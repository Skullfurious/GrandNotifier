# Grand Notifier

Alerts and a notification tray for World of Warcraft Forever (Interface 16001). `README.md` lists the features and each Lua file's role. Rules shared by every Grand addon are in `..\AGENTS.md` (the maintainer's working folder, not part of this repository). Read it first unless it is already in context.

## Status

- `v1.0.0` is tagged and published on GitHub and CurseForge (`1893529`). The repo is now on dev `1.0.1` in `GrandNotifier.toc` with an `Unreleased` section in `CHANGELOG.txt`.
- Registered 8 boolean settings in `GrandThemeLink.settings` (with live language refresh) and registered `notifier.bell` (floating or minimap bell button with click shake-off), `GrandNotifierTray`, `GrandNotifierWindow`, and primary popup alert plates (`notifier.alert1`, `notifier.alert2`) in `GrandThemeLink.weather`; ThemeKit scanlines and corner ornaments are wired across popup alert cards, cast/kick banners, notification tray (including `DrawPlate` corner fade), settings window, setup wizard, and dropdown lists, and verified offline.
- **Next:** complete the maintainer in-game verification checklist in `NEXT_STEPS.md` and queue any 1.0.1 fixes or changes.
- Backlog: `NEXT_STEPS.md`.

## Facts

- Commands: `/gnot`, `/grandnotifier` (`/gnot install` runs the setup; plus shared `/gdebug` / `/gdebug notifier`). Saved variables: `GrandNotifierDB`.
- Licence: GPL-3.0-or-later (`LICENSE`); outside code is listed in `NOTICE.md`.
- Version: `## Version` in `GrandNotifier.toc`; history in `CHANGELOG.txt`.
- Optional: Grand Creator Kit (themes), Grand Compass HUD (`Tray.lua` reads its tooltip timings, `GrandCompassHUDDB.tipP`).
- `Libs/` is unmodified third-party code (LibStub, LibEditMode). Do not edit it, and skip it when searching.
- `ThemeKit.lua` and `Locales\Locale.lua` are copies; change only the masters in `..\theme-kit` and `..\locale-kit`.
