namespace Webby;

/// <summary>How Webby holds off sleep while it runs. The Mac edition uses the same three choices.</summary>
enum KeepAwake { Off, System, SystemAndDisplay }

static class KeepAwakeState
{
    internal const uint Continuous = 0x80000000;
    internal const uint SystemRequired = 0x00000001;
    internal const uint DisplayRequired = 0x00000002;

    internal static string Title(KeepAwake mode) => mode switch
    {
        KeepAwake.System => "Keep the computer awake",
        KeepAwake.SystemAndDisplay => "Keep the computer and display awake",
        _ => "Off"
    };

    /// <summary>The flags for SetThreadExecutionState. Continuous alone releases an earlier request.</summary>
    internal static uint ExecutionState(KeepAwake mode) => mode switch
    {
        KeepAwake.System => Continuous | SystemRequired,
        KeepAwake.SystemAndDisplay => Continuous | SystemRequired | DisplayRequired,
        _ => Continuous
    };
}
