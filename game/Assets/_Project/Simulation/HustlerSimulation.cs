using System;

namespace ComeUp.Simulation
{
    /// <summary>
    /// Hustler layer rules. Presentation calls the command methods; time moves only through Advance.
    /// Runs on the host only.
    /// </summary>
    public sealed class HustlerSimulation
    {
        public HustlerConfig Config { get; }
        public GameState State { get; }

        public HustlerSimulation(HustlerConfig config, GameState state)
        {
            Config = config ?? throw new ArgumentNullException(nameof(config));
            State = state ?? throw new ArgumentNullException(nameof(state));
        }

        public static GameState NewGame(HustlerConfig config, ulong seed)
        {
            return new GameState
            {
                RngState = Rng.Seed(seed),
                DirtyCash = config.StartingDirtyCash,
                DebtBalance = config.StartingDebt,
                HasMotelRoom = true,
                LockpickLevel = config.StartingLockpickLevel,
            };
        }

        public void Advance(long minutes)
        {
            if (minutes < 0)
                throw new ArgumentOutOfRangeException(nameof(minutes), minutes, "Time can't run backwards.");

            for (long i = 0; i < minutes; i++)
            {
                State.Minute++;
                if (State.Batch != null && State.Minute >= State.Batch.ReadyAtMinute)
                    FinishBatch();
                if (State.Minute % HustlerConfig.MinutesPerDay == 0)
                    StartNewDay();
            }
        }

        public CommandResult StealCar(CarTier tier)
        {
            CarTierConfig car = Config.Tier(tier);
            if (State.LockpickLevel < car.RequiredLockpickLevel)
                return CommandResult.Fail($"{tier} needs lockpick level {car.RequiredLockpickLevel}.");
            if (car.RequiresHackingTool && !State.HasHackingTool)
                return CommandResult.Fail($"{tier} needs a hacking tool.");

            State.StolenCars.Add(tier);
            return CommandResult.Ok;
        }

        public CommandResult StripCar()
        {
            if (State.StolenCars.Count == 0)
                return CommandResult.Fail("No stolen car to strip.");

            CarTier tier = State.StolenCars[0];
            State.StolenCars.RemoveAt(0);
            CarTierConfig car = Config.Tier(tier);
            long value = Rng.Range(State, car.MinPartValue, car.MaxPartValue);
            if (!State.HasGarage)
                value = value * Config.AlleyStripYieldPercent / 100;
            State.PartsValue += value;
            return CommandResult.Ok;
        }

        /// <param name="haggle">-1 (lost the haggle) .. 1 (won it), from the haggling minigame.</param>
        public CommandResult SellParts(double haggle)
        {
            if (haggle < -1 || haggle > 1)
                throw new ArgumentOutOfRangeException(nameof(haggle), haggle, "Haggle must be within -1..1.");
            if (State.PartsValue == 0)
                return CommandResult.Fail("No parts to sell.");

            double rate = Config.FencePayoutPercent / 100.0 * (1 + haggle * Config.HaggleRangePercent / 100.0);
            State.DirtyCash += (long)Math.Round(State.PartsValue * rate);
            State.PartsValue = 0;
            return CommandResult.Ok;
        }

        /// <summary>The first day is paid up front so renting just before midnight isn't a free day.</summary>
        public CommandResult RentGarage()
        {
            if (State.HasGarage)
                return CommandResult.Fail("Garage already rented.");
            if (State.DirtyCash < Config.GarageRentPerDay)
                return CommandResult.Fail($"Garage rent is ${Config.GarageRentPerDay}.");

            State.DirtyCash -= Config.GarageRentPerDay;
            State.HasGarage = true;
            return CommandResult.Ok;
        }

