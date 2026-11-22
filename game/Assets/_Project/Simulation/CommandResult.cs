namespace ComeUp.Simulation
{
    /// <summary>Outcome of a player command. A rejected command is normal gameplay, not an exception.</summary>
    public sealed class CommandResult
    {
        public static readonly CommandResult Ok = new CommandResult(null);

        public string? Error { get; }
        public bool Succeeded => Error == null;

        private CommandResult(string? error) => Error = error;

        public static CommandResult Fail(string error) => new CommandResult(error);

        public override string ToString() => Succeeded ? "Ok" : "Rejected: " + Error;
    }
}
