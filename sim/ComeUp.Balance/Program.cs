// Plays scripted "normal play" through the simulation and checks the targets in docs/ECONOMY.md.
// Exit code 1 if any check fails, so it can gate balance changes.
using ComeUp.Simulation;

const int Seeds = 50;
const double TargetDebtDay = 10;
int stealMinutes = HustlerConfig.RealMinutes(4);
int stripMinutes = HustlerConfig.RealMinutes(3);
int sellMinutes = HustlerConfig.RealMinutes(3);
int runMinutes = stealMinutes + stripMinutes + sellMinutes;
var config = HustlerConfig.FromEconomyDoc();
// Bench measurements isolate one loop: no rent, no debt.
var benchConfig = HustlerConfig.FromEconomyDoc();
benchConfig.GarageRentPerDay = 0;
benchConfig.MotelRentPerDay = 0;
var failures = new List<string>();

Console.WriteLine("Come Up — Hustler balance report (first-pass numbers, " + Seeds + " seeds, haggle 0)\n");

// --- Income per real hour per loop -------------------------------------------------------------
Console.WriteLine("Income per real hour (dirty cash, before rent):");
foreach (var (label, tier, garage) in new[]
{
    ("Junker, alley", CarTier.Junker, false), ("Junker, garage", CarTier.Junker, true),
    ("Mid, garage", CarTier.Mid, true), ("Premium, garage", CarTier.Premium, true),
})
{
    double perHour = Average(seed =>
    {
        var sim = Bench(seed, cash: 0);
        sim.State.HasGarage = garage;
        sim.State.LockpickLevel = 3;
        sim.State.HasHackingTool = true;
        for (int i = 0; i < 6; i++) ChopRun(sim, tier);
        return sim.State.DirtyCash;
    });
    Console.WriteLine($"  {label,-18} {perHour,8:N0}");
}
foreach (double quality in new[] { 0.0, 0.5, 1.0 })
{
    double batchesPerHour = 60.0 / 20;
    double net = config.PrintBatchFaceValue * Lerp(config.FakeCashMinPricePercent, config.FakeCashMaxPricePercent, quality) / 100
                 - config.PrintBatchSuppliesCost;
    Console.WriteLine($"  {"Printer, q " + quality,-18} {net * batchesPerHour,8:N0}  (runs alongside car theft)");
}

// --- Garage pays for itself within one in-game day ---------------------------------------------
const int GarageRuns = 10;
double runsPerDay = (double)HustlerConfig.MinutesPerDay / runMinutes;
double garageGain = Average(seed =>
{
    var alley = Bench(seed, cash: 0);
    var garage = Bench(seed, cash: 0);
    garage.State.HasGarage = true;
    for (int i = 0; i < GarageRuns; i++)
    {
        ChopRun(alley, CarTier.Junker);
        ChopRun(garage, CarTier.Junker);
    }
    return garage.State.DirtyCash - alley.State.DirtyCash;
}) / GarageRuns * runsPerDay;
Check($"Garage pays for itself in 1 in-game day (extra ${garageGain:N0}/day vs rent ${config.GarageRentPerDay})",
    garageGain >= config.GarageRentPerDay);

// --- Printer pays for itself within ~2 real hours ----------------------------------------------
foreach (double quality in new[] { 0.0, 0.5, 1.0 })
{
    var sim = Bench(1, cash: config.PrinterPrice + 100_000);
    long start = sim.State.DirtyCash;
    sim.BuyPrinter();
    while (sim.State.DirtyCash < start)
    {
        Require(sim.StartPrintBatch(quality));
        sim.Advance(config.PrintBatchMinutes);
        Require(sim.SellFakeCash());
    }
    double hours = sim.State.Minute / 60.0 / HustlerConfig.GameMinutesPerRealMinute;
    Check($"Printer at quality {quality:0.0} pays back in {hours:0.0} real h (target <= ~2 h)", hours <= 2.25);
}

