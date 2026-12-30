# Webby for Windows

Webby for Windows is a portable app for Windows 10 (version 1809 or later) and Windows 11. Choose the download for your PC’s processor (x64 or ARM64). Windows needs the [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/#download-section) to display websites. It is included with current Windows 11 and most updated Windows 10 PCs; if it is missing, Webby offers the download when it opens.

Extract the entire ZIP, including the license and notice files, to a folder you can write to. Open **Webby.exe** from that folder. If you only use Webby for wallpaper, you can skip screen saver setup and leave your settings unchanged.

Webby Settings has **Wallpaper**, **Screen Saver**, and **General** tabs. The tray icon’s menu opens **Wallpaper Settings…** or **Screen Saver Settings…** directly. The wallpaper and the screen saver keep separate websites and display choices.

## Tray shortcuts

Right-click Webby in the taskbar’s notification area. Windows may put it under the hidden icons arrow.

- **Pause Wallpaper** shows the regular desktop until you choose **Resume Wallpaper** or restart Webby. Resume reloads the selected wallpaper and still respects battery and lock restrictions.
- **Moving Wallpaper** lists the built-in scenes. A check mark shows the current scene. Choose one to enable it with your saved moving wallpaper layout. If paused, the selection changes and waits for Resume.
- **Use Website** returns from a scene to your saved website layout. It’s available when that layout has the addresses and displays it needs. Pending edits stay in Settings until you apply them.

Close the gallery before switching sources from the tray. Use the gallery for imported videos.

## Wallpaper

### Moving wallpapers

Open **Webby.exe** and select **Wallpaper → Moving Wallpaper**. Scroll through **Library** and select a thumbnail to preview a built-in scene or an imported video. The outline follows your selection. **Current** marks the applied scene. The built-in scenes play offline in silent 20-second loops.

The full collection has 22 scenes, including **Northern Fjord**, **Orbital Dawn** and [20 original illustrations](../tools/Motion/README.md#illustrated-scenes). Try **Summer Rise** for a sunny meadow, **Astral Tide** for a cosmic turtle or **Second Shift** for a silver gull-wing coupe. **Signal Garden** is a silent animation and uses no audio input. Local builds show the illustrations packaged with that build.

**My displays** shows the selected screens in their desktop positions, including gaps. **One display** compares the first selected screen. This switch affects only the preview. The summary beside **Cancel** describes the layout that **Set Wallpaper** applies immediately. Press Escape to cancel. To change scenes later, use **Choose…** beside the active thumbnail.

Choose **Import MP4…** beside the **Library** heading to copy a video into Webby’s local library. Choose H.264 MP4 for both platforms. Webby mutes imported audio. **Cancel Import** stops a copy in progress. Completed imports stay in the library when you cancel the gallery. Select an imported thumbnail and choose **Remove…** to discard the copy. Change wallpapers first if it’s current. Your original stays untouched.

Moving wallpapers pause automatically when all the displays showing the same playback are fully covered. Uncover any part of a spanning wallpaper to resume it from the same point. Transparent windows and gaps can leave the wallpaper visible. Website and screen saver behavior stays separate.

**Automatic** follows connected displays and spans a compatible row of landscape screens. On one screen, it chooses the normal or panoramic framing by shape. Stacked or mixed-orientation screens get separate copies. Imported videos repeat if spanning would cut away more than a quarter of the picture.

Webby picks the smallest built-in movie that covers the selected displays, up to the largest available size. A 2560 × 1440 monitor uses a matching video. A 6400 × 1440 span plays one 6400 × 1500 video and trims 30 pixels above and below.

The player scales uniformly to fill the screen and trims the edges when the proportions differ. For example, three 2560 × 1440 displays show a centered 7680 × 1440 section of the 7680 × 1800 panorama. A 6000 × 1800 desktop keeps the full height. A smaller video with the same proportions is available if the larger version cannot play.

Select specific screens to limit the wallpaper, or check all connected screens to follow new ones again. **One display**, **Each display** and **Span across displays** override the automatic choice. Click **Apply** after editing the layout or switching back to **Website**. The gallery’s **Set Wallpaper** enables the wallpaper immediately and uses the moving wallpaper layout. Pending website edits stay in Settings until you apply them in **Website**. Webby remembers each source’s layout and displays and reopens the gallery on the last scene. Screen saver settings stay separate.

### Website wallpapers

1. Extract the download and open **Webby.exe**.
2. On the **Wallpaper** tab, check **Show wallpaper**, choose **Website** and enter the website.
3. Check the displays to use and pick a layout, then click **Apply**.

| Layout | What you see |
| --- | --- |
| One display | The website on the first checked display. |
| Each display | A page on every checked display. **Websites by display…** gives any display its own site. |
| Span one website across the displays | One page stretched across all checked displays as if they were one big screen. |
| Image: fill each display | A direct image URL fills each checked display and crops as needed. |
| Image: tile on each display | A direct image URL repeats at its original size on each checked display. |

One display and Span use the main website and keep your display assignments for later. In the other layouts, you can leave the main website blank if every selected display has a website, including disconnected displays and any primary display currently used as a fallback.

**Identify Displays** shows each display’s number on its screen for three seconds. Display 1 is the main display.

Span makes one browser viewport as large as the checked displays’ combined desktop rectangle, with gaps clipped out. Three side-by-side 1080p displays give the site a 5760 × 1080 viewport. Span keeps one CSS pixel per desktop pixel across the canvas, so pages look smaller on a display scaled above 100%. Other layouts and the screen saver preview use Windows display scaling. If the website needs its viewport dimensions in the URL, use `[[screenWidth]]` and `[[screenHeight]]`.

Websites in wallpaper mode are muted and mouse clicks go to the desktop. Webby pauses the wallpaper while Windows is locked and reloads it after wake. Check **Deactivate while on battery** to pause it on battery power.

With wallpaper enabled, select at least one display before choosing **Apply**. If all saved displays are disconnected, Webby temporarily uses the primary one. Open **Display status…** on the Wallpaper tab to check each active page. Choose a row to reload just that page. In Span, all displays share a single page.

If the connection drops or the server returns a temporary gateway or availability error (502–504), Webby retries the affected wallpaper or screen saver page after 10 seconds, then 30 seconds, then once a minute until it loads.

## Screen saver

**Span requires a main website.** Individual display addresses stay saved for when you turn Span off.

1. On the **Screen Saver** tab, enter the screen saver’s website. Check **Span one website across all displays**, or leave it off and use **Websites by display…** for different sites. Click **Save**.
2. Click **Preview** to try it full screen. Move the mouse or press a key to dismiss it.
3. Click **Use as Windows screen saver…** on first use and again after each Webby update. Webby copies **Webby.exe** to **Webby.scr** in the same folder if the saver is missing, older or a different size. It opens Windows Screen Saver Settings with Webby selected. Choose the wait time there. You can also right-click the generated **Webby.scr** and choose **Install**.

The screen saver starts with a fresh, muted browser session and hides the pointer. Choose sites that open without signing in. Windows controls the idle timer and the sign-in screen when you resume. **Settings** in Windows Screen Saver Settings opens the same options.

## General

- **Show in taskbar** is on by default. Turn it off to hide the Settings button immediately. Closing or minimizing Settings then sends it to the tray. Double-click the tray icon to reopen Settings. Webby remembers this choice across launches.
- **Launch at login** registers the current location of Webby for your Windows account. Webby starts in the system tray and restores the saved wallpaper. If you move the executable, turn the option off and back on from the new folder.
- **Keep awake** holds off sleep while Webby is running. **Keep the computer awake** still lets the display turn off; **Keep the computer and display awake** keeps it on. Windows can still start the screen saver in both cases.
- **Check for Updates** in the **General** tab looks for a newer ZIP on GitHub. If one is available, choose **Open Download**, quit Webby and extract the ZIP into your writable Webby folder, replacing **Webby.exe** and the notices. If you use the saver, open the updated **Webby.exe** and choose **Screen Saver → Use as Windows screen saver…** to refresh the local copy.
- **Report a Problem…** in the **General** tab or the tray menu opens a new GitHub issue in your browser with the Webby and Windows versions filled in. Describe the problem, remove any private details, and submit it yourself. Webby sends nothing on its own.
- **Browser** shows the installed WebView2 version, or a button to get it.

## Build and verify

Use .NET 10. Build and test on your own computer.

```sh
dotnet run --project Windows/Tests
dotnet publish Windows/Webby -c Release -r win-x64 --self-contained true \
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true \
  -p:EnableCompressionInSingleFile=true
```

Use `win-arm64` for ARM64. Each architecture’s ZIP should contain one published `Webby.exe`, Webby’s MIT notice and the license and notice files for redistributed dependencies. Leave `Webby.scr` out of the ZIP. The saver handles Windows’ full-screen, configuration, and embedded preview commands.

On Windows, test **Use as Windows screen saver…** after a fresh extraction and again after updating an existing installation. After each test, run this SHA-256 comparison in **Windows PowerShell from the extracted folder**. It should return `True`.

```powershell
(Get-FileHash -LiteralPath .\Webby.exe -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath .\Webby.scr -Algorithm SHA256).Hash
```

The Mac build checks geometry, URL substitution, and launch arguments. Before releasing on Windows, verify that desktop icons and the taskbar remain usable, the span crosses monitor seams at mixed DPI, Explorer restarts recover cleanly, and Screen Saver Settings can preview, start on idle, and dismiss the saver.

Desktop wallpaper uses Explorer’s existing background window on Windows 10 and Windows 11 desktop layouts, including the raised desktop in Windows 11 24H2. Webby leaves the system wallpaper in place when it cannot locate that window. Explorer’s desktop layering can change across Windows releases.
