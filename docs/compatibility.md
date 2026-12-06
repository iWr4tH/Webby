# Webby 0.2.0 compatibility checks

## Display test page

[Open the display test source](../Tests/display-check.html). It is a self-contained, offline page that shows its browser viewport in CSS pixels, device pixel ratio, a coordinate grid, numbered edges, circles, and small text.

To use it in Webby, run this from the repository root on the computer being tested:

```sh
python3 -m http.server 8765 --bind 127.0.0.1 --directory Tests
```

Enter `http://127.0.0.1:8765/display-check.html` in Wallpaper or Screen saver settings. In Repeat, compare each display’s viewport and small text. In Span, check that the grid, circles, and labels continue through the monitor seams and that each monitor shows a different part of the same canvas. The metrics appear in the upper left of the page. On macOS, Span uses desktop points and WebKit scaling. On Windows, Span uses the desktop’s physical-pixel bounds for one CSS viewport. In both, a staggered monitor still occupies its true position within the canvas.

Try one display, three side-by-side 1080p displays, 1080p beside a scaled 4K or Retina display, and a portrait or staggered layout. Unplug and reconnect a display during wallpaper use, then sleep and wake the machine. For the native saver, check preview, idle start, and dismissal independently. Restore the previous site and stop the test server when finished.

## Verified for 0.2.0

| Area | Evidence |
| --- | --- |
| macOS 27.2.1 on Apple silicon | Builds of the app and saver. Earlier live checks loaded three independent wallpaper websites in Repeat and one site in Span. The native full-screen saver reported one 6400 × 1440 viewport with a distinct crop on each of the three displays. The native Options sheet has intermittently failed to open. |
| Isolated macOS WebKit rendering | The fixture reported and painted the right edge at 1920 × 1080, 5760 × 1080, 4480 × 1440, 2868 × 1780, and 900 × 1600. Resizing back to 1920 × 1080 also passed. These were simulated viewports at DPR 1. |
| Windows x64 and ARM64 | Both builds produced self-contained executables. Automated checks covered 150% Repeat scaling, the fixed Span canvas, monitor selection after disconnect and reconnect, and saver launch arguments and preview geometry. Missing, older, current and damaged Windows settings were exercised with temporary files. |
| Native behavior still to verify | A clean Windows install, missing WebView2 and unavailable Explorer desktop target, saver idle start and dismissal, mixed-density seam and text appearance, and wake recovery. Test older macOS versions, Intel Macs, and both Windows architectures on hardware or a Windows VM as available. |

Run the isolated WebKit check from the repository root on a Mac with Xcode:

```sh
xcrun clang -fobjc-arc Tests/DisplayCheckTests.m -framework AppKit -framework WebKit -o /tmp/webby-display-check
/tmp/webby-display-check "$PWD/Tests/display-check.html"
```

[Microsoft’s WebView2 distribution guide](https://learn.microsoft.com/microsoft-edge/webview2/concepts/distribution) covers the runtime required by Windows.
