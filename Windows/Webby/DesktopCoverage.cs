using System.Runtime.InteropServices;

namespace Webby;

/// One watcher per active movie desktop. The UI thread installs and removes
/// the out-of-context hooks and receives the callbacks on its message loop.
sealed class DesktopCoverage : IDisposable
{
    private const uint Foreground = 0x0003, MoveStart = 0x000A, MoveEnd = 0x000B;
    private const uint MinimizeStart = 0x0016, MinimizeEnd = 0x0017, DesktopSwitch = 0x0020;
    private const uint Destroy = 0x8001, Hide = 0x8003, Reorder = 0x8004, StateChange = 0x800A, LocationChange = 0x800B;
    private const uint Cloaked = 0x8017, Uncloaked = 0x8018;
    private const int SettleMs = 120;

    private readonly DesktopTarget desktop;
    private readonly Surface[] plan;
    private readonly BrowserSurface[] pages;
    private readonly Rectangle[] windows = new Rectangle[MotionCoverage.MaxWindows];
    private readonly Native.WinEventCallback callback;
    private readonly List<nint> hooks = [];
    private readonly System.Windows.Forms.Timer changes = new();
    private bool anyCovered;
    private bool disposed;

    private DesktopCoverage(DesktopTarget desktop, Surface[] plan, BrowserSurface[] pages)
    {
        this.desktop = desktop;
        this.plan = plan;
        this.pages = pages;
        callback = WindowChanged;
        changes.Tick += CheckChanges;
    }

    internal static DesktopCoverage? Start(DesktopTarget desktop, Surface[] plan, BrowserSurface[] pages)
    {
        var watcher = new DesktopCoverage(desktop, plan, pages);
        if (!watcher.Listen(Foreground, Foreground) || !watcher.Listen(MoveStart, MoveEnd)
            || !watcher.Listen(MinimizeStart, MinimizeEnd) || !watcher.Listen(DesktopSwitch, DesktopSwitch)
            || !watcher.Listen(Destroy, Reorder) || !watcher.Listen(StateChange, LocationChange)
            || !watcher.Listen(Cloaked, Uncloaked))
        {
            // Never pause if we cannot also observe a reveal.
            watcher.Dispose();
            return null;
        }
        watcher.Refresh();
        return watcher;
    }

    private bool Listen(uint first, uint last)
    {
        const uint skipOwnProcess = 2;
        nint hook = Native.SetWinEventHook(first, last, 0, callback, 0, 0, skipOwnProcess);
        if (hook == 0) return false;
        hooks.Add(hook);
        return true;
    }

    private void WindowChanged(nint hook, uint kind, nint window, int objectId, int childId, uint thread, uint time)
    {
        if (disposed) return;
        // A definite hide or switch can overtake a pending settle check.
        // Keep repeated location events coalesced throughout a drag.
        if (changes.Enabled && (!anyCovered || changes.Interval != SettleMs ||
            kind is not (Hide or Cloaked or MinimizeStart or DesktopSwitch or MoveEnd))) return;
        const uint root = 2;
        if (kind >= Destroy)
        {
            // Ignore caret, accessibility, and child-control traffic. A destroyed
            // window might already be gone when the callback reaches us.
            if (objectId != 0 || childId != 0 || window == 0) return;
            if (kind == Destroy ? !anyCovered : Native.GetAncestor(window, root) != window) return;
        }
        changes.Interval = anyCovered ? 16 : SettleMs;
        changes.Start();
    }

    private void CheckChanges(object? sender, EventArgs args)
    {
        changes.Stop();
        if (disposed) return;
        if (changes.Interval != SettleMs)
        {
            // Check a possible reveal immediately, then once more after the
            // minimize animation or move. Bursts share these two samples.
            changes.Interval = SettleMs;
            changes.Start();
        }
        Refresh();
    }

    internal void Refresh()
    {
        if (disposed) return;
        int count = Snapshot();
        anyCovered = false;
        for (int i = 0; i < plan.Length; i++)
        {
            bool covered = MotionCoverage.IsCovered(plan[i], windows.AsSpan(0, count));
            anyCovered |= covered;
            pages[i].SetMovieCovered(covered);
        }
    }

    private int Snapshot()
    {
        uint shell = Native.ProcessId(Native.GetShellWindow());
        if (!desktop.IsAlive || shell == 0 || Native.ProcessId(desktop.Parent) != shell) return 0;
        // Walk only siblings above the actual WorkerW or raised Progman.
        // Bound the walk even if the z-order changes under us.
        const uint previous = 3;
        nint window = desktop.Parent;
        int count = 0;
        for (int i = 0; i < 1024; i++)
        {
            window = Native.GetWindow(window, previous);
            if (window == 0) return Marshal.GetLastPInvokeError() == 0 ? count : 0;
            if (!Native.IsWindowVisible(window) || Native.IsIconic(window)) continue;
            uint owner = Native.ProcessId(window);
            if (owner == 0 || owner == shell || owner == Environment.ProcessId) continue;
            if (!TryOpaqueFrame(window, out var frame)) continue;
            if (count == windows.Length) return 0;
            windows[count++] = frame;
        }
        return 0;
    }

    private static bool TryOpaqueFrame(nint window, out Rectangle frame)
    {
        frame = default;
        const long uncertain = Native.Transparent | Native.Layered | Native.NoRedirectionBitmap |
            Native.ToolWindow | Native.NoActivate;
        long extended = (long)Native.GetWindowStyle(window, Native.ExStyle);
        if ((extended == 0 && Marshal.GetLastPInvokeError() != 0) || (extended & uncertain) != 0) return false;

        const uint cloaked = 14, visibleFrame = 9, corners = 33, backdrop = 38;
        if (Native.DwmGetWindowAttribute(window, cloaked, out int hidden, 4) != 0 || hidden != 0) return false;
        // No explicit window region returns ERROR with no last error. Even a
        // simple custom region can cover less than the visual frame.
        if (Native.GetWindowRgnBox(window, out _) != 0 || Marshal.GetLastPInvokeError() != 0) return false;
        if (OperatingSystem.IsWindowsVersionAtLeast(10, 0, 22621) &&
            (Native.DwmGetWindowAttribute(window, backdrop, out int material, 4) != 0 || material is not (0 or 1)))
            return false;
        if (OperatingSystem.IsWindowsVersionAtLeast(10, 0, 22000) && !Native.IsZoomed(window))
        {
            const int style = -16, captionOrResizeFrame = 0x00C40000;
            long flags = (long)Native.GetWindowStyle(window, style);
            if (flags == 0 || Native.DwmGetWindowAttribute(window, corners, out int preference, 4) != 0) return false;
            // Only accept explicitly square or default borderless windows.
            if (preference != 1 && (preference != 0 || (flags & captionOrResizeFrame) != 0)) return false;
        }
        // Physical screen pixels, excluding invisible resize borders and shadows.
        if (Native.DwmGetWindowAttribute(window, visibleFrame, out Native.Rect rect, 16) != 0 ||
            rect.Right <= rect.Left || rect.Bottom <= rect.Top) return false;
        frame = Rectangle.FromLTRB(rect.Left, rect.Top, rect.Right, rect.Bottom);
        return true;
    }

    public void Dispose()
    {
        if (disposed) return;
        disposed = true;
        changes.Dispose();
        foreach (var hook in hooks) Native.UnhookWinEvent(hook);
        hooks.Clear();
        GC.KeepAlive(callback);
    }
}
