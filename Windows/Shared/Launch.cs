using System.Globalization;

namespace Webby;

enum RunMode { Settings, Background, RunSaver, ConfigureSaver, PreviewSaver, Invalid }

record Launch(RunMode Mode, nint Parent = 0)
{
    internal const string BackgroundArgument = "--background";

    internal static Launch Parse(string[] args, bool saverFile)
    {
        if (args.Length == 0) return new(saverFile ? RunMode.ConfigureSaver : RunMode.Settings);
        if (!saverFile && args.Length == 1 && string.Equals(args[0], BackgroundArgument, StringComparison.OrdinalIgnoreCase))
            return new(RunMode.Background);
        if (args.Length > 2) return new(RunMode.Invalid);

        string[] flag = args[0].Split(':', 2);
        string command = flag[0].TrimStart('/', '-').ToLowerInvariant();
        if (command == "s" && args.Length == 1 && flag.Length == 1) return new(RunMode.RunSaver);

        string? handle = flag.Length == 2 ? flag[1] : args.ElementAtOrDefault(1);
        if (flag.Length == 2 && args.Length != 1) return new(RunMode.Invalid);
        if (command == "c" && handle is null) return new(RunMode.ConfigureSaver);
        if (!nint.TryParse(handle, NumberStyles.None, CultureInfo.InvariantCulture, out var parent) || parent <= 0)
            return new(RunMode.Invalid);

        return command switch
        {
            "c" => new(RunMode.ConfigureSaver, parent),
            "p" => new(RunMode.PreviewSaver, parent),
            _ => new(RunMode.Invalid)
        };
    }
}
