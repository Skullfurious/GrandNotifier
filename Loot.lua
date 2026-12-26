local _, GN = ...

-- Says when someone wins an item with Need that looks wrong for their class, and why. It reads the game's
-- loot history and tells only you. It is a guess from class rules: a player can have a good reason.

local L, LocKey = GN.L, GN.LocKey

GN.Define({
  key = "ninja", category = "group", title = "Possible ninja loot",
  help = "Someone else won an item with Need that their class cannot use or rarely wants, or needed it for an off spec. The reason is a guess from class rules, and only you see it.",
  on = true, sound = "ping", chat = false, flash = false,
  test = function()
    GN.Notify("ninja", L["Somebody won Shadow Hood"], L["Rogue needed cloth, usually wears leather"], true)
  end,
})

-- Item classes and subclasses, as the client numbers them.
local WEAPON, ARMOR = 2, 4
local CLOTH, SHIELD = 1, 6
-- Cloth is never named in a reason, so it is not translated.
local MATERIAL = { "cloth", LocKey("leather"), LocKey("mail"), LocKey("plate") }

-- The heaviest armour each class ever learns, and what it usually wears.
local HEAVIEST = { MAGE = 1, PRIEST = 1, WARLOCK = 1, ROGUE = 2, DRUID = 2, HUNTER = 3, SHAMAN = 3, WARRIOR = 4, PALADIN = 4 }
-- Classes with no use for cloth. The others have healers or casters who take it.
local NO_CLOTH = { ROGUE = true, WARRIOR = true, HUNTER = true }
local SHIELDS = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local RELICS = { [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN" }
-- Pieces that count as cloth, or as no material, for everyone.
local ANYONE = { INVTYPE_CLOAK = true, INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true,
  INVTYPE_BODY = true, INVTYPE_TABARD = true, INVTYPE_HOLDABLE = true }

local WEAPONS = {
  [0] = LocKey("one-handed axes"), [1] = LocKey("two-handed axes"), [2] = LocKey("bows"),
  [3] = LocKey("guns"), [4] = LocKey("one-handed maces"), [5] = LocKey("two-handed maces"),
  [6] = LocKey("polearms"), [7] = LocKey("one-handed swords"), [8] = LocKey("two-handed swords"),
  [10] = LocKey("staves"), [13] = LocKey("fist weapons"), [15] = LocKey("daggers"),
  [16] = LocKey("thrown weapons"), [18] = LocKey("crossbows"), [19] = LocKey("wands"),
}

-- The weapons each class can learn. Where Classic, Forever and later versions differ, the weapon is listed,
-- so a change in Forever leads to a missed case and never to a wrong one.
local function set(...)
  local t = {}
  for _, id in ipairs({ ... }) do t[id] = true end
  return t
end
local CAN_USE = {
  WARRIOR = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18),
  PALADIN = set(0, 1, 4, 5, 6, 7, 8),
  HUNTER = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
  ROGUE = set(0, 2, 3, 4, 7, 13, 15, 16, 18),
  PRIEST = set(4, 10, 15, 19),
  SHAMAN = set(0, 1, 4, 5, 10, 13, 15),
  MAGE = set(7, 10, 15, 19),
  WARLOCK = set(7, 10, 15, 19),
  DRUID = set(4, 5, 6, 10, 13, 15),
}

local FIGHTER = { WARRIOR = true, ROGUE = true }
local CASTER = { MAGE = true, PRIEST = true, WARLOCK = true }

-- Which kinds of stat an item has: fighter's, caster's. Nil when the client has not loaded it.
local function stats(link)
  local list = GN.Call(C_Item and C_Item.GetItemStats, link)
  if type(list) ~= "table" or GN.Secret(list) then return end
  local fighter, caster = false, false
  for name in pairs(list) do
    if name:find("STRENGTH") or name:find("AGILITY") or name:find("ATTACK_POWER") then fighter = true end
    if name:find("INTELLECT") or name:find("SPIRIT") or name:find("SPELL") then caster = true end
  end
  return fighter, caster
end

-- Why Need looks wrong for class on this item, in the language in use, or nil. offSpec is true when the roll was marked off spec.
function GN.LootReason(class, link, offSpec)
  if not HEAVIEST[class] then return end
  local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class:sub(1, 1) .. class:sub(2):lower()
  local _, _, _, slot, _, kind, sub = GN.Call(C_Item and C_Item.GetItemInfoInstant, link)
  local fighter, caster = stats(link)
  if kind == WEAPON and WEAPONS[sub] and not CAN_USE[class][sub] then
    return L["%s cannot use %s"]:format(name, L[WEAPONS[sub]])
  elseif kind == ARMOR then
    if sub == SHIELD and not SHIELDS[class] then return L["%s cannot use shields"]:format(name) end
    if RELICS[sub] and RELICS[sub] ~= class then return L["%s cannot use this relic"]:format(name) end
    if MATERIAL[sub] and not ANYONE[slot] then
      if sub > HEAVIEST[class] then return L["%s cannot wear %s"]:format(name, L[MATERIAL[sub]]) end
      if sub == CLOTH and NO_CLOTH[class] and not fighter then
        return L["%s needed cloth, usually wears %s"]:format(name, L[MATERIAL[HEAVIEST[class]]])
      end
    end
  end
  if fighter ~= nil then
    if FIGHTER[class] and caster and not fighter then return L["%s needed an item with only caster stats"]:format(name) end
    if CASTER[class] and fighter and not caster then return L["%s needed an item with only fighter stats"]:format(name) end
  end
  if offSpec then return L["%s needed it for an off spec"]:format(name) end
end

local judged = {}

-- Looks at one item once its winner is known. Waits a moment, once, for the item's stats to load.
local function judge(encounter, key, again)
  local id = tostring(encounter) .. ":" .. tostring(key)
  if judged[id] or not GN.Enabled("ninja") then return end
  local drop = GN.Call(C_LootHistory and C_LootHistory.GetSortedInfoForDrop, encounter, key)
  if type(drop) ~= "table" or GN.Secret(drop) or type(drop.winner) ~= "table" then return end
  local winner, link = drop.winner, drop.itemHyperlink
  local states = Enum and Enum.EncounterLootDropRollState
  if not states or GN.Secret(winner.state) or GN.Secret(winner.playerClass) or GN.Secret(winner.playerName)
    or GN.Secret(link) or type(link) ~= "string" then return end
  if winner.state ~= states.NeedMainSpec and winner.state ~= states.NeedOffSpec or GN.Yes(winner.isSelf) then
    judged[id] = true
    return
  end
  if not again and stats(link) == nil then
    C_Timer.After(1.5, GN.Guard("loot", function() judge(encounter, key, true) end))
    return
  end
  judged[id] = true
  local reason = GN.LootReason(tostring(winner.playerClass):upper(), link, winner.state == states.NeedOffSpec)
  if not reason then return end
  local beaten = 0
  for _, roll in ipairs(type(drop.rollInfos) == "table" and drop.rollInfos or {}) do
    if not roll.isWinner and (roll.state == states.NeedMainSpec or roll.state == states.NeedOffSpec) then beaten = beaten + 1 end
  end
  if beaten == 1 then
    reason = L["%s. Beat 1 other Need"]:format(reason)
  elseif beaten > 1 then
    reason = L["%s. Beat %d other Needs"]:format(reason, beaten)
  end
  local item = link:match("|h%[(.-)%]|h") or L["an item"]
  local icon = select(5, GN.Call(C_Item and C_Item.GetItemInfoInstant, link))
  GN.Notify("ninja", L["%s won %s"]:format(winner.playerName, item), reason, false, false, icon)
end

GN.On("LOOT_HISTORY_UPDATE_DROP", function(encounter, key)
  if GN.Secret(encounter) or GN.Secret(key) then return end
  judge(encounter, key)
end)

-- Item numbers start again after the client clears its list.
GN.On("LOOT_HISTORY_CLEAR_HISTORY", function() judged = {} end)
