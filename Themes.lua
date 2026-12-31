local _, GN = ...

-- Colour themes for the alerts on screen. The themes themselves are in ThemeKit.lua, which every Grand addon shares; new ones are
-- made in Grand Creator Kit.

local Kit = GN.ThemeKit

-- The theme in use: bg (plate), accent (titles and corner pieces), text, and optionally edge (hairlines, else the accent), font,
-- alpha and outline. Without a match it follows your faction.
function GN.Theme() return Kit.Palette(GN.db.theme, GN.db) end

local rooms = setmetatable({}, { __mode = "k" }) -- font string -> { width, height } it has to fit

-- Shrinks a translated text that is too big for its place, down to 60%. English is left as it was laid out.
-- Give the room once; after that GN.Fit(fs) measures again. height is for wrapped text. Never use it on text
-- that can be hidden. Returns fs.
function GN.Fit(fs, width, height)
  if not (fs and fs.SetTextScale) then return fs end
  if width then rooms[fs] = { width, height } end
  local room = rooms[fs]
  if not room then return fs end
  fs:SetTextScale(1)
  if GN.CurrentLocale() == "enUS" then return fs end
  if room[2] then
    local scale = 1
    while scale > 0.6 and fs:GetStringHeight() > room[2] do
      scale = scale - 0.05
      fs:SetTextScale(scale)
    end
    return fs
  end
  local used = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
  if used > room[1] then fs:SetTextScale(math.max(0.6, room[1] / used)) end
  return fs
end
GN.OnLocaleChange(function()
  for fs in pairs(rooms) do GN.Fit(fs) end
end)

local plates, texts, panels, panelByFrame = {}, {}, {}, {}

local PLATE_SCAN_OPTS = { inset = 1, layer = "BACKGROUND", sublevel = 1, autoResize = true }
local PLATE_CORNER_OPTS = { size = 9, thickness = 1.5, inset = 4, alpha = 0.9, layer = "OVERLAY", sublevel = 2 }
local PANEL_SCAN_OPTS = { inset = 1, layer = "BACKGROUND", sublevel = 1, autoResize = true }
local PANEL_CORNER_OPTS = { size = 10, thickness = 1.5, inset = 3, alpha = 0.85, layer = "OVERLAY", sublevel = 2 }

-- Fills tex with a colour whose opacity runs from "from" to "to": left to right, or bottom to top.
local function gradient(tex, orientation, c, from, to)
  tex:SetColorTexture(1, 1, 1, 1)
  local ok = pcall(function()
    tex:SetGradient(orientation, CreateColor(c[1], c[2], c[3], from), CreateColor(c[1], c[2], c[3], to))
  end)
  if not ok then tex:SetColorTexture(c[1], c[2], c[3], math.max(from, to)) end
end

local function paintPlate(p, t)
  -- Only the background thins out, so text, icons and edges stay readable.
  local alpha = p.opacity and GN.db[p.opacity] / 100 or t.alpha or 0.90 -- 100% is solid
  if p.fill then p.fill:SetColorTexture(t.bg[1], t.bg[2], t.bg[3], alpha) end
  local edge = t.edge or t.accent
  for _, line in ipairs(p.lines) do
    local a = line.alpha * p.strength
    line.mid:SetColorTexture(edge[1], edge[2], edge[3], a)
    local orientation = line.horizontal and "HORIZONTAL" or "VERTICAL"
    gradient(line.before, orientation, edge, 0, a)
    gradient(line.after, orientation, edge, a, 0)
  end
  if p.frame and p.fill then Kit.ApplyScanlines(p.frame, t, PLATE_SCAN_OPTS) end
  if p.frame and p.hasCorners then Kit.ApplyCornerOrnaments(p.frame, t, PLATE_CORNER_OPTS) end
end

-- Applies the active theme's scanlines and corner ornaments to a registered UI panel frame.
local function paintDecorPanel(entry, t)
  Kit.ApplyScanlines(entry.frame, t, entry.scanOpts or PANEL_SCAN_OPTS)
  Kit.ApplyCornerOrnaments(entry.frame, t, entry.cornerOpts or PANEL_CORNER_OPTS)
end

local function paintText(entry, t)
  local fs, role = entry.fs, entry.role
  local flags = role == "plain" and "OUTLINE" or "" -- an outline crowds small text on themed plates
  GN.LocFont(fs, t.font, entry.size, flags)
  local c = role == "plain" and { 1, 1, 1 } or role == "danger" and { 1, 0.38, 0.32 } or t[role]
  fs:SetTextColor(c[1], c[2], c[3])
  -- A drop shadow instead, except on plain text (outlined) and themes that ask for flat text.
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, (role ~= "plain" and t.outline ~= false) and 1 or 0)
end

