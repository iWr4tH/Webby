# Webby compatibility checks

Use the checklist in [the results template](compatibility/RESULTS-TEMPLATE.md) for a new test run. The [0.2.0 results record](compatibility/0.2.0.md) preserves the available release evidence and marks missing details as unknown or untested. The [0.3.1 results record](compatibility/0.3.1.md) covers the Settings window fix and the GitHub upgrade test. The [0.3.2 results record](compatibility/0.3.2.md) covers page recovery, display selection, downloads and pending hands-on checks.

## Display test page

[Open the display test source](../Tests/display-check.html). It is a self-contained, offline page that shows its browser viewport in CSS pixels, device pixel ratio, a coordinate grid, numbered edges, circles, and small text.

To use it in Webby, run this from the repository root on the computer being tested:

```sh
python3 -m http.server 8765 --bind 127.0.0.1 --directory Tests
```

Enter `http://127.0.0.1:8765/display-check.html` in Wallpaper or Screen saver settings. In Repeat, compare each display’s viewport and small text. In Span, check that the grid, circles, and labels continue through the monitor seams and that each monitor shows a different part of the same canvas. The metrics appear in the upper left of the page. On macOS, Span uses desktop points and WebKit scaling. On Windows, Span uses the desktop’s physical-pixel bounds for one CSS viewport. In both, a staggered monitor still occupies its true position within the canvas.

Cover one display, three side-by-side 1080p displays, mixed scaled displays (such as 1080p beside scaled 4K or Retina), portrait, staggered, and ultrawide layouts. Inspect seams, text, viewport and DPR values. Unplug and reconnect a display during wallpaper use, then sleep and wake the machine. For the native saver, check preview, idle start, and dismissal independently. On Windows, also check launch preflight and behavior when the Explorer desktop target or WebView2 is unavailable. Restore the previous site and stop the test server when finished.

## Isolated WebKit fixture

Run this isolated renderer check from the repository root on a Mac with Xcode:

```sh
xcrun clang -fobjc-arc Tests/DisplayCheckTests.m -framework AppKit -framework WebKit -o /tmp/webby-display-check
/tmp/webby-display-check "$PWD/Tests/display-check.html"
```

This does not verify native wallpaper placement, the screen saver lifecycle, display hotplug, sleep/wake, or Windows behavior. Record results separately from live desktop and compiled-build evidence.

[Microsoft’s WebView2 distribution guide](https://learn.microsoft.com/microsoft-edge/webview2/concepts/distribution) covers the runtime required by Windows.
