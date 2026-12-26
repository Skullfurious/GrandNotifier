local _, GN = ...

-- "Something is targeting you" (from enemy nameplates) and "a cast is aimed at you".
-- Outside instances the client lets addons compare a nameplate's target with you. Inside instances that
-- comparison is hidden and no alert is raised.

local L = GN.L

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
  local hidden = GN.Secret(onMe)
  if hidden then onMe = false end
  -- A creature's target can be hidden or unset while it is already after you, so its threat on you is
  -- asked as well. 2 and 3 mean you are what it is attacking.
  if not onMe and not isPlayer then
    local status = GN.Call(UnitThreatSituation, "player", unit)
    if GN.Secret(status) then return end
    onMe = type(status) == "number" and status >= 2
  end
  if not onMe then
    if not hidden then watching[unit] = nil end
    return
  end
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
  test = function() GN.Notify("targetedPlayer", L["Enemy Rogue"], nil, true) end,
})
GN.Define({
  key = "targetedNPC", category = "combat", title = "Enemy creature targeting you",
  help = "The same for creatures, and also needs enemy nameplates switched on. Noisy while questing, so it starts switched off.",
  on = false, sound = "ping", chat = false, flash = false,
  test = function() GN.Notify("targetedNPC", L["Defias Bandit"], nil, true) end,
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

-- "/gnot targets" prints what the client tells an addon about each enemy nameplate.
function GN.ReportTargets()
  local function show(v)
    if GN.Secret(v) then return "hidden" end
    return tostring(v)
  end
  local n = 0
  for unit in pairs(plates) do
    n = n + 1
    print(string.format("Grand Notifier: %s attackable=%s player=%s targetsYou=%s threat=%s", unit,
      show((GN.Call(UnitCanAttack, "player", unit))), show((GN.Call(UnitIsPlayer, unit))),
      show((GN.Call(UnitIsUnit, unit .. "target", "player"))), show((GN.Call(UnitThreatSituation, "player", unit)))))
  end
  print("Grand Notifier: " .. n .. " nameplates. Creature alert is " .. (GN.Enabled("targetedNPC") and "on." or "off."))
end

-- Casts aimed at you -------------------------------------------------------
-- The client's answer to "is this cast aimed at the player" is hidden from addons, but a widget can turn
-- it into visibility. Each enemy gets its own banner at the same spot: the ones not aimed at you are
-- fully transparent, so no sound or chat line can depend on the answer.

local banners = {}
local SCALES = { Small = 0.85, Medium = 1, Large = 1.25 }

-- Applies the banner settings: its size, and whether the spell icon and caster name show.
local function style(b)
  local cfg = GN.Config("aimed")
  b:SetScale(SCALES[cfg.size] or 1)
  b.icon:SetShown(cfg.icon)
  b.border:SetShown(cfg.icon)
  b.caster:SetShown(cfg.caster)
  local x = cfg.icon and 62 or 14
  for _, row in ipairs({ { b.head, -8 }, { b.spell, -23 }, { b.caster, -8 } }) do
    row[1]:ClearAllPoints()
    if row[1] == b.caster then
      row[1]:SetPoint("TOPRIGHT", b, "TOPRIGHT", -12, row[2])
    else
      row[1]:SetPoint("TOPLEFT", b, "TOPLEFT", x, row[2])
    end
  end
  b.spell:SetWidth(320 - x - 12)
end

-- The banner for one nameplate, created on first use.
local function banner(unit)
  local b = banners[unit]
  if b then return b end
  local anchor = GN.Anchor("aimed", 320, 56, "cast on you")
  local holder = CreateFrame("Frame", nil, anchor)
  holder:SetAllPoints(anchor)
  b = CreateFrame("Frame", nil, holder)
  b.holder = holder
  b:SetSize(320, 56)
  b:SetPoint("CENTER", anchor)
  GN.Plate(b, 18, 8, true)
  -- A red wash that pulses. It is a child, so the hidden aimed-at-you answer still controls the banner.
  local glow = b:CreateTexture(nil, "BORDER")
  glow:SetAllPoints(b)
  glow:SetColorTexture(0.8, 0.08, 0.05, 0.35)
  pcall(function()
    local pulse = glow:CreateAnimationGroup()
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.3)
    fade:SetDuration(0.45)
    pulse:SetLooping("BOUNCE")
    pulse:Play()
  end)
  b.border = b:CreateTexture(nil, "ARTWORK")
  b.border:SetPoint("LEFT", 9, 0)
  b.border:SetSize(44, 44)
  b.border:SetColorTexture(0.9, 0.15, 0.1, 1)
  b.icon = b:CreateTexture(nil, "OVERLAY")
  b.icon:SetPoint("CENTER", b.border)
  b.icon:SetSize(40, 40)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- One line of banner text: hidden values may be shown, never measured.
  local function text(role, size, width, justify)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    GN.Text(fs, role, size)
    fs:SetWidth(width)
    fs:SetJustifyH(justify)
    fs:SetWordWrap(false)
    return fs
  end
  b.head = text("danger", 11, 110, "LEFT")
  GN.Fit(GN.LocText(b.head, "CAST ON YOU"), 110)
  b.spell = text("text", 18, 246, "LEFT")
  b.caster = text("accent", 11, 130, "RIGHT")
  b:Hide()
  banners[unit] = b
  return b
end

-- Fills the banner. name, texture and caster may be hidden values.
local function fillBanner(b, name, texture, caster)
  style(b)
  b.spell:SetText("")
  b.caster:SetText("")
  b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
  if GN.Secret(name) or name ~= nil then b.spell:SetText(name) end
  if GN.Secret(caster) or caster ~= nil then b.caster:SetText(caster) end
  if GN.Secret(texture) or texture ~= nil then pcall(b.icon.SetTexture, b.icon, texture) end
end

local coverUnit, coverLocked, coverPartial -- the cast the kick prompt is showing, if any

-- Fades the banner of nameplate unit while the kick prompt shows the same cast.
local function cover(unit, b)
  local same = coverUnit and GN.Yes(GN.Call(UnitIsUnit, unit, coverUnit))
  if not same then
    b.holder:SetAlpha(1)
  elseif coverPartial then
    -- The prompt is invisible when the cast cannot be interrupted, so the banner shows exactly then.
    if not pcall(b.holder.SetAlphaFromBoolean, b.holder, coverLocked, 1, 0) then b.holder:SetAlpha(1) end
  else
    b.holder:SetAlpha(0)
  end
end

-- Told by the kick prompt which unit it shows, or nil. partial: it hides itself if locked is true.
function GN.CoverCast(unit, locked, partial)
  coverUnit, coverLocked, coverPartial = unit, locked, partial
  for plate, b in pairs(banners) do cover(plate, b) end
end

-- Shows the banner for an enemy cast that has just started.
local function onCastStart(unit, channel)
  if GN.Secret(unit) or not plates[unit] or not GN.Enabled("aimed") or not GN.Config("aimed").screen then return end
  if not PlayerIsSpellTarget or not GN.Yes(GN.Call(UnitCanAttack, "player", unit)) then return end
  local name, _, texture = GN.Call(channel and UnitChannelInfo or UnitCastingInfo, unit)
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
  fillBanner(b, name, texture, (GN.Call(UnitName, unit)))
  cover(unit, b)
  b:Show()
end

-- Hides an enemy's banner when its cast ends or its nameplate goes.
local function clear(unit)
  if not GN.Secret(unit) and banners[unit] then banners[unit]:Hide() end
end

GN.Define({
  key = "aimed", own = true, category = "combat", title = "Cast aimed at you",
  help = "A banner while an enemy with a nameplate casts at you. The client hides the answer from addons, so sound, chat and flash may never fire.",
  on = true, sound = "none", chat = false, flash = false,
  extra = { size = "Medium", icon = true, caster = true },
  test = function()
    local b = banner("test")
    fillBanner(b, L["Frostbolt"], "Interface\\Icons\\Spell_Frost_FrostBolt02", L["Defias Mage"])
    GN.Effects("aimed")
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
