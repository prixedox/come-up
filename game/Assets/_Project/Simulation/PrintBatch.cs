namespace ComeUp.Simulation
{
    public sealed class PrintBatch
    {
        public long ReadyAtMinute;

        /// <summary>0..1, from the hand-done steps (paper, drying, aging).</summary>
        public double Quality;
    }
}
