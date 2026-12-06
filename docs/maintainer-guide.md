# Webby maintainer guide

[Agent and contributor instructions](../AGENTS.md) · [Mac user guide](../readme.md) · [Windows user and build guide](../Windows/README.md)

## Changes on both platforms

Follow the cross-platform rule in [AGENTS.md](../AGENTS.md). Keep the settings names and user-facing behavior aligned in one pull request. The Mac and Windows hosts have different entry points, so prove the result in each one rather than assuming a passing layout test proves a live host. Windows can put a single browser across the display area in its full-screen saver; macOS gives each monitor its own browser view and crop.

## Where things live

| Area | Location |
| --- | --- |
| macOS wallpaper, settings, and menu | `Webby/` |
| macOS wallpaper display geometry and window placement | `Webby/WallpaperGeometry.swift`, `Webby/WallpaperLayout.swift`, `Webby/DesktopWindow.swift`, `Webby/AppState.swift` |
| Native macOS saver and address validation | `ScreenSaver/WebbyScreenSaverView.m`, `ScreenSaver/WebbySaverURL.m` |
| Native macOS saver span geometry | `ScreenSaver/WebbySaverSpan.m` |
| Mac build and shared scheme | `Webby.xcodeproj`, `Config.xcconfig` |
| Cross-platform Windows logic and tests | `Windows/Shared/`, `Windows/Tests/` |
| Native Windows wallpaper, settings, and screen saver | `Windows/Webby/` |

## Website assignments and icons

Wallpaper and screen saver have independent defaults and display assignments. Keep assignments keyed to persistent monitor IDs. In Repeat, each selected display uses its assigned site or the default. Span uses the default and preserves the assignments for when the user switches back. A missing assignment or removed saved website falls back to the default.

The Mac app stays in the Dock while running and clicking the Dock icon opens settings. Windows keeps the settings window on its taskbar when minimized. Both also provide a menu bar or tray icon. Run `swift tools/draw-icons.swift` from the repository root to regenerate the macOS color and template assets and the matching Windows icon from one design.

## Settings layout

Both editions use one settings window with **Wallpaper**, **Screen Saver**, and **General** tabs (the Mac adds **Shortcuts**). The menu bar or tray menu opens the Wallpaper or Screen Saver tab directly. Keep layout titles, descriptions, and the **Keep awake** choices (`Off`, `Keep the computer awake`, `Keep the computer and display awake`) worded the same on both platforms.

Keep awake uses an IOKit power assertion on macOS (`AppState.updateKeepAwake`) and `SetThreadExecutionState` on Windows (`WallpaperContext.ApplyKeepAwake`). Both last only while Webby runs and never change system power settings.

## Mac screen saver settings sync

The app and `Webby.saver` live in different sandboxes (the saver runs inside Apple’s `legacyScreenSaver`). `Webby/ScreenSaverSync.swift` and `ScreenSaver/WebbyScreenSaverView.m` exchange the saver settings as a JSON string in the distributed notifications `ca.iwr4th.Webby.ScreenSaver.request` and `ca.iwr4th.Webby.ScreenSaver.settings`. Each side keeps a `revision` timestamp and adopts only newer settings. A saver view posts a request with its own settings when it is created; Webby adopts newer ones (from Options) or replies with its own. Saving in Webby also posts the settings so a running preview reloads. The saver stores what it receives in its own `ScreenSaverDefaults`, so it keeps working when Webby is not running.

The saver observes `com.apple.screensaver.willstop` and removes its web view, because the host on macOS 14 and later may not call `stopAnimation` after dismissal. It reloads on `com.apple.screensaver.didstart` if the host reuses a view.

## Mac wallpaper Span windows

Span uses one `DesktopWindow` when every checked display has the same backing scale and **Displays have separate Spaces** is off. Otherwise (`WallpaperGeometry.spansWithWindowPerDisplay`) each display gets its own window whose web view is the size of the whole canvas, offset to that display’s slice, as the saver does. This keeps text sharp on mixed-scale displays and keeps Span visible when each display has its own Spaces. The page instances are independent.

## macOS screen saver choices

