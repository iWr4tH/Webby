# Webby for Windows

Webby for Windows is a portable Windows 11 app. Choose the download for your PC’s processor (x64 or ARM64). Windows needs the [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/#download-section) to display websites.

## Wallpaper

1. Extract the download. Open **Webby.exe** and enter the website address.
2. Check the displays to use. Pick **Normal**, **Repeat**, **Span**, **Fill**, or **Tile**.
3. Check **Show wallpaper** and click **Apply**. Use Webby’s taskbar button to reopen settings and its tray icon to reopen settings, reload, or exit.

Use **Websites by display…** to enter an optional address for each monitor. Unassigned displays use the default website. Choose **Repeat** to display a page on each checked monitor. Span uses the same default site across the canvas. **Identify Displays** shows each display’s number on its screen for three seconds.

Normal uses the first selected display. Repeat runs a copy of the same page on each display. Span makes one browser viewport as large as the selected displays’ combined desktop rectangle, with gaps clipped out. Three side-by-side 1080p displays give the site a 5760 × 1080 viewport. Span keeps one CSS pixel per desktop pixel across the canvas. Independent pages (including Repeat and the screen saver preview) use Windows display scaling. If the website needs its viewport dimensions in the URL, use `[[screenWidth]]` and `[[screenHeight]]`.

For direct images, Fill keeps the aspect ratio and crops as needed. Tile repeats the image at its original size. For normal websites, both modes load the page at each selected display’s viewport size. Websites in wallpaper mode are muted and mouse clicks go to the desktop.

## Wallpaper while away

Webby pauses the wallpaper while Windows is locked and reloads it after wake. To pause it while on battery, check **Deactivate while on battery** and choose **Apply**. These settings leave the native screen saver independent.

**Launch at login** registers the current location of Webby for your Windows account. Webby starts in the system tray and restores the saved wallpaper. If you move the executable, turn the option off and back on from the new folder. Windows Startup Apps can also disable a registered program.

## Screen saver

Right-click **Webby.scr** and choose **Install**. Select Webby in Windows Screen Saver Settings. Use **Settings** to enter a separate website address, and **Preview** to try it. Windows controls the idle timer and the sign-in screen when you resume.

The screen saver starts with a fresh, muted browser session. Use **Websites by display…** to set separate addresses, or keep the default website on every display. Check **Span across displays** to give the default website one combined viewport with gaps clipped out. The small Windows preview fits its own window. Choose sites that open without signing in. The app’s **Screen saver…** button opens the same options. If the browser runtime is missing, choose **Get Microsoft WebView2…** from the Webby tray menu.

## Build and verify

Use .NET 10. Build and test on your own computer.

```sh
dotnet run --project Windows/Tests
dotnet publish Windows/Webby -c Release -r win-x64 --self-contained true \
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true \
  -p:EnableCompressionInSingleFile=true
```

Use `win-arm64` for ARM64. To make the native screen saver, duplicate the published `Webby.exe` and name the copy `Webby.scr`. The saver handles Windows’ full-screen, configuration, and embedded preview commands.

The Mac build checks geometry, URL substitution, and launch arguments. Before releasing on Windows, verify that desktop icons and the taskbar remain usable, the span crosses monitor seams at mixed DPI, Explorer restarts recover cleanly, and Screen Saver Settings can preview, start on idle, and dismiss the saver.

Desktop wallpaper uses Explorer’s existing background window on supported Windows 11 desktop layouts. Webby leaves the system wallpaper in place when it cannot locate that window. Explorer’s desktop layering can change across Windows releases.
