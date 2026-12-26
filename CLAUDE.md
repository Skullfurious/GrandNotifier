# CLAUDE.md: Grand Notifier

Alerts and a notification tray for World of Warcraft Forever (Interface 16001). `README.md` describes the features and each Lua file's role.

## Where you are, and where builds go

| What | Where |
|---|---|
| Source (edit and commit here) | This folder: the whole addon, at the root |
| Deploy script | `..\deploy.ps1`, one folder above this one. It is not part of this repository |
| Game folder (build output) | The `-AddOns` default inside `..\deploy.ps1` |
| Zip builds | Written next to `..\deploy.ps1` |

Do not read, write or run git in the game's `Interface\AddOns` folder; deploying with the script is the only contact with it. It holds deployed copies, which the next deploy overwrites. `Interface\AddOns\...` paths inside Lua and TOC files are the game client's runtime paths; keep them.

When you give the user a command to run, start the block with `cd` to the full path of the folder it runs in (here `cd D:\dev\mods\wowf\GrandNotifier`), so it can be pasted from anywhere.

Run from this folder, in PowerShell, when the user asks for a deploy or an in-game test:

```powershell
# cd: go to the folder the script path is relative to
cd D:\dev\mods\wowf\GrandNotifier
# -ExecutionPolicy Bypass: lets this unsigned script run, for this one process only
# -File: the script to run; what follows goes to the script
# -DryRun: list what would be copied and removed, and change nothing
powershell -ExecutionPolicy Bypass -File ..\deploy.ps1 GrandNotifier -DryRun
# no switch: copy into the game, then write a timestamped zip
powershell -ExecutionPolicy Bypass -File ..\deploy.ps1 GrandNotifier
```

- `-Clean` deletes this addon's game folders and copies everything fresh, discarding edits made there. Use it only when the user asks.
- `-ZipOnly` packages without touching the game folder. `-NoZip` deploys without packaging.
- If the script reports newer files in the game folder, stop and show the user. `-Force` overwrites them.
- A Lua change needs `/reload`. A new file or a TOC change needs a full client restart.

## Facts

- Slash command: `/gnot` (`/gnot install` runs the setup). Saved variables: `GrandNotifierDB`. Optional dependency: `GrandCompassHUD` (theme sync).
- Version: `## Version` in `GrandNotifier.toc`; history in `CHANGELOG.txt`.

## Full deploy

`full-deploy.ps1` (double-click `full-deploy.cmd`) pushes `main` when everything is committed, deploys into the game, writes a new zip beside `..\deploy.ps1` and deletes this addon's older zips there. It takes `-DryRun` and `-Clean`. Because it pushes, run it only when the user asks for a full deploy.

## Fixed rules

- Change only this addon. Other addons are read, never modified.
- Never register `COMBAT_LOG_EVENT_UNFILTERED`; Forever blocks addons that do.
- Do not taint the game's UI or assign to client globals.
- Lua 5.1 only. Wrap client calls that can fail in `pcall`, and do not compare or do arithmetic on secret values.
- Do not push, tag or publish unless the user asks.

## Testing and writing

- Syntax-check every edited Lua file and check every file in the TOC exists. In-game behavior is verified by the author; say what was not verified.
- Public text is plain and factual, with no emojis or marketing tone.

## Localization (standing rule)

Every text a player sees is translated. Do this for each new or changed feature without being asked; a feature is not finished until it is done.

1. Never put plain English in the UI, chat replies, tooltips, alerts, menus, setup tour or key binding names. Use `L["English text"]`, `LocText` for text set once on a widget, and `LocKey("English text")` for text kept in a table.
2. Use whole sentences with `%s`/`%d` in one key. Never join translated pieces. Text kept in tables at load time is translated when it is shown.
3. Set fonts through `LocFont`/`LocaleFont`, never a bare `SetFont`, so Chinese, Korean and Russian letters appear.
4. In the same change, write the translation in every file in `Locales\`, matching the terms already used there. When an English text changes, its key changes in every language. When a text goes away, remove its key.
5. Changing the language must update the new text without a reload, and long translations must fit the control.
6. Check from the folder above this one: `python locale-kit\locales.py check GrandNotifier --strict`. It must report no problems. Rules, fixed terms and steps for new languages are in `..\locale-kit` (`README.md`, `GLOSSARY.md`, `TRANSLATE.md`), which is not part of this repository. A new helper that translates its own arguments goes into `..\locale-kit\projects\GrandNotifier.json`.
7. Errors, logs and debug output meant for the author stay in English.
