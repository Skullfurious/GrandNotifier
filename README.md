# Grand Notifier

**Clean, themeable real-time alerts and a swipeable notification tray for World of Warcraft Forever (`1.60.1 / 1.60.2`, Interface `16001`).**

Grand Notifier keeps you on top of combat interrupts, incoming casts, whispers, auction payouts, mail, group prompts, and character warnings—with per-alert screen banners, chat lines, sounds, taskbar flashes, and a persistent history tray styled to match **Grand Compass HUD**.

---

## Highlights

- **Movable Bell & Swipeable History Tray** — Left-click the bell to inspect the last 50 notifications grouped by day (with an unread counter); swipe or flick any card left/right past 150 px to dismiss it, with one-click **Undo** and **Clear all**. Drag the bell anywhere on screen, or drop it back onto the minimap to reattach.
- **Smart Whisper Grouping & Dialog Avoidance** — Repeated whispers from the same player collapse into a single live card showing the latest message and count. On-screen banners automatically shift clear of group invite, ready check, and queue popups.
- **Per-Alert Customization** — Every alert has its own enable toggle, **Test** button, screen banner, chat output, taskbar flash, and sound picker (with instant preview on selection).
- **Auction & Alt-Mail Awareness** — Remembers posted auction prices, alerts both when an auction sells and again an hour later when gold arrives, and tracks letters sent between your own characters on the same account so the recipient sees sender and contents at login.
- **Grand Compass HUD Theme Sync** — Defaults to **Match compass**, automatically inheriting **Grand Compass HUD**'s active hairline border color, palette, and font (while keeping the critical *Cast aimed at you* banner unmistakably red).

---

## Notification Categories

| Category | Alerts |
|---|---|
| **Combat** | Kick / stun a cast, cast aimed at you, enemy player or creature targeting you |
| **PvP** | Battleground ready, match starting, duel request, PvP flag enabled |
| **Messages** | Whisper, your name mentioned in chat, new mail |
| **Auction House** | Sold, won, outbid, expired |
| **Group** | Ready check, group invite, guild invite, summon, resurrection |
| **Character** | Gear below 25% durability, two or fewer free bag slots |

---

## Installation & Access

1. Copy `GrandNotifier` into `World of Warcraft\_forever_\Interface\AddOns\` and restart the game client.
2. Enable **Grand Notifier** on the character select screen's AddOns list.
3. Open settings via `Esc > Options > AddOns > Grand Notifier`, by **right-clicking the bell**, or via the Addon Compartment menu. Use **Move Alerts** in Options to drag the three alert regions anywhere on screen.

---

## Client Security Limits (Secret Values)

World of Warcraft Forever shields select combat and instance values from addons; Grand Notifier degrades gracefully rather than throwing errors:

- **Kick / Stun:** Uninterruptible flags are hidden by the client; the `KICK` label hides automatically while audio cues still play. Watches target and focus only; stun immunity is not detected.
- **Cast Aimed at You:** Displays as a screen banner when target identity is hidden.
- **Targeting:** Requires enemy nameplates and is disabled inside instances.
- **Instances & PvP Matches:** Chat text is hidden by the client, so name-mention detection pauses (whispers continue to alert normally).

---

## Architecture

| File | Role |
|---|---|
| `Core.lua` | Settings, event dispatch, secret-value guards |
| `Themes.lua` | Color palettes and Grand Compass HUD theme sync |
| `Alerts.lua` | Sound playback, alert stacking, movable display regions |
| `Events.lua` | Messages, auctions, PvP, group, and character hooks |
| `Targeting.lua` | Enemy targeting and incoming-cast detection |
| `Interrupt.lua` | Kick / stun prompt logic |
| `Libs/` | LibStub and LibEditMode (unmodified, licence included) |
| `Tray.lua` | Notification history store, swipeable tray, and bell button |
| `Options.lua` | Settings UI (Grand Compass HUD layout) |

---

## Status

Version `0.1.0` (early release). Syntax-checked and tested against an offline Lua harness; in-game validation of the notification tray, detached bell positioning, and cross-alt mail tracking is ongoing.