// --- Debt payable by day ~10 with normal play --------------------------------------------------
Console.WriteLine();
foreach (var (label, buyPrinter, lockpick) in new[]
{
    ("junkers only", false, 1), ("junkers + printer q 0.5", true, 1), ("mid cars from the start (lockpick 2)", false, 2),
})
{
    var outcomes = Enumerable.Range(1, Seeds).Select(seed => PlayDebtScenario((ulong)seed, buyPrinter, lockpick)).ToList();
    var paid = outcomes.Where(o => o.PaidOnDay != null).Select(o => o.PaidOnDay!.Value).ToList();
    string when = paid.Count == 0 ? "never within 21 days" : $"median day {Median(paid):0.0}, {paid.Count}/{Seeds} seeds paid off";
    Check($"Debt, {label}: {when}; missed payments avg {outcomes.Average(o => o.Missed):0.0}",
        paid.Count == Seeds && Median(paid) <= TargetDebtDay + 1);
}

Console.WriteLine(failures.Count == 0 ? "\nAll checks pass." : $"\n{failures.Count} check(s) fail.");
return failures.Count == 0 ? 0 : 1;

// Normal play: chop-shop runs back to back, garage after ~1 real hour, pay debt with cash above a $300 reserve.
// Debt days are fractional in-game days; the doc target is day ~10.
(double? PaidOnDay, int Missed) PlayDebtScenario(ulong seed, bool buyPrinter, int lockpick)
{
    var sim = new HustlerSimulation(config, HustlerSimulation.NewGame(config, seed));
    sim.State.LockpickLevel = lockpick;
    CarTier tier = lockpick >= 2 ? CarTier.Mid : CarTier.Junker;
    long garageAt = HustlerConfig.RealMinutes(60);
    const long reserve = 300;
    while (sim.State.Day < 21)
    {
        if (!sim.State.HasGarage && sim.State.Minute >= garageAt) sim.RentGarage();
        if (buyPrinter && !sim.State.HasPrinter && sim.State.HasGarage && sim.State.DirtyCash >= config.PrinterPrice + reserve)
            sim.BuyPrinter();
        if (sim.State.HasPrinter && sim.State.Batch == null)
        {
            if (sim.State.FakeCash.Count > 0) sim.SellFakeCash();
            sim.StartPrintBatch(0.5);
        }

        ChopRun(sim, tier);

        // While saving for the printer, only the weekly collection touches the debt.
        bool savingForPrinter = buyPrinter && !sim.State.HasPrinter;
        long spare = Math.Min(sim.State.DirtyCash - reserve, sim.State.DebtBalance);
        if (spare > 0 && !savingForPrinter) Require(sim.PayDebt(spare));
        if (sim.State.DebtBalance == 0)
            return ((double)sim.State.Minute / HustlerConfig.MinutesPerDay, sim.State.MissedPayments);
    }
    return (null, sim.State.MissedPayments);
}

void ChopRun(HustlerSimulation sim, CarTier tier)
{
    Require(sim.StealCar(tier));
    sim.Advance(stealMinutes);
    Require(sim.StripCar());
    sim.Advance(stripMinutes);
    Require(sim.SellParts(0));
    sim.Advance(sellMinutes);
}

HustlerSimulation Bench(ulong seed, long cash)
{
    var state = HustlerSimulation.NewGame(benchConfig, seed);
    state.DirtyCash = cash;
    state.DebtBalance = 0;
    return new HustlerSimulation(benchConfig, state);
}

double Average(Func<ulong, long> measure) => Enumerable.Range(1, Seeds).Average(s => (double)measure((ulong)s));

double Median(List<double> values)
{
    var sorted = values.OrderBy(v => v).ToList();
    int mid = sorted.Count / 2;
    return sorted.Count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}

static double Lerp(double a, double b, double t) => a + (b - a) * t;

static void Require(CommandResult result)
{
    if (!result.Succeeded) throw new InvalidOperationException("Scripted play hit a rejected command: " + result.Error);
}

void Check(string description, bool pass)
{
    Console.WriteLine($"  [{(pass ? "PASS" : "FAIL")}] {description}");
    if (!pass) failures.Add(description);
}
