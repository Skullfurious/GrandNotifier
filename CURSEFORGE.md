# Grand Notifier

Alerts and a notification tray for World of Warcraft Forever.

Whispers, sales, ready checks and incoming casts are easy to lose in a busy chat window. Grand Notifier puts them on screen when they happen and keeps them in a tray, so you can catch up after a fight or a trip to the kitchen.

## The tray

- Click the bell, or type `/gnot`, to open your last 50 notifications, grouped by day.
- Drag a card sideways to dismiss it. **Clear all** empties the list, then turns into **Undo** in case you change your mind.
- Repeated whispers from one player share a card that shows the latest message and a count.
- Use a floating bell or a minimap button. The floating bell can be moved and resized in Edit Mode.

## What it tells you about

| Group | Alerts |
|---|---|
| Combat | A cast you can kick or stun, a cast aimed at you, an enemy player or creature targeting you |
| PvP | Battleground ready, match starting, duel request, PvP flag turned on |
| Messages | Whisper, your name in chat, new mail, friends and guild members online or offline (off by default) |
| Auction House | Sold, won, outbid, expired |
| Group | Ready check, group invite, guild invite, summon, resurrection, applicants to your group listing, answers to your applications, possible ninja loot |
| Character | Gear below 25% durability, two or fewer free bag slots, marked away, about to be logged out, low breath, fatigue |

Auction sales are announced when the item sells. While mail is already waiting, further mail and sales use a softer sound. Letters sent between your own characters are noted for the one receiving them.

Invites, summons, resurrections, duels, ready checks and battlegrounds have accept and decline buttons on the alert. They are hidden in combat, when the game does not allow them.

**Possible ninja loot** tells you, and only you, when someone wins with Need on gear their class cannot use or rarely wants, and says why. It is a guess from class rules, so give people a chance to explain.

## In combat

- The **kick / stun prompt** appears when your target or focus is casting and your interrupt or stun is ready. It names the spell, shows the icon of the ability to use and flashes if the cast is aimed at you.
- The **cast aimed at you** banner covers other enemies with a nameplate, and names the spell and caster.

## Make it yours

Each alert can be turned off, and each has its own sound, volume, chat line and taskbar flash, with a **Test** button. **Tray Only** keeps an alert off the screen and in the tray. The rest pop up in one spot, which you can place with **Move Alerts**, and a second zone is there if you want to split them. The bell can have its own color, and sliders set how see-through the alerts and the tray are. If you use Grand Compass HUD, Grand Notifier can match its colors and font. It also works on its own.

A short setup opens the first time you log in, with a random test alert to try. Run it again with `/gnot install`.

Open the settings with a right-click on the bell, or through `Esc > Options > AddOns > Grand Notifier`.

## What the game will not allow

Forever hides some combat information from addons. These limits follow from that:

- Stun immunity cannot be detected.
- The kick sound can play on a cast that cannot be kicked. The **KICK** label stays hidden for those.
- The sound, chat line and flash for **cast aimed at you** may never fire. The banner is the part to rely on.
- Targeting alerts need enemy nameplates switched on and do not work inside instances.
- Applicants to your group listing cannot be invited from the alert.
- Name mentions pause inside instances and PvP matches. Whispers still alert.

## Status

This is an early version (0.2.0) and parts of it are still being tested in game. If something looks wrong, please report it with a screenshot and what you were doing at the time.

Includes LibStub and LibEditMode (by p3lim).

License: GPL-3.0-or-later.
