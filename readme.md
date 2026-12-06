# Webby

Show a live website as your wallpaper, your native screen saver, or both.

**Windows 11** · [Setup, builds, and verification](Windows/README.md)

**Contributors** · [Maintainer guide](docs/maintainer-guide.md) · [Agent instructions](AGENTS.md)

**macOS 15.2 and later**

## Wallpaper

Open **Webby.app**. Its purple **W** stays in the Dock while Webby runs. Click it to reopen wallpaper settings. Use the **W** in the menu bar to add websites, switch between saved sites, or open **Settings…**.

In **Settings → General**, check the displays you want and choose a layout. Choose **Websites by display…** to pick a different saved website for each monitor. Choose **Repeat** to have a page on each checked display. A display set to **Use active website** follows the site selected in the menu. Span uses that one active site for the whole canvas. **Identify Displays** shows each display’s number on its screen for three seconds.

| Layout | What you see |
| --- | --- |
| Normal | The website on the first selected display. |
| Repeat | A copy of the page that fits each selected display. |
| Span | One live browser page across the selected displays. |
| Fill | A standalone image fills each selected display and crops as needed. |
| Tile | A standalone image repeats at its original size on each selected display. |

Fill and Tile apply their fitting rules to direct image URLs. A regular web page still sizes itself to the display in those modes.

Span follows the arrangement in macOS Displays settings. Its viewport is the bounding rectangle of the selected displays in macOS logical points. The spaces between staggered or unselected displays are masked out. For URL templates, `[[screenWidth]]` and `[[screenHeight]]` use that same viewport in Span and the individual display in Repeat. For example, three 1920 × 1080 displays side by side at 1× have a 5760 × 1080 viewport when the wallpaper extends beneath the menu bar.

Webby remembers the selected displays when they disconnect. If none are available, the primary display is used until a selected display reconnects.

## Screen saver

1. Open **Webby.saver** to install it for your account.
2. Open **System Settings → Screen Saver** or **Wallpaper → Screen Saver**, depending on your macOS version, and select **Webby**.
3. Open **Options** and enter a default website address. Set optional addresses beside the monitor names to use different websites on different monitors. Check **Span across displays** to use the default website across one combined viewport. Set your normal macOS screen saver idle timer to control when it starts.

The screen saver has its own website address and loads a fresh browser session. It is read-only and designed for pages that open without a login. macOS can store a different saver for each display and Space. If some displays show a different saver, move the Wallpaper settings window to each affected display and select Webby there.

If the macOS Options panel fails to save an address, a local build can provide a fallback with the Xcode build setting `WEBBY_DEFAULT_SAVER_URL`. A website saved in Options takes precedence. Standard builds leave this setting empty. Keep URLs for private dashboards in the local build configuration.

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
