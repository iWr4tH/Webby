# Working on Webby

Webby has native macOS and Windows editions. This file applies throughout the repository and is intended for people and agents using any development tool.

## Start here

- Read the [maintainer guide](docs/maintainer-guide.md) for the code map, build commands, and acceptance checks.
- Read the [user guide](readme.md) for macOS behavior and the [Windows guide](Windows/README.md) for its platform-specific behavior.
- Check the current branch and pull requests before editing. Base new changes on the current default branch, or use the existing feature branch for follow-up work on its open pull request.

## macOS and Windows move together

- Treat macOS and Windows as two editions of one product. For every change, inspect both editions. Ship matching user-facing features, settings, and behavior fixes for both platforms in the same pull request.
- Use each platform's native implementation while keeping behavior and labels aligned. For a fix to a platform-specific system integration, check whether the equivalent behavior needs a fix or test on the other platform and record the result in the pull request.
- Include verification for both platforms. If a platform has a concrete limitation or lacks a live test machine, report the evidence and tell the repository owner what is pending. Any deferral of a matching implementation requires the repository owner's explicit approval.

## Work and review

- Put changes on a task branch and open a pull request. The repository owner reviews and merges. Do not push directly to the default branch, force-push, enable auto-merge, change repository visibility, or delete remote branches.
- Open a ready-for-review pull request when it contains the requested work and passes the required tests. Use a draft for unfinished work or pending required checks.
- Run builds and tests locally. Do not add, enable, or expand GitHub Actions without the repository owner's approval for that workflow.
- Preserve the MIT license and Plash attribution. Use the native APIs and existing platform code where they serve the requested behavior.
- Keep private dashboard URLs, settings, display identifiers, screenshots, build outputs, and local logs out of commits and pull request text. Use a harmless fixture or example address in source and tests.
- Keep wallpaper and screen saver settings independent. Changes to the code do not authorize permanent changes to a user's desktop, screen saver selection, or idle and lock settings.
- Report which checks ran on the actual target platform. Compilation and an isolated renderer test do not verify native desktop placement, full-screen saver behavior, or idle activation.
- Keep durable instructions in the repo. Explain the user-visible change, how another person can reproduce the check, and what remains unverified in the pull request.

## Where the owner's AI rules live

- The repository owner keeps his AI rules and decisions in a separate private AI workflow repository. Agents working for him read its `DECISIONS.md` before advising on or changing AI tools, models, bots or routines, and save notes about how AI is used there, not here.
