# Compatibility results template

Copy this file for each release or test session. Use one row per check. Record `unknown` when the date, commit, OS version, architecture, or other provenance was not preserved. Mark checks `untested` rather than inferring a result from a build or a related test. Do not include private URLs, hostnames, serials, UUIDs, local paths, or screenshots.

## Run details

- Product version:
- Test date (ISO 8601, or `unknown`):
- Source commit (or `unknown`):
- OS and version, CPU architecture (Apple silicon, Intel, x64, or ARM64):
- Display arrangement for this run (resolution, scaling, orientation, and position):
- Evidence location in this public repository (or `none`):

## Evidence by platform and type

Keep live desktop, isolated fixture, and compiled-only evidence in separate rows. `Live` means observed in the running native app or saver on the target OS. `Isolated` means a fixture or simulated renderer test. `Compiled` means a build or executable was produced; it does not establish runtime behavior.

| Platform / environment | Evidence type (live / isolated / compiled) | Check | Result (pass / fail / untested) | Date / commit | Notes (sanitized, concise) |
| --- | --- | --- | --- | --- | --- |
| macOS version / hardware: | | Build app | untested | | |
| macOS version / hardware: | | Build native screen saver | untested | | |
| macOS | live | One display, Repeat and Span | untested | | |
| macOS | live | Three side-by-side 1080p displays | untested | | |
| macOS | live | Mixed-resolution or scaled displays | untested | | |
| macOS | live | Portrait display | untested | | |
| macOS | live | Staggered display arrangement | untested | | |
| macOS | live | Ultrawide display | untested | | |
| macOS | live | Span seam alignment | untested | | |
| macOS | live | Small text sharpness | untested | | |
| macOS | live | Reported viewport and DPR | untested | | |
| macOS | live | Display hotplug and reconnection | untested | | |
| macOS | live | Sleep and wake recovery | untested | | |
| macOS | live | Wallpaper pauses on lock and restores on unlock | untested | | |
| macOS | live | Wallpaper pauses on battery and restores on AC | untested | | |
| macOS | live | Launch at login on and off | untested | | |
| macOS | live | Saver preview | untested | | |
| macOS | live | Saver idle start | untested | | |
| macOS | live | Saver dismissal | untested | | |
| macOS | isolated | Fixture viewport, edges, text, and DPR | untested | | |
| Windows version / architecture / hardware: | | Build executable | untested | | |
| Windows version / architecture / hardware: | live | One display, Repeat and Span | untested | | |
| Windows version / architecture / hardware: | live | Three side-by-side 1080p displays | untested | | |
| Windows version / architecture / hardware: | live | Mixed-resolution or scaled displays | untested | | |
| Windows version / architecture / hardware: | live | Portrait display | untested | | |
| Windows version / architecture / hardware: | live | Staggered display arrangement | untested | | |
| Windows version / architecture / hardware: | live | Ultrawide display | untested | | |
| Windows version / architecture / hardware: | live | Span seam alignment | untested | | |
| Windows version / architecture / hardware: | live | Small text sharpness | untested | | |
| Windows version / architecture / hardware: | live | Reported viewport and DPR | untested | | |
| Windows version / architecture / hardware: | live | Display hotplug and reconnection | untested | | |
| Windows version / architecture / hardware: | live | Sleep and wake recovery | untested | | |
| Windows version / architecture / hardware: | live | Wallpaper pauses on lock and restores on unlock | untested | | |
| Windows version / architecture / hardware: | live | Wallpaper pauses on battery and restores on AC | untested | | |
| Windows version / architecture / hardware: | live | Launch at login on and off | untested | | |
| Windows version / architecture / hardware: | live | Saver preview | untested | | |
| Windows version / architecture / hardware: | live | Saver idle start | untested | | |
| Windows version / architecture / hardware: | live | Saver dismissal | untested | | |
| Windows version / architecture / hardware: | live | Preflight with WebView2 missing or unavailable | untested | | |
| Windows version / architecture / hardware: | live | Preflight with Explorer desktop target unavailable | untested | | |
| Windows version / architecture / hardware: | live | Explorer restart and desktop recovery | untested | | |
| Windows | isolated | Settings file tests: missing, old, current, damaged inputs | untested | | |
| Windows | isolated | Monitor selection after disconnect and reconnect | untested | | |
| Windows | isolated | Saver launch arguments and preview geometry | untested | | |

## Open issues and follow-up

- Untested or failed checks:
- Known limitations:
- Follow-up owner or release:
