local ADDON, GN = ...

-- Shared state, secret-value helpers, the notification catalogue, saved settings and event dispatch.
-- The client hides some values from addons ("secret values"). Such a value can be handed to a widget,
-- but testing, comparing or joining it raises an error, so every outside value goes through GN.Secret.
GN.errors = {}
GN.defs, GN.byKey = {}, {}

-- True when v is a value the client hides from addons.
function GN.Secret(v)
  return issecretvalue ~= nil and issecretvalue(v) == true
end

-- True only when v can be read and is truthy.
function GN.Yes(v)
  if GN.Secret(v) then return false end
  return v and true or false
end

-- Passes on the results of a pcall, or nothing when it failed.
local function results(ok, ...)
  if ok then return ... end
end

-- Calls a client function that may be missing or may fail. Returns its results, or nothing.
function GN.Call(fn, ...)
  if type(fn) ~= "function" then return end
  return results(pcall(fn, ...))
end

-- This character as Name-Realm, the key for anything kept per character.
function GN.Me()
  return (GN.Call(UnitName, "player") or "?") .. "-" .. (GN.Call(GetRealmName) or "?")
end

-- Records an error once per source and message, for the settings window. Returns nothing.
function GN.Fail(where, err)
  local line = where .. ": " .. tostring(err)
  for _, e in ipairs(GN.errors) do
    if e == line then return end
  end
  if #GN.errors < 20 then GN.errors[#GN.errors + 1] = line end
end

-- Wraps fn so an error is recorded and never reaches the client. Returns the wrapper.
function GN.Guard(where, fn)
  return function(...)
    local ok, err = pcall(fn, ...)
    if not ok then GN.Fail(where, err) end
  end
end

local handlers = {}
local frame = CreateFrame("Frame")

-- Calls fn(...) with the event's arguments each time the client fires event. Handlers run only once the
-- saved settings are loaded. Returns nothing.
function GN.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    pcall(frame.RegisterEvent, frame, event) -- an event this client lacks is skipped
  end
  table.insert(handlers[event], GN.Guard(event, fn))
end

frame:SetScript("OnEvent", function(_, event, ...)
  if not GN.db and event ~= "ADDON_LOADED" then return end
  for _, fn in ipairs(handlers[event] or {}) do fn(...) end
end)

GN.CATEGORIES = {
  { key = "combat", name = "Combat", icon = "Interface\\Icons\\Ability_DualWield", color = { 1.00, 0.30, 0.25 } },
  { key = "pvp", name = "PvP", icon = "Interface\\Icons\\INV_BannerPVP_02", color = { 0.95, 0.55, 0.15 } },
  { key = "social", name = "Messages", icon = "Interface\\Icons\\INV_Letter_15", color = { 0.85, 0.45, 0.95 } },
  { key = "auction", name = "Auction House", icon = "Interface\\Icons\\INV_Misc_Coin_02", color = { 0.95, 0.80, 0.25 } },
  { key = "group", name = "Group", icon = "Interface\\Icons\\Spell_Holy_PrayerOfSpirit", color = { 0.35, 0.65, 1.00 } },
  { key = "character", name = "Character", icon = "Interface\\Icons\\INV_Misc_Bag_08", color = { 0.45, 0.85, 0.45 } },
}

-- Adds a notification to the catalogue. def holds key, category, title, help (both in English, looked up in
-- L when shown) and the defaults
-- on, sound (a sound key), chat and flash. show is the zone its alert appears in: "center" (zone 1) or
-- "side" (zone 2). tray keeps it off the screen, in the tray only. stay keeps the alert up until it is clicked. own marks one that draws its own frame, which is
-- switched by the screen setting. Returns nothing.
function GN.Define(def)
  GN.defs[#GN.defs + 1] = def
  GN.byKey[def.key] = def
end

-- The player's settings for one notification, or nil before the settings are loaded.
function GN.Config(key)
  return GN.db and GN.db.alerts[key]
end

-- True when the addon and this notification are both switched on.
function GN.Enabled(key)
  local cfg = GN.Config(key)
  return cfg ~= nil and GN.db.enabled and cfg.on
end

-- Fills missing or wrongly typed entries of t from defaults. Returns t.
local function fill(t, defaults)
  if type(t) ~= "table" then t = {} end
  for k, v in pairs(defaults) do
    if type(t[k]) ~= type(v) then t[k] = v end
  end
  return t
end

GN.On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  -- Settings saved before rev 2: 100% background was not solid then, so both sliders take their new defaults.
  local rev = type(GrandNotifierDB) == "table" and (GrandNotifierDB.rev or 1) or 3
  local old = rev < 2
  if old then GrandNotifierDB.alertOpacity, GrandNotifierDB.trayOpacity = nil, nil end
  local db = fill(GrandNotifierDB, { enabled = true, theme = "Match compass", minimap = true, iconStyle = "bell", bellSize = 100, minimapAngle = 215, duration = 6, durability = 25, bagSlots = 2, maxAlerts = 3,
    hideInvites = true, volume = 100, bellVolume = 25, bellSound = "bellDesk", alertOpacity = 75, trayOpacity = 90, language = "auto" })
  db.rev = 3
  db.alerts = fill(db.alerts, {})
  db.positions = fill(db.positions, {})
  db.posts = fill(db.posts, {}) -- item name -> what you last posted it for
  if type(db.bellColor) ~= "table" or #db.bellColor ~= 3 then db.bellColor = nil end -- nil follows the theme
  db.due = nil                  -- an earlier queue of timed sale notices
  db.sent = fill(db.sent, {})   -- letters your characters sent, until the receiver is told
  db.history = fill(db.history, {}) -- Name-Realm -> what was raised, for the tray
  for _, def in ipairs(GN.defs) do
    local saved = db.alerts[def.key]
    -- Settings saved before rev 2 had other places. Everything returns to zone 1, and what was already off
    -- the screen, or is routine, is kept in the tray.
    if old and type(saved) == "table" and not def.own then
      if saved.show == "tray" or saved.show == nil and saved.screen == false then saved.tray = true end
      if saved.show == "side" then saved.tray = def.tray or false end
      if saved.show == "center" then saved.tray = false end
      saved.show = "center"
    end
    -- Rev 3 changed whether these start in the tray only.
    if rev < 3 and type(saved) == "table" and (def.key == "whisper" or def.key == "mail" or def.key == "auctionSold"
      or def.key == "auctionWon") then saved.tray = def.tray or false end
    db.alerts[def.key] = fill(db.alerts[def.key], {
      on = def.on, screen = true, sound = def.sound, chat = def.chat, flash = def.flash,
      show = def.show or "center", tray = def.tray or false, stay = def.stay or false, volume = 100,
    })
    if def.extra then fill(db.alerts[def.key], def.extra) end
  end
  GrandNotifierDB = db
  GN.db = db
  GN.ApplyLocale()
end)
