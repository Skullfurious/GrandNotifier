local _, GN = ...

-- Notification history, the tray that lists it, and the bell icon that opens it.
--
-- The swipe follows patterns used by phone and web notification lists:
--   * the card fades as it is dragged and is dismissed past a distance threshold (Android's
--     SwipeDismissBehavior uses half the width);
--   * a quick flick dismisses from a shorter distance (Sonner uses velocity for this);
--   * the cards below ease into the gap. Once the list is empty, Clear all turns into Undo.
-- Unlike those, a card breaks away while the button is still held once it passes the threshold.

local L = GN.L

local KEEP = 50                                       -- history entries kept per character
local MERGE = 6 * 3600                                -- seconds an entry stays open to more from its group
local WIDTH, HEADER, LIST, FOOTER = 340, 48, 420, 30
local CARD_W, CARD_H, GAP, HEAD_H = 320, 62, 6, 22
local RIP_AT = 150    -- dragged this far, a card breaks off the cursor
local TENSION = 0.25  -- the share of the drag a card holds back as it nears that point
local FLICK = 600     -- released faster than this (pixels a second) it is dismissed
local SLOP = 4        -- movement below this is a click

local tray, icon
local cards, flying, cardPool, heads = {}, {}, {}, {}
local drag            -- the card being held
local removed         -- the last dismissal, for Undo: a list of { entry, index }
local scroll = 0      -- entries scrolled past at the top

-- This character's history, newest last.
local function history()
  local all, me = GN.db.history, GN.Me()
  if type(all[me]) ~= "table" then all[me] = {} end
  return all[me]
end

-- Text that can be saved. Hidden values cannot be kept, so they are replaced. The history keeps finished
-- text, so an entry stays in the language it was written in; only its title follows the language in use.
local function safe(v)
  if GN.Secret(v) then return L["Hidden by the game here"] end
  if type(v) == "string" or type(v) == "number" then return tostring(v) end
end

-- How many entries have not been looked at.
local function unread()
  local n = 0
  for _, entry in ipairs(history()) do
    if entry.new then n = n + 1 end
  end
  return n
end

-- Shows the unread count on the icon.
local function badge()
  if not icon then return end
  local n = unread()
  icon.badge:SetShown(n > 0)
  icon.count:SetShown(n > 0)
  icon.count:SetText(n > 9 and "9+" or n)
end

-- How long ago a time was, in a few characters.
local function age(at)
  local s = time() - at
  if s < 60 then return L["now"] end
  if s < 3600 then return L["%dm"]:format(math.floor(s / 60)) end
  if s < 86400 then return L["%dh"]:format(math.floor(s / 3600)) end
  return L["%dd"]:format(math.floor(s / 86400))
end

-- The day heading an entry belongs under.
local function day(at)
  local d = date("%Y%m%d", at)
  if d == date("%Y%m%d", time()) then return L["Today"] end
  if d == date("%Y%m%d", time() - 86400) then return L["Yesterday"] end
  return L["Earlier"]
end

local function place(card)
  card:ClearAllPoints()
  card:SetPoint("TOPLEFT", tray.body, "TOPLEFT", 10 + card.x, -(HEADER + card.y))
  card:SetAlpha(math.max(0, math.min(1, card.a)))
end

