local _, GN = ...

-- Sounds, the on-screen alert stack, movable anchors and GN.Notify.

local L = GN.L

-- kit is the client's SOUNDKIT name; id is used when the client has no such name. For your own sound, add
-- a line with file instead (.ogg or .mp3), for example:
--   { key = "chime", name = "Chime", file = "Interface\\AddOns\\GrandNotifier\\Sounds\\chime.ogg", levels = true },
-- levels says that quieter copies named chime-25.ogg, chime-50.ogg and chime-75.ogg are beside it.
GN.SOUNDS = {
  { key = "none", name = "Silent" },
  { key = "bellBright", name = "Bright bell", file = "Interface\\AddOns\\GrandNotifier\\media\\bell_bright.ogg", levels = true },
  { key = "bellDesk", name = "Desk bell", file = "Interface\\AddOns\\GrandNotifier\\media\\bell_desk.ogg", levels = true },
  { key = "bellJingle", name = "Jingle bells", file = "Interface\\AddOns\\GrandNotifier\\media\\bell_jingle.ogg", levels = true },
  { key = "bellCrystal", name = "Crystal bell", file = "Interface\\AddOns\\GrandNotifier\\media\\bell_crystal.ogg", levels = true },
  { key = "bell", name = "Hand bell", file = "Interface\\AddOns\\GrandNotifier\\media\\bell.ogg", levels = true },
  { key = "tell", name = "Whisper", kit = "TELL_MESSAGE", id = 3081 },
  { key = "raid", name = "Raid warning", kit = "RAID_WARNING", id = 8959 },
  { key = "alarm", name = "Alarm clock", kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
  { key = "ready", name = "Ready check", kit = "READY_CHECK", id = 8960 },
  { key = "coin", name = "Coins", kit = "LOOT_WINDOW_COIN_SOUND", id = 120 },
  { key = "auction", name = "Auction", kit = "AUCTION_WINDOW_OPEN", id = 5274 },
  { key = "ping", name = "Map ping", kit = "MAP_PING", id = 3175 },
  { key = "invite", name = "Invite", kit = "IG_PLAYER_INVITE", id = 880 },
  { key = "alarm1", name = "Alarm clock soft", kit = "ALARM_CLOCK_WARNING_1", id = 18871 },
  { key = "alarm2", name = "Alarm clock mid", kit = "ALARM_CLOCK_WARNING_2", id = 12867 },
  { key = "queue", name = "Queue ready", kit = "PVP_THROUGH_QUEUE", id = 8459 },
  { key = "enter", name = "Queue joined", kit = "PVP_ENTER_QUEUE", id = 8458 },
  { key = "boss", name = "Boss whisper", kit = "UI_RAID_BOSS_WHISPER_WARNING", id = 37666 },
  { key = "bnet", name = "Battle.net toast", kit = "UI_BNET_TOAST", id = 18019 },
  { key = "epic", name = "Epic loot", kit = "UI_EPICLOOT_TOAST", id = 31578 },
  { key = "level", name = "Level up", id = 888 },
  { key = "quest", name = "Quest complete", kit = "IG_QUEST_LIST_COMPLETE", id = 878 },
  { key = "log", name = "Quest log", kit = "IG_QUEST_LOG_OPEN", id = 844 },
  { key = "page", name = "Page turn", kit = "IG_ABILITY_PAGE_TURN", id = 836 },
  { key = "bag", name = "Backpack", kit = "IG_BACKPACK_OPEN", id = 862 },
  { key = "money", name = "Money window", kit = "MONEY_FRAME_OPEN", id = 891 },
  { key = "reel", name = "Fishing reel", kit = "FISHING_REEL_IN", id = 3407 },
  { key = "tutorial", name = "Tutorial", kit = "TUTORIAL_POPUP", id = 7355 },
}

-- The sounds the bell can make when it is clicked.
GN.BELL_SOUNDS = { "bellDesk", "bellBright", "bellJingle", "bellCrystal", "bell" }

local soundByKey = {}
for _, s in ipairs(GN.SOUNDS) do soundByKey[s.key] = s end

-- The display name of a sound key, in the language in use.
function GN.SoundName(key)
  return L[(soundByKey[key] or soundByKey.none).name]
end

-- Plays a sound key on the Master channel, so it is heard with effects turned down. volume is 0 to 100,
-- a share of the overall volume.
-- The client can play its own sounds at any volume but not an addon's files, so a file with quieter copies
-- (see GN.SOUNDS) plays the nearest one. Returns nothing.
function GN.Sound(key, volume)
  local s = soundByKey[key]
  volume = (volume or 100) * GN.db.volume / 100 -- its own volume within the overall one
  if not s or volume <= 0 then return end
  if s.file then
    local file = s.file
    if s.levels and volume < 88 then
      file = file:gsub("%.(%w+)$", (volume < 38 and "-25" or volume < 63 and "-50" or "-75") .. ".%1")
    end
    GN.Call(PlaySoundFile, file, "Master")
    return
  end
  if not s.id then return end
  local id = SOUNDKIT and s.kit and SOUNDKIT[s.kit] or s.id
  if volume >= 100 then
    GN.Call(PlaySound, id, "Master")
  else
    GN.Call(PlaySound, id, "Master", false, false, nil, volume / 100)
  end
end

-- Sound, chat line and taskbar flash for a notification. Returns nothing.
function GN.Effects(key)
  local def, cfg = GN.byKey[key], GN.Config(key)
  if not (def and cfg) then return end
  GN.Sound(cfg.sound, cfg.volume)
  if cfg.chat then print("|cffffd100Grand Notifier:|r " .. L[def.title]) end
  if cfg.flash then GN.Call(FlashClientIcon) end
end

local DEFAULT_POS = { toast = { "TOP", 0, -160 }, prompt = { "CENTER", 0, 140 }, aimed = { "CENTER", 0, 210 },
  side = { "LEFT", 40, 120 } }
local anchors, unlocked = {}, false

-- The movable frame other alerts hang from. label is what its drag handle calls it. Returns it, creating it
-- on first use.
function GN.Anchor(name, width, height, label)
  if anchors[name] then return anchors[name] end
  local a = CreateFrame("Frame", nil, UIParent)
  a:SetSize(width, height)
  a:SetFrameStrata("FULLSCREEN_DIALOG") -- above the Options window, so Test and dragging work from there
  a:SetMovable(true)
  a:SetClampedToScreen(true)
  local p = GN.db.positions[name] or DEFAULT_POS[name]
  a:SetPoint(p[1], UIParent, p[1], p[2], p[3])

  local handle = CreateFrame("Frame", nil, a)
  handle:SetAllPoints(a)
  handle:SetFrameLevel(a:GetFrameLevel() + 10)
  local bg = handle:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(handle)
  bg:SetColorTexture(0.1, 0.5, 0.9, 0.55)
  local text = handle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  text:SetPoint("CENTER")
  function a.Name()
    text:SetText(L["Drag: %s"]:format(L[label]))
    GN.Fit(text, width - 12)
  end
  a.Name()
  handle:EnableMouse(true)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", function() a:StartMoving() end)
  handle:SetScript("OnDragStop", function()
    a:StopMovingOrSizing()
    local point, _, _, x, y = a:GetPoint(1)
    GN.db.positions[name] = { point, x, y }
  end)
  handle:SetShown(unlocked)
  a.handle = handle
  anchors[name] = a
  return a
end

-- Shows or hides the drag handles. Returns the new state.
function GN.SetUnlocked(flag)
  unlocked = flag and true or false
  GN.Anchor("toast", 360, 72, "alerts, zone 1")
  GN.Anchor("side", 360, 72, "alerts, zone 2")
  GN.Anchor("prompt", 300, 58, "kick / stun prompt")
  GN.Anchor("aimed", 320, 56, "cast on you")
  for _, a in pairs(anchors) do a.handle:SetShown(unlocked) end
  return unlocked
end

GN.OnLocaleChange(function()
  for _, a in pairs(anchors) do a.Name() end
end)

-- True while the drag handles are showing.
function GN.Unlocked()
  return unlocked
end

local toasts = {}

-- The two zones alerts stack up in. All of them use the first until the player moves some to the second.
local AREAS = {
  center = { anchor = "toast", scale = 1, label = "alerts, zone 1" },
  side = { anchor = "side", scale = 1, label = "alerts, zone 2" },
}

local WIDTH, HEIGHT = 360, 72
local PITCH, CLEAR = 92, 12 -- space for each alert with the hairlines that run past it; gap kept from a window

-- The game's windows that ask you something, which the alerts must not cover: the group invite and other
-- pop-ups, the ready check, the queue pop-ups.
local QUESTIONS = { "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4", "ReadyCheckFrame",
  "PVPReadyDialog", "LFGDungeonReadyDialog", "LFGDungeonReadyPopup" }

-- A number the game gave that can be used in arithmetic.
local function number(v)
  return type(v) == "number" and not GN.Secret(v) and v == v and v
end

-- The shown question windows as { left, bottom, right, top } in screen units. Read only.
local function questions()
  local found, base = {}, UIParent:GetEffectiveScale()
  for _, name in ipairs(QUESTIONS) do
    local f = _G[name]
    if type(f) == "table" and GN.Yes(GN.Call(f.IsShown, f)) and not GN.Covered(f) then
      local l, b, w, h = GN.Call(f.GetRect, f)
      local s = GN.Call(f.GetEffectiveScale, f)
      if number(l) and number(b) and number(w) and number(h) and number(s) and base > 0 then
        local k = s / base
        found[#found + 1] = { l * k, b * k, (l + w) * k, (b + h) * k }
      end
    end
  end
  return found
end

-- How far to move a stack up or down so it clears every question window: 0 when it already does. It goes
-- below a window, or above it when there is no room below.
local function dodge(left, top, width, height)
  local dy, windows = 0, questions()
  for _ = 0, #windows do
    local moved = false
    for _, r in ipairs(windows) do
      local bottom = top + dy - height
      if left < r[3] + CLEAR and left + width > r[1] - CLEAR and top + dy > r[2] - CLEAR and bottom < r[4] + CLEAR then
        dy = (r[2] - CLEAR - height >= 0) and (r[2] - CLEAR - top) or (r[4] + CLEAR + height - top)
        moved = true
      end
    end
    if not moved then break end
  end
  return dy
end

-- The visible alerts of one area, oldest first.
local function visibleToasts(area)
  local visible = {}
  for _, t in ipairs(toasts) do
    if t:IsShown() and t.area == area then visible[#visible + 1] = t end
  end
  table.sort(visible, function(a, b) return a.order < b.order end)
  return visible
end

-- Where a stack of count alerts starts: the distance of its top above its anchor's, the anchor, and true
-- when the stack grows upwards, which it does from the lower half of the screen.
local function stackStart(area, count)
  local a = AREAS[area]
  local anchor = GN.Anchor(a.anchor, WIDTH * a.scale, HEIGHT * a.scale, a.label)
  local left, top = anchor:GetLeft(), anchor:GetTop()
  if not (number(left) and number(top)) or count == 0 then return 0, anchor, false end
  local run = (count - 1) * PITCH * a.scale
  local up = top < UIParent:GetHeight() / 2
  local start = up and run or 0
  return start + dodge(left, top + start, WIDTH * a.scale, run + HEIGHT * a.scale), anchor, up
end

-- Moves the visible alerts into their stacks, clear of any question window. The oldest stays nearest the
-- anchor. Returns nothing.
local function layout()
  for name, a in pairs(AREAS) do
    local visible = visibleToasts(name)
    local start, anchor, up = stackStart(name, #visible)
    a.start = start
    for i, t in ipairs(visible) do
      local row = up and #visible - i or i - 1
      t:ClearAllPoints()
      t:SetScale(a.scale)
      t:SetPoint("TOP", anchor, "TOP", 0, start / a.scale - row * PITCH)
      GN.UpdateButtons(t)
    end
  end
end

-- A window can open or close while alerts are showing, so the stacks are checked four times a second.
local watcher, waited = CreateFrame("Frame"), 0
watcher:SetScript("OnUpdate", GN.Guard("alert stack", function(_, elapsed)
  waited = waited + elapsed
  if waited < 0.25 then return end
  waited = 0
  local moved = false
  for name, a in pairs(AREAS) do
    local count = #visibleToasts(name)
    if count > 0 and math.abs(stackStart(name, count) - (a.start or 0)) > 1 then moved = true end
  end
  if moved then return layout() end
  for _, t in ipairs(toasts) do
    if t:IsShown() then GN.UpdateButtons(t) end
  end
end))

-- One line of alert text with a fixed width, so hidden text never needs to be measured.
local function line(parent, role, size, y)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  GN.Text(fs, role, size)
  fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 70, y)
  fs:SetWidth(280)
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  return fs
end

-- Builds one alert frame.
local function create()
  local t = CreateFrame("Frame", nil, UIParent)
  t:SetSize(WIDTH, HEIGHT)
  t:SetFrameStrata("FULLSCREEN_DIALOG")
  GN.Plate(t, 18, 8, true, nil, "alertOpacity")
  t.frame = t:CreateTexture(nil, "BORDER") -- the category colour around the icon
  t.frame:SetPoint("TOPLEFT", 10, -10)
  t.frame:SetSize(52, 52)
  t.icon = t:CreateTexture(nil, "ARTWORK")
  t.icon:SetPoint("CENTER", t.frame)
  t.icon:SetSize(48, 48)
  t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  t.title = line(t, "accent", 11, -11)
  t.who = line(t, "text", 16, -28)
  t.text = line(t, "text", 12, -50)
  -- Narrows the text to leave room for buttons.
  function t.width(w)
    for _, fs in ipairs({ t.title, t.who, t.text }) do fs:SetWidth(w) end
  end
  t:EnableMouse(true)
  t:SetScript("OnMouseUp", function(self) self:Hide() layout() end)
  t:SetScript("OnHide", GN.Guard("alert buttons", GN.HideButtons))
  t:SetScript("OnUpdate", function(self, elapsed)
    if self.stay or self.asking then return end
    self.left = self.left - elapsed
    if self.left <= 0 then
      self:Hide()
      layout()
    elseif self.left < 1 then
      self:SetAlpha(self.left)
    end
  end)
  t:Hide()
  return t
end

-- An alert frame for area: a free one, or the oldest there once the area is full. Alerts that fade are
-- replaced before those that stay. Nil when it is full of alerts waiting for an answer.
local function obtain(area)
  local spare, oldest, count = nil, nil, 0
  -- True when a should be replaced before b.
  local function sooner(a, b)
    if (a.stay == true) ~= (b.stay == true) then return not a.stay end
    return a.order < b.order
  end
  for _, t in ipairs(toasts) do
    if not t:IsShown() then
      spare = t
    elseif t.area == area then
      count = count + 1
      if not t.asking and (not oldest or sooner(t, oldest)) then oldest = t end
    end
  end
  if count >= GN.db.maxAlerts then return oldest end
  if spare then return spare end
  local t = create()
  toasts[#toasts + 1] = t
  if #toasts <= 2 and GN.ThemeKit and GN.ThemeKit.RegisterWeatherBox then
    GN.ThemeKit.RegisterWeatherBox("notifier.alert" .. #toasts, t, { insetX = 4, topOffset = 0, priority = 55 })
  end
  return t
end

-- Takes down the alerts of one group. Returns nothing.
function GN.Dismiss(group)
  for _, t in ipairs(toasts) do
    if t:IsShown() and t.group == group then t:Hide() end
  end
  layout()
end

-- Fills a sample alert with a whisper.
local function whisperSample(t, who, text)
  for _, c in ipairs(GN.CATEGORIES) do
    if c.key == "social" then
      t.frame:SetColorTexture(c.color[1], c.color[2], c.color[3], 1)
      t.icon:SetTexture(c.icon)
    end
  end
  t.title:SetText(L["Whisper"])
  t.who:SetText(who)
  t.text:SetText(text)
end

-- A sample alert that belongs to parent, never fades and ignores the mouse. Returns it; Set(who, text)
-- changes its words.
function GN.SampleAlert(parent)
  local t = create()
  t:SetParent(parent)
  t:SetFrameStrata(parent:GetFrameStrata()) -- real alerts pass in front of it
  t:EnableMouse(false)
  t.stay, t.Set = true, whisperSample
  t:Show()
  return t
end

local sample -- the one theme preview, kept out of the alert stack
local ROOM = 390 -- width it needs beside the settings, line ends included

-- Shows the theme preview beside host, the settings controls, so it never covers the theme buttons.
-- With no room at either side it sits over the lower part of the list.
function GN.Preview(theme, host)
  GN.ApplyTheme()
  sample = sample or create()
  local t = sample
  t:SetParent(host) -- closes along with the settings
  t:SetFrameStrata("FULLSCREEN_DIALOG")
  t:ClearAllPoints()
  local left, right = host:GetLeft(), host:GetRight()
  if right and UIParent:GetWidth() - right >= ROOM then
    t:SetPoint("TOPLEFT", host, "TOPRIGHT", 26, 0)
  elseif left and left >= ROOM then
    t:SetPoint("TOPRIGHT", host, "TOPLEFT", -26, 0)
  else
    t:SetPoint("BOTTOM", host, "BOTTOM", 0, 56)
  end
  whisperSample(t, L["Theme preview"], GN.ThemeKit.Label(theme))
  t.left = GN.db.duration
  t:SetAlpha(1)
  t:Show()
end

-- Writes an alert's title, with how many it stands for.
local function writeTitle(t)
  local title = L[t.def.title]
  t.title:SetText(t.count > 1 and (title .. " (" .. t.count .. ")") or title)
end
GN.OnLocaleChange(function()
  for _, t in ipairs(toasts) do
    if t:IsShown() then writeTitle(t) end
  end
end)

local order = 0

local softAt = -10 -- when a follow-up last made a sound

-- The quiet form for follow-ups: a soft sound at most every 5 seconds, with no chat line or flash. An alert
-- set to Silent stays silent.
local function softly(cfg)
  if cfg.sound == "none" or GetTime() - softAt < 5 then return end
  softAt = GetTime()
  GN.Sound("page", cfg.volume)
end

-- Raises the notification key. who and text are optional and may be hidden values: they are only handed
-- to text widgets. force shows it even when switched off (the Test button). quiet shows the alert alone,
-- with no tray entry, sound, chat line or flash. icon replaces the category's icon. group is a
-- string: alerts with the same group are one, which counts up and moves to the newest place. soft is for a
-- follow-up, which only makes a soft sound. Returns true when raised.
function GN.Notify(key, who, text, force, quiet, icon, group, soft)
  local def, cfg = GN.byKey[key], GN.Config(key)
  if not (def and cfg) or not (force or GN.Enabled(key)) then return false end
  local function effects()
    if soft then softly(cfg) else GN.Effects(key) end
  end
  local category
  for _, c in ipairs(GN.CATEGORIES) do
    if c.key == def.category then category = c end
  end
  if not quiet and GN.Record then GN.Record(key, who, text, icon or category.icon, group) end
  local area = (quiet or not cfg.tray) and (AREAS[cfg.show] and cfg.show or "center") -- false: the tray only
  if area then
    GN.ApplyTheme() -- picks up changes made in the compass since the last alert
    local t
    for _, other in ipairs(toasts) do
      if group and other:IsShown() and other.group == group then t = other end
    end
    local again = t ~= nil
    t = t or obtain(area)
    if not t then -- full of alerts waiting for an answer: the tray has this one
      if not quiet then effects() end
      return true
    end
    t.group, t.area, t.stay = group, area, cfg.stay and not (quiet or force) -- a test always fades
    t.ask, t.asking, t.sample, t.replaces = def.ask, false, force and def.ask ~= nil, def.replaces
    t.count = again and (t.count or 1) + 1 or 1
    t.frame:SetColorTexture(category.color[1], category.color[2], category.color[3], 1)
    t.icon:SetTexture(icon or category.icon)
    t.def = def
    writeTitle(t)
    t.who:SetText("")
    t.text:SetText("")
    if GN.Secret(who) or who ~= nil then t.who:SetText(who) end
    if GN.Secret(text) or text ~= nil then t.text:SetText(text) end
    order = order + 1
    t.order, t.left = order, GN.db.duration
    t:SetAlpha(1)
    t:Show()
    layout()
    -- The game may open its window just after this, so look again on the next frame.
    if def.ask then
      C_Timer.After(0, GN.Guard("alert buttons", function()
        if t:IsShown() then GN.UpdateButtons(t) end
      end))
    end
  end
  if not quiet then effects() end
  return true
end
