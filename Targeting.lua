local _, GN = ...

-- "Something is targeting you" (from enemy nameplates) and "a cast is aimed at you".
-- Outside instances the client lets addons compare a nameplate's target with you. Inside instances that
-- comparison is hidden and no alert is raised.

local REPEAT_AFTER = 8 -- seconds before the same nameplate can alert again

local plates, watching, lastAlert = {}, {}, {}

-- Checks one enemy nameplate and raises an alert when it starts targeting you.
local function check(unit)
  local attack = GN.Call(UnitCanAttack, "player", unit)
  if not GN.Yes(attack) then watching[unit] = nil return end
  local isPlayer = GN.Call(UnitIsPlayer, unit)
  if GN.Secret(isPlayer) then return end
  local key = isPlayer and "targetedPlayer" or "targetedNPC"
  if not GN.Enabled(key) then return end

  local onMe = GN.Call(UnitIsUnit, unit .. "target", "player")
  if GN.Secret(onMe) then return end
  if not onMe then watching[unit] = nil return end
  if watching[unit] then return end
  watching[unit] = true
  local now = GetTime()
  if lastAlert[unit] and now - lastAlert[unit] < REPEAT_AFTER then return end
  lastAlert[unit] = now
  GN.Notify(key, (GN.Call(UnitName, unit)))
end

GN.Define({
  key = "targetedPlayer", category = "combat", title = "Enemy player targeting you",
  help = "Needs enemy nameplates switched on, and only sees enemies close enough to have one. Does not work inside instances.",
  on = true, sound = "alarm", chat = false, flash = true,
  test = function() GN.Notify("targetedPlayer", "Enemy Rogue", nil, true) end,
})
GN.Define({
  key = "targetedNPC", category = "combat", title = "Enemy creature targeting you",
  help = "The same for creatures. Noisy while questing, so it starts switched off.",
  on = false, sound = "ping", chat = false, flash = false,
  test = function() GN.Notify("targetedNPC", "Defias Bandit", nil, true) end,
})

local scanner = CreateFrame("Frame")
local since = 0
scanner:SetScript("OnUpdate", GN.Guard("targeting", function(_, elapsed)
  if next(plates) == nil then return end
  since = since + elapsed
  if since < 0.2 or not GN.db then return end
  since = 0
  if not (GN.Enabled("targetedPlayer") or GN.Enabled("targetedNPC")) then return end
  for unit in pairs(plates) do check(unit) end
end))

-- Casts aimed at you -------------------------------------------------------
-- The client's answer to "is this cast aimed at the player" is hidden from addons, but a widget can turn
-- it into visibility. Each enemy gets its own banner at the same spot: the ones not aimed at you are
-- fully transparent, so no sound or chat line can depend on the answer.

local banners = {}

-- The banner for one nameplate, created on first use.
local function banner(unit)
  local b = banners[unit]
  if b then return b end
  local anchor = GN.Anchor("aimed", 300, 40, "cast on you")
  b = CreateFrame("Frame", nil, anchor)
  b:SetAllPoints(anchor)
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(b)
  bg:SetColorTexture(0.55, 0.05, 0.05, 0.92)
  local head = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  head:SetPoint("TOP", b, "TOP", 0, -4)
  GN.Text(head, "plain", 16)
  head:SetText("CAST ON YOU")
  b.spell = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.spell:SetPoint("BOTTOM", b, "BOTTOM", 0, 4)
  GN.Text(b.spell, "plain", 11)
  b.spell:SetWidth(290)
  b.spell:SetWordWrap(false)
  b:Hide()
  banners[unit] = b
  return b
end

-- Shows the banner for an enemy cast that has just started.
local function onCastStart(unit, channel)
  if GN.Secret(unit) or not plates[unit] or not GN.Enabled("aimed") or not GN.Config("aimed").screen then return end
  if not PlayerIsSpellTarget or not GN.Yes(GN.Call(UnitCanAttack, "player", unit)) then return end
  local name = GN.Call(channel and UnitChannelInfo or UnitCastingInfo, unit)
  local ok, aimed = pcall(PlayerIsSpellTarget, unit)
  if not ok then return end
  local b = banner(unit)
  GN.ApplyTheme()
  if GN.Secret(aimed) then
    if not pcall(b.SetAlphaFromBoolean, b, aimed, 1, 0) then return end
  elseif aimed then
    b:SetAlpha(1)
    GN.Effects("aimed")
  else
    return
  end
  b.spell:SetText("")
  if GN.Secret(name) or name ~= nil then b.spell:SetText(name) end
  b:Show()
end

-- Hides an enemy's banner when its cast ends or its nameplate goes.
local function clear(unit)
  if not GN.Secret(unit) and banners[unit] then banners[unit]:Hide() end
end

GN.Define({
  key = "aimed", category = "combat", title = "Cast aimed at you",
  help = "A banner while an enemy with a nameplate casts at you. The client hides the answer from addons, so sound, chat and flash may never fire.",
  on = true, sound = "none", chat = false, flash = false,
  test = function()
    local b = banner("test")
    b.spell:SetText("Frostbolt")
    b:SetAlpha(1)
    b:Show()
    C_Timer.After(3, function() b:Hide() end)
  end,
})

GN.On("NAME_PLATE_UNIT_ADDED", function(unit) plates[unit] = true end)
GN.On("NAME_PLATE_UNIT_REMOVED", function(unit)
  plates[unit], watching[unit], lastAlert[unit] = nil, nil, nil
  clear(unit)
end)
GN.On("UNIT_SPELLCAST_START", function(unit) onCastStart(unit, false) end)
GN.On("UNIT_SPELLCAST_CHANNEL_START", function(unit) onCastStart(unit, true) end)
GN.On("UNIT_SPELLCAST_STOP", clear)
GN.On("UNIT_SPELLCAST_CHANNEL_STOP", clear)
GN.On("UNIT_SPELLCAST_INTERRUPTED", clear)