        public CommandResult BuyPrinter()
        {
            if (State.HasPrinter)
                return CommandResult.Fail("Printer already owned.");
            if (State.DirtyCash < Config.PrinterPrice)
                return CommandResult.Fail($"Printer costs ${Config.PrinterPrice}.");

            State.DirtyCash -= Config.PrinterPrice;
            State.HasPrinter = true;
            return CommandResult.Ok;
        }

        /// <param name="quality">0..1, from the hand-done steps (paper, drying, aging).</param>
        public CommandResult StartPrintBatch(double quality)
        {
            if (quality < 0 || quality > 1)
                throw new ArgumentOutOfRangeException(nameof(quality), quality, "Quality must be within 0..1.");
            if (!State.HasPrinter)
                return CommandResult.Fail("No printer.");
            if (State.Batch != null)
                return CommandResult.Fail("A batch is already printing.");
            if (State.DirtyCash < Config.PrintBatchSuppliesCost)
                return CommandResult.Fail($"Paper and ink cost ${Config.PrintBatchSuppliesCost}.");

            State.DirtyCash -= Config.PrintBatchSuppliesCost;
            State.Batch = new PrintBatch { ReadyAtMinute = State.Minute + Config.PrintBatchMinutes, Quality = quality };
            return CommandResult.Ok;
        }

        public CommandResult SellFakeCash()
        {
            if (State.FakeCash.Count == 0)
                return CommandResult.Fail("No fake cash to sell.");

            int spread = Config.FakeCashMaxPricePercent - Config.FakeCashMinPricePercent;
            foreach (FakeCashLot lot in State.FakeCash)
            {
                double percent = Config.FakeCashMinPricePercent + spread * lot.Quality;
                State.DirtyCash += (long)Math.Round(lot.FaceValue * percent / 100.0);
            }
            State.FakeCash.Clear();
            return CommandResult.Ok;
        }

        public CommandResult PayDebt(long amount)
        {
            if (amount <= 0)
                throw new ArgumentOutOfRangeException(nameof(amount), amount, "Payment must be positive.");
            if (State.DebtBalance == 0)
                return CommandResult.Fail("No debt left.");
            if (amount > State.DebtBalance)
                return CommandResult.Fail($"Only ${State.DebtBalance} is owed.");
            if (amount > State.DirtyCash)
                return CommandResult.Fail($"Only ${State.DirtyCash} in hand.");

            State.DirtyCash -= amount;
            State.DebtBalance -= amount;
            State.DebtPaidThisWeek += amount;
            return CommandResult.Ok;
        }

        private void FinishBatch()
        {
            State.FakeCash.Add(new FakeCashLot { FaceValue = Config.PrintBatchFaceValue, Quality = State.Batch!.Quality });
            State.Batch = null;
        }

        private void StartNewDay()
        {
            if (State.HasMotelRoom)
                State.HasMotelRoom = TryPay(Config.MotelRentPerDay);
            if (State.HasGarage)
                State.HasGarage = TryPay(Config.GarageRentPerDay);
            if (State.Day % HustlerConfig.DaysPerWeek == 0)
                CollectInstallment();
        }

        /// <summary>
        /// Whatever the player paid this week counts; the loan shark takes the rest of the installment
        /// in one go or adds the penalty. Escalation beyond the penalty (beating, car taken) is presentation's job,
        /// driven by MissedPayments.
        /// </summary>
        private void CollectInstallment()
        {
            long due = Math.Min(Config.WeeklyInstallment, State.DebtBalance + State.DebtPaidThisWeek) - State.DebtPaidThisWeek;
            State.DebtPaidThisWeek = 0;
            if (due <= 0)
                return;

            if (TryPay(due))
            {
                State.DebtBalance -= due;
                return;
            }
            State.DebtBalance += State.DebtBalance * Config.MissedPaymentPenaltyPercent / 100;
            State.MissedPayments++;
        }

        private bool TryPay(long amount)
        {
            if (State.DirtyCash < amount)
                return false;
            State.DirtyCash -= amount;
            return true;
        }
    }
}
