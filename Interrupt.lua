local _, GN = ...

-- The kick / stun prompt: while your target or focus is casting and you have an interrupt or stun ready,
-- it names the button to press and shows the cast's progress.
-- The client hides whether another unit's cast can be interrupted. A widget can still turn that answer
-- into visibility, so the KICK label is hidden on such casts and the STUN label shows in its place.

-- Rank 1 spell IDs; the highest rank you know is found by name.
local KICKS = { 1766, 6552, 72, 2139, 8042, 15487, 16979, 19244 } -- Kick, Pummel, Shield Bash, Counterspell, Earth Shock, Silence, Feral Charge, Spell Lock
local STUNS = { 853, 408, 1833, 1776, 5211, 12809, 20549, 20252, 19577, 19503 } -- Hammer of Justice, Kidney Shot, Cheap Shot, Gouge, Bash, Concussion Blow, War Stomp, Intercept, Intimidation, Scatter Shot
local UNITS = { "target", "focus" }

local known = { kick = {}, stun = {} } -- lists of { id, name }
local offCooldown = {}                 -- spellID -> last answer taken during a cooldown event

-- Adds every spell of one spellbook bank to byName. Later entries are higher ranks and win.
local function readBank(byName, bank, first, count)
  for i = first, first + count - 1 do
    local info = GN.Call(C_SpellBook.GetSpellBookItemInfo, i, bank)
    local future = Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
    if info and info.name and info.spellID and not info.isPassive and info.itemType ~= future then
      byName[info.name] = info.spellID
    end
  end
end

-- Rebuilds the lists of interrupts and stuns you (or your pet) know.
local function learn()
  known.kick, known.stun = {}, {}
  if not (C_SpellBook and C_Spell and Enum and Enum.SpellBookSpellBank) then return end
  local byName = {}
  for line = 1, GN.Call(C_SpellBook.GetNumSpellBookSkillLines) or 0 do
    local info = GN.Call(C_SpellBook.GetSpellBookSkillLineInfo, line)
    if info then
      readBank(byName, Enum.SpellBookSpellBank.Player, info.itemIndexOffset + 1, info.numSpellBookItems)
    end
  end
  readBank(byName, Enum.SpellBookSpellBank.Pet, 1, GN.Call(C_SpellBook.HasPetSpells) or 0)
  for kind, list in pairs({ kick = KICKS, stun = STUNS }) do
    for _, id in ipairs(list) do
      local name = GN.Call(C_Spell.GetSpellName, id)
      if name and byName[name] then table.insert(known[kind], { id = byName[name], name = name }) end
    end
  end
end

-- The spell's cooldown table, or nil.
local function cooldown(id)
  return GN.Call(C_Spell.GetSpellCooldown, id)
end

-- Notes which spells are free of a real cooldown; isOnGCD is only reliable inside this event.
local function onCooldown()
  for _, list in pairs(known) do
    for _, spell in ipairs(list) do
      local info = cooldown(spell.id)
      if info then offCooldown[spell.id] = not GN.Yes(info.isActive) or GN.Yes(info.isOnGCD) end
    end
  end
end

-- The first ready spell of a kind for this unit, and a note when something else still stops it.
local function ready(kind, unit)
  local fallback, fallbackNote
  for _, spell in ipairs(known[kind]) do
    local info = cooldown(spell.id)
    if info and (not GN.Yes(info.isActive) or offCooldown[spell.id]) then
      local usable, noPower = GN.Call(C_Spell.IsSpellUsable, spell.id)
      local inRange = GN.Call(C_Spell.IsSpellInRange, spell.id, unit)
      local note
      if GN.Yes(noPower) then
        note = "not enough resource"
      elseif not GN.Secret(inRange) and inRange == false then
        note = "out of range"
      end
      -- Unusable for another reason (stance, stealth, combo points): leave it out.
      if note then
        if not fallback then fallback, fallbackNote = spell, note end
      elseif GN.Secret(usable) or usable ~= false then
        return spell, nil
      end
    end
  end
  return fallback, fallbackNote
