local _, GN = ...

-- The settings controls, laid out like the Grand Compass HUD options page and shown both under
-- Options > AddOns and in their own window, plus /gnot.

local L, LocKey = GN.L, GN.LocKey

local WIDTH = 660         -- fits the game's Options window
local WINDOW_WIDTH = 720  -- our own window
local PAGE_HEIGHT = 600   -- fits the game's Options window
local WINDOW_HEIGHT = 740 -- our own window shows more of the list
local ROW = 26
local SIZES = { LocKey("Small"), LocKey("Medium"), LocKey("Large") } -- saved in English
local PLACES = { "center", "side" }
local PLACE_NAMES = { LocKey("Alert Zone 1"), LocKey("Alert Zone 2") }

-- A view is one copy of the controls: the window's or the Options page's.
local window, views = nil, {}

-- The compass's colours.
local BORDER, RULE = { 0.6, 0.5, 0.3, 1 }, { 0.55, 0.42, 0.24, 0.8 }
local LIST_CORNER_OPTS = { size = 7, thickness = 1.5, inset = 2, alpha = 0.80, layer = "OVERLAY", sublevel = 2 }

local refreshAll -- defined below; every change redraws both copies of the controls

-- The translations of a list of English texts, for a drop-down list.
local function translated(names)
  local out = {}
  for i, name in ipairs(names) do out[i] = L[name] end
  return out
end

-- A one pixel gold border around frame, filled with a flat shade.
local function panel(frame, shade, alpha)
  local edge = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  edge:SetColorTexture(unpack(BORDER))
  local fill = frame:CreateTexture(nil, "BACKGROUND")
  fill:SetAllPoints()
  fill:SetColorTexture(shade, shade, shade, alpha)
  -- Snapping to whole pixels can round a one unit border away, so it is switched off for both layers.
  for _, tex in ipairs({ edge, fill }) do
    if tex.SetSnapToPixelGrid then
      tex:SetSnapToPixelGrid(false)
      tex:SetTexelSnappingBias(0)
    end
  end
end

-- A line of text at x, y from the top left of parent. value is English and shown translated. Returns it.
local function label(parent, value, x, y, template)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
  fs:SetPoint("TOPLEFT", x, y)
  GN.LocText(fs, value)
  fs:SetJustifyH("LEFT")
  return fs
end

-- A thin rule of width w at x, y.
local function rule(parent, x, y, w)
  local line = parent:CreateTexture(nil, "ARTWORK")
  line:SetPoint("TOPLEFT", x, y)
  line:SetSize(w, 1)
  line:SetColorTexture(unpack(RULE))
end

-- A section heading with a rule under it. Returns the heading's text.
local function header(parent, value, x, y, w)
  local fs = GN.Fit(label(parent, value, x, y, "GameFontNormalLarge"), w)
  rule(parent, x, y - 22, w)
  return fs
end

-- Writes a push button's label again, shrunk if it needs to be.
local function caption(b, value)
  b:SetText(value)
  GN.Fit(b:GetFontString())
end

-- A push button. Returns it.
local function button(parent, value, x, y, w, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 24)
  b:SetPoint("TOPLEFT", x, y)
  GN.LocText(b, value)
  GN.Fit(b:GetFontString(), w - 12)
  b:SetScript("OnClick", GN.Guard("button " .. value, onClick))
  return b
end

