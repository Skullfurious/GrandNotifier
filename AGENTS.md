# Grand Notifier

Alerts and a notification tray for World of Warcraft Forever (Interface 16001). `README.md` lists the features and each Lua file's role. Rules shared by every Grand addon are in `..\AGENTS.md` (the maintainer's working folder, not part of this repository). Read it first unless it is already in context.

## Status

- The TOC says 0.2.0, and a long "Unreleased" list sits on top of it. `.pkgmeta` and `.github/workflows/release.yml` are ready; no tag or GitHub release exists yet.
- **Next:** choose the version for the "Unreleased" changes, check `README.md` against them, and publish with `..\publish.ps1 GrandNotifier <Version>` when asked.
- Backlog: `NEXT_STEPS.md`.

## Facts

- Command: `/gnot` (`/gnot install` runs the setup). Saved variables: `GrandNotifierDB`.
- Licence: GPL-3.0-or-later (`LICENSE`); outside code is listed in `NOTICE.md`.
- Version: `## Version` in `GrandNotifier.toc`; history in `CHANGELOG.txt`.
- Optional: Grand Creator Kit (themes), Grand Compass HUD (`Tray.lua` reads its tooltip timings, `GrandCompassHUDDB.tipP`).
- `Libs/` is unmodified third-party code (LibStub, LibEditMode). Do not edit it, and skip it when searching.
- `ThemeKit.lua` and `Locales\Locale.lua` are copies; change only the masters in `..\theme-kit` and `..\locale-kit`.
