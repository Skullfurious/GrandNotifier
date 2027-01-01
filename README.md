# Grand Notifier

**Themeable real-time alerts and a swipeable notification tray for World of Warcraft Forever (`1.60.1 / 1.60.2`, Interface `16001`).**

Grand Notifier tracks combat interrupts, incoming casts, whispers, auction payouts, mail, group prompts, and character warnings with per-alert screen banners, chat lines, sounds, taskbar flashes, and a persistent history tray styled to match the other Grand addons.

---

## Highlights

- **Movable Bell & Swipeable History Tray** — Left-click the bell to inspect the last 50 notifications grouped by day (with an unread counter); swipe or flick any card left/right past 150 px to dismiss it, with one-click **Clear all** that turns into **Undo**. Drag the bell anywhere on screen (or resize it in Edit Mode), or drop it back onto the minimap to reattach.
- **Smart Whisper Grouping & Dialog Avoidance** — Repeated whispers from the same player collapse into a single live card showing the latest message and count. On-screen banners automatically shift clear of group invite, ready check, and queue popups.
- **Per-Alert Customization** — Every alert has its own enable toggle, **Test** button, **Tray Only** switch, zone, chat output, taskbar flash, volume, and searchable sound picker (with instant preview on selection).
- **Accept and Decline Buttons** — Invites, summons, resurrections, duels, ready checks and battlegrounds can be answered on the alert. The buttons press the ones in the game's own window and are hidden in combat.
- **Auction & Alt-Mail Awareness** — Remembers posted auction prices, alerts when an auction sells, and tracks letters sent between your own characters on the same account so the recipient sees sender and contents at login.
- **Themes, Scanlines & Corner Ornaments** — Shares all 24 built-in themes and custom themes from **Grand Creator Kit** with **Match All Grand Addons**. Popup alert cards, cast banners, the notification tray, settings window, setup wizard, and dropdown lists honor theme-controlled animated scrolling scanlines and corner ornaments, updating live from Creator Kit and persisting standalone. The *Cast aimed at you* banner keeps its own colors.
- **Shared Hub, Spotlight & Ambient Weather** — Registers with the shared **Grand Minimap Button** hub (while keeping the notification bell separate for unread alerts), exposes live boolean toggles for **Grand Spotlight** `[Setting]` search, and registers the bell, tray, settings window, and alert plates with **Grand Dynamic Interface Events** (snow accumulates on the floating or minimap bell and shakes off when clicked).
- **9 Languages** — English, German (`deDE`), Spanish (`esES` / `esMX`), French (`frFR`), Korean (`koKR`), Brazilian Portuguese (`ptBR` / `ptPT`), Russian (`ruRU`), Simplified Chinese (`zhCN`), and Traditional Chinese (`zhTW`). Switches live without a reload, with automatic Cyrillic/CJK font fallback.

---

## Notification Categories

| Category | Alerts |
|---|---|
| **Combat** | Kick / stun a cast, cast aimed at you, enemy player or creature targeting you |
| **PvP** | Battleground ready, match starting, duel request, PvP flag enabled |
| **Messages** | Whisper, your name mentioned in chat, new mail, friend or guild member online or offline (off by default) |
| **Auction House** | Sold, won, outbid, expired |
| **Group** | Ready check, group invite, guild invite, summon, resurrection, group listing applicants, invitations and declines, possible ninja loot |
| **Character** | Gear below 25% durability, two or fewer free bag slots, marked away, about to be logged out, low breath, fatigue |

---

## Installation & Access

1. Copy `GrandNotifier` into `World of Warcraft\_forever_\Interface\AddOns\` and restart the game client.
2. Enable **Grand Notifier** on the character select screen's AddOns list.
3. A short setup opens the first time you log in. Run it again with `/gnot install` (or `/grandnotifier install`).
4. Open settings with `/gnot` (or `/grandnotifier`), via the shared **Grand Minimap Button**, via `Esc > Options > AddOns > Grand Notifier`, by **right-clicking the bell**, or via the Addon Compartment menu. Use **Move Alerts** in Options to drag the two alert zones, the kick prompt and the cast banner anywhere on screen. Run `/gdebug` for a concise status of every installed Grand addon (`/gdebug notifier` for Notifier details).

---

## The Grand Addons Suite

All seven standalone addons for WoW Forever share the 24 built-in themes, **Match All Grand Addons**, scanline/ornament styling, and the **Grand Minimap Button**:

- **Grand Compass HUD** — Rotating compass bar with integrated XP fill, party portrait arrows, and world markers.
- **Grand Creator Kit** — Theme studio for custom colors, scanlines and corner ornaments, with live preview.
- **Grand Navigator** — Navmesh pathfinding and multi-leg travel planning across Eastern Kingdoms, Kalimdor, and Zephras Isle.
- **Grand Notifier** — Real-time combat, whisper, auction, mail, group, and character alerts with a swipeable tray and movable bell.
- **Grand Radar** — Standalone see-through vector overlay map with walls, roads, solid objects, contours, and quest or service marks.
- **Grand Spotlight** — Quick-search bar (`Ctrl+Space`) for slash commands, addon settings, live `[Setting]` and `[CVar]` toggles, and optional QuestieDB NPCs, quests, services, and places.
- **Grand Dynamic Interface Events** — Optional snow, rain, ashes and cinders over the interface, by zone and by the weather in the game.

---

## Client Security Limits (Secret Values)

World of Warcraft Forever shields select combat and instance values from addons; Grand Notifier degrades gracefully rather than throwing errors:

- **Kick / Stun:** Uninterruptible flags are hidden by the client; the `KICK` label hides automatically while audio cues still play. Watches target and focus only; stun immunity is not detected.
- **Cast Aimed at You:** Displays as a screen banner when target identity is hidden.
- **Targeting:** Requires enemy nameplates and is disabled inside instances.
- **Group listings:** The game only lets its own window invite an applicant, so that alert has no buttons.
- **Possible ninja loot:** A guess from class rules. Weapon rules start from Classic and may miss changes made in Forever.
- **Instances & PvP Matches:** Chat text is hidden by the client, so name-mention detection pauses (whispers continue to alert normally).

---

## Architecture

| File | Role |
|---|---|
| `Core.lua` | Settings, event dispatch, secret-value guards |
| `Themes.lua` | Color palettes and ThemeKit / Grand Creator Kit sync |
| `Alerts.lua` | Sound playback, alert stacking, movable display regions |
| `Events.lua` | Messages, auctions, PvP, group, and character hooks |
| `Loot.lua` | Possible ninja loot: class rules and reasons |
| `Buttons.lua` | Accept and decline buttons on alerts |
| `Targeting.lua` | Enemy targeting and incoming-cast detection |
| `Interrupt.lua` | Kick / stun prompt logic |
| `Locales/` | Language choice and translation files for all 9 languages |
| `Libs/` | LibStub and LibEditMode (unmodified, licence included) |
| `Tray.lua` | Notification history store, swipeable tray, and bell button |
| `Setup.lua` | First-run setup window |
| `Options.lua` | Settings UI (Grand Compass HUD layout) |

---

## Status

Version `1.0.1`. Syntax-checked and verified against an offline Lua harness; in-game validation is ongoing.

---

## License

GNU General Public License v3.0 or later. See `LICENSE` and `NOTICE.md`.
