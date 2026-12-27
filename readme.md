# Webby

Set a moving scene, a local MP4 or a live website as your wallpaper. Show a website as your native screen saver, independently.

**Windows 10 (1809) and Windows 11** · [Setup, builds, and verification](Windows/README.md)

**Contributors** · [Maintainer guide](docs/maintainer-guide.md) · [Agent instructions](AGENTS.md)

**macOS 14 and later** for the app (not yet tested live on macOS 14) · **macOS 12 and later** for the screen saver

Webby Settings has four tabs. **Wallpaper** and **Screen Saver** sit side by side so you can switch between them with one click, and the menu bar **W** has **Wallpaper Settings…** and **Screen Saver Settings…** to open either one directly. The two keep separate websites and display choices.

## Wallpaper

Open **Webby.app**. Use the menu bar icon to choose a wallpaper, pause or resume it, open Settings, or quit. Closing Settings keeps Webby running. When the Dock icon is visible, click it to reopen Settings.

### Moving wallpapers

In **Settings → Wallpaper**, select **Moving Wallpaper**. Scroll through **Library** and select a thumbnail to preview a built-in scene or an imported video. The outline follows your selection. **Current** marks the applied scene. The built-in scenes play offline in silent 20-second loops.

The full collection has 22 scenes, including **Northern Fjord**, **Orbital Dawn** and [20 original illustrations](./tools/Motion/README.md#illustrated-scenes). Try **Summer Rise** for a sunny meadow, **Astral Tide** for a cosmic turtle or **Second Shift** for a silver gull-wing coupe. **Signal Garden** is a silent animation and uses no audio input. Local builds show the illustrations packaged with that build.

**My displays** shows the selected screens in their desktop positions, including gaps. **One display** compares the first selected screen. This switch affects only the preview. The summary beside **Cancel** describes the layout that **Set Wallpaper** applies immediately. Press Escape to cancel. To change scenes later, use **Choose…** beside the active thumbnail.

Choose **Import MP4…** beside the **Library** heading to copy a video into Webby’s local library. Choose H.264 MP4 for both platforms. Webby mutes imported audio. **Cancel Import** stops a copy in progress. Completed imports stay in the library when you cancel the gallery. Select an imported thumbnail and choose **Remove…** to discard the copy. Change wallpapers first if it’s current. Your original stays untouched.

Moving wallpapers pause automatically when all the displays showing the same playback are fully covered. Uncover any part of a spanning wallpaper to resume it from the same point. Transparent windows and gaps can leave the wallpaper visible. Website and screen saver behavior stays separate.

**Automatic** follows connected displays and spans a compatible row of landscape screens. On one screen, it chooses the normal or panoramic framing by shape. Stacked or mixed-orientation screens get separate copies. Imported videos repeat if spanning would cut away more than a quarter of the picture.

Webby picks the smallest built-in movie that covers the selected displays, up to the largest available size. A 2560 × 1440 monitor uses a matching video. A 6400 × 1440 span plays one 6400 × 1500 video and trims 30 pixels above and below.

The player scales uniformly to fill the screen and trims the edges when the proportions differ. For example, three 2560 × 1440 displays show a centered 7680 × 1440 section of the 7680 × 1800 panorama. A 6000 × 1800 desktop keeps the full height. A smaller video with the same proportions is available if the larger version cannot play.

Select specific screens to limit the wallpaper, or check all connected screens to follow new ones again. **One display**, **Each display** and **Span across displays** override the automatic choice. You can also switch scenes from the menu bar. Select **Website** to return to your saved sites. Webby remembers each source’s layout and displays and reopens the gallery on the last scene. Screen saver settings stay separate.

### Website wallpapers

In **Settings → Wallpaper**:

1. Choose the **Main website** from your saved websites, or add one.
2. Pick a **Layout** and check the displays to use.
3. In **Each display** (and the image layouts), pick a website beside any display to give it its own site. Displays left on **Main website** follow the main website.

| Layout | What you see |
| --- | --- |
| One display | The main website on the first checked display. |
| Each display | A page on every checked display, each with the main website or its own. |
| Span across displays | One website stretched across all checked displays as if they were one big screen. |
| Image: fill each display | A direct image URL fills each checked display and crops as needed. |
| Image: tile on each display | A direct image URL repeats at its original size on each checked display. |

**Identify Displays** shows each display’s number on its screen for three seconds.

Span follows the arrangement in macOS Displays settings. Its viewport is the bounding rectangle of the checked displays in macOS points, and spaces between staggered displays are masked out. For URL templates, `[[screenWidth]]` and `[[screenHeight]]` use that whole viewport in Span and the individual display otherwise. Three 1920 × 1080 displays side by side at 1× give a 5760 × 1080 viewport when the wallpaper extends beneath the menu bar.

When the displays use the same scale and **Displays have separate Spaces** is off, Span is one browser page. Otherwise (the macOS default, or a Retina display beside a 1× display) each display gets its own copy of the page showing its slice of the canvas, so every display renders sharply. Those copies run independently, so animations can drift slightly between displays.

Webby remembers the checked displays when they disconnect. If none are available, the primary display is used until a checked display reconnects.

In **Wallpaper**, each active page shows its loading status. Choose **Reload** beside a display to refresh just that page. **Reload Span** refreshes all displays sharing one page. Webby leaves interactive browsing sessions alone during an outage.

If the connection drops or the server returns a temporary gateway or availability error (502–504), Webby retries the affected wallpaper or screen saver page after 10 seconds, then 30 seconds, then once a minute until it loads.

## Screen saver

**Span requires a main website.** Individual display addresses stay saved for when you turn Span off.

1. In **Settings → Screen Saver**, click **Install Screen Saver…** (or open **Webby.saver**) to add it for your account.
2. Click **Open Screen Saver Settings…** and select **Webby**. macOS can use a different saver on each display and Space, so select Webby on each display if needed.
3. Back in Webby, enter the screen saver’s website. Turn on **Span one website across all displays**, or leave it off and enter a different website beside any display. Click **Save**.

The screen saver picks up these settings each time it starts while Webby is running. Its **Options** button in System Settings edits the same settings, and the newest change wins. macOS controls when the screen saver starts and when it asks for your password.

The screen saver loads a fresh, muted browser session each time and is read-only, so choose pages that open without signing in. It stops its pages as soon as macOS dismisses it.

If neither Webby nor Options can save an address, a local build can provide a fallback with the Xcode build setting `WEBBY_DEFAULT_SAVER_URL`. Saved settings take precedence. Standard builds leave this setting empty. Keep URLs for private dashboards in the local build configuration.

## General

- **Show in Dock** is on by default. Turn it off for menu bar only. The change takes effect immediately and Webby remembers it across launches.
- **Launch at login** starts Webby when you log in.
- **Keep awake** holds off sleep while Webby is running. **Keep the computer awake** still lets the display turn off and the screen saver start. **Keep the computer and display awake** keeps the display on, which also stops macOS from starting the screen saver.

## Updates

In **Settings → General**, use **Check for Updates** to see whether GitHub has a newer Mac download. Choose **Open Download** to get the ZIP. Quit Webby before replacing the app and saver. Your settings carry over.

To report a problem, choose **Report a Problem…** in **Settings → General** or in the **More** menu. Webby opens a new GitHub issue in your browser with the Webby and macOS versions filled in. Describe the problem, remove any private details, and submit it yourself. Webby sends nothing on its own.

## Build and check locally

Open `Webby.xcodeproj` and build the **Webby** scheme. That scheme builds both `Webby.app` and `Webby.saver`.

```sh
xcodebuild -project Webby.xcodeproj -scheme Webby -configuration Release \
  -derivedDataPath /tmp/webby-build CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build

swiftc -parse-as-library Webby/WallpaperGeometry.swift Tests/WallpaperGeometryTests.swift \
  -o /tmp/webby-geometry-tests
/tmp/webby-geometry-tests

xcrun clang -fobjc-arc Tests/SaverURLTests.m ScreenSaver/WebbySaverURL.m \
  -framework Foundation -o /tmp/webby-saver-url-tests
/tmp/webby-saver-url-tests
```

For display acceptance, test Span across two 1080p monitors and a scaled Retina or 4K monitor. Verify that lines align at the seams, text remains sharp, and reconnecting a monitor updates the page layout. Check layouts with Spaces enabled and exercise the screen saver from System Settings preview and from the idle timer.

## License

[MIT license and copyright notices](license).
