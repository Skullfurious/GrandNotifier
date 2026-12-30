local _, GN = ...

-- The setup window: three short pages in the style of Grand Compass HUD's tour, with a sample alert and
-- tray beside them that follow every change. It opens by itself once and
-- changes only what the player picks. Closing it in any way counts as done (db.setupDone).

local L = GN.L

local ui = GN.ui
local W, H = 540, 380
local SIDE, SPACE, ALERT_H = 360, 28, 72 -- the preview column: its width, the gaps around it, the alert
local GOLD, GREY = { 1, 0.82, 0 }, { 0.65, 0.65, 0.65 }

local frame, current = nil, 1
local pages, dots = {}, {}
local refreshers = {} -- functions that redraw the controls from the saved settings

-- A wrapped block of text, given in English.
local function text(parent, value, x, y, width, color, template)
  local fs = ui.label(parent, value, x, y, template)
  fs:SetWidth(width)
  fs:SetWordWrap(true)
  if color then fs:SetTextColor(color[1], color[2], color[3]) end
  return fs
end

-- The heading and subtitle a page starts with.
local function heading(p, title, sub)
  GN.Fit(text(p, title, 24, -14, W - 48, GOLD, "GameFontNormalHuge"), W - 48, 28)
  GN.Fit(text(p, sub, 24, -46, W - 48, GREY, "GameFontHighlightSmall"), W - 48, 40)
end

