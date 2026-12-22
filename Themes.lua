local _, GN = ...

-- Colour themes for the alerts on screen. The palettes are the ones from the author's compass addon (Grand Compass HUD).
-- "Match compass" reads the compass's saved colours and font and never writes to them.

local ARIAL, MORPHEUS = "Fonts\\ARIALN.TTF", "Fonts\\MORPHEUS.ttf"

-- A colour from a six digit hex string.
local function hex(h)
  return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end

-- A theme: bg (plate), accent (titles and corner pieces), text, and optionally edge (hairlines, else the
-- accent), font, alpha and outline.
local function theme(bg, accent, text, extra)
  local t = { bg = bg, accent = accent, text = text }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end

local FACTION = {
  Alliance = theme({ 0.05, 0.09, 0.18 }, { 0.96, 0.78, 0.30 }, { 0.92, 0.94, 0.98 }),
  Horde = theme({ 0.16, 0.05, 0.05 }, { 0.95, 0.72, 0.25 }, { 0.96, 0.91, 0.88 }),
  Neutral = theme({ 0.08, 0.08, 0.10 }, { 1.00, 0.82, 0.00 }, { 0.95, 0.95, 0.95 }),
}

local THEMES = {
  ["Dark"] = theme({ 0.05, 0.05, 0.05 }, { 0.92, 0.92, 0.92 }, { 0.80, 0.80, 0.80 }),
  ["High Contrast"] = theme({ 0, 0, 0 }, { 1.00, 0.90, 0.00 }, { 1, 1, 1 }, { alpha = 1 }),
  ["Assassins"] = theme({ 0.95, 0.94, 0.89 }, { 0.10, 0.20, 0.45 }, { 0.12, 0.12, 0.16 }, { outline = false }),
  ["Alliance"] = theme({ 0.04, 0.10, 0.25 }, { 1.00, 0.82, 0.20 }, { 0.90, 0.93, 1.00 }),
  ["Horde"] = theme({ 0.25, 0.04, 0.04 }, { 0.96, 0.32, 0.24 }, { 0.95, 0.85, 0.80 }),
  ["UNSC"] = theme({ 0.08, 0.10, 0.07 }, { 1.00, 0.72, 0.15 }, { 0.78, 0.85, 0.70 }, { font = ARIAL }),
  ["Nordic"] = theme({ 0.12, 0.15, 0.18 }, { 0.55, 0.70, 0.78 }, { 0.82, 0.87, 0.90 }, { font = ARIAL }),
  ["Azeroth"] = theme({ 0.28, 0.20, 0.10 }, { 1.00, 0.82, 0.00 }, { 0.95, 0.88, 0.70 }, { font = MORPHEUS }),
  ["Pink"] = theme({ 0.35, 0.10, 0.25 }, { 1.00, 0.50, 0.75 }, { 1.00, 0.90, 0.95 }),
  ["Tactical"] = theme({ 0.04, 0.12, 0.05 }, { 0.30, 1.00, 0.30 }, { 0.70, 1.00, 0.70 }, { font = ARIAL }),
  ["Frost"] = theme({ 0.05, 0.12, 0.20 }, { 0.45, 0.80, 1.00 }, { 0.85, 0.95, 1.00 }),
  ["Ember"] = theme({ 0.18, 0.06, 0.02 }, { 1.00, 0.55, 0.15 }, { 1.00, 0.90, 0.80 }),
  ["Catppuccin"] = theme({ 0.118, 0.118, 0.180 }, { 0.796, 0.651, 0.969 }, { 0.804, 0.839, 0.957 }),
  ["Tokyo Night"] = theme({ 0.102, 0.106, 0.149 }, { 0.478, 0.635, 0.969 }, { 0.753, 0.792, 0.961 }),
  ["Rose Pine"] = theme(hex("191724"), hex("f6c177"), hex("e0def4")),
  ["Gruvbox"] = theme(hex("282828"), hex("fe8019"), hex("ebdbb2")),
  ["Dracula"] = theme(hex("282a36"), hex("bd93f9"), hex("f8f8f2")),
  ["Kanagawa"] = theme(hex("1f1f28"), hex("e6c384"), hex("dcd7ba"), { font = ARIAL }),
  ["Everforest"] = theme(hex("2d353b"), hex("a7c080"), hex("d3c6aa")),
  ["Synthwave"] = theme(hex("140a2a"), hex("ff2e97"), hex("c8f4ff")),
}

