using System.Collections.Generic;

namespace ComeUp.Simulation
{
    /// <summary>
    /// Everything a save must hold. Public fields so Unity's JsonUtility and System.Text.Json can both serialise it.
    /// </summary>
    public sealed class GameState
    {
        public const int CurrentVersion = 1;

        public int Version = CurrentVersion;
        public long Minute;
        public ulong RngState;

        public long DirtyCash;

        public long DebtBalance;
        public long DebtPaidThisWeek;
        public int MissedPayments;

        public bool HasMotelRoom;
        public bool HasGarage;

        public int LockpickLevel;
        public bool HasHackingTool;
        public List<CarTier> StolenCars = new List<CarTier>();
        public long PartsValue;

        public bool HasPrinter;
        public PrintBatch? Batch;
        public List<FakeCashLot> FakeCash = new List<FakeCashLot>();

        public long Day => Minute / HustlerConfig.MinutesPerDay;
    }
}
