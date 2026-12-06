using System.ComponentModel;
using System.Diagnostics;
using Microsoft.Web.WebView2.Core;

namespace Webby;

/// <summary>Finds the Microsoft Edge WebView2 Runtime, which Windows needs to show websites.</summary>
static class BrowserRuntime
{
    internal const string DownloadAddress = "https://developer.microsoft.com/microsoft-edge/webview2/#download-section";

    internal static string? Version()
    {
        try
        {
            return CoreWebView2Environment.GetAvailableBrowserVersionString();
        }
        catch (Exception error) when (error is WebView2RuntimeNotFoundException or FileNotFoundException
            or DllNotFoundException or BadImageFormatException or System.Runtime.InteropServices.COMException)
        {
            return null;
        }
    }

    internal static bool IsAvailable => !string.IsNullOrEmpty(Version());

    internal static string Description => Version() is { Length: > 0 } version
        ? $"Browser: Microsoft Edge WebView2 {version}"
        : "Microsoft Edge WebView2 Runtime is missing. Webby needs it to show websites.";

    internal static bool OpenDownload() => Shell.Open(DownloadAddress);
}

static class Shell
{
    internal static bool Open(string target, string? arguments = null)
    {
        try
        {
            using var process = Process.Start(new ProcessStartInfo(target)
            {
                Arguments = arguments ?? "",
                UseShellExecute = true
            });
            return true;
        }
        catch (Exception error) when (error is Win32Exception or InvalidOperationException or FileNotFoundException)
        {
            return false;
        }
    }

    internal static bool OpenScreenSaverSettings() => Open("control.exe", "desk.cpl,,@screensaver");

    /// <summary>Runs Webby's own full-screen saver once so the user can try it.</summary>
    internal static bool PreviewScreenSaver() =>
        Environment.ProcessPath is string path && Open(path, "/s");

    /// <summary>
    /// Makes Webby the Windows screen saver through the standard "Install" action for a .scr file.
    /// Webby.scr is the same program as Webby.exe; it is created beside Webby.exe when missing or older.
    /// </summary>
    internal static string? InstallScreenSaver()
    {
        string? path = Environment.ProcessPath;
        if (path is null) return "Webby couldn’t find its own program file.";
        string saver = string.Equals(Path.GetExtension(path), ".scr", StringComparison.OrdinalIgnoreCase)
            ? path : Path.ChangeExtension(path, ".scr");
        try
        {
            if (!string.Equals(saver, path, StringComparison.OrdinalIgnoreCase)
                && (!File.Exists(saver) || File.GetLastWriteTimeUtc(saver) < File.GetLastWriteTimeUtc(path)
                    || new FileInfo(saver).Length != new FileInfo(path).Length))
                File.Copy(path, saver, overwrite: true);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            return "Webby couldn’t create Webby.scr in its folder. Move Webby to a folder you can change, or right-click Webby.scr and choose Install.";
        }

        return Open("rundll32.exe", $"desk.cpl,InstallScreenSaver \"{saver}\"")
            ? null : "Windows couldn’t open Screen Saver Settings.";
    }
}