GN.THEME_NAMES = { "Match compass", "Default", "Dark", "High Contrast", "Assassins", "Alliance", "Horde", "UNSC",
  "Nordic", "Azeroth", "Pink", "Tactical", "Frost", "Ember", "Catppuccin", "Tokyo Night", "Rose Pine", "Gruvbox",
  "Dracula", "Kanagawa", "Everforest", "Synthwave" }

-- True when c looks like a saved colour.
local function colour(c)
  return type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number"
end

-- The compass's current look, or nil when it is not installed or its settings are not readable.
local function compass()
  local db = GrandCompassHUDDB or CHUDDB -- CHUDDB: its name before the rename
  if type(db) ~= "table" then return end
  local bg = db.bgMode == "solid" and db.bgSolid or db.bgCenter
  if not (colour(bg) and colour(db.cardinalColor) and colour(db.textColor)) then return end
  local font = type(db.fontPath) == "string" and db.fontPath ~= "" and db.fontPath or nil
  local edge = colour(db.edgeColor) and db.edgeColor or nil
  return theme(bg, db.cardinalColor, db.textColor, { font = font, edge = edge })
end

-- The theme in use. "Default", and "Match compass" without a compass, follow your faction.
function GN.Theme()
  local name = GN.db.theme
  local t = name == "Match compass" and compass() or THEMES[name]
  return t or FACTION[GN.Call(UnitFactionGroup, "player") or "Neutral"] or FACTION.Neutral
end

local plates, texts = {}, {}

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
  for _, tex in ipairs(p.corners) do tex:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.9) end
end

local function paintText(entry, t)
  local fs, role = entry.fs, entry.role
  local flags = role == "plain" and "OUTLINE" or "" -- an outline crowds small text on themed plates
  if fs:SetFont(t.font or STANDARD_TEXT_FONT, entry.size, flags) == false then
    fs:SetFont(STANDARD_TEXT_FONT, entry.size, flags)
  end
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
  local p = { lines = {}, corners = {}, strength = strength or 1, opacity = opacity }
  p.fill = frame:CreateTexture(nil, "BACKGROUND")
  p.fill:SetAllPoints()
  for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local horizontal = side == "TOP" or side == "BOTTOM"
    p.lines[#p.lines + 1] = hairline(frame, side, 1, horizontal and reachX or reachY, 0, 0.9, "BORDER")
    if corners and horizontal then
      p.lines[#p.lines + 1] = hairline(frame, side, 4, reachX, 1.5, 0.18, "BORDER")
    end
  end
  if corners then
    for _, point in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
      local x = point:find("LEFT") and 4 or -4
      local y = point:find("TOP") and -4 or 4
      for _, size in ipairs({ { 9, 1.5 }, { 1.5, 9 } }) do
        local tex = frame:CreateTexture(nil, "ARTWORK")
        tex:SetPoint(point, x, y)
        tex:SetSize(size[1], size[2])
        p.corners[#p.corners + 1] = tex
      end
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
  for _, tex in ipairs(p.corners) do tex:SetAlpha(ends) end
end

-- A single hairline along the top of frame that fades out reach pixels past each end. Returns nothing.
function GN.Rule(frame, reach)
  local p = { lines = { hairline(frame, "TOP", 1, reach, 0, 0.6, "ARTWORK") }, corners = {}, strength = 1 }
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
  return string.format("%.3f,%.3f,%.3f|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f|%s|%s|%s",
    bg[1], bg[2], bg[3], ac[1], ac[2], ac[3], tx[1], tx[2], tx[3], ed[1], ed[2], ed[3],
    tostring(t.font or ""), tostring(t.alpha or 0.9), tostring(t.outline ~= false))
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
  for _, entry in ipairs(texts) do paintText(entry, t) end
  for _, fn in ipairs(hooks) do fn(t) end
end
