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

-- Adds a notification to the catalogue. def holds key, category, title, help and the defaults
-- on, sound (a sound key), chat and flash. Returns nothing.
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
  local db = fill(GrandNotifierDB, { enabled = true, theme = "Match compass", minimap = true, iconStyle = "bell", bellSize = 100, minimapAngle = 215, duration = 6, durability = 25, bagSlots = 2 })
  db.alerts = fill(db.alerts, {})
  db.positions = fill(db.positions, {})
  db.posts = fill(db.posts, {}) -- item name -> what you last posted it for
  db.due = fill(db.due, {})     -- sales whose money has not been announced yet
  db.sent = fill(db.sent, {})   -- letters your characters sent, until the receiver is told
  db.history = fill(db.history, {}) -- Name-Realm -> what was raised, for the tray
  for _, def in ipairs(GN.defs) do
    db.alerts[def.key] = fill(db.alerts[def.key], {
      on = def.on, screen = true, sound = def.sound, chat = def.chat, flash = def.flash,
    })
    if def.extra then fill(db.alerts[def.key], def.extra) end
  end
  GrandNotifierDB = db
  GN.db = db
end)
