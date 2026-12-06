using Microsoft.Win32;

namespace Webby;

static class LaunchAtLogin
{
    private const string RunPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string EntryName = "Webby";

    internal static bool IsRegistered()
    {
        using RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunPath);
        return key?.GetValue(EntryName) is string command && !string.IsNullOrWhiteSpace(command);
    }

    internal static void SetRegistered(bool enabled)
    {
        if (!enabled)
        {
            using RegistryKey? key = Registry.CurrentUser.OpenSubKey(RunPath, writable: true);
            key?.DeleteValue(EntryName, throwOnMissingValue: false);
            return;
        }

        string path = Environment.ProcessPath ?? throw new IOException("No executable path.");
        string command = $"\"{path}\" {Launch.BackgroundArgument}";
        if (command.Length > 260) throw new IOException("The executable path is too long for Windows startup.");
        using RegistryKey keyForWrite = Registry.CurrentUser.CreateSubKey(RunPath);
        keyForWrite.SetValue(EntryName, command, RegistryValueKind.String);
    }
}
