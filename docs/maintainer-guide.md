# Webby maintainer guide

[Agent and contributor instructions](../AGENTS.md) · [Mac user guide](../readme.md) · [Windows user and build guide](../Windows/README.md)

[Webby to-do](motion-handoff.md#webby-to-do) · [Motion preview and deployment handoff](motion-handoff.md)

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

## Moving wallpapers

Both apps bundle MP4 loops and JPEG posters from [Motion](../Motion). The [renderer](../tools/Motion/README.md) is only for generating assets. Keep clip IDs stable. An absent motion ID means website mode. Video has independent layout and display selections. An absent video display list follows all connected screens. Screen savers remain website-only.

Northern Fjord and Orbital Dawn stay first. Both apps then read [Illustrations.json](../Motion/Illustrations.json) in order and offer each additional title once its six MP4s and two JPEGs are packaged. macOS copies the Motion folder. Both Windows projects embed the same files with the `Motion.` resource prefix. Only the chosen movie and any fallback are extracted for playback. Keep render sources, proof images, sample clips and partial files outside the packaged folder.

The Mac catalog and playback tests and the Windows suite **require all 22 built-ins by default**. They compare IDs and titles in exact gallery order, starting with `Fjord` (Northern Fjord) and `Orbit` (Orbital Dawn). Each entry needs six movies and both posters. The tests also remove each required filename in turn from an in-memory set for every illustration and check that the app hides the incomplete scene.

Use the [preview and encoding instructions](../tools/Motion/README.md#preview-and-encode) to prepare the files. The standalone Mac catalog check runs without starting Webby.

**Mac, zsh, from the repository root**

~~~sh
swiftc Webby/WallpaperLayout.swift Webby/MotionLibrary.swift Tests/MotionCatalogTests.swift -o /tmp/webby-catalog-tests
/tmp/webby-catalog-tests
~~~

In **Windows PowerShell from the repository root**, run `dotnet run --project Windows/Tests` with .NET 10. After copying the verified files, also run `python3 tools/Motion/collection.py check Motion` in **Mac zsh** to check the streams and byte count before packaging. The media total excludes the executable, runtime and the local copy Webby creates when a Windows user installs the saver.

For staging only, use `/tmp/webby-catalog-tests --allow-partial` or `/tmp/webby-motion-tests --allow-partial` in **Mac zsh**, or `dotnet run --project Windows/Tests -- --allow-partial` in **Windows PowerShell**. This still requires both complete originals, the exact 20-entry manifest and every fully packaged illustration in order. Rerun without the flag for full verification.

Automatic mode sorts frames by horizontal position. Adjacent landscape screens must meet within two desktop units and share at least 55% of the bounding height. Built-ins span ratios from 2.2 through 6.25. For imports, compare the video aspect to the span and require a visible fraction of at least 75%. Imports without dimensions use a 16∶9 estimate until reimported. This decision happens after display selection and runs again on topology changes.

Choose framing from the target canvas ratio. Treat 2.2 and above as panoramic. Choose the smallest source in that family that covers both pixel dimensions, or the largest available size when none fits. Test 2560 × 1440 for QHD and 6400 × 1440 for Panorama. Increasing either dimension past 2560 × 1440 or 6400 × 1500 must select UHD or Wide respectively. The smaller gallery and decoder fallback formats stay HD and Compact. macOS uses the highest backing scale for the common canvas while preserving the arrangement in points. Windows uses the combined desktop pixel rectangle. Test one HD, one 4K, two HD, three HD, three QHD, a 6000 × 1800 canvas and a disconnected middle display.

The gallery resolves the moving wallpaper selection even when a website is active. On Mac use the desktop’s points and each screen’s backing scale for its resolution label. Windows uses desktop pixels. Fit the entire bounding rectangle once, preserving offsets and holes. Span clips one canvas to the screens. Repeat fills each screen independently. **One display** changes only the preview. The footer still describes **My displays**. Preview the smaller source in the matching family and fall back within that family.

Visibility belongs to each playing video. A single visible display keeps a shared span running. On Mac, use AppKit window occlusion and screen sleep notifications. Release the last layer when the wallpaper stops, but retain the queue at the same position while covered. Cover the gallery separately to check that its preview follows its own window. On Windows, test full coverage across the selected display rectangles, including negative origins, gaps and multiple overlapping windows. Keep the video playing if coverage cannot be established.

On Mac, cover one display of a shared Span or Repeat group for more than two seconds. Check that the covered layer disconnects while the visible layers keep the same player and advance through the loop. Uncover it and check that it rejoins at the current position. A brief cover should leave it connected. Covering the last display should pause immediately and leave disconnected layers alone. Reveal a different display first and check that its layer is ready and playback resumes on the same queue. Windows Span uses one video element across the desktop, so there are no separate player layers to disconnect.

For an energy comparison, use the same media, selected displays and other apps. Measure at least one full loop with the gallery closed, first uncovered, then with opaque windows covering every selected desktop, then with one screen partly exposed. Check that the movie resumes without a seek or a fresh decoder. Recheck after a lock, wake, Space or virtual desktop switch, display reconnect and a decoder fallback. Track the app and decoder separately. Record background GPU load and repeat in reverse order before drawing conclusions from small differences.

On Mac, a fresh video-only launch should open no WebKit pages. Switch from a harmless local website to motion, check that page retries stop and the views are released, then switch back and verify that the pages reload. Check a locked or disabled session too. On Windows confirm that topology changes and Explorer replacement trigger recovery without waiting for a routine health check.

On Mac, each desktop layout pass groups windows by ordered source URLs, including the fallback. Split Span and matching Repeat windows share an AVQueuePlayer and AVPlayerLooper. Detaching the last layer stops playback. The gallery has its own group. Imported thumbnails come from a decoded frame and a bounded cache holds resized posters.

Windows uses a separate WebView2 profile. Each player maps one app-owned folder to a reserved host with cross-origin access denied and accepts only its own player page. Imports have generated IDs and fixed movie filenames. Native controls display their titles. Keep filenames out of HTML and retain HTTP-only website validation. The gallery reuses a controller per visible canvas, clears the previous folder mapping on a host change and matches both the page URL and request suffix on playback events. Large copies and variant extraction run off the UI thread. A Windows import keeps a pending title until the local player reports valid dimensions. Canceled and failed copies are discarded. Reopening the gallery cleans up pending copies older than a day after an interrupted shutdown.

### Gallery acceptance checks

- With all 22 scenes, scroll from Northern Fjord through Paper Fleet, then through imported videos. Verify **Import MP4…** remains beside **Library**, including at the minimum window size. Reopen on a selection near the bottom and check keyboard navigation, focus, the current badge and the two preview layouts.
- Start with a fictional website. On a bottom-aligned 1920 × 1080, 2560 × 1440, 1920 × 1080 row, verify 30%, 40%, 30% widths and a higher middle screen at equal scale. Uncheck the middle screen and verify the gap in Repeat and manual Span. Check a portrait screen, a single screen, a high display scale and reconnect while the gallery is open.
- Select another card by keyboard. Verify **Current** stays put, focus is visible, and **One display** leaves the footer unchanged. Cancel, reopen and use **Set Wallpaper**. Verify the title, thumbnail, and layout in Settings. On Windows edit the website address and display choices, open and cancel the gallery, then set a scene. Return to Website before clicking Apply. Verify the draft, the current badge when reopening the gallery, and the separately remembered motion settings.
- Cancel a large import, close during validation, retry a damaged MP4 and check the library after reopening. Verify a successful import gets a thumbnail, survives Cancel and cannot be removed while current. Switch rapidly between scenes and close the gallery. On Windows verify only the latest preview can enable Set and controller counts return to baseline.
- Compare visible playback on hardware through a loop, lock, battery pause, wake and reconnect. On Mac check one shared queue for three identical Repeat sources, two for mixed HD and UHD variants, and no extra preview queue after dismissal. Record frame timing, processor and GPU measurements separately from offscreen tests.

**Mac, zsh, from the repository root** — run offscreen player tests in a logged-in session.

~~~sh
swiftc -D MOTION_PLAYBACK_TESTS Webby/WallpaperLayout.swift Webby/MotionLibrary.swift Webby/MotionView.swift \
  Tests/MotionCatalogTests.swift Tests/MotionTests.swift -o /tmp/webby-motion-tests
/tmp/webby-motion-tests
~~~

Windows shared tests cover resource extraction, import, removal and preference migration. For live checks on each OS, start with a fictional website. Cancel a preview and confirm the wallpaper stays put. Set each scene, wait through a loop and check desktop icon clicks. Import a video with audio, relaunch and verify silent playback. Check reconnect, sleep, lock, battery pause and resume. Restore website mode, confirm assignments, then remove only the test copy. Try a damaged MP4 and verify that the screen saver stays independent.

## Website assignments and icons

Wallpaper and screen saver have independent defaults and display assignments. Keep assignments keyed to persistent monitor IDs. One display and Span always use the main website and preserve assignments for later. In Repeat, each selected display uses its assigned site or the default. A missing assignment or removed saved website falls back to the default.

In General, toggle **Show in Dock** on macOS or **Show in taskbar** on Windows while Orbital Dawn spans three displays. Check that Settings stays usable and the video continues without a restart. Close Settings, reopen from the menu bar or tray, and repeat after minimizing. Test both values across quit and relaunch. Check that launch at login stays unchanged and the menu bar or tray still offers Quit. On Mac, check that the Dock icon reopens Settings when enabled and that the menu bar can pause, select a scene and resume when hidden. On Windows, also test a tray-only login and check that toggling the taskbar button preserves unsaved edits and leaves the wallpaper surfaces intact.

For Windows tray checks, start with a saved local test site, leave a different address unsaved and select a built-in from **Moving Wallpaper**. Verify one check mark, then pause, choose another scene and confirm the desktop stays clear until Resume. Choose **Use Website** and verify the saved page loads while Settings retains the draft. Try a tray-only start, an empty site, a per-display-only site and an open gallery. Check that restarting clears manual pause, lock and battery rules still apply, and the saver stays independent.

Run `swift tools/draw-icons.swift` from the repository root to regenerate the Horizon design for the Mac Dock and menu bar and the Windows taskbar and tray.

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

swiftc Webby/WallpaperLayout.swift Tests/WallpaperLayoutTests.swift -o /tmp/webby-layout-tests
/tmp/webby-layout-tests

xcrun clang -fobjc-arc Tests/SaverLifecycleTests.m ScreenSaver/WebbySaverURL.m \
  ScreenSaver/WebbySaverSpan.m ScreenSaver/WebbyDisplayIdentifiers.m \
  -framework ScreenSaver -framework WebKit -framework Cocoa -framework QuartzCore -o /tmp/webby-lifecycle-tests
/tmp/webby-lifecycle-tests

xcrun clang -fobjc-arc Tests/SaverURLTests.m ScreenSaver/WebbySaverURL.m \
  -framework Foundation -o /tmp/webby-saver-url-tests
/tmp/webby-saver-url-tests

xcrun clang -fobjc-arc Tests/SaverSpanTests.m ScreenSaver/WebbySaverSpan.m \
  -framework Foundation -o /tmp/webby-saver-span-tests
/tmp/webby-saver-span-tests

swiftc Webby/UpdateCheck.swift Tests/UpdateCheckTests.swift -o /tmp/webby-update-check-tests
/tmp/webby-update-check-tests

swiftc Webby/ProblemReport.swift Tests/ProblemReportTests.swift -o /tmp/webby-problem-report-tests
/tmp/webby-problem-report-tests
```

The lifecycle test simulates dismissal, settings delivery and restart in an off-screen window. It also checks rapid saves with a stalled or backwards clock. Run it in a logged-in Mac session.

Use the [display test and compatibility record](compatibility.md) for repeatable browser checks and hardware results.

For a real Mac saver test, install the built `Webby.saver`, select Webby for every participating display, and start the full-screen preview. Use a page with large coordinate marks across its width to see where the cuts happen. The log subsystem `ca.iwr4th.Webby.ScreenSaver` reports each browser viewport and crop offset without logging the site address. A Span check should find the same viewport with a different offset for every participating monitor. Separately verify ordinary repeat, dismissing the saver, idle start, and restoring the expected display selection after reconnecting. A temporary browser test outside the native macOS host proves rendering only.

On Windows use .NET 10 and the commands in the [Windows guide](../Windows/README.md). Cross-compiling from a Mac verifies the build. Use a Windows desktop to verify Explorer places it behind the desktop icons, resizing and mixed scaling, and all three native screen saver entry points.

### Check page recovery and display settings

- Serve the display fixture on two different local ports. Assign one to each display in Each display mode. Stop one server and reload only that page from Wallpaper (Display status on Windows). Check that the other page stays loaded. Restore the server and verify automatic recovery after 10, 30 or 60 seconds. Confirm manual reload cancels a pending retry and that pausing wallpaper or dismissing the saver stops retries. In single-page Span, one reload covers the shared canvas.
- In Screen Saver, leave the main address blank with individual sites assigned. Span must block saving, including Mac Options and Windows Preview and Install. Repeat must still accept individual sites. On Windows try applying enabled wallpaper with no selected displays, then verify an offline saved selection still reconnects. Mac already prevents unchecking the last connected selection.
- The Mac lifecycle test exercises the actual saver retry timer with a stand-in browser, without network requests. Windows shared tests cover the retry schedule and validation. Neither proves live browser recovery or desktop placement.

## GitHub releases

Publish manual downloads through [Webby Releases](https://github.com/iWr4tH/Webby/releases). Build and package locally from the reviewed commit on the default branch. Record the commit you intend to tag. The source branch can contain newer changes than the release; describe only the features present at the release tag. Webby’s **Check for Updates** button reads the public GitHub release list when clicked. It looks for uploaded ZIPs for the current platform and sorts numeric versions, including releases marked as previews. The release tag must be formatted as three numbers, such as `v0.3.0`, and the archive names must match the check on both platforms. Mac users open the matching download and replace the app and saver. Settings are stored separately on both platforms.

Windows users extract the matching ZIP to a writable folder and run `Webby.exe`. Users who want the saver choose **Screen Saver → Use as Windows screen saver…** on first use and again after each update. Webby creates or refreshes `Webby.scr` beside the executable as needed. Wallpaper-only users need no settings changes.

1. Build the Mac app and saver with the shared Xcode scheme. On Windows, publish a self-contained single-file build for x64 and ARM64. Package one `Webby.exe` per Windows ZIP with the notices below. Omit `Webby.scr`. Check that each finished ZIP is **under 2 GiB** to meet [GitHub’s per-file release limit](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases#storage-and-bandwidth-quotas).
2. Include Webby’s MIT copyright and permission notices and the license and notice files for redistributed dependencies. Get the notices for the versions pinned by the build. Keep archives and machine-specific settings out of Git.
3. For Mac ZIPs, strip debug symbols from the app, embedded extension, and both copies of the saver (embedded and standalone) to remove absolute build paths. Sign the modified bundles again, starting with the embedded extension and saver. Extract the finished ZIP and verify signatures and architectures. On Windows, verify that the bundled WebView2 loader matches the architecture. Test both first-time saver installation and an update using the extracted app. In each case, [compare the SHA-256 hashes](../Windows/README.md#build-and-verify) of the generated `Webby.scr` and `Webby.exe`. They must match.
4. Audit the tracked source, reachable Git history, pull request text, and exact ZIPs for credentials, private links, and personal data. Check the author display names as well as email addresses. GitHub’s no-reply email setting still allows a display name in merge metadata. Confirm that distributed saver settings have empty local fallbacks.
5. Create a SHA-256 checksum file for the three ZIPs. Tag the reviewed commit locally and upload the ZIPs and checksum file to a draft release. Compare the uploaded asset digests against the local files before publishing. After publishing, verify each download while signed out. Keep the previous release available as a rollback.
6. Mark a package as a preview when native compatibility is still being checked. Identify unsigned or unnotarized downloads in the release notes and link the [compatibility record](compatibility.md).

### Native checks before the next release

- On Windows, verify Explorer placement and recovery, reload after wake, pausing on lock and battery, launch at login, and the screen saver’s preview, idle start, and dismissal. Check the WebView2 prompt with the runtime unavailable.
- On Mac, test the saver after repeated idle starts and dismissals, and confirm that settings entered in Webby reach the native saver. Check Span across mixed display scales and separate Spaces.
- Use the [results template](compatibility/RESULTS-TEMPLATE.md) to log each live check. Keep those observations separate from cross-builds and isolated browser tests.