-- The compass's tooltip: a white title and a wrapped grey explanation. title and body are functions.
local function tooltip(frame, title, body)
  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title(), 1, 1, 1)
    GameTooltip:AddLine(body(), 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A tooltip with fixed words, given in English.
local function tip(frame, title, body)
  tooltip(frame, function() return L[title] end, function() return L[body] end)
end

local reaches = {} -- functions that measure the check box labels again after a change of language

-- A check box at x, y with an optional label beside it, which has room pixels. onClick receives the new state.
-- Returns it.
local function check(parent, value, x, y, onClick, room)
  local c = CreateFrame("CheckButton", nil, parent)
  c:SetSize(18, 18)
  c:SetPoint("TOPLEFT", x + 2, y - 2)
  panel(c, 0.08, 1)
  c:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
  c:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
  if value then
    local fs = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", c, "RIGHT", 6, 0)
    GN.Fit(GN.LocText(fs, value), room)
    local function reach() c:SetHitRectInsets(0, -(fs:GetStringWidth() + 6), 0, 0) end -- clicking the label counts too
    reach()
    reaches[#reaches + 1] = reach
  end
  c:SetScript("OnClick", GN.Guard("checkbox", function(self)
    onClick(self:GetChecked() and true or false)
    refreshAll()
  end))
  return c
end

-- The compass's drop-down button. Returns it and its text.
local function dropdown(parent, x, y, width)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, 24)
  b:SetPoint("TOPLEFT", x, y)
  panel(b, 0.08, 1)
  b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  local arrow = b:CreateTexture(nil, "ARTWORK")
  arrow:SetSize(18, 18)
  arrow:SetPoint("RIGHT", -3, 0)
  arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  fs:SetPoint("LEFT", 8, 0)
  fs:SetPoint("RIGHT", arrow, "LEFT", -2, 0)
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  return b, fs
end

-- A slider with its name at x and its value at the right; at is where the bar starts. set is called while it
-- is dragged, done (optional) when it is let go. shape is the format of the value. Returns it; its Refresh
-- reads the value again.
local function slider(parent, name, x, y, at, width, range, shape, get, set, done)
  GN.Fit(label(parent, name, x, y - 5), at - x - 6)
  local s = CreateFrame("Slider", nil, parent)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(width, 18)
  s:SetPoint("TOPLEFT", at, y - 3)
  s:SetHitRectInsets(0, 0, -4, -4)
  s:EnableMouse(true)
  local track = CreateFrame("Frame", nil, s)
  track:SetPoint("LEFT")
  track:SetPoint("RIGHT")
  track:SetHeight(4)
  track:SetFrameLevel(math.max(0, s:GetFrameLevel() - 1))
  panel(track, 0.08, 1)
  s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
  local thumb = s:GetThumbTexture()
  if thumb then thumb:SetSize(24, 24) end
  s:SetMinMaxValues(range[1], range[2])
  s:SetValueStep(range[3])
  s:SetObeyStepOnDrag(true)
  local value = label(parent, "", at + width + 10, y - 5)
  s:SetScript("OnValueChanged", GN.Guard("slider " .. name, function(_, v, byUser)
    v = math.floor(v / range[3] + 0.5) * range[3]
    value:SetText(L[shape]:format(v))
    if byUser then set(v) end
  end))
  if done then s:SetScript("OnMouseUp", GN.Guard("slider " .. name, done)) end
  function s.Refresh()
    s:SetValue(get())
    value:SetText(L[shape]:format(get()))
  end
  return s
end

local LIST_WIDTH = 200

-- The compass's scrolling list, shared by the sound and theme drop-downs. A click elsewhere closes it.
-- open(anchor, names, selected, onPick, stay, up, search) shows it under anchor (above it when up). names are
-- shown as given. onPick
-- receives the index picked, and stay keeps it open so several choices can be tried. search adds a box to
-- type in: it narrows the list, the arrow keys move the highlight, Enter picks it and Escape closes.
local function buildList(parent)
  local list = CreateFrame("Frame", nil, parent)
  list:SetFrameStrata("FULLSCREEN_DIALOG")
  list:SetClampedToScreen(true)
  list:EnableMouse(true)
  panel(list, 0.06, 0.98)
  GN.DecoratePanel(list, LIST_CORNER_OPTS)
  list:Hide()
  local catcher = CreateFrame("Button", nil, list)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameLevel(list:GetFrameLevel())
  catcher:SetScript("OnClick", function() list:Hide() end)
  local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("BOTTOMRIGHT", -26, 4)
  scroll:SetFrameLevel(list:GetFrameLevel() + 2)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(LIST_WIDTH - 32, 10)
  scroll:SetScrollChild(child)

  local box = CreateFrame("EditBox", nil, list)
  box:SetPoint("TOPLEFT", 6, -5)
  box:SetPoint("TOPRIGHT", -6, -5)
  box:SetHeight(20)
  box:SetFrameLevel(list:GetFrameLevel() + 2)
  box:SetAutoFocus(false)
  box:SetFontObject("GameFontHighlight")
  box:SetTextInsets(6, 6, 0, 0)
  box:SetMaxLetters(40)
  if box.SetAltArrowKeyMode then box:SetAltArrowKeyMode(false) end -- arrow keys reach the box without Alt
  panel(box, 0.12, 1)
  local hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", 6, 0)
  GN.LocText(hint, "Type to search")
  local none = child:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  none:SetPoint("TOPLEFT", 6, -6)
  GN.LocText(none, "No match")

  local CELL = 22
  local cells, all, matches = {}, {}, {} -- matches holds positions in all
  local pick, owner, keep = nil, nil, false
  local chosen -- the highlighted position in all

  -- Highlights the chosen entry and scrolls to it.
  local function mark(index)
    chosen = index
    for i, cell in ipairs(cells) do
      local on = matches[i] ~= nil and matches[i] == index
      cell.chosen:SetShown(on)
      if on then
        local view, top = scroll:GetHeight(), (i - 1) * CELL
        local at = scroll:GetVerticalScroll()
        if top < at then scroll:SetVerticalScroll(top) end
        if top + CELL > at + view then scroll:SetVerticalScroll(math.max(0, top + CELL - view)) end
      end
    end
  end

  -- Picks an entry. close shuts the list even when it is kept open for clicks.
  local function choose(index, close)
    mark(index)
    local call = pick
    if close or not keep then list:Hide() end
    call(index)
  end

  local function cellAt(i)
    local cell = cells[i]
    if cell then return cell end
    cell = CreateFrame("Button", nil, child)
    cell:SetSize(LIST_WIDTH - 32, CELL)
    cell:SetPoint("TOPLEFT", 0, -(i - 1) * CELL)
    cell:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    cell.chosen = cell:CreateTexture(nil, "BACKGROUND")
    cell.chosen:SetAllPoints()
    cell.chosen:SetColorTexture(1, 0.82, 0, 0.15)
    cell.text = label(cell, "", 6, -5)
    cell:SetScript("OnClick", GN.Guard("list", function() choose(matches[i]) end))
    cells[i] = cell
    return cell
  end

  -- Lists the entries that contain typed, those that start with it first.
  local function filter(typed)
    typed = typed:lower()
    matches = {}
    for pass = 1, 2 do
      for i, name in ipairs(all) do
        local at = name:lower():find(typed, 1, true)
        if at and (at == 1) == (pass == 1) then matches[#matches + 1] = i end
      end
    end
    for i, index in ipairs(matches) do
      local cell = cellAt(i)
      cell.text:SetText(all[index])
      GN.Fit(cell.text, LIST_WIDTH - 44)
      cell:Show()
    end
    for i = #matches + 1, #cells do cells[i]:Hide() end
    none:SetShown(#matches == 0)
    child:SetHeight(math.max(1, #matches) * CELL)
  end

  box:SetScript("OnTextChanged", GN.Guard("search", function(self, byUser)
    local typed = self:GetText() or ""
    hint:SetShown(typed == "")
    if not byUser then return end
    filter(typed)
    scroll:SetVerticalScroll(0)
    mark(matches[1])
  end))
  box:SetScript("OnEnterPressed", GN.Guard("search", function()
    if chosen then choose(chosen, true) end
  end))
  box:SetScript("OnEscapePressed", function() list:Hide() end)
  box:SetScript("OnArrowPressed", GN.Guard("search", function(_, key)
    local step = key == "DOWN" and 1 or key == "UP" and -1
    if not step or #matches == 0 then return end
    local at = step == 1 and 0 or #matches + 1
    for i, index in ipairs(matches) do
      if index == chosen then at = i end
    end
    mark(matches[math.max(1, math.min(#matches, at + step))])
  end))
  list:SetScript("OnHide", function() box:ClearFocus() end)

  function list.open(anchor, names, selected, onPick, stay, up, search)
    if list:IsShown() and owner == anchor then list:Hide() return end
    pick, owner, keep = onPick, anchor, stay
    all = names
    local top = search and 30 or 4
    box:SetShown(search == true)
    scroll:SetPoint("TOPLEFT", 4, -top)
    list:SetSize(LIST_WIDTH, math.min(#names * CELL + top + 4, 300))
    GN.DecoratePanel(list, LIST_CORNER_OPTS)
    list:ClearAllPoints()
    if up then
      list:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 2)
    else
      list:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    end
    box:SetText("")
    filter("")
    scroll:SetVerticalScroll(0)
    list:Show()
    mark(selected)
    if search then box:SetFocus() end
  end
  return list
end

-- The themes that can be picked: their ids, the texts to show, and the position of the one in use.
local function themeList()
  local ids, texts, at = GN.ThemeKit.Ids(), {}, 1
  for i, id in ipairs(ids) do
    texts[i] = GN.ThemeKit.Label(id)
    if id == GN.db.theme then at = i end
  end
  return ids, texts, at
end

-- Shows a silent sample alert in the current theme.
local function preview(host)
  GN.Preview(GN.db.theme, host)
end

-- Switches to a theme. Returns nothing.
local function setTheme(id, host)
  GN.db.theme = id
  GN.ThemeKit.Picked(id)
  refreshAll()
  preview(host)
end

-- The theme row and the two addon-wide switches along the top.
local function buildTop(view, f)
  label(f, "", 16, -14, "GameFontNormalHuge"):SetText("Grand Notifier")
  local command = label(f, "/gnot opens these settings in a window", 16, -35, "GameFontHighlightSmall")
  command:SetWidth(210)
  view.link = check(f, "Match All Grand Addons", 16, -50, function(state) GN.ThemeKit.SetLinked(state) end, 210)
  view.link:SetScript("OnEnter", GN.Guard("match tip", function()
    GameTooltip:SetOwner(view.link, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Match All Grand Addons"], 1, 1, 1)
    GameTooltip:AddLine(GN.ThemeKit.LinkHelp(), 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end))
  view.link:SetScript("OnLeave", function() GameTooltip:Hide() end)

  GN.Fit(label(f, "Theme", 236, -17, "GameFontNormal"), 50)
  local drop, value = dropdown(f, 316, -12, 124)
  view.theme = value
  drop:SetScript("OnClick", GN.Guard("theme list", function()
    local ids, texts, at = themeList()
    view.list.open(drop, texts, at, function(i) setTheme(ids[i], f) end, false, false, true)
  end))
  tip(drop, "Theme", "Colors and font of the alerts.")
  -- Goes dir places along the list, wrapping at both ends.
  local function step(dir)
    local ids, _, at = themeList()
    setTheme(ids[(at - 1 + dir) % #ids + 1], f)
  end
  local previous = button(f, "", 290, -12, 24, function() step(-1) end)
  previous:SetText("<")
  tip(previous, "Previous Theme",
    "Applies the theme before this one in the list.")
  local following = button(f, "", 444, -12, 24, function() step(1) end)
  following:SetText(">")
  tip(following, "Next Theme",
    "Applies the next theme in the list.")
  tip(button(f, "Preview", 472, -12, 72, function() preview(f) end), "Preview", "Shows a sample alert without its sound.")
  local create = button(f, "Create", 548, -12, 72, function() GN.ThemeKit.OpenCreator(GN.db.theme) end)
  create:SetScript("OnEnter", GN.Guard("create tip", function()
    GameTooltip:SetOwner(create, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Create Themes"], 1, 1, 1)
    GameTooltip:AddLine(GN.ThemeKit.CreateHelp(), 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end))
  create:SetScript("OnLeave", function() GameTooltip:Hide() end)

  view.master = check(f, "Notifications Enabled", 236, -46, function(state) GN.db.enabled = state end, 164)
  view.minimap = check(f, "Show Notifier Icon", 430, -46, function(state) GN.SetIconShown(state) end, 190)
end

-- Opens the sound list under drop for the notification def. Each pick is played.
local function openSounds(view, drop, def)
  local cfg = GN.Config(def.key)
  local names, selected = {}, 1
  for i, sound in ipairs(GN.SOUNDS) do
    names[i] = GN.SoundName(sound.key)
    if sound.key == cfg.sound then selected = i end
  end
  view.list.open(drop, names, selected, function(i)
    cfg.sound = GN.SOUNDS[i].key
    GN.Sound(cfg.sound, cfg.volume)
    refreshAll()
  end, true, false, true)
end

-- One notification: on switch, name (click for more settings), tray only, chat line, sound and Test. The
-- columns are placed from the right, so a wider window gives the names more room.
local function buildRow(view, f, def, y)
  local row, right = { def = def }, view.width - 56
  row.on = check(f, nil, 0, y, function(state)
    GN.Config(def.key).on = state
    view.selected = def
  end)
  local name = CreateFrame("Button", nil, f)
  name:SetSize(right - 378, 22)
  name:SetPoint("TOPLEFT", 28, y)
  name:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  row.chosen = name:CreateTexture(nil, "BACKGROUND")
  row.chosen:SetAllPoints()
  row.chosen:SetColorTexture(1, 0.82, 0, 0.15)
  row.text = label(name, def.title, 4, -5)
  row.text:SetWidth(right - 386)
  row.text:SetWordWrap(false)
  name:SetScript("OnClick", GN.Guard("select", function()
    view.selected = def
    view.list:Hide()
    refreshAll()
  end))
  tooltip(name, function() return L[def.title] end,
    function() return L["%s Click for more settings below."]:format(L[def.help]) end)
  if not def.own then
    row.tray = check(f, nil, right - 336, y, function(state) GN.Config(def.key).tray = state end)
    tip(row.tray, "Tray Only", "No alert on screen. It still goes to the tray and rings the bell, with its sound, chat line and flash.")
  end
  row.chat = check(f, nil, right - 292, y, function(state) GN.Config(def.key).chat = state end)
  local drop, value = dropdown(f, right - 252, y + 1, 196)
  row.sound = value
  drop:SetScript("OnClick", GN.Guard("sound list", function() openSounds(view, drop, def) end))
  local test = button(f, "Test", right - 46, y, 46, function() def.test() end)
  test:SetHeight(22)
  view.rows[#view.rows + 1] = row
end

-- A scrolling list of every notification under its category, height pixels tall.
local function buildRows(view, f, height)
  local right = view.width - 40
  GN.Fit(label(f, "Tray Only", right - 352, -74, "GameFontNormalSmall"), 56)
  GN.Fit(label(f, "Chat", right - 292, -74, "GameFontNormalSmall"), 36)
  label(f, "Sound", right - 252, -74, "GameFontNormalSmall")
  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 16, -90)
  scroll:SetSize(view.width - 48, height)
  scroll:HookScript("OnVerticalScroll", function() view.list:Hide() end)
  local child = CreateFrame("Frame", nil, scroll)
  scroll:SetScrollChild(child)
  local y = 0
  for _, category in ipairs(GN.CATEGORIES) do
    header(child, category.name, 0, y, view.width - 56)
    y = y - 30
    for _, def in ipairs(GN.defs) do
      if def.category == category.key then
        buildRow(view, child, def, y)
        y = y - ROW
      end
    end
    y = y - 8
  end
  child:SetSize(view.width - 48, -y)
end

-- The other settings of the selected notification, shifted down by extra.
local function buildDetail(view, f, extra)
  view.title = header(f, "", 16, -428 - extra, view.width - 32)
  view.help = label(f, "", 16, -456 - extra, "GameFontHighlightSmall")
  view.help:SetWidth(view.width - 32)
  view.help:SetWordWrap(true)
  GN.Fit(view.help, view.width - 32, 34)
  -- Writes one setting of the selected notification.
  local function write(key)
    return function(state) GN.Config(view.selected.key)[key] = state end
  end
  local y = -492 - extra
  local where, place = dropdown(f, 16, y, 130)
  view.where, view.place = where, place
  where:SetScript("OnClick", GN.Guard("place list", function()
    local cfg, selected = GN.Config(view.selected.key), 1
    for i, key in ipairs(PLACES) do
      if key == cfg.show then selected = i end
    end
    view.list.open(where, translated(PLACE_NAMES), selected, function(i)
      cfg.show = PLACES[i]
      refreshAll()
    end, false, true)
  end))
  tip(where, "Where It Shows", "The zone this alert pops up in. Every alert uses zone 1 unless you change it here. Use Move Alerts to place the zones.")
  view.trayNote = GN.Fit(label(f, "Goes to the tray, nothing pops up.", 16, y - 5, "GameFontDisable"), 300)
  view.stay = check(f, "Stay Until Clicked", 166, y, write("stay"), 134)
  tip(view.stay, "Stay Until Clicked", "Keeps the alert on screen until you click it.")
  view.screen = check(f, "Screen Alert", 16, y, write("screen"), 280)
  view.flash = check(f, "Taskbar Flash", 330, y, write("flash"), 230)
  button(f, "Test", view.width - 66, y, 50, function() view.selected.test() end)
  y = y - 30
  view.volume = slider(f, "Volume", 16, y, 70, 120, { 0, 100, 5 }, "%d%%",
    function() return GN.Config(view.selected.key).volume end, write("volume"), function()
      local cfg = GN.Config(view.selected.key)
      GN.Sound(cfg.sound, cfg.volume)
    end)
  view.sliders[#view.sliders + 1] = view.volume
  tip(view.volume, "Volume", "How loud this alert's sound is. Let go to hear it.")

  -- Only the cast banner has these.
  local banner = CreateFrame("Frame", nil, f)
  banner:SetPoint("TOPLEFT", 270, y)
  banner:SetSize(320, 24)
  view.banner = banner
  view.icon = check(banner, "Spell Icon", 0, 0, write("icon"), 72)
  view.caster = check(banner, "Caster Name", 100, 0, write("caster"), 90)
  local drop, value = dropdown(banner, 220, 0, 100)
  view.size = value
  drop:SetScript("OnClick", GN.Guard("size list", function()
    local selected = 2
    for i, size in ipairs(SIZES) do
      if size == GN.Config("aimed").size then selected = i end
    end
    view.list.open(drop, translated(SIZES), selected, function(i)
      GN.Config("aimed").size = SIZES[i]
      refreshAll()
      view.selected.test()
    end, false, true)
  end))
  tip(drop, "Banner Size", "How large the cast banner is.")
end

-- Opens the game's colour picker on the bell's colour. Cancel puts back what was there before.
local function pickBellColor()
  local picker, before = ColorPickerFrame, GN.db.bellColor
  if not (picker and picker.SetupColorPickerAndShow) then return end
  local function apply(color)
    GN.db.bellColor = color
    GN.PaintBell()
    refreshAll()
  end
  local r, g, b = GN.BellColor()
  picker:SetupColorPickerAndShow({
    r = r, g = g, b = b, hasOpacity = false,
    swatchFunc = GN.Guard("bell color", function() apply({ picker:GetColorRGB() }) end),
    cancelFunc = GN.Guard("bell color", function() apply(before) end),
  })
  picker:Raise() -- above our window
end

local GOLDEN = { 0xF6 / 255, 0xBD / 255, 0x2D / 255 }

-- The bell colour controls: a swatch that opens the picker, and two quick choices. Returns a function that
-- redraws them.
local function bellColor(parent, x, y)
  GN.Fit(label(parent, "Bell Color", x, y - 6), 78)
  local swatch = CreateFrame("Button", nil, parent)
  swatch:SetSize(40, 20)
  swatch:SetPoint("TOPLEFT", x + 84, y - 2)
  panel(swatch, 0.08, 1)
  local paint = swatch:CreateTexture(nil, "ARTWORK")
  paint:SetAllPoints()
  swatch:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  swatch:SetScript("OnClick", GN.Guard("bell color", pickBellColor))
  tip(swatch, "Bell Color", "Click to choose a color for the bell. White shows the bell as drawn.")
  local function use(color)
    return function()
      GN.db.bellColor = color
      GN.PaintBell()
      refreshAll()
    end
  end
  local match = button(parent, "Match Theme", x + 136, y, 110, use(nil))
  tip(match, "Match Theme", "The bell follows the theme's color.")
  tip(button(parent, "Make Golden", x + 252, y, 110, use(GOLDEN)), "Make Golden", "A golden bell, whatever the theme is.")
  return function()
    local r, g, b = GN.BellColor()
    paint:SetColorTexture(r, g, b, 1)
    match:SetEnabled(GN.db.bellColor ~= nil)
  end
end

-- The language drop-down at x, y. lists returns the scrolling list it opens, which goes above it. Returns a
-- function that redraws it.
local function language(parent, x, y, width, lists)
  local drop, value = dropdown(parent, x, y, width)
  drop:SetScript("OnClick", GN.Guard("language list", function()
    local choices, names, selected = GN.LanguageList(), {}, 1
    for i, choice in ipairs(choices) do
      names[i] = choice.text
      if choice.value == GN.db.language then selected = i end
    end
    lists().open(drop, names, selected, function(i) GN.SetLanguage(choices[i].value) end, false, true)
  end))
  tip(drop, "Language", "The language of Grand Notifier's own texts. Automatic follows the language of your game. Entries already in the tray stay as they were written.")
  return function() value:SetText(GN.LanguageLabel()) end
end

-- The page for settings shared by all alerts.
local function buildDisplay(view, f)
  header(f, "On Screen", 16, -84, view.width - 32)
  local function setting(name, y, range, shape, key, help, changed, done)
    local s = slider(f, name, 16, y, 190, 220, range, shape, function() return GN.db[key] end, function(v)
      GN.db[key] = v
      if changed then changed() end
    end, done)
    tip(s, name, help)
    view.sliders[#view.sliders + 1] = s
  end
  setting("Most Alerts per Zone", -116, { 1, 6, 1 }, "%d", "maxAlerts",
    "How many alerts each zone holds. Older ones make room for new ones and stay in the tray.")
  setting("Time on Screen", -146, { 3, 20, 1 }, LocKey("%d s"), "duration", "How long an alert stays before it fades.")
  local function repaint() GN.ApplyTheme(true) end
  setting("Alert Background", -176, { 10, 100, 5 }, "%d%%", "alertOpacity",
    "Lower is more see-through. Text and icons keep their strength. Let go to see a sample.", repaint,
    function() preview(view.frame) end)
  setting("Tray Background", -206, { 10, 100, 5 }, "%d%%", "trayOpacity",
    "The same for the notification tray. Open it with Recent to watch it change.", repaint)
  setting("Overall Volume", -236, { 0, 100, 5 }, "%d%%", "volume",
    "For all alert sounds. Each alert also has its own volume. Let go to hear a whisper sound.", nil,
    function() GN.Sound("tell") end)
  header(f, "Bell", 16, -280, view.width - 32)
  view.style = button(f, "", 16, -312, 190, function()
    GN.SetIconStyle(GN.db.iconStyle == "minimap" and "bell" or "minimap")
    refreshAll()
  end)
  tip(view.style, "Icon Style", "A floating bell you can drag anywhere, or a button on the minimap.")
  -- The steps are the loudness levels the bell sound comes in.
  local click = slider(f, "Click Volume", 230, -313, 340, 130, { 0, 100, 25 }, "%d%%",
    function() return GN.db.bellVolume end, function(v) GN.db.bellVolume = v end,
    function() GN.Sound(GN.db.bellSound, GN.db.bellVolume) end)
  tip(click, "Click Volume", "How loud the bell sounds when you click it. 0% is silent. Let go to hear it.")
  view.sliders[#view.sliders + 1] = click
  GN.Fit(label(f, "Click Sound", 398, -351), 82)
  local drop, sound = dropdown(f, 484, -345, 150)
  view.bellSound = sound
  drop:SetScript("OnClick", GN.Guard("bell sound list", function()
    local names, selected = {}, 1
    for i, key in ipairs(GN.BELL_SOUNDS) do
      names[i] = GN.SoundName(key)
      if key == GN.db.bellSound then selected = i end
    end
    view.list.open(drop, names, selected, function(i)
      GN.db.bellSound = GN.BELL_SOUNDS[i]
      GN.Sound(GN.db.bellSound, GN.db.bellVolume)
      refreshAll()
    end, true)
  end))
  tip(drop, "Click Sound", "The sound the bell makes when you click it. Pick one to hear it.")
  view.bellColor = bellColor(f, 16, -345)
  tip(button(f, "Run Setup", 16, -392, 190, function()
    if window then window:Hide() end
    GN.StartSetup()
  end), "Run Setup", "Opens the first-run setup again. Nothing is reset. /gnot install does the same.")
  view.hideInvites = check(f, "Hide the Game's Group and Guild Invite Windows", 230, -392, function(state) GN.db.hideInvites = state end, view.width - 270)
  tip(view.hideInvites, "Invite Windows", "Our alert takes the place of the game's window. In combat, or if you close the alert, the game's window comes back.")
  header(f, "Language", 16, -436, 220)
  view.language = language(f, 16, -468, 220, function() return view.list end)
  header(f, "Grand Addons", 256, -436, view.width - 272)
  view.hub = check(f, "Grand Minimap Button", 256, -468, function(state) GN.ThemeKit.SetHubShown(state) end, view.width - 296)
  view.hub:SetScript("OnEnter", GN.Guard("hub tip", function()
    GameTooltip:SetOwner(view.hub, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Grand Minimap Button"], 1, 1, 1)
    GameTooltip:AddLine(GN.ThemeKit.HubHelp(), 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end))
  view.hub:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Switches every notification on or off.
local function setAll(state)
  for _, def in ipairs(GN.defs) do GN.Config(def.key).on = state end
  refreshAll()
end

-- The bar along the bottom.
local function buildBottom(view, f, extra)
  local y = -568 - extra
  rule(f, 16, -556 - extra, view.width - 32)
  view.move = button(f, "Move Alerts", 16, y, 120, function()
    GN.SetUnlocked(not GN.Unlocked())
    refreshAll()
  end)
  tip(view.move, "Move Alerts", "Shows the alert areas so you can drag them. Click again to lock them.")
  button(f, "All On", 142, y, 90, function() setAll(true) end)
  button(f, "All Off", 238, y, 90, function() setAll(false) end)
  tip(button(f, "Recent", 334, y, 90, function() GN.ToggleTray() end), "Recent",
    "Lists your recent notifications.")
  view.page = button(f, "", view.width - 166, y, 150, function()
    view.showDisplay = not view.showDisplay
    view.list:Hide()
    refreshAll()
  end)
  tip(view.page, "Settings Page", "Switches between the list of alerts and the settings shared by all of them.")
  view.errors = CreateFrame("Frame", nil, f)
  view.errors:SetSize(150, 20)
  view.errors:SetPoint("TOPLEFT", view.width - 166, -432 - extra)
  view.errors:EnableMouse(true)
  local errorText = view.errors:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
  errorText:SetPoint("RIGHT")
  GN.Fit(GN.LocText(errorText, "Internal errors (hover)"), 150)
  tooltip(view.errors, function() return L["Errors"] end, function() return table.concat(GN.errors, "\n") end)
end

-- Redraws one copy from the saved settings.
local function refresh(view)
  for _, row in ipairs(view.rows) do
    local on = GN.Config(row.def.key).on
    row.on:SetChecked(on)
    row.chat:SetChecked(GN.Config(row.def.key).chat)
    if row.tray then
      local only = GN.Config(row.def.key).tray
      row.tray:SetChecked(only)
      local title = L[row.def.title]
      row.text:SetText(only and (title .. "  |cff8c8c8c" .. L["tray only"] .. "|r") or title)
    end
    row.sound:SetText(GN.SoundName(GN.Config(row.def.key).sound))
    local shade = on and 1 or 0.45
    row.text:SetTextColor(shade, shade, shade)
    row.chosen:SetShown(row.def == view.selected)
  end
  local def = view.selected
  local cfg = GN.Config(def.key)
  view.title:SetText(L[def.title])
  GN.Fit(view.title)
  view.help:SetText(def.key == "interrupt" and L["%s Found: %s."]:format(L[def.help], GN.KnownControls()) or L[def.help])
  GN.Fit(view.help)
  view.screen:SetChecked(cfg.screen)
  view.screen:SetShown(def.own == true)
  local pops = not def.own and not cfg.tray -- the zone and staying up mean nothing for the tray only
  view.where:SetShown(pops)
  view.stay:SetShown(pops)
  view.trayNote:SetShown(not def.own and cfg.tray)
  view.stay:SetChecked(cfg.stay)
  for i, key in ipairs(PLACES) do
    if key == cfg.show then view.place:SetText(L[PLACE_NAMES[i]]) end
  end
  for _, s in ipairs(view.sliders) do s.Refresh() end
  view.alerts:SetShown(not view.showDisplay)
  view.display:SetShown(view.showDisplay == true)
  caption(view.page, view.showDisplay and L["Alert Settings"] or L["Display Settings"])
  view.flash:SetChecked(cfg.flash)
  view.banner:SetShown(def.key == "aimed")
  local aimed = GN.Config("aimed")
  view.icon:SetChecked(aimed.icon)
  view.caster:SetChecked(aimed.caster)
  view.size:SetText(L[aimed.size])
  view.master:SetChecked(GN.db.enabled)
  view.minimap:SetChecked(GN.db.minimap)
  caption(view.style, GN.db.iconStyle == "minimap" and L["Icon: Minimap button"] or L["Icon: Floating bell"])
  view.theme:SetText(GN.ThemeKit.Label(GN.db.theme))
  view.link:SetChecked(GN.ThemeKit.Linked())
  view.hub:SetChecked(GN.ThemeKit.HubShown())
  view.language()
  view.bellColor()
  view.bellSound:SetText(GN.SoundName(GN.db.bellSound))
  view.hideInvites:SetChecked(GN.db.hideInvites)
  caption(view.move, GN.Unlocked() and L["Lock Alerts"] or L["Move Alerts"])
  view.errors:SetShown(#GN.errors > 0)
end

function refreshAll()
  for _, view in ipairs(views) do refresh(view) end
  if GN.RefreshSetup then GN.RefreshSetup() end
end
GN.OnLocaleChange(function()
  for _, reach in ipairs(reaches) do reach() end
  refreshAll()
end)

-- What the setup window (Setup.lua) shares with the settings.
GN.ui = { panel = panel, label = label, rule = rule, button = button, tip = tip, check = check, slider = slider,
  dropdown = dropdown, buildList = buildList, bellColor = bellColor, language = language, caption = caption,
  translated = translated, themeList = themeList, refreshAll = function() refreshAll() end }

-- Reads every control again, for a change made outside the settings. Returns nothing.
function GN.RefreshOptions() refreshAll() end

-- Fills f, at least WIDTH wide and PAGE_HEIGHT tall, with the controls. Returns the view.
local function buildBody(f)
  local view = { frame = f, width = f:GetWidth(), rows = {}, sliders = {}, selected = GN.byKey.interrupt }
  view.list = buildList(f)
  buildTop(view, f)
  local extra = f:GetHeight() - PAGE_HEIGHT
  -- Two pages share the space between the top row and the bottom bar.
  for _, name in ipairs({ "alerts", "display" }) do
    view[name] = CreateFrame("Frame", nil, f)
    view[name]:SetAllPoints()
  end
  buildRows(view, view.alerts, 326 + extra)
  buildDetail(view, view.alerts, extra)
  buildDisplay(view, view.display)
  buildBottom(view, f, extra)
  views[#views + 1] = view
  return view
end

-- Creates the window on first use.
local function build()
  local f = CreateFrame("Frame", "GrandNotifierWindow", UIParent)
  window = f
  f:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  panel(f, 0.06, 0.97)
  GN.DecoratePanel(f)
  tinsert(UISpecialFrames, "GrandNotifierWindow") -- Esc closes it, as in the compass
  if GN.ThemeKit and GN.ThemeKit.RegisterWeatherBox then
    GN.ThemeKit.RegisterWeatherBox("notifier.window", f, { insetX = 4, topOffset = 0, priority = 20 })
  end
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -4)
  f:Hide()
  local view = buildBody(f)
  f:SetScript("OnShow", GN.Guard("window", function() refresh(view) end))
  f:SetScript("OnHide", function() view.list:Hide() end)
end

-- Opens the settings window (leaving it open if already shown).
function GN.OpenOptions()
  if not GN.db then return end
  if not window then build() end
  window:Show()
end

-- Opens or closes the settings window.
function GrandNotifier_Toggle()
  if not GN.db then return end
  if not window then build() end
  window:SetShown(not window:IsShown())
end

-- Adds the page under Options > AddOns. Its controls are built the first time it is opened.
local function registerPage()
  if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
  local page = CreateFrame("Frame")
  page:Hide()
  local view
  page:SetScript("OnShow", GN.Guard("options page", function()
    if not view then
      local body = CreateFrame("Frame", nil, page)
      body:SetSize(WIDTH, PAGE_HEIGHT)
      body:SetPoint("TOPLEFT")
      view = buildBody(body)
    end
    refresh(view)
  end))
  page:SetScript("OnHide", function() if view then view.list:Hide() end end)
  Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page, "Grand Notifier"))
end

GN.On("PLAYER_LOGIN", registerPage)

SLASH_GRANDNOTIFIER1, SLASH_GRANDNOTIFIER2 = "/gnot", "/grandnotifier"
SlashCmdList.GRANDNOTIFIER = GN.Guard("command", function(text)
  local cmd = type(text) == "string" and text:lower():match("^%s*(.-)%s*$") or ""
  if cmd == "targets" then return GN.ReportTargets() end
  if cmd == "install" or cmd == "setup" then return GN.StartSetup() end
  GrandNotifier_Toggle()
end)
