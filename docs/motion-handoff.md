# Webby motion preview and deployment handoff

December 26, 2026. The last Mac preview tested in this session was `0b82a2c`. The motion work was local and unmerged. Diagnostics are paused. The continuing Webby session owns the Dock changes and next deployment.

## Webby to-do

The continuing Webby session owns verification and the next deployment. The Mac Dock and Windows taskbar controls were implemented locally in `e0f629f`. The earlier measurements below cover `0b82a2c`. Keep any newer verification results with the build that was actually tested.

### Before the next deployment

- [ ] Reconcile the latest build with the [icon visibility checks](maintainer-guide.md). Record any missing Mac and Windows results for hiding and restoring the icon, reopening settings, quitting, relaunching and keeping playback uninterrupted.
- [ ] On Windows hardware, run Orbital Dawn across three displays. Check proportions, continuous playback, pause when fully covered, resume on reveal, and recovery after display reconnect. Record the build tested. Keep the separate screen saver check in [issue 15](https://github.com/iWr4tH/Webby/issues/15).
- [ ] Have the continuing session record the deployment target, approved scope, tested revision and rollback build. Keep public tracking, review and release pending until authorized. Check existing issues again before posting.

### Diagnostics paused until requested

- [ ] Repeat the [whole-Mac comparison](#whole-mac-power) when the GPU is idle. Check whether WindowServer’s extra CPU use persists. Measure Windows power separately on a Windows machine.
- [ ] Investigate the occasional missed pause. Verify the covering windows’ bounds and stacking order during repeated short covers, Space switches and sleep or wake. Check that the final visible display pauses and a different display can resume first on the same queue.
- [ ] If assessing smoothness, measure actual frame presentation through a loop and a display reveal. Player readiness and clock progress alone cannot rule out dropped frames.

## Restart prompt

Continue in the registered checkout at `~/Workspace/.worktrees/webby/moving-wallpapers` on `codex/moving-wallpapers`. Keep its original task record held. First check the current branch, local changes and newer owner instructions. Read the [maintainer guide](maintainer-guide.md). Leave the stable checkout alone. This handoff grants no permission for public tracking, pushes, reviews, merges, releases, CI changes or permanent desktop, login or saver settings. Use local tools and existing subscriptions. Confirm the deployment target and authority from the continuing session before deploying.

The local icon implementation supersedes the earlier prompt. Preserve newer work. For a local rollback, restore icon visibility from the menu bar or tray. To return to the earlier preview, quit only the isolated preview and reopen the retained build. Avoid running two copies together.

## Motion work and evidence

- The gallery supports MP4 imports, Northern Fjord and Orbital Dawn. The redesign separates the current wallpaper from the selection and reflects the display layout. Offline rendering improved fine detail in matched side-display crops. The contrast measurement did not establish a doubling of perceived sharpness. See the [render and crop procedure](../tools/Motion/README.md).
- QHD and Panorama variants reduce unnecessary decoding. The mixed three-display test used one silent 6400 × 1500 movie at 24 fps across a 6400 × 1440 canvas. The smaller stream and release of idle web views reduced memory. Early energy comparisons changed direction with test order.
- Mac Span and matching Repeat sources share playback. A covered output disconnects after two seconds while others play. Full coverage pauses immediately. Leaving disconnected outputs alone during pause reduced observed memory from roughly 413 to 280 MiB. Resume the queue before reconnecting returning layers. Simply hiding layers, forcing lossless buffers or using a custom decoder did not show a clear benefit.
- With only the center desktop visible, eight launches averaged 13.72 versus 11.28 mW for Webby and its decoder before and after disconnecting covered outputs. One short coverage test missed a pause. Four follow-ups with verified coverage passed. The cause remains uncertain.
- With all three desktops visible, Webby and its decoder averaged 11.65 mW over 65 seconds. Native tests covered both scenes, rapid changes, fallback and simulated sleep and wake. Twelve rotating first reveals were ready in 23–33 ms. Readiness and playback clocks cannot prove every frame reached the monitor.
- Windows Span uses a single video surface. Shared Windows tests passed on Mac. Local Windows packages were built. Live Windows playback, coverage, shell behavior and energy remain unverified. [Issue 15](https://github.com/iWr4tH/Webby/issues/15) is a separate screen saver check. Public motion and icon tracking remains pending.

## Whole-Mac power

Three complete pairs of 24-second samples averaged 49.15 W with static wallpaper and 48.55 W with Orbital Dawn. GPU power averaged 13.49 and 13.19 W respectively and is included in system load. GPU utilization was about 98% even with Webby quit. Paired changes ranged from −3.03 to +0.92 W. No reliable standalone wattage or saving follows from those readings. WindowServer consistently used more CPU with motion, averaging an extra 0.27 of one core.

Only resume diagnostics on request. For a quieter repeat, keep displays and power source constant, alternate order and exclude transitions. Compare Webby fully quit on native still images against a full panorama loop or longer. Check all three window positions and desktop visibility at multiple points throughout. Discard interrupted pairs, as happened on the fourth pair and retry. Read Mac power from the PSTR sensor and GPU energy from IOReport over elapsed time. External monitors require separate metering. Restore the original Spaces and preview afterward. Keep raw readings, screenshots and build outputs outside Git.
