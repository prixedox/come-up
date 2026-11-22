using System;

namespace ComeUp.Simulation
{
    /// <summary>
    /// Tunable numbers for the Hustler layer. Plain data so tests can hand-write it;
    /// later filled from ScriptableObjects. All durations are in-game minutes, money in whole dollars.
    /// </summary>
    public sealed class HustlerConfig
    {
        public const int MinutesPerDay = 24 * 60;
        public const int DaysPerWeek = 7;

        /// <summary>1 in-game day = 24 real minutes, so one real minute is one in-game hour.</summary>
        public const int GameMinutesPerRealMinute = MinutesPerDay / 24;

        public long StartingDirtyCash;
        public long StartingDebt;
        public long WeeklyInstallment;
        public int MissedPaymentPenaltyPercent;
        public long MotelRentPerDay;
        public long GarageRentPerDay;
        public int StartingLockpickLevel;

        public CarTierConfig Junker = new CarTierConfig();
        public CarTierConfig Mid = new CarTierConfig();
        public CarTierConfig Premium = new CarTierConfig();

        public int AlleyStripYieldPercent;
        public int FencePayoutPercent;
        public int HaggleRangePercent;

        public long PrinterPrice;
        public long PrintBatchSuppliesCost;
        public long PrintBatchFaceValue;
        public int PrintBatchMinutes;
        public int FakeCashMinPricePercent;
        public int FakeCashMaxPricePercent;

        public CarTierConfig Tier(CarTier tier)
        {
            switch (tier)
            {
                case CarTier.Junker: return Junker;
                case CarTier.Mid: return Mid;
                case CarTier.Premium: return Premium;
                default: throw new ArgumentOutOfRangeException(nameof(tier), tier, "Unknown car tier.");
            }
        }

        public static int RealMinutes(int realMinutes) => realMinutes * GameMinutesPerRealMinute;

        /// <summary>First-pass numbers from docs/ECONOMY.md.</summary>
        public static HustlerConfig FromEconomyDoc()
        {
            return new HustlerConfig
            {
                StartingDirtyCash = 200,
                StartingDebt = 5000,
                WeeklyInstallment = 1000,
                MissedPaymentPenaltyPercent = 20,
                MotelRentPerDay = 40,
                GarageRentPerDay = 150,
                StartingLockpickLevel = 1,
                Junker = new CarTierConfig { MinPartValue = 250, MaxPartValue = 400, RequiredLockpickLevel = 1 },
                Mid = new CarTierConfig { MinPartValue = 600, MaxPartValue = 900, RequiredLockpickLevel = 2 },
                Premium = new CarTierConfig
                {
                    MinPartValue = 1500, MaxPartValue = 2500, RequiredLockpickLevel = 3, RequiresHackingTool = true,
                },
                // Assumption: ECONOMY.md says "fewer parts" in the alley but gives no number.
                AlleyStripYieldPercent = 60,
                FencePayoutPercent = 60,
                HaggleRangePercent = 15,
                PrinterPrice = 2500,
                PrintBatchSuppliesCost = 100,
                PrintBatchFaceValue = 1000,
                PrintBatchMinutes = RealMinutes(20),
                FakeCashMinPricePercent = 20,
                FakeCashMaxPricePercent = 45,
            };
        }
    }
}