local function release(card)
  card:Hide()
  card.entry = nil
  cardPool[#cardPool + 1] = card
end

local refresh -- defined below

-- Sends a card off sideways. delay staggers Clear all.
local function throw(card, direction, speed, delay)
  cards[card.entry] = nil
  card.v, card.delay = direction * speed, delay or 0
  flying[#flying + 1] = card
end

-- Deletes one entry and throws its card.
local function dismiss(card, direction, speed)
  local list = history()
  for i, entry in ipairs(list) do
    if entry == card.entry then
      table.remove(list, i)
      removed = { { entry = entry, index = i } }
      break
    end
  end
  drag = nil
  GameTooltip:Hide()
  throw(card, direction, speed)
  refresh()
  badge()
end

local function clearAll()
  local list = history()
  if #list == 0 then return end
  removed = {}
  for i, entry in ipairs(list) do removed[i] = { entry = entry, index = i } end
  local shown = {}
  for _, card in pairs(cards) do shown[#shown + 1] = card end
  table.sort(shown, function(a, b) return a.y < b.y end)
  drag = nil
  for i, card in ipairs(shown) do throw(card, 1, 500, (i - 1) * 0.04) end
  for i = #list, 1, -1 do list[i] = nil end
  refresh()
  badge()
end

local function undo()
  if not removed then return end
  local list = history()
  for _, r in ipairs(removed) do
    table.insert(list, math.min(r.index, #list + 1), r.entry)
  end
  removed = nil
  while #list > KEEP do table.remove(list, 1) end
  refresh()
  badge()
end

-- The pointer's horizontal position in the tray's own units.
local function cursorX()
  local x = GetCursorPosition()
  return x / tray:GetEffectiveScale()
end

local function press(card, button)
  if button ~= "LeftButton" or drag then return end
  local x = cursorX()
  drag = { card = card, start = x, samples = { { t = GetTime(), x = x } } }
  card:SetFrameLevel(tray:GetFrameLevel() + 20)
end

-- Speed over the last tenth of a second, so a pause before letting go does not count as a flick.
local function velocity(x, now)
  local s = drag.samples
  s[#s + 1] = { t = now, x = x }
  while #s > 2 and now - s[1].t > 0.1 do table.remove(s, 1) end
  local dt = now - s[1].t
  return dt > 0 and (x - s[1].x) / dt or 0
end

-- Moves the held card with the pointer.
local function follow()
  local card = drag.card
  local x = cursorX()
  local dx = x - drag.start
  local v = velocity(x, GetTime())
  if not drag.active and math.abs(dx) > SLOP then
    drag.active = true
    GameTooltip:Hide()
  end
  local direction = dx < 0 and -1 or 1
  if drag.active then
    local progress = math.min(math.abs(dx) / RIP_AT, 1)
    if progress >= 1 then
      card.x = dx * (1 - TENSION)
      dismiss(card, direction, 1400) -- it snaps ahead of the pointer
      return
    end
    card.x = dx * (1 - TENSION * progress)
    card.a = 1 - 0.75 * progress
    place(card)
  end
  if drag.released or not IsMouseButtonDown("LeftButton") then
    if drag.active and math.abs(dx) > 30 and v * direction > FLICK then
      dismiss(card, direction, math.abs(v))
    else
      drag = nil -- it eases back into place
    end
  end
end

-- The title of a notification. It can be gone from the catalogue, since entries are kept.
local function titleOf(def)
  return L[def and def.title or "Notification"]
end

-- Builds the look of a card.
local function drawCard(parent)
  local card = CreateFrame("Frame", nil, parent)
  card:SetSize(CARD_W, CARD_H)
  GN.Plate(card, 7, 3, false, 0.45, "trayOpacity")
  local lift = card:CreateTexture(nil, "BORDER", nil, -1) -- lightens the card against the panel
  lift:SetAllPoints()
  lift:SetColorTexture(1, 1, 1, 0.05)
  card.stripe = card:CreateTexture(nil, "ARTWORK") -- marks an unread card
  card.stripe:SetPoint("TOPLEFT")
  card.stripe:SetPoint("BOTTOMLEFT")
  card.stripe:SetWidth(3)
  card.icon = card:CreateTexture(nil, "ARTWORK")
  card.icon:SetPoint("LEFT", 10, 0)
  card.icon:SetSize(36, 36)
  card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- One line of card text.
  local function text(role, size, y, width)
    local fs = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    GN.Text(fs, role, size)
    fs:SetPoint("TOPLEFT", 56, y)
    fs:SetWidth(width)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
  end
  card.title = text("accent", 10, -8, 200)
  card.who = text("text", 13, -23, 256)
  card.text = text("text", 11, -42, 256)
  card.age = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  card.age:SetPoint("TOPRIGHT", -8, -8)
  return card
end

local function newCard()
  local card = table.remove(cardPool)
  if card then return card end
  card = drawCard(tray.body)
  card:EnableMouse(true)
  card:SetScript("OnMouseDown", GN.Guard("card press", press))
  card:SetScript("OnMouseUp", function(self)
    if drag and drag.card == self then drag.released = true end
  end)
  card:SetScript("OnEnter", GN.Guard("card hover", function(self)
    local entry = self.entry
    if drag or not entry then return end
    local def = GN.byKey[entry.key]
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(titleOf(def), 1, 1, 1)
    if entry.who then GameTooltip:AddLine(entry.who, 1, 0.82, 0, true) end
    if entry.text then GameTooltip:AddLine(entry.text, 0.9, 0.9, 0.9, true) end
    GameTooltip:AddLine(L["Swipe left or right to remove"], 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end))
  card:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return card
end

local function fill(card, entry)
  local def = GN.byKey[entry.key]
  card.entry = entry
  local title = titleOf(def)
  card.title:SetText((entry.count or 1) > 1 and (title .. " (" .. entry.count .. ")") or title)
  card.who:SetText(entry.who or "")
  card.text:SetText(entry.text or "")
  card.age:SetText(age(entry.at or time()))
  card.icon:SetTexture(entry.icon or "Interface\\Icons\\INV_Misc_Bell_01")
  local color = { 0.6, 0.6, 0.6 }
  for _, c in ipairs(GN.CATEGORIES) do
    if def and c.key == def.category then color = c.color end
  end
  card.stripe:SetColorTexture(color[1], color[2], color[3], 1)
  card.stripe:SetShown(entry.new == true)
end

-- Lays out the entries that fit, newest first, under day headings. Cards ease to their new places.
function refresh()
  if not (tray and tray:IsShown()) then return end
  local list = history()
  scroll = math.max(0, math.min(scroll, #list - 1))
  local used, y, heading, shownHeads, shown = {}, 0, nil, 0, 0
  for i = #list - scroll, 1, -1 do
    local entry = list[i]
    local label = day(entry.at or time())
    local need = CARD_H + (label ~= heading and HEAD_H or 0)
    if y + need > LIST then break end
    if label ~= heading then
      heading, shownHeads = label, shownHeads + 1
      local head = heads[shownHeads]
      if not head then
        head = tray.body:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        GN.Text(head, "accent", 11)
        heads[shownHeads] = head
      end
      head:ClearAllPoints()
      head:SetPoint("TOPLEFT", 14, -(HEADER + y + 4))
      head:SetText(label)
      head:Show()
      y = y + HEAD_H
    end
    local card = cards[entry]
    if not card then
      card = newCard()
      card.x, card.y, card.a = 0, y, 0 -- fades in where it belongs
      card:SetFrameLevel(tray.body:GetFrameLevel() + 2)
      cards[entry] = card
      fill(card, entry)
      place(card)
      card:Show()
    else
      fill(card, entry)
    end
    card.target = y
    used[entry] = true
    y = y + CARD_H + GAP
    shown = shown + 1
  end
  for i = shownHeads + 1, #heads do heads[i]:Hide() end
  for entry, card in pairs(cards) do
    if not used[entry] then
      cards[entry] = nil
      release(card)
    end
  end
  tray.empty:SetShown(#list == 0)
  local below = #list - scroll - shown
  tray.more:SetText(below > 0 and L["%d older: scroll down"]:format(below) or "")
  tray.clear:SetText(#list > 0 and L["Clear all"] or L["Undo"])
  GN.Fit(tray.clear:GetFontString(), 68)
  tray.clear:SetShown(#list > 0 or removed ~= nil)
end
GN.OnLocaleChange(refresh)

-- The opening animation of Grand Compass HUD's XP tooltip: slide out and fade in, grow to full height,
-- and draw the border from the middles. Its timings are used when the compass has saved its own.
local TIMING = { slideDur = 0.7, slideDist = 24, growDur = 0.5, linesDur = 0.5 }
local opening -- seconds since the tray opened, or nil when it is at rest

local function timing(key)
  local db = GrandCompassHUDDB
  local v = type(db) == "table" and type(db.tipP) == "table" and db.tipP[key]
  return type(v) == "number" and v > 0 and v or TIMING[key]
end

local function clamp(x) return math.max(0, math.min(1, x)) end

local function easeOutExpo(x)
  x = clamp(x)
  return x >= 1 and 1 or 1 - 2 ^ (-10 * x)
end

local function easeInOutExpo(x)
  x = clamp(x)
  if x == 0 or x == 1 then return x end
  if x < 0.5 then return 2 ^ (20 * x - 10) / 2 end
  return (2 - 2 ^ (10 - 20 * x)) / 2
end

-- Draws the tray as it is t seconds after opening.
local function reveal(t)
  local full = HEADER + LIST + FOOTER
  local grow = 1 - (1 - clamp(t / timing("growDur"))) ^ 3
  local slide = (1 - easeOutExpo(t / timing("slideDur"))) * timing("slideDist")
  local done = t >= math.max(timing("slideDur"), timing("growDur"), timing("linesDur") + 0.05)
  local p = tray.place
  tray:SetAlpha(clamp(t / (timing("slideDur") * 0.5)))
  tray:SetHeight(math.max(2, math.floor(full * grow + 0.5)))
  if p then -- starts nearer the icon and moves away from it
    tray:ClearAllPoints()
    tray:SetPoint(p[1], p[2], p[3], p[4], p[5] - p[6] * slide)
  end
  GN.DrawPlate(tray.plate, easeInOutExpo((t - 0.05) / timing("linesDur")))
  -- Cards can be swiped out past the edges, so the content is only clipped while it opens.
  if tray.clip.SetClipsChildren then tray.clip:SetClipsChildren(not done) end
  opening = not done and t or nil
end

-- Starts the animation, or shows the tray at rest when the compass has animations switched off.
local function open()
  local db = GrandCompassHUDDB
  reveal(type(db) == "table" and db.tipAnim == false and 60 or 0)
end

local function animate(_, elapsed)
  local dt = math.min(elapsed, 0.05)
  if opening then reveal(opening + dt) end
  local k = 1 - math.exp(-18 * dt) -- settles in about a fifth of a second
  if drag then follow() end
  for _, card in pairs(cards) do
    if not (drag and drag.card == card and drag.active) then
      card.x = card.x + (0 - card.x) * k
      card.a = card.a + (1 - card.a) * k
      card.y = card.y + (card.target - card.y) * k
      place(card)
    end
  end
  for i = #flying, 1, -1 do
    local card = flying[i]
    if card.delay > 0 then
      card.delay = card.delay - dt
    else
      card.v = card.v + (card.v < 0 and -5000 or 5000) * dt
      card.x = card.x + card.v * dt
      card.a = card.a - 5 * dt
      place(card)
      if card.a <= 0 then
        table.remove(flying, i)
        release(card)
      end
    end
  end
end

-- Closing marks everything as seen.
local function closed()
  drag, removed, scroll = nil, nil, 0
  for entry, card in pairs(cards) do
    cards[entry] = nil
    release(card)
  end
  for i = #flying, 1, -1 do release(table.remove(flying, i)) end
  for _, entry in ipairs(history()) do entry.new = nil end
  badge()
end

local function build()
  tray = CreateFrame("Frame", "GrandNotifierTray", UIParent)
  tray:SetSize(WIDTH, HEADER + LIST + FOOTER)
  tray:SetFrameStrata("DIALOG")
  tray:SetToplevel(true)
  tray:SetClampedToScreen(true)
  tray:EnableMouse(true)
  tray:EnableMouseWheel(true)
  tray:Hide()
  tray.plate = GN.Plate(tray, 18, 14, true, nil, "trayOpacity")
  tray.clip = CreateFrame("Frame", nil, tray)
  tray.clip:SetAllPoints()
  local body = CreateFrame("Frame", nil, tray.clip) -- fixed size, so growing uncovers it without squashing
  body:SetSize(WIDTH, HEADER + LIST + FOOTER)
  body:SetPoint("TOPLEFT")
  tray.body = body
  tray:SetClampRectInsets(-18, 18, 14, -14) -- keeps the line ends on screen too
  -- A rule under the header that fades at both ends.
  local rule = CreateFrame("Frame", nil, body)
  rule:SetPoint("TOPLEFT", 60, -HEADER + 3)
  rule:SetPoint("TOPRIGHT", -60, -HEADER + 3)
  rule:SetHeight(1)
  GN.Rule(rule, 46)
  local title = body:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  GN.Text(title, "accent", 16)
  title:SetPoint("TOPLEFT", 14, -16)
  GN.LocText(title, "Notifications")

  local close = CreateFrame("Button", nil, body, "UIPanelCloseButton")
  close:SetScript("OnClick", function() tray:Hide() end) -- the template would hide only body
  close:SetPoint("TOPRIGHT", -6, -11)
  tray.clear = CreateFrame("Button", nil, body, "UIPanelButtonTemplate") -- refresh writes its label
  tray.clear:SetSize(80, 22)
  tray.clear:SetScript("OnClick", GN.Guard("tray clear", function()
    if #history() > 0 then clearAll() else undo() end
  end))
  tray.clear:SetPoint("TOPRIGHT", -40, -16)
  tray.more = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  tray.more:SetPoint("BOTTOMLEFT", 18, 12)
  tray.empty = body:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
  tray.empty:SetPoint("CENTER", 0, 0)
  GN.LocText(tray.empty, "All caught up")

  tray:SetScript("OnMouseWheel", GN.Guard("tray scroll", function(_, delta)
    if drag then return end
    scroll = scroll - delta
    refresh()
  end))
  tray:SetScript("OnUpdate", GN.Guard("tray animation", animate))
  tray:SetScript("OnHide", GN.Guard("tray close", closed))
  tinsert(UISpecialFrames, "GrandNotifierTray") -- Esc closes it
  if GN.ThemeKit and GN.ThemeKit.RegisterWeatherBox then
    GN.ThemeKit.RegisterWeatherBox("notifier.tray", tray, { insetX = 4, topOffset = 0, priority = 60 })
  end
end

-- Opens the tray beside the icon, towards the middle of the screen.
local function anchor()
  tray:ClearAllPoints()
  local x, y
  if icon then x, y = icon:GetCenter() end
  tray.place = nil
  tray.body:ClearAllPoints()
  tray.body:SetPoint("TOPLEFT")
  if not x then
    tray:SetPoint("CENTER")
    return
  end
  local scale = icon:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local right = x * scale > UIParent:GetWidth() / 2
  local top = y * scale > UIParent:GetHeight() / 2
  local side = right and "RIGHT" or "LEFT"
  -- point, frame, its point, x, y (clear of the line ends), and which way is away from the icon
  tray.place = { (top and "TOP" or "BOTTOM") .. side, icon, (top and "BOTTOM" or "TOP") .. side, 0, top and -18 or 18, top and 1 or -1 }
  tray:SetPoint(unpack(tray.place, 1, 5))
  -- Held by the edge that stays still, so a tray opening upwards is uncovered from the bottom.
  tray.body:ClearAllPoints()
  tray.body:SetPoint(top and "TOPLEFT" or "BOTTOMLEFT")
end

-- Opens or closes the list of recent notifications.
function GN.ToggleTray()
  if not GN.db then return end
  if not tray then build() end
  if tray:IsShown() then
    tray:Hide()
    return
  end
  anchor()
  tray:Show()
  GN.ApplyTheme()
  refresh()
  open()
end

-- Adds a raised notification to the history. who and text may be hidden values. An entry of the same
-- group from the last few hours is updated and moved to the top instead, with its count raised.
function GN.Record(key, who, text, image, group)
  if not GN.db then return end
  local list = history()
  local entry
  for i = #list, 1, -1 do
    local old = list[i]
    if group and old.group == group and time() - (old.at or 0) < MERGE then entry = table.remove(list, i) break end
  end
  if entry then
    entry.who, entry.text, entry.icon = safe(who), safe(text), image
    entry.at, entry.new, entry.count = time(), true, (entry.count or 1) + 1
  else
    entry = { key = key, group = group, count = 1, who = safe(who), text = safe(text), icon = image, at = time(), new = true }
    if scroll > 0 then scroll = scroll + 1 end -- keep the view still while reading older entries
  end
  list[#list + 1] = entry
  while #list > KEEP do table.remove(list, 1) end
  GN.RingBell()
  refresh()
  badge()
end

-- The icon ----------------------------------------------------------------
-- Two buttons share the work: a floating bell that stays off the minimap, where button collectors do not
-- look for it, and an ordinary minimap button. GN.db.iconStyle picks one.

local buttons = {} -- bell and minimap
local sampleBells = {} -- bells drawn in previews

-- The bell's colour: the player's own choice, else the theme's accent.
function GN.BellColor()
  local c = GN.db.bellColor or GN.Theme().accent
  return c[1], c[2], c[3]
end

-- Colours both bells.
function GN.PaintBell()
  for _, b in pairs(buttons) do b.art:SetVertexColor(GN.BellColor()) end
  for _, art in ipairs(sampleBells) do art:SetVertexColor(GN.BellColor()) end
end

local MEDIA = "Interface\\AddOns\\GrandNotifier\\media\\"
-- Each sheet holds 24 frames, 8 to a row, in 64 pixel cells of a 512 x 256 texture.
local RING, SHINE = MEDIA .. "bell_ring.tga", MEDIA .. "bell_shine.tga"
local FRAMES, PER_SECOND = 24, 24

local function setFrame(art, index)
  local col, row = index % 8, math.floor(index / 8)
  art:SetTexCoord(col / 8, (col + 1) / 8, row / 4, (row + 1) / 4)
end

local REST = 6 -- the frame of the idle shine the bell rests on, and where its loop starts

-- A still picture of the tray with a few made-up cards and the bell, for the setup window. It has its own
-- frames, so the real history is neither shown nor changed. Returns it.
function GN.SampleTray(parent, height)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(WIDTH, height)
  GN.Plate(f, 18, 14, true, nil, "trayOpacity")
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  GN.Text(title, "accent", 16)
  title:SetPoint("TOPLEFT", 14, -16)
  GN.LocText(title, "Notifications")
  local bell = f:CreateTexture(nil, "ARTWORK")
  bell:SetSize(36, 36)
  bell:SetPoint("TOPRIGHT", -12, -6)
  bell:SetTexture(SHINE)
  setFrame(bell, REST)
  bell:SetVertexColor(GN.BellColor())
  sampleBells[#sampleBells + 1] = bell
  local rule = CreateFrame("Frame", nil, f)
  rule:SetPoint("TOPLEFT", 60, -HEADER + 3)
  rule:SetPoint("TOPRIGHT", -60, -HEADER + 3)
  rule:SetHeight(1)
  GN.Rule(rule, 46)
  local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  GN.Text(head, "accent", 11)
  head:SetPoint("TOPLEFT", 14, -(HEADER + 4))
  GN.LocText(head, "Today")
  local shown = {}
  -- Fills the cards, building them the first time.
  local function draw()
    local entries = {
      { key = "auctionSold", who = L["Linen Cloth"], text = L["About 1s 90c after the cut"], new = true },
      { key = "whisper", who = L["Somebody"], text = L["Are you still selling that?"], new = true },
      { key = "mail", who = L["You've got mail!"], text = L["From a friend"] },
    }
    for i, entry in ipairs(entries) do
      for _, c in ipairs(GN.CATEGORIES) do
        if c.key == GN.byKey[entry.key].category then entry.icon = c.icon end
      end
      local card = shown[i]
      if not card then
        card = drawCard(f)
        card:SetPoint("TOPLEFT", 10, -(HEADER + HEAD_H + (i - 1) * (CARD_H + GAP)))
        shown[i] = card
      end
      fill(card, entry)
    end
  end
  draw()
  GN.OnLocaleChange(draw)
  return f
end

local animator = CreateFrame("Frame")
-- playing is the sheet in motion, first the frame it started at, shown the frame last reached (not wrapped).
local playing, first, shown, elapsedTime = nil, 0, 0, 0
local hovering = false
animator:Hide()

local function rest()
  if icon then
    icon.art:SetTexture(SHINE)
    setFrame(icon.art, REST)
  end
  playing = nil
  animator:Hide()
end

local function play(sheet, from)
  if not (icon and icon:IsShown()) then return end
  playing, first, shown, elapsedTime = sheet, from, from, 0
  icon.art:SetTexture(sheet)
  setFrame(icon.art, from)
  animator:Show()
end

animator:SetScript("OnUpdate", function(_, elapsed)
  if not icon then return rest() end
  elapsedTime = elapsedTime + elapsed
  local at = first + math.floor(elapsedTime * PER_SECOND)
  if playing == RING then
    -- The swing ends lit like frame 0 of the shine, which then carries the light on to the resting frame.
    if at >= FRAMES then return play(SHINE, 0) end
  else
    -- The shine loops while the pointer is on the bell, and stops the next time it passes the resting frame.
    local passed = math.floor((at - REST) / FRAMES) > math.floor((shown - REST) / FRAMES)
    if passed and not hovering then return rest() end
    shown = at
  end
  setFrame(icon.art, at % FRAMES)
end)

-- Swings the bell once. A swing already under way is left to finish.
function GN.RingBell()
  if playing ~= RING then play(RING, 0) end
end

-- Puts the icon where it was left.
local function placeIcon()
  local key = GN.db.iconStyle == "minimap" and "icon" or "bell"
  local free = GN.db[key]
  if type(free) ~= "table" or type(free.x) ~= "number" or type(free.y) ~= "number" then free = nil end
  local onRing = key == "icon" and not free and Minimap
  icon:SetParent(onRing and Minimap or UIParent)
  icon:SetFrameStrata("MEDIUM")
  icon:SetFrameLevel(8)
  icon:ClearAllPoints()
  if free and type(free.point) == "string" then
    icon:SetPoint(free.point, UIParent, free.point, free.x, free.y)
  elseif free then
    local scale = icon:GetScale()
    icon:SetPoint("CENTER", UIParent, "BOTTOMLEFT", free.x / scale, free.y / scale)
  elseif onRing then
    local angle = math.rad(GN.db.minimapAngle)
    local radius = Minimap:GetWidth() / 2 + 5
    icon:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
  else
    icon:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -40)
  end
end

-- While dragging: the minimap button sticks to the ring when near it. The bell goes where you put it.
local function dragIcon()
  local x, y = GetCursorPosition()
  if GN.db.iconStyle == "minimap" and Minimap then
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = Minimap:GetCenter()
    local dx, dy = x / scale - cx, y / scale - cy
    if math.sqrt(dx * dx + dy * dy) < Minimap:GetWidth() / 2 + 30 then
      GN.db.icon = nil
      GN.db.minimapAngle = math.deg(math.atan2(dy, dx))
      placeIcon()
      return
    end
  end
  local scale = UIParent:GetEffectiveScale()
  GN.db[GN.db.iconStyle == "minimap" and "icon" or "bell"] = { x = x / scale, y = y / scale }
  placeIcon()
end

-- Shows or hides the icon.
function GN.SetIconShown(shown)
  GN.db.minimap = shown
  if icon then icon:SetShown(shown) end
end

-- Registers whichever bell button is currently active as a curved dome weather box so snow drapes over its crown and shoulders.
local function registerBellWeather()
  if not (icon and GN.ThemeKit and GN.ThemeKit.RegisterWeatherBox) then return end
  if GN.db and GN.db.iconStyle == "minimap" then
    icon._weatherShape = "dome"
    icon._weatherDomeDrop = 7
    GN.ThemeKit.RegisterWeatherBox("notifier.bell", icon, { insetX = 4, topOffset = -4, priority = 85, shape = "dome", domeDrop = 7 })
  else
    icon._weatherShape = "dome"
    icon._weatherDomeDrop = 9
    GN.ThemeKit.RegisterWeatherBox("notifier.bell", icon, { insetX = 13, topOffset = -12, priority = 85, shape = "dome", domeDrop = 9 })
  end
end

-- Switches between "bell" and "minimap".
function GN.SetIconStyle(style)
  GN.db.iconStyle = style
  if not icon then return end
  if tray then tray:Hide() end
  hovering = false
  rest()
  icon:Hide()
  icon = style == "minimap" and buttons.minimap or buttons.bell
  placeIcon()
  rest()
  icon:SetShown(GN.db.minimap)
  badge()
  registerBellWeather()
end

-- The addon menu's click handler: left for notifications, right for settings.
function GrandNotifier_Click(_, button)
  if button == "RightButton" then
    GrandNotifier_Toggle()
  else
    GN.ToggleTray()
  end
end

-- What both buttons have: the unread count, clicks, dragging and the tooltip.
local function finish(b, badgeX, badgeY, hint)
  b:SetClampedToScreen(true)
  b.badge = b:CreateTexture(nil, "OVERLAY", nil, 2)
  b.badge:SetSize(13, 13)
  b.badge:SetPoint("CENTER", b, "TOPRIGHT", badgeX, badgeY)
  b.badge:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") -- a white disc
  b.badge:SetVertexColor(0.85, 0.12, 0.10)
  b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.count:SetDrawLayer("OVERLAY", 3)
  b.count:SetPoint("CENTER", b.badge)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnClick", GN.Guard("icon click", function(...)
    play(RING, 0) -- every click swings it afresh, even in the middle of a swing
    if GN.ThemeKit and GN.ThemeKit.ShakeWeatherBox then
      GN.ThemeKit.ShakeWeatherBox("notifier.bell", 1.5)
    end
    GN.Sound(GN.db.bellSound, GN.db.bellVolume)
    GrandNotifier_Click(...)
  end))
  b:SetScript("OnDragStart", function(self)
    GameTooltip:Hide()
    self:SetScript("OnUpdate", GN.Guard("icon drag", dragIcon))
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    hovering = true
    if not playing then play(SHINE, REST) end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Grand Notifier", 1, 1, 1)
    GameTooltip:AddLine(L["Left-click: recent notifications"], 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L["Right-click: settings"], 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L[hint], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function()
    hovering = false
    GameTooltip:Hide()
  end)
  b.art:SetTexture(SHINE)
  setFrame(b.art, REST)
  GN.OnTheme(GN.PaintBell)
  b:Hide()
end

-- Lists the floating bell in the game's Edit Mode, where it can be moved and resized. One position and
-- size serve every layout.
local function editMode(bell)
  local lib = LibStub and LibStub("LibEditMode", true)
  if not (lib and EditModeManagerFrame) then return end
  local moved = GN.Guard("edit mode move", function(_, _, point, x, y)
    GN.db.bell = { point = point, x = x, y = y }
  end)
  local size = {
    kind = lib.SettingType.Slider, default = 100, minValue = 50, maxValue = 200, valueStep = 5,
    get = function() return GN.db.bellSize end,
    set = function(_, value)
      GN.db.bellSize = value
      bell:SetScale(value / 100)
    end,
  }
  -- Adding a frame again only replaces what is stored for it, its name included.
  local function name()
    size.name = L["Size"]
    lib:AddFrame(bell, moved, { point = "TOPRIGHT", x = -260, y = -40 }, L["Grand Notifier bell"])
  end
  name()
  lib:AddFrameSettings(bell, { size })
  GN.OnLocaleChange(GN.Guard("edit mode name", name))
end

-- The client writes some names as a code that only works until you log out ("|K"). Old ones are replaced.
GN.On("PLAYER_LOGIN", function()
  for _, entry in ipairs(history()) do
    for _, field in ipairs({ "who", "text" }) do
      if type(entry[field]) == "string" and entry[field]:find("|K", 1, true) then entry[field] = L["Name not kept"] end
    end
  end
end)

GN.On("PLAYER_LOGIN", function()
  local bell = CreateFrame("Button", "GrandNotifierBell", UIParent)
  bell:SetSize(52, 52)
  bell.art = bell:CreateTexture(nil, "ARTWORK")
  bell.art:SetAllPoints()
  finish(bell, -11, -10, "Drag: move it anywhere.")
  buttons.bell = bell
  bell:SetScale(GN.db.bellSize / 100)
  GN.Guard("edit mode", editMode)(bell)

  local b = CreateFrame("Button", "GrandNotifierIcon", UIParent)
  b:SetSize(31, 31)
  -- Sizes and offsets are those of LibDBIcon, which most addons' minimap buttons use.
  local modern = AddonCompartmentFrame ~= nil
  local back = b:CreateTexture(nil, "BACKGROUND")
  back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  back:SetSize(modern and 24 or 20, modern and 24 or 20)
  if modern then back:SetPoint("CENTER") else back:SetPoint("TOPLEFT", 7, -5) end
  b.art = b:CreateTexture(nil, "ARTWORK")
  b.art:SetSize(27, 27)
  b.art:SetPoint("CENTER", back)
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  ring:SetSize(modern and 50 or 53, modern and 50 or 53)
  ring:SetPoint("TOPLEFT")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  finish(b, -6, -6, "Drag: move anywhere. Drop on the minimap to reattach.")
  buttons.minimap = b

  GN.PaintBell()
  icon = buttons.bell
  GN.SetIconStyle(GN.db.iconStyle)
end)
