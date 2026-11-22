using System;

namespace ComeUp.Simulation
{
    /// <summary>
    /// xorshift64* over a state stored in GameState, so a loaded save keeps rolling the same numbers.
    /// System.Random can't be serialised.
    /// </summary>
    public static class Rng
    {
        public static ulong Seed(ulong seed) => seed == 0 ? 0x9E3779B97F4A7C15UL : seed;

        public static long Range(GameState state, long minInclusive, long maxInclusive)
        {
            if (maxInclusive < minInclusive)
                throw new ArgumentException($"Empty range [{minInclusive}, {maxInclusive}].");

            ulong x = state.RngState;
            x ^= x >> 12;
            x ^= x << 25;
            x ^= x >> 27;
            state.RngState = x;
            ulong span = (ulong)(maxInclusive - minInclusive) + 1;
            // shortcut: modulo bias is negligible for spans of a few thousand.
            return minInclusive + (long)((x * 0x2545F4914F6CDD1DUL) % span);
        }
    }
}