-- One edge of a frame: a line along side that runs reach pixels past both corners and fades out there.
-- offset moves it outwards, so a wide faint line can sit centred on a thin one. Returns its parts.
local function hairline(frame, side, thickness, reach, offset, alpha, layer)
  local horizontal = side == "TOP" or side == "BOTTOM"
  local line = { horizontal = horizontal, alpha = alpha, frame = frame, side = side }
  for _, part in ipairs({ "mid", "before", "after" }) do
    line[part] = frame:CreateTexture(nil, layer)
  end
  local out = (side == "TOP" or side == "RIGHT") and offset or -offset
  line.out = out
  if horizontal then
    line.mid:SetPoint(side .. "LEFT", frame, side .. "LEFT", 0, out)
    line.mid:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 0, out)
    line.mid:SetHeight(thickness)
    line.before:SetPoint("RIGHT", line.mid, "LEFT")
    line.after:SetPoint("LEFT", line.mid, "RIGHT")
    line.before:SetSize(reach, thickness)
    line.after:SetSize(reach, thickness)
  else
    line.mid:SetPoint("TOP" .. side, frame, "TOP" .. side, out, 0)
    line.mid:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, out, 0)
    line.mid:SetWidth(thickness)
    line.before:SetPoint("TOP", line.mid, "BOTTOM") -- gradients run bottom to top
    line.after:SetPoint("BOTTOM", line.mid, "TOP")
    line.before:SetSize(thickness, reach)
    line.after:SetSize(thickness, reach)
  end
  return line
end