end

local prompt, ticker

-- A label frame inside the prompt, so its visibility can be set on its own.
local function label(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetPoint("TOPLEFT", parent, "TOPLEFT", 40, -3)
  f:SetSize(216, 34)
  f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  GN.Text(f.head, "accent", 16)
  f.head:SetPoint("TOPLEFT")
  f.head:SetWidth(216)
  f.head:SetJustifyH("LEFT")
  f.head:SetWordWrap(false)
  f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.note:SetPoint("BOTTOMLEFT")
  GN.Text(f.note, "text", 10)
  return f
end

-- The prompt frame, created on first use.
local function build()
  if prompt then return prompt end
  local anchor = GN.Anchor("prompt", 260, 58, "kick / stun prompt")
  prompt = CreateFrame("Frame", nil, anchor)
  prompt:SetAllPoints(anchor)
  GN.Plate(prompt, 18, 8) -- no corner pieces: the icon and cast bar fill the corners
  prompt.icon = prompt:CreateTexture(nil, "ARTWORK")
  prompt.icon:SetSize(32, 32)
  prompt.icon:SetPoint("TOPLEFT", 4, -4)
  prompt.kick, prompt.stun = label(prompt), label(prompt)
  prompt.bar = CreateFrame("StatusBar", nil, prompt)
  prompt.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  prompt.bar:SetPoint("BOTTOMLEFT", 4, 4)
  prompt.bar:SetPoint("BOTTOMRIGHT", -4, 4)
  prompt.bar:SetHeight(14)
  prompt.spell = prompt.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  prompt.spell:SetPoint("CENTER")
  GN.Text(prompt.spell, "text", 11)
  prompt.spell:SetWidth(240)
  prompt.spell:SetWordWrap(false)
  prompt:Hide()
  return prompt
end

-- Repaints the prompt, including the cast bar, in the current theme.
local function tint()
  GN.ApplyTheme()
  local c = GN.Theme().accent
  prompt.bar:SetStatusBarColor(c[1], c[2], c[3], 0.55)
end

-- What the unit is casting: a table of name, icon, locked (cannot be interrupted; may be hidden) and
-- channel, or nil when it is not casting.
local function readCast(unit)
  local name, _, icon, _, _, _, _, locked = GN.Call(UnitCastingInfo, unit)
  if GN.Secret(name) or name ~= nil then return { name = name, icon = icon, locked = locked, channel = false } end
  name, _, icon, _, _, _, locked = GN.Call(UnitChannelInfo, unit)
  if GN.Secret(name) or name ~= nil then return { name = name, icon = icon, locked = locked, channel = true } end
end

local shownUnit, sounded, stale = nil, {}, true

-- Fills one label, or hides it when there is no spell for it.
local function paint(f, verb, spell, note)
  if not spell then f:Hide() return end
  f.head:SetText(verb .. ": " .. spell.name)
  f.note:SetText(note or "")
  f:SetAlpha(1)
  f:Show()
end

-- Draws the prompt for one casting unit. Returns false when you have nothing to answer the cast with.
local function show(unit, cast)
  local kick, kickNote = ready("kick", unit)
  local stun, stunNote = ready("stun", unit)
  local hidden = GN.Secret(cast.locked)
  if not hidden and cast.locked then kick = nil end
  if kick and kickNote and stun and not stunNote then kick = nil end -- a usable stun beats a blocked kick
  if not (kick or stun) then return false end

  local p = build()
  paint(p.kick, "KICK", kick, kickNote)
  paint(p.stun, "STUN", stun, stunNote)
  p:SetAlpha(1)
  if hidden and kick then
    -- One of the two labels ends up visible: KICK when the cast can be interrupted, STUN when not.
    pcall(p.kick.SetAlphaFromBoolean, p.kick, cast.locked, 0, 1)
    if stun then
      pcall(p.stun.SetAlphaFromBoolean, p.stun, cast.locked, 1, 0)
    else
      pcall(p.SetAlphaFromBoolean, p, cast.locked, 0, 1)
    end
  elseif kick then
    p.stun:Hide()
  end

  if stale or shownUnit ~= unit then
    stale, shownUnit = false, unit
    tint()
    p.icon:SetTexture(cast.icon)
    p.spell:SetText(cast.name)
    local duration = GN.Call(cast.channel and UnitChannelDuration or UnitCastingDuration, unit)
    if duration and Enum.StatusBarInterpolation and Enum.StatusBarTimerDirection then
      pcall(p.bar.SetTimerDuration, p.bar, duration, Enum.StatusBarInterpolation.Immediate,
        cast.channel and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime)
    end
  end
  p:Show()
  return true
end

-- Picks the casting enemy (target first, then focus), updates the prompt and runs a short timer while a
-- cast lasts, so a cooldown or range change during the cast is picked up.
local function evaluate()
  local casting, shown = false, false
  if GN.Enabled("interrupt") then
    for _, unit in ipairs(UNITS) do
      local attack = GN.Call(UnitCanAttack, "player", unit)
      local cast = (GN.Secret(attack) or attack) and readCast(unit)
      if cast then
        casting = true
        if not shown and show(unit, cast) then
          shown = true
          if not sounded[unit] then
            sounded[unit] = true
            GN.Effects("interrupt")
          end
          if prompt and not GN.Config("interrupt").screen then prompt:Hide() end
        end
      else
        sounded[unit] = nil
      end
    end
  end
  if not shown and prompt then
    prompt:Hide()
    shownUnit = nil
  end
  if casting and not ticker then
    ticker = C_Timer.NewTicker(0.1, GN.Guard("interrupt timer", evaluate))
  elseif not casting and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

-- A cast event on a watched unit: redraw, and let a new cast sound again.
local function onCast(unit, isNew)
  if GN.Secret(unit) or (unit ~= "target" and unit ~= "focus") then return end
  stale = true
  if isNew then sounded[unit] = nil end
  evaluate()
end

GN.Define({
  key = "interrupt", category = "combat", title = "Kick / stun a cast",
  help = "Your target or focus is casting and you have an interrupt or stun ready. Creatures immune to stuns cannot be detected, and the sound also plays on casts that cannot be kicked.",
  on = true, sound = "raid", chat = false, flash = false,
  test = function()
    local p = build()
    tint()
    paint(p.kick, "KICK", { name = "Pummel" })
    p.stun:Hide()
    p.icon:SetTexture("Interface\\Icons\\Spell_Frost_FrostBolt02")
    p.spell:SetText("Frostbolt")
    p.bar:SetMinMaxValues(0, 1)
    p.bar:SetValue(0.6)
    p:SetAlpha(1)
    p:Show()
    stale = true
    GN.Effects("interrupt")
    C_Timer.After(3, function() p:Hide() end)
  end,
})

for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }) do
  GN.On(event, function(unit) onCast(unit, true) end)
end
for _, event in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_FAILED",
  "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_UPDATE",
  "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }) do
  GN.On(event, function(unit) onCast(unit, false) end)
end
for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED" }) do
  GN.On(event, function()
    stale, shownUnit = true, nil
    sounded[event == "PLAYER_TARGET_CHANGED" and "target" or "focus"] = nil
    evaluate()
  end)
end
GN.On("SPELL_UPDATE_COOLDOWN", onCooldown)
GN.On("SPELLS_CHANGED", learn)
GN.On("PET_BAR_UPDATE", learn)
GN.On("PLAYER_ENTERING_WORLD", learn)

-- The names of the interrupts and stuns found, for the settings window.
function GN.KnownControls()
  local names = {}
  for _, kind in ipairs({ "kick", "stun" }) do
    for _, spell in ipairs(known[kind]) do names[#names + 1] = spell.name end
  end
  return #names > 0 and table.concat(names, ", ") or "none found"
end
