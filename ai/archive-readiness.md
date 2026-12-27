# Webby verification follow-up

## 2026-12-12 · webby-stress-fixes

[Stress fixes](https://github.com/iWr4tH/Webby/pull/12) and [recovery](https://github.com/iWr4tH/Webby/pull/13) reached stable and shipped in 0.3.2 Preview. The [compatibility record](../docs/compatibility/0.3.2.md) covers release checks, local upgrade, rollback, recovery and the unresolved Mac rendering check. The owner will run the [Windows checklist](https://github.com/iWr4tH/Webby/issues/15). Keep the preview designation.

Reviewed release and Span notes under docs, checked the published tag and merged history, and removed the task's temporary build directories and merged local stress branch. Private settings, backups and machine details remain outside Git. The documentation update still needs owner review and merge before closeout.

## 2026-12-27 UTC · moving-wallpapers · PR #19

[PR #19](https://github.com/iWr4tH/Webby/pull/19) merged all 14 commits into `stable` at `b7b4d06`. The merge tree matches the tested head `290ecca`. The Mac Release build, native motion and saver tests, Windows cross-build and shared tests passed. The primary checkout was synchronized, and the released worktree and local feature branch were removed. The remote branch remains by repository policy.

The Mac preview and both verified Windows ZIPs were retained for testing. No release was published. The [Webby to-do](../docs/motion-handoff.md#webby-to-do) tracks native Windows checks and paused diagnostics. The [restart instructions](../docs/motion-handoff.md#resume-windows-testing) supersede the original local-only handoff.
