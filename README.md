# Grand Notifier

Alerts for World of Warcraft Forever (Interface 16001). Settings are under Options > AddOns > Grand Notifier,
or right-click the bell. Every notification has a switch and a Test button. Click its name to set the
screen alert, chat line, taskbar flash and sound. "Move Alerts" lets you drag the three alert areas.

## The bell and the tray

Left-click the bell for recent notifications, right-click it for settings. Drag it anywhere on the screen;
drop it on the minimap to reattach it. A red number counts what you have not looked at.

Whispers from one person are a single alert and a single tray entry: it shows the newest message and a
count, and moves to the top when another arrives. Alerts on screen move out of the way of the group
invite, ready check, queue and other question windows, and back when those close.

The tray lists the last 50 notifications of this character, newest first, grouped by day. Drag a card
left or right: it fades, and past 150 pixels it breaks away and is deleted. A quick flick does the same.
"Undo" brings back the last removal, "Clear all" empties the list, and the mouse wheel reaches older entries.
The history, including whisper text, is saved on your computer with the addon's settings.

## Sounds

The Sound drop-down of the selected notification lists built-in game sounds. Clicking one selects it and plays it.

## Auctions and mail

Auction alerts show the item's icon and name. Prices are remembered when you post, so auctions posted
before installing show no amount. A sale alerts twice: when the item sells, and an hour later when the
money is due, even if you logged out in between. Sales and expiries that happen while you are offline
are not seen.

Letters sent from one of your characters to another are noted when sent, so the receiver is told the
sender and contents at login. Both characters must be on the same WoW account on this computer. For any
other letter the client reveals only the sender until the mailbox is opened, and the alert says one of a
few old catchphrases.

## Themes

Alerts and the tray are enclosed in hairlines that fade out past the corners, in the compass's edge color
under "Match compass". The settings are laid out like the Grand Compass HUD options page. "Theme" colours the alerts, the kick / stun
prompt and their fonts. "Match compass" (the default) follows the compass's current colours and font; the
others are the compass's palettes. The "cast on you" banner stays red in every theme.

## Notifications

| Category | Notifications |
|---|---|
| Combat | Kick / stun a cast, cast aimed at you, enemy player or creature targeting you |
| PvP | Battleground ready, match starting, duel request, PvP flag on |
| Messages | Whisper, your name in chat, new mail |
| Auction House | Sold, won, outbid, expired |
| Group | Ready check, group invite, guild invite, summon, resurrection |
| Character | Gear below 25% durability, two or fewer free bag slots |

## Limits set by the client

The client hides some values from addons. Grand Notifier can pass them to the screen but cannot test them.

- **Kick / stun.** Whether another unit's cast can be interrupted is hidden. The KICK label is hidden on
  such casts, but the sound still plays. Stun immunity is not detected. Only the target and focus are watched.
- **Cast aimed at you.** Screen banner only while the client hides the answer.
- **Targeting.** Needs enemy nameplates. Not available inside instances.
- **Inside instances and PvP matches** chat text is hidden, so name mentions are not detected. Whispers
  still alert.

## Files

| File | Contents |
|---|---|
| `Core.lua` | Settings, events, hidden-value helpers |
| `Themes.lua` | Alert themes |
| `Alerts.lua` | Sounds, alert stack, movable areas |
| `Events.lua` | Messages, auctions, PvP, group, character |
| `Targeting.lua` | Targeting and casts aimed at you |
| `Interrupt.lua` | Kick / stun prompt |
| `Options.lua` | Settings window |
| `Tray.lua` | History, tray, bell icon |

## Status

0.1.0. Syntax-checked and run against a stand-in client with Lua 5.3. The tray, the moved icon and the
tracking of your own letters have not been tried in the game.
