# Grand Notifier

Alerts and a notification tray for World of Warcraft Forever (Interface 16001). `README.md` lists the features and each Lua file's role. Rules shared by every Grand addon are in `..\AGENTS.md` (the maintainer's working folder, not part of this repository). Read it first unless it is already in context.

## Status

- `v1.0.1` is tagged and published on GitHub and CurseForge (`1893529`). An `Unreleased` section is open in `CHANGELOG.txt`.
- Latest: synced `ThemeKit.lua` with unified 2 px/s default scanline scroll speed, physical-pixel snapping, and a shared drift clock so tray and cards stay phase-locked, and added `scanlineScroll`/`scanlineSpeed` to `themeSig` in `Themes.lua`.
- **Next:** bell snow contour on the floating bell button (`Tray.lua` / `Weather.lua`; see `NEXT_STEPS.md`).
- Backlog: `NEXT_STEPS.md`.

## Facts

- Commands: `/gnot`, `/grandnotifier` (`/gnot install` runs the setup; plus shared `/gdebug` / `/gdebug notifier`). Saved variables: `GrandNotifierDB`.
- Licence: GPL-3.0-or-later (`LICENSE`); outside code is listed in `NOTICE.md`.
- Version: `## Version` in `GrandNotifier.toc`; history in `CHANGELOG.txt`.
- Optional: Grand Creator Kit (themes), Grand Compass HUD (`Tray.lua` reads its tooltip timings, `GrandCompassHUDDB.tipP`).
- `Libs/` is unmodified third-party code (LibStub, LibEditMode). Do not edit it, and skip it when searching.
- `ThemeKit.lua` and `Locales\Locale.lua` are copies; change only the masters in `..\theme-kit` and `..\locale-kit`.
