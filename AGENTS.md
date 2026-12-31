# Grand Notifier

Alerts and a notification tray for World of Warcraft Forever (Interface 16001). `README.md` lists the features and each Lua file's role. Rules shared by every Grand addon are in `..\AGENTS.md` (the maintainer's working folder, not part of this repository). Read it first unless it is already in context.

## Status

- `v1.0.1` is tagged and published on GitHub and CurseForge (`1893529`). An `Unreleased` section is open in `CHANGELOG.txt`.
- Latest: conformed the floating bell (`insetX = 13`, `topOffset = -12`, `domeDrop = 9`) and circular minimap bell (`insetX = 4`, `topOffset = -4`, `domeDrop = 7`) in `Tray.lua` to curved `"dome"` weather boxes so snow drapes over the bell crown and shoulders below the hanging loop.
- **Next:** none (backlog empty; see `NEXT_STEPS.md` for in-game testing).
- Backlog: `NEXT_STEPS.md`.

## Facts

- Commands: `/gnot`, `/grandnotifier` (`/gnot install` runs the setup; plus shared `/gdebug` / `/gdebug notifier`). Saved variables: `GrandNotifierDB`.
- Licence: GPL-3.0-or-later (`LICENSE`); outside code is listed in `NOTICE.md`.
- Version: `## Version` in `GrandNotifier.toc`; history in `CHANGELOG.txt`.
- Optional: Grand Creator Kit (themes), Grand Compass HUD (`Tray.lua` reads its tooltip timings, `GrandCompassHUDDB.tipP`).
- `Libs/` is unmodified third-party code (LibStub, LibEditMode). Do not edit it, and skip it when searching.
- `ThemeKit.lua` and `Locales\Locale.lua` are copies; change only the masters in `..\theme-kit` and `..\locale-kit`.
