using ComeUp.Simulation;
using Xunit;

namespace ComeUp.Simulation.Tests;

public class HustlerSimulationTests
{
    private const int Day = HustlerConfig.MinutesPerDay;

    private static HustlerSimulation NewSim(long dirtyCash = 200, ulong seed = 1)
    {
        var config = HustlerConfig.FromEconomyDoc();
        var state = HustlerSimulation.NewGame(config, seed);
        state.DirtyCash = dirtyCash;
        return new HustlerSimulation(config, state);
    }

    [Fact]
    public void NewGame_StartsFromEconomyDoc()
    {
        var sim = new HustlerSimulation(HustlerConfig.FromEconomyDoc(), HustlerSimulation.NewGame(HustlerConfig.FromEconomyDoc(), 1));

        Assert.Equal(200, sim.State.DirtyCash);
        Assert.Equal(5000, sim.State.DebtBalance);
        Assert.True(sim.State.HasMotelRoom);
        Assert.Equal(GameState.CurrentVersion, sim.State.Version);
    }

    [Fact]
    public void Midnight_ChargesMotelAndGarage()
    {
        var sim = NewSim(dirtyCash: 1000);
        Assert.True(sim.RentGarage().Succeeded);

        sim.Advance(Day);

        Assert.Equal(1000 - 150 - 40 - 150, sim.State.DirtyCash);
        Assert.True(sim.State.HasGarage);
    }

    [Fact]
    public void Midnight_UnpaidGarageRent_LosesGarage()
    {
        var sim = NewSim(dirtyCash: 150);
        sim.RentGarage();

        sim.Advance(Day);

        Assert.False(sim.State.HasGarage);
        Assert.False(sim.State.HasMotelRoom);
    }

    [Fact]
    public void WeekEnd_CollectsShortfallOfInstallment()
    {
        var sim = NewSim(dirtyCash: 5000);
        sim.PayDebt(400);

        sim.Advance(7 * Day);

        Assert.Equal(5000 - 1000, sim.State.DebtBalance);
        Assert.Equal(5000 - 1000 - 7 * 40, sim.State.DirtyCash);
        Assert.Equal(0, sim.State.MissedPayments);
    }

    [Fact]
    public void WeekEnd_PaidAheadOfSchedule_CollectsNothing()
    {
        var sim = NewSim(dirtyCash: 5000);
        sim.PayDebt(1500);

        sim.Advance(7 * Day);

        Assert.Equal(3500, sim.State.DebtBalance);
        Assert.Equal(0, sim.State.DebtPaidThisWeek);
    }

    [Fact]
    public void WeekEnd_CantPay_AddsPenalty()
    {
        var sim = NewSim(dirtyCash: 1000);

        sim.Advance(7 * Day);

        Assert.Equal(6000, sim.State.DebtBalance);
        Assert.Equal(1, sim.State.MissedPayments);
        Assert.Equal(1000 - 7 * 40, sim.State.DirtyCash);
    }

    [Fact]
    public void WeekEnd_LastSmallBalance_CollectsOnlyWhatIsOwed()
    {
        var sim = NewSim(dirtyCash: 6000);
        sim.PayDebt(4700);
        sim.Advance(7 * Day); // week 1: paid ahead
        sim.Advance(7 * Day); // week 2: $300 left

        Assert.Equal(0, sim.State.DebtBalance);
        Assert.Equal(6000 - 4700 - 300 - 14 * 40, sim.State.DirtyCash);
    }

    [Fact]
    public void PayDebt_RejectsMoreThanCashOrBalance()
    {
        var sim = NewSim(dirtyCash: 100);

        Assert.False(sim.PayDebt(101).Succeeded);
        sim.State.DirtyCash = 10_000;
        Assert.False(sim.PayDebt(5001).Succeeded);
    }

    [Fact]
    public void StealCar_EnforcesLockpickAndHackingTool()
    {
        var sim = NewSim();

        Assert.True(sim.StealCar(CarTier.Junker).Succeeded);
        Assert.False(sim.StealCar(CarTier.Mid).Succeeded);
        sim.State.LockpickLevel = 3;
        Assert.False(sim.StealCar(CarTier.Premium).Succeeded);
        sim.State.HasHackingTool = true;
        Assert.True(sim.StealCar(CarTier.Premium).Succeeded);
    }

    [Fact]
    public void StripCar_InGarage_GivesFullValue_InAlley_Reduced()
    {
        var garage = NewSim(dirtyCash: 1000, seed: 7);
        var alley = NewSim(dirtyCash: 1000, seed: 7);
        garage.RentGarage();
        garage.StealCar(CarTier.Junker);
        alley.StealCar(CarTier.Junker);

        garage.StripCar();
        alley.StripCar();

        Assert.InRange(garage.State.PartsValue, 250, 400);
        Assert.Equal(garage.State.PartsValue * 60 / 100, alley.State.PartsValue);
        Assert.Empty(garage.State.StolenCars);
    }

    [Theory]
    [InlineData(-1, 510)]
    [InlineData(0, 600)]
    [InlineData(1, 690)]
    public void SellParts_PaysFenceRateWithHaggle(double haggle, long expected)
    {
        var sim = NewSim(dirtyCash: 0);
        sim.State.PartsValue = 1000;

        sim.SellParts(haggle);

        Assert.Equal(expected, sim.State.DirtyCash);
        Assert.Equal(0, sim.State.PartsValue);
    }

    [Theory]
    [InlineData(0.0, 200)]
    [InlineData(1.0, 450)]
    public void PrintBatch_FinishesAfter20RealMinutes_SellsByQuality(double quality, long expected)
    {
        var sim = NewSim(dirtyCash: 2600);
        sim.BuyPrinter();
        sim.StartPrintBatch(quality);
        Assert.Equal(0, sim.State.DirtyCash);

        sim.Advance(HustlerConfig.RealMinutes(20) - 1);
        Assert.False(sim.SellFakeCash().Succeeded);
        sim.Advance(1);
        Assert.True(sim.SellFakeCash().Succeeded);

        Assert.Equal(expected, sim.State.DirtyCash);
    }

    [Fact]
    public void SameSeed_SameOutcome()
    {
        long Play(ulong seed)
        {
            var sim = NewSim(seed: seed);
            for (int i = 0; i < 20; i++)
            {
                sim.StealCar(CarTier.Junker);
                sim.StripCar();
            }
            return sim.State.PartsValue;
        }

        Assert.Equal(Play(42), Play(42));
        Assert.NotEqual(Play(42), Play(43));
    }
}
