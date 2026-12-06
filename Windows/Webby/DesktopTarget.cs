namespace Webby;

record DesktopTarget(nint Parent, nint Icons)
{
    internal bool IsRaised => Icons != 0;
    internal bool IsAlive => Native.IsWindow(Parent)
        && (!IsRaised || (Native.IsWindow(Icons) && Native.GetParent(Icons) == Parent));

    internal static DesktopTarget? Find()
    {
        nint progman = Native.FindWindow("Progman", null);
        uint shell = Native.ProcessId(Native.GetShellWindow());
        if (progman == 0 || shell == 0 || Native.ProcessId(progman) != shell) return null;

        DesktopTarget? target = Locate(progman, shell);
        if (target is not null) return target;

        const uint raiseDesktop = 0x052C;
        const uint abortIfHung = 0x0002;
        Native.SendMessageTimeout(progman, raiseDesktop, 0xD, 0, abortIfHung, 350, out _);
        Native.SendMessageTimeout(progman, raiseDesktop, 0xD, 1, abortIfHung, 350, out _);
        return Locate(progman, shell);
    }

    private static DesktopTarget? Locate(nint progman, uint shell)
    {
        nint icons = Native.FindWindowEx(progman, 0, "SHELLDLL_DefView", null);
        bool raised = ((long)Native.GetWindowStyle(progman, Native.ExStyle) & Native.NoRedirectionBitmap) != 0;
        if (raised)
        {
            nint worker = icons == 0 ? 0 : Native.FindWindowEx(progman, icons, "WorkerW", null);
            return worker != 0 && Native.ProcessId(icons) == shell && Native.ProcessId(worker) == shell
                ? new DesktopTarget(progman, icons) : null;
        }

        DesktopTarget? target = null;
        Native.EnumWindows((window, _) =>
        {
            if (Native.ProcessId(window) != shell || Native.FindWindowEx(window, 0, "SHELLDLL_DefView", null) == 0)
                return true;

            nint worker = Native.FindWindowEx(0, window, "WorkerW", null);
            if (worker == 0 || Native.ProcessId(worker) != shell || Native.FindWindowEx(worker, 0, "SHELLDLL_DefView", null) != 0)
                return true;

            target = new DesktopTarget(worker, 0);
            return false;
        }, 0);

        return target;
    }
}