Repeat fits a separate website to each monitor that macOS assigns to Webby. The app bundles `Webby.saver` in its Resources so the Screen Saver tab can install it. In **Span across displays**, each WebKit view receives the same full viewport in macOS logical points. The saver clips each instance to the monitor’s slice and respects the monitor positions set in Displays. The macOS screen saver host provides one view per display, so the page instances have independent JavaScript and browser storage. Visual transitions that need to align should use shared time or server state. The small System Settings preview uses its own size.

Choose Webby separately on displays or Spaces where macOS is still using a different saver. In Wallpaper settings, use the Window menu to move System Settings to a different monitor, then reopen Screen Saver and check the chosen saver there. Avoid changing wallpaper, screen sleep, or lock timing while diagnosing a rendering issue.

The bundled saver uses its Options address first. For local testing on a Mac where Options is intermittent, use Xcode build settings as fallbacks:

- `WEBBY_DEFAULT_SAVER_URL` supplies a website when no address has been saved.
- `WEBBY_DEFAULT_SAVER_SPAN=YES` enables Span when no explicit Span preference has been saved.
- `WEBBY_DEFAULT_SAVER_SPAN_DISPLAYS` optionally limits the Span calculation to a comma-separated list of persistent Core Graphics display UUIDs. Leave it empty to use all active displays. This controls the canvas. macOS still chooses what saver runs on each display.

Put local settings on the build command line or in an untracked local configuration. Standard distributed builds leave these settings empty.

## Local verification

From the repository root on a Mac with Xcode:

```sh
xcodebuild -project Webby.xcodeproj -scheme Webby -configuration Release \
  -derivedDataPath /tmp/webby-build CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build

swiftc -parse-as-library Webby/WallpaperGeometry.swift Tests/WallpaperGeometryTests.swift \
  -o /tmp/webby-geometry-tests
/tmp/webby-geometry-tests

xcrun clang -fobjc-arc Tests/SaverURLTests.m ScreenSaver/WebbySaverURL.m \
  -framework Foundation -o /tmp/webby-saver-url-tests
/tmp/webby-saver-url-tests

xcrun clang -fobjc-arc Tests/SaverSpanTests.m ScreenSaver/WebbySaverSpan.m \
  -framework Foundation -o /tmp/webby-saver-span-tests
/tmp/webby-saver-span-tests
```

Use the [display test and compatibility record](compatibility.md) for repeatable browser checks and hardware results.

For a real Mac saver test, install the built `Webby.saver`, select Webby for every participating display, and start the full-screen preview. Use a page with large coordinate marks across its width to see where the cuts happen. The log subsystem `ca.iwr4th.Webby.ScreenSaver` reports each browser viewport and crop offset without logging the site address. A Span check should find the same viewport with a different offset for every participating monitor. Separately verify ordinary repeat, dismissing the saver, idle start, and restoring the expected display selection after reconnecting. A temporary browser test outside the native macOS host proves rendering only.

On Windows use .NET 10 and the commands in the [Windows guide](../Windows/README.md). Cross-compiling from a Mac verifies the build. Use a Windows desktop to verify Explorer places it behind the desktop icons, resizing and mixed scaling, and all three native screen saver entry points.

## Packaging and follow-up

Verify the built artifacts before packaging. On macOS the scheme produces both `Webby.app` and `Webby.saver`. For Windows, publish a separate single-file app for x64 and ARM64 and package the corresponding executable as both `Webby.exe` and `Webby.scr`, with redistribution notices. Include Webby’s MIT license and the license and notice files for dependencies redistributed with each binary archive. Use the pinned dependency versions from that build. Keep installers, archives, copied test dashboards, and machine-specific settings out of Git. Record live verification and remaining limitations on the current pull request.


Before sharing source or downloads publicly, check tracked files, Git history, pull request text, screenshots, and the exact release archives for credentials, local paths, and personal data. An ignore rule only affects future untracked files. Preserve the upstream MIT license and attribution in any public source snapshot.

For Mac ZIPs, debug symbols can include absolute build paths. Strip debug symbols from the app, embedded extension, and screen saver binaries before signing the release copies. If you strip an already signed build, sign the modified bundles again from the innermost bundle out. Extract the finished ZIP, verify signatures and architectures, and check the packaged executables and property lists for local paths or machine-specific settings before uploading.
