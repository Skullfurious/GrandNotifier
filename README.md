# Grand Notifier

Real-time alerts and a swipeable notification tray for World of Warcraft Forever (`1.60.1 / 1.60.2`, Interface `16001`). Tracks interrupts, incoming casts, whispers, auction sales, mail, group prompts, and character warnings with customizable banners, chat lines, sounds, taskbar flashes, and a history tray.

![Mail and auction alerts](docs/GrandNotifier.gif)

## Movable Bell and Swipeable Tray

Click the bell to look back through your last 50 alerts grouped by day, with an unread counter right on the button. Swipe or flick any card left or right to dismiss it, or hit **Clear all** (which flips to **Undo** in case you cleared by mistake). Drag the bell anywhere on screen, resize it in Edit Mode, or drop it back onto the minimap.

![Dismiss individual alerts](docs/GrandNotifier-Dismiss.gif)

## What Else It Handles

- **Answer right from the alert:** Invites, summons, resurrections, duels, ready checks, and battleground queues show Accept and Decline buttons on the card outside combat.
- **Smarter whispers and layout:** Repeated whispers from the same player fold into a single card with the latest message and count. On-screen banners shift out of the way of group invite, ready check, and queue popups.
- **Auctions and alt mail:** Remembers the prices of auctions you post, lets you know when they sell or get outbid, and tracks mail sent between your own characters on the same account so you see who sent what when you log over.
- **Per-alert controls:** Every alert has its own enable switch, **Test** button, **Tray Only** mode, screen zone, chat line, taskbar flash, volume slider, and searchable sound picker with instant preview.

## Alert Categories

| Category | Alerts |
|---|---|
| Combat | Kick / stun a cast, cast aimed at you, enemy player or creature targeting you |
| PvP | Battleground ready, match starting, duel request, PvP flag enabled |
| Messages | Whisper, your name mentioned in chat, new mail, friend or guild member online or offline (off by default) |
| Auction House | Sold, won, outbid, expired |
| Group | Ready check, group invite, guild invite, summon, resurrection, group listing applicants, invitations and declines, possible ninja loot |
| Character | Gear below 25% durability, two or fewer free bag slots, marked away, about to be logged out, low breath, fatigue |

## Forever Client Limits

WoW Forever hides certain combat and instance details from addons, so a few alerts adapt automatically:

- **Kick / Stun:** Watches target and focus only. When the client hides uninterruptible flags, the `KICK` label hides while audio cues still play. Stun immunity is not detected.
- **Cast Aimed at You:** Shows as a screen banner when target identity is hidden.
- **Targeting:** Needs enemy nameplates and pauses inside instances.
- **Group listings:** The client only lets its own window invite applicants, so that alert has no buttons.
- **Possible ninja loot:** Based on Classic class rules and may miss Forever-specific weapon changes.
- **Instances and battlegrounds:** Chat text is hidden by the client, so name-mention alerts pause while whispers continue normally.

## Installation and Commands

1. Copy `GrandNotifier` into `World of Warcraft\_forever_\Interface\AddOns\` and restart the game client.
2. Enable **Grand Notifier** on the character select screen.
3. A quick setup window opens on your first login (re-run it anytime with `/gnot install` or `/grandnotifier install`).
4. Open settings with `/gnot` or `/grandnotifier`, by right-clicking the bell, from the shared **Grand Minimap Button**, or under `Esc > Options > AddOns > Grand Notifier`. Use **Move Alerts** in options to drag the alert zones, kick prompt, and cast banner where you want them. Run `/gdebug notifier` for diagnostics.

## Themes, Languages, and Other Grand Addons

Shares the 24 built-in themes, custom Grand Creator Kit themes (including animated scanlines and corner ornaments; the *Cast aimed at you* banner keeps its own colors), Match All Grand Addons, and the Grand Minimap Button. Switches live without a reload across 9 languages (English, German, Spanish, French, Korean, Brazilian Portuguese, Russian, Simplified Chinese, and Traditional Chinese). Clicking the bell also shakes off settled snow when Grand Dynamic Interface Events is installed.

Other Grand addons (each works standalone):

- [Grand Compass HUD](https://github.com/Skullfurious/Grand-Compass-HUD): rotating compass bar, XP fill, party portrait arrows, and world markers.
- [Grand Creator Kit](https://github.com/Skullfurious/Grand-Creator-Kit): theme editor with live preview.
- [Grand Navigator](https://github.com/Skullfurious/Grand-Navigator): walkable navmesh routing and multi-leg trip planning.
- [Grand Radar](https://github.com/Skullfurious/Grand-Radar): see-through vector map overlay.
- [Grand Spotlight](https://github.com/Skullfurious/Grand-Spotlight): `Ctrl+Space` quick search for commands, settings, CVars, NPCs, and quests.
- [Grand Dynamic Interface Events](https://github.com/Skullfurious/Grand-Dynamic-Interface-Events): snow, rain, and ashes over your interface.

## License

GNU General Public License v3.0 or later. See `LICENSE` and `NOTICE.md`.

Creator:

![Skullfurious](docs/Skullfurious-Idle.gif)
