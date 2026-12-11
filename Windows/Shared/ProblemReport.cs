using System.Runtime.InteropServices;

namespace Webby;

/// <summary>
/// Builds a prefilled GitHub “new issue” page. Webby only opens the page in the user’s browser.
/// Nothing is sent until the user reviews and submits the issue on GitHub.
/// </summary>
static class ProblemReport
{
    internal const string NewIssue = "https://github.com/iWr4tH/Webby/issues/new";
    internal const string Title = "Problem report";

    /// <summary>Keep this text identical to <c>WebbyProblemReport.body</c> in the Mac edition.</summary>
    internal static string Body(string appVersion, string system) =>
        "**Describe the problem**\n\n\n\n"
        + "**Info**\n\n"
        + $"- Webby version: {appVersion}\n"
        + $"- Operating system: {system}\n\n"
        + "<!-- Remove personal information and private website addresses before you submit. -->";

    internal static string Address(string appVersion, string system) =>
        $"{NewIssue}?labels=bug&title={Uri.EscapeDataString(Title)}&body={Uri.EscapeDataString(Body(appVersion, system))}";

    /// <summary>For example, “0.3.1 (Windows, x64)”, naming the processor the app was built for.</summary>
    internal static string AppVersion(Version? version, Architecture process) =>
        $"{(version ?? new Version(0, 0, 0)).ToString(3)} (Windows, {Name(process)})";

    /// <summary>For example, “Windows 11 (10.0.26100, ARM64)”. Windows 11 still reports version 10.0.</summary>
    internal static string System(Version version, Architecture os)
    {
        string name = version.Major == 10 && version.Build >= 22000 ? "Windows 11" : $"Windows {version.Major}";
        return $"{name} ({version.Major}.{version.Minor}.{version.Build}, {Name(os)})";
    }

    private static string Name(Architecture architecture) => architecture switch
    {
        Architecture.Arm64 => "ARM64",
        _ => architecture.ToString().ToLowerInvariant()
    };

    internal static string CurrentAddress(Version? appVersion) => Address(
        AppVersion(appVersion, RuntimeInformation.ProcessArchitecture),
        System(Environment.OSVersion.Version, RuntimeInformation.OSArchitecture));
}