-- A slider for one shared setting.
local function setting(p, name, y, range, key, help, changed, done)
  local s = ui.slider(p, name, 24, y, 160, 220, range, "%d%%", function() return GN.db[key] end, function(v)
    GN.db[key] = v
    if changed then changed() end
  end, done)
  ui.tip(s, name, help)
  refreshers[#refreshers + 1] = s.Refresh
end

-- Page 1: theme, background, bell and language.
local function buildLook(p)
  heading(p, "Welcome to Grand Notifier",
    "Alerts for the things you would miss, and a bell that keeps them. Pick a look. Everything can be changed later with /gnot.")
  GN.Fit(ui.label(p, "Theme", 24, -101), 130)
  local drop, value = ui.dropdown(p, 160, -96, 200)
  local function pick(id)
    GN.db.theme = id
    GN.ThemeKit.Picked(id)
    GN.ApplyTheme()
    GN.PaintBell()
    ui.refreshAll()
  end
  drop:SetScript("OnClick", GN.Guard("setup theme", function()
    local ids, texts, at = ui.themeList()
    frame.list.open(drop, texts, at, function(i) pick(ids[i]) end, false, false, true)
  end))
  ui.tip(drop, "Theme", "Colors and font of the alerts.")
  refreshers[#refreshers + 1] = function() value:SetText(GN.ThemeKit.Label(GN.db.theme)) end
  setting(p, "Alert Background", -138, { 10, 100, 5 }, "alertOpacity", "Lower is more see-through. Watch the sample alert.",
    function() GN.ApplyTheme(true) end)
  setting(p, "Tray Background", -168, { 10, 100, 5 }, "trayOpacity", "The same for the tray.",
    function() GN.ApplyTheme(true) end)
  refreshers[#refreshers + 1] = ui.bellColor(p, 24, -212)
  GN.Fit(ui.label(p, "Language", 24, -251), 130)
  refreshers[#refreshers + 1] = ui.language(p, 160, -246, 200, function() return frame.list end)
end

local lastTest

-- Shows the sample of a random alert that pops up and has a sound, never the same one twice in a row.
local function randomTest()
  local choices = {}
  for _, def in ipairs(GN.defs) do
    local cfg = GN.Config(def.key)
    if not def.own and not cfg.tray and cfg.sound ~= "none" and def.key ~= lastTest then choices[#choices + 1] = def end
  end
  if #choices == 0 then return end
  local def = choices[math.random(#choices)]
  lastTest = def.key
  def.test()
end

-- Page 2: volume, a test, and where alerts appear.
local function buildSound(p)
  heading(p, "Sound and place", "Try a few alerts until the volume is right, then put them where you want them.")
  setting(p, "Overall Volume", -96, { 0, 100, 5 }, "volume", "For all alert sounds. Each alert also has its own volume in the settings.",
    nil, function() GN.Sound("tell") end)
  ui.tip(ui.button(p, "Random Test Alert", 24, -142, 190, randomTest), "Random Test Alert",
    "Shows a sample of one of your alerts, with its sound.")
  text(p, "A different one each time. Samples also go to the tray, under the bell.", 228, -148, W - 252, GREY, "GameFontHighlightSmall")
  local move = ui.button(p, "", 24, -182, 190, function()
    GN.SetUnlocked(not GN.Unlocked())
    ui.refreshAll()
  end)
  text(p, "Shows the alert areas so you can drag them. Click again when done.", 228, -188, W - 252, GREY, "GameFontHighlightSmall")
  refreshers[#refreshers + 1] = function() ui.caption(move, GN.Unlocked() and L["Lock Alerts"] or L["Move Alerts"]) end
end

local COMMON = { "whisper", "mail", "auctionSold", "auctionWon", "auctionExpired", "durability", "bags", "ninja" }

-- Page 3: which common alerts pop up.
local function buildPops(p)
  heading(p, "What pops up",
    "Ticked alerts appear on screen. The others wait in the tray and ring the bell, with their sound. The full list is in /gnot.")
  for i, key in ipairs(COMMON) do
    local x, y = i % 2 == 1 and 24 or 280, -96 - math.floor((i - 1) / 2) * 30
    local box = ui.check(p, GN.byKey[key].title, x, y, function(state) GN.Config(key).tray = not state end, 208)
    refreshers[#refreshers + 1] = function() box:SetChecked(not GN.Config(key).tray) end
  end
end

local BUILDERS = { buildLook, buildSound, buildPops }

-- Redraws every control built so far, after a change here or in the settings.
function GN.RefreshSetup()
  if not (frame and frame:IsShown()) then return end
  for _, fn in ipairs(refreshers) do fn() end
  ui.caption(frame.next, current == #BUILDERS and L["Finish"] or L["Next"])
end

-- Shows page n, building it the first time.
local function go(n)
  n = math.max(1, math.min(#BUILDERS, n))
  frame.list:Hide()
  if pages[current] then pages[current]:Hide() end
  current = n
  if not pages[n] then
    local p = CreateFrame("Frame", nil, frame)
    p:SetPoint("TOPLEFT", 0, -44)
    p:SetPoint("BOTTOMRIGHT", 0, 58)
    pages[n] = p
    BUILDERS[n](p)
  end
  pages[n]:Show()
  for i, dot in ipairs(dots) do
    if i == n then dot:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1) else dot:SetColorTexture(0.4, 0.4, 0.4, 1) end
  end
  frame.back:SetEnabled(n > 1)
  GN.RefreshSetup()
end

local function build()
  local f = CreateFrame("Frame", "GrandNotifierSetup", UIParent)
  frame = f
  f:SetSize(W, H)
  f:SetPoint("CENTER", -(SIDE + SPACE) / 2, -100) -- centred together with the previews
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:SetClampRectInsets(0, SIDE + SPACE + 18, 0, 0) -- keeps the previews on screen too
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  ui.panel(f, 0.06, 0.98)
  GN.DecoratePanel(f)
  f:Hide()
  tinsert(UISpecialFrames, "GrandNotifierSetup") -- Esc closes it
  ui.label(f, "GRAND NOTIFIER SETUP", 20, -14, "GameFontNormalLarge")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -4)
  ui.rule(f, 20, -40, W - 40)
  ui.rule(f, 20, -(H - 56), W - 40)
  -- The previews are part of the window: they open, move and close with it.
  local alert = GN.SampleAlert(f)
  alert:ClearAllPoints()
  alert:SetPoint("TOPLEFT", f, "TOPRIGHT", SPACE, 0)
  refreshers[#refreshers + 1] = function() alert:Set(L["Somebody"], L["Theme: %s"]:format(GN.ThemeKit.Label(GN.db.theme))) end
  local tray = GN.SampleTray(f, H - ALERT_H - SPACE)
  tray:SetPoint("TOP", alert, "BOTTOM", 0, -SPACE)
  f.list = ui.buildList(f)
  f.back = ui.button(f, "Back", 20, -(H - 44), 100, function() go(current - 1) end)
  f.next = ui.button(f, "Next", W - 140, -(H - 44), 120, function()
    if current == #BUILDERS then f:Hide() else go(current + 1) end
  end)
  for i = 1, #BUILDERS do
    dots[i] = f:CreateTexture(nil, "ARTWORK")
    dots[i]:SetSize(8, 8)
    dots[i]:SetPoint("BOTTOM", f, "BOTTOM", (i - (#BUILDERS + 1) / 2) * 18, 24)
  end
  f:SetScript("OnHide", GN.Guard("setup close", function()
    f.list:Hide()
    if GN.Unlocked() then GN.SetUnlocked(false) end
    if not GN.db.setupDone then print("|cffffd100Grand Notifier:|r " .. L["setup closed. Type /gnot install to run it again."]) end
    GN.db.setupDone = true
    ui.refreshAll()
  end))
end

-- Opens the setup at its first page. Nothing is reset.
function GN.StartSetup()
  if not GN.db then return end
  if not frame then build() end
  frame:Show()
  go(1)
end

-- First run: opens a few seconds after login, once you are alive, out of combat and done with the compass's tour.
GN.On("PLAYER_LOGIN", function()
  if GN.db.setupDone then return end
  local function try()
    if GN.db.setupDone or frame and frame:IsShown() then return end
    local busy = InCombatLockdown() or GN.Yes(GN.Call(UnitIsDeadOrGhost, "player"))
      or type(GCHInstall) == "table" and GN.Yes(GN.Call(GCHInstall.IsShown, GCHInstall))
    if busy then return C_Timer.After(5, GN.Guard("setup", try)) end
    GN.StartSetup()
  end
  C_Timer.After(8, GN.Guard("setup", try))
end)