-- Gives frame a themed background enclosed in hairlines that fade out past its corners, like the compass
-- bar's edges. reachX and reachY are how far they run on. corners adds a small L inside each corner, and
-- the top and bottom lines a soft glow. strength scales the lines' opacity. opacity names the setting that
-- thins the background, if any. Returns the plate.
function GN.Plate(frame, reachX, reachY, corners, strength, opacity)
  local p = { frame = frame, lines = {}, hasCorners = corners and true or false, strength = strength or 1, opacity = opacity }
  p.fill = frame:CreateTexture(nil, "BACKGROUND")
  p.fill:SetAllPoints()
  for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local horizontal = side == "TOP" or side == "BOTTOM"
    p.lines[#p.lines + 1] = hairline(frame, side, 1, horizontal and reachX or reachY, 0, 0.9, "BORDER")
    if corners and horizontal then
      p.lines[#p.lines + 1] = hairline(frame, side, 4, reachX, 1.5, 0.18, "BORDER")
    end
  end
  plates[#plates + 1] = p
  paintPlate(p, GN.Theme())
  return p
end

-- Draws a plate's edges out from their middles. progress runs 0-1; the fading ends and corners appear
-- over the last part.
function GN.DrawPlate(p, progress)
  local ends = math.max(0, math.min(1, (progress - 0.7) / 0.3))
  for _, line in ipairs(p.lines) do
    local frame, side, out = line.frame, line.side, line.out
    local length = line.horizontal and frame:GetWidth() or frame:GetHeight()
    local inset = length * (1 - progress) / 2
    if line.horizontal then
      line.mid:SetPoint(side .. "LEFT", frame, side .. "LEFT", inset, out)
      line.mid:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", -inset, out)
    else
      line.mid:SetPoint("TOP" .. side, frame, "TOP" .. side, out, -inset)
      line.mid:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, out, inset)
    end
    line.before:SetAlpha(ends)
    line.after:SetAlpha(ends)
  end
  if p.hasCorners and p.frame then Kit.SetCornerOrnamentsAlpha(p.frame, ends) end
end

-- Registers frame for theme-controlled scanlines and corner ornaments and applies them now.
-- Safe to call again after resizing frame; it reuses the existing registration.
function GN.DecoratePanel(frame, cornerOpts, scanOpts)
  if not frame then return end
  local entry = panelByFrame[frame]
  if not entry then
    entry = { frame = frame, cornerOpts = cornerOpts, scanOpts = scanOpts }
    panelByFrame[frame] = entry
    panels[#panels + 1] = entry
  else
    if cornerOpts then entry.cornerOpts = cornerOpts end
    if scanOpts then entry.scanOpts = scanOpts end
  end
  paintDecorPanel(entry, GN.Theme())
end

-- A single hairline along the top of frame that fades out reach pixels past each end. Returns nothing.
function GN.Rule(frame, reach)
  local p = { lines = { hairline(frame, "TOP", 1, reach, 0, 0.6, "ARTWORK") }, strength = 1 }
  plates[#plates + 1] = p
  paintPlate(p, GN.Theme())
end

-- Puts a font string under the theme. role is "accent", "text", or "plain" (white, for coloured plates).
function GN.Text(fs, role, size)
  local entry = { fs = fs, role = role, size = size }
  texts[#texts + 1] = entry
  paintText(entry, GN.Theme())
end

-- Text drawn before a scale change can keep the old letter spacing, so every font is set again. The
-- size is changed and changed back because setting the same font twice may not redraw it.
local rescales = 0
local function rescaled()
  rescales = rescales + 1
  local mine = rescales
  C_Timer.After(0.5, GN.Guard("rescale", function()
    if mine ~= rescales then return end -- only the last of a burst of events repaints
    local t = GN.Theme()
    for _, entry in ipairs(texts) do
      paintText({ fs = entry.fs, role = entry.role, size = entry.size + 1 }, t)
      paintText(entry, t)
    end
  end))
end
GN.On("UI_SCALE_CHANGED", rescaled)
GN.On("DISPLAY_SIZE_CHANGED", rescaled)

-- Fingerprint of a theme's visual values so ApplyTheme skips full widget repaints when nothing changed.
local lastThemeSig
local function themeSig(t)
  local bg, ac, tx, ed = t.bg, t.accent, t.text, t.edge or t.accent
  local sc = t.scanlineColor or bg
  return string.format("%.3f,%.3f,%.3f|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f|%s|%s|%s|%s|%.3f|%d|%s|%.2f|%.3f,%.3f,%.3f|%s",
    bg[1], bg[2], bg[3], ac[1], ac[2], ac[3], tx[1], tx[2], tx[3], ed[1], ed[2], ed[3],
    tostring(t.font or ""), tostring(t.alpha or 0.9), tostring(t.outline ~= false),
    tostring(t.scanlines ~= false), t.scanlineAlpha or 0.28, t.scanlineSpacing or 4,
    tostring(t.scanlineScroll ~= false), t.scanlineSpeed or 2,
    sc[1], sc[2], sc[3], tostring(t.cornerOrnaments ~= false))
end

local hooks = {}

-- Calls fn with the theme now and after every change of theme.
function GN.OnTheme(fn)
  hooks[#hooks + 1] = fn
  fn(GN.Theme())
end

-- Repaints everything with the current theme when it changed (or when `force` is true). Returns nothing.
function GN.ApplyTheme(force)
  local t = GN.Theme()
  local sig = themeSig(t)
  if not force and sig == lastThemeSig then return end
  lastThemeSig = sig
  for _, p in ipairs(plates) do paintPlate(p, t) end
  for _, entry in ipairs(panels) do paintDecorPanel(entry, t) end
  for _, entry in ipairs(texts) do paintText(entry, t) end
  for _, fn in ipairs(hooks) do fn(t) end
end

Kit.Connect({
  id = "GrandNotifier", title = "Grand Notifier",
  Get = function() return GN.db.theme end,
  Set = function(id)
    GN.db.theme = id
    GN.ApplyTheme()
    Kit.Picked(id)
    if GN.RefreshOptions then GN.RefreshOptions() end
  end,
  Store = function() return GN.db end,
  Refresh = function()
    if not GN.db then return end
    GN.ApplyTheme()
    if GN.RefreshOptions then GN.RefreshOptions() end
  end,
})

Kit.RegisterHub("notifier", {
  title = "Grand Notifier",
  order = 40,
  open = function() if GN.OpenOptions then GN.OpenOptions() else GrandNotifier_Toggle() end end,
  store = function() return GN.db end,
  refresh = function() if GN.RefreshOptions then GN.RefreshOptions() end end,
})

-- Concise status summary for the shared /gdebug command.
local function DebugStatus()
  local ver = "?"
  if C_AddOns and C_AddOns.GetAddOnMetadata then
    local ok, v = pcall(C_AddOns.GetAddOnMetadata, "GrandNotifier", "Version")
    if ok and type(v) == "string" and v ~= "" then ver = v end
  end
  local onCount, total = 0, #(GN.defs or {})
  for _, def in ipairs(GN.defs or {}) do
    if GN.Enabled and GN.Enabled(def.key) then onCount = onCount + 1 end
  end
  local db = GN.db
  return {
    string.format("v%s | enabled=%s | theme=%s | alerts=%d/%d | errors=%d",
      ver, db and db.enabled and "on" or "off", tostring(db and db.theme or "?"), onCount, total, #(GN.errors or {})),
    string.format("volume=%d%% | bell=%d%% | matchAll=%s",
      db and db.volume or 0, db and db.bellVolume or 0, Kit.Linked() and "on" or "off"),
  }
end

-- Detailed chat breakdown for /gdebug notifier (passes "targets" through to GN.ReportTargets).
local function DebugDetail(rest)
  if type(rest) == "string" and rest:lower():match("^%s*targets%s*$") then
    if GN.ReportTargets then GN.ReportTargets() end
    return
  end
  local chat = DEFAULT_CHAT_FRAME
  local function say(s)
    if chat and chat.AddMessage then pcall(chat.AddMessage, chat, s) else print(s) end
  end
  local lines = DebugStatus()
  say("|cffd9bf4d[Grand Notifier]|r " .. lines[1])
  say("  " .. lines[2])
  if GN.errors and #GN.errors > 0 then
    for _, e in ipairs(GN.errors) do say("  error: " .. tostring(e)) end
  end
end

Kit.RegisterDebug("notifier", {
  title = "Grand Notifier",
  order = 50,
  aliases = { "not", "gnot" },
  status = DebugStatus,
  detail = DebugDetail,
})

local GOLDEN_BELL = { 0xF6 / 255, 0xBD / 255, 0x2D / 255 }

-- Refreshes the options window/page if currently built.
local function refreshOptions()
  if GN.RefreshOptions then GN.RefreshOptions() end
end

-- True when the bell is currently set to the golden colour preset.
local function isGoldenBell()
  local c = GN.db and GN.db.bellColor
  return type(c) == "table"
    and math.abs((c[1] or 0) - GOLDEN_BELL[1]) < 0.01
    and math.abs((c[2] or 0) - GOLDEN_BELL[2]) < 0.01
    and math.abs((c[3] or 0) - GOLDEN_BELL[3]) < 0.01
end

-- Publishes Grand Notifier's key boolean toggles into the shared GrandThemeLink.settings registry (idempotent on locale change).
local function registerSettings()
  if not Kit.RegisterSettings then return end
  local L = GN.L
  Kit.RegisterSettings("GrandNotifier", {
    {
      id = "notifier.enabled",
      label = L["Notifications Enabled"],
      get = function() return GN.db ~= nil and GN.db.enabled == true end,
      set = function(v)
        if not GN.db then return end
        GN.db.enabled = v and true or false
        refreshOptions()
      end,
      combatSafe = true,
      keywords = "notifier alerts notifications enable disable master",
    },
    {
      id = "notifier.icon",
      label = L["Show Notifier Icon"],
      get = function() return GN.db ~= nil and GN.db.minimap == true end,
      set = function(v)
        if not GN.db then return end
        if GN.SetIconShown then GN.SetIconShown(v and true or false) else GN.db.minimap = v and true or false end
        refreshOptions()
      end,
      combatSafe = true,
      keywords = "notifier icon bell minimap show hide",
    },
    {
      id = "notifier.floatingBell",
      label = L["Icon: Floating bell"],
      get = function() return GN.db ~= nil and GN.db.iconStyle ~= "minimap" end,
      set = function(v)
        if not GN.db then return end
        if GN.SetIconStyle then GN.SetIconStyle(v and "bell" or "minimap") else GN.db.iconStyle = v and "bell" or "minimap" end
        refreshOptions()
      end,
      combatSafe = true,
      keywords = "notifier bell floating minimap icon style",
    },
    {
      id = "notifier.golden",
      label = L["Make Golden"],
      get = isGoldenBell,
      set = function(v)
        if not GN.db then return end
        GN.db.bellColor = v and { GOLDEN_BELL[1], GOLDEN_BELL[2], GOLDEN_BELL[3] } or nil
        if GN.PaintBell then GN.PaintBell() end
        refreshOptions()
      end,
      combatSafe = true,
      keywords = "notifier gold golden bell color theme",
    },
    {
      id = "notifier.hideInvites",
      label = L["Hide the Game's Group and Guild Invite Windows"],
      get = function() return GN.db ~= nil and GN.db.hideInvites == true end,
      set = function(v)
        if not GN.db then return end
        GN.db.hideInvites = v and true or false
        refreshOptions()
      end,
      combatSafe = true,
      keywords = "notifier hide blizzard group guild invite windows popup",
    },
    {
      id = "notifier.unlock",
      label = L["Move Alerts"],
      get = function() return GN.Unlocked ~= nil and GN.Unlocked() or false end,
      set = function(v)
        if GN.SetUnlocked then GN.SetUnlocked(v and true or false) end
        refreshOptions()
      end,
      combatSafe = true,
      keywords = "notifier move unlock lock alerts drag position",
    },
    {
      id = "notifier.matchAll",
      label = L["Match All Grand Addons"],
      get = Kit.Linked,
      set = function(v) Kit.SetLinked(v and true or false); refreshOptions() end,
      combatSafe = true,
      keywords = "notifier theme match all grand addons link sync",
    },
    {
      id = "notifier.hub",
      label = L["Grand Minimap Button"],
      get = Kit.HubShown,
      set = function(v) Kit.SetHubShown(v and true or false); refreshOptions() end,
      combatSafe = true,
      keywords = "notifier minimap button hub icon",
    },
  })
end
if GN.OnLocaleChange then GN.OnLocaleChange(registerSettings) end
registerSettings()
