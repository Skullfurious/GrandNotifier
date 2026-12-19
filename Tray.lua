local _, GN = ...

-- Notification history, the tray that lists it, and the bell icon that opens it.
--
-- The swipe follows patterns used by phone and web notification lists:
--   * the card fades as it is dragged and is dismissed past a distance threshold (Android's
--     SwipeDismissBehavior uses half the width);
--   * a quick flick dismisses from a shorter distance (Sonner uses velocity for this);
--   * the cards below ease into the gap, and Undo brings the last removal back.
-- Unlike those, a card breaks away while the button is still held once it passes the threshold.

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

-- Text that can be saved. Hidden values cannot be kept, so they are replaced.
local function safe(v)
  if GN.Secret(v) then return "Hidden by the game here" end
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
  if s < 60 then return "now" end
  if s < 3600 then return math.floor(s / 60) .. "m" end
  if s < 86400 then return math.floor(s / 3600) .. "h" end
  return math.floor(s / 86400) .. "d"
end

-- The day heading an entry belongs under.
local function day(at)
  local d = date("%Y%m%d", at)
  if d == date("%Y%m%d", time()) then return "Today" end
  if d == date("%Y%m%d", time() - 86400) then return "Yesterday" end
  return "Earlier"
end

local function place(card)
  card:ClearAllPoints()
  card:SetPoint("TOPLEFT", tray, "TOPLEFT", 10 + card.x, -(HEADER + card.y))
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

local function newCard()
  local card = table.remove(cardPool)
  if card then return card end
  card = CreateFrame("Frame", nil, tray)
  card:SetSize(CARD_W, CARD_H)
  GN.Plate(card, 7, 3, false, 0.45)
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
    GameTooltip:SetText(def and def.title or "Notification", 1, 1, 1)
    if entry.who then GameTooltip:AddLine(entry.who, 1, 0.82, 0, true) end
    if entry.text then GameTooltip:AddLine(entry.text, 0.9, 0.9, 0.9, true) end
    GameTooltip:AddLine("Swipe left or right to remove", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end))
  card:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return card
end

local function fill(card, entry)
  local def = GN.byKey[entry.key]
  card.entry = entry
  local title = def and def.title or "Notification"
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
        head = tray:CreateFontString(nil, "OVERLAY", "GameFontNormal")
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
      card:SetFrameLevel(tray:GetFrameLevel() + 2)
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
  tray.more:SetText(below > 0 and (below .. " older: scroll down") or "")
  tray.undo:SetShown(removed ~= nil)
  tray.clear:SetShown(#list > 0)
end

local function animate(_, elapsed)
  local dt = math.min(elapsed, 0.05)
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
  GN.Plate(tray, 18, 14, true)
  tray:SetClampRectInsets(-18, 18, 14, -14) -- keeps the line ends on screen too
  -- A rule under the header that fades at both ends.
  local rule = CreateFrame("Frame", nil, tray)
  rule:SetPoint("TOPLEFT", 60, -HEADER + 3)
  rule:SetPoint("TOPRIGHT", -60, -HEADER + 3)
  rule:SetHeight(1)
  GN.Rule(rule, 46)
  local title = tray:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  GN.Text(title, "accent", 16)
  title:SetPoint("TOPLEFT", 14, -16)
  title:SetText("Notifications")

  local close = CreateFrame("Button", nil, tray, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -11)
  -- A small push button.
  local function button(label, width, onClick)
    local b = CreateFrame("Button", nil, tray, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(label)
    b:SetScript("OnClick", GN.Guard("tray " .. label, onClick))
    return b
  end
  tray.clear = button("Clear all", 80, clearAll)
  tray.clear:SetPoint("TOPRIGHT", -40, -16)
  tray.undo = button("Undo", 70, undo)
  tray.undo:SetPoint("BOTTOMRIGHT", -18, 6)
  tray.more = tray:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  tray.more:SetPoint("BOTTOMLEFT", 18, 12)
  tray.empty = tray:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
  tray.empty:SetPoint("CENTER", 0, 0)
  tray.empty:SetText("All caught up")

  tray:SetScript("OnMouseWheel", GN.Guard("tray scroll", function(_, delta)
    if drag then return end
    scroll = scroll - delta
    refresh()
  end))
  tray:SetScript("OnUpdate", GN.Guard("tray animation", animate))
  tray:SetScript("OnHide", GN.Guard("tray close", closed))
  tinsert(UISpecialFrames, "GrandNotifierTray") -- Esc closes it
end

-- Opens the tray beside the icon, towards the middle of the screen.
local function anchor()
  tray:ClearAllPoints()
  local x, y
  if icon then x, y = icon:GetCenter() end
  if not x then
    tray:SetPoint("CENTER")
    return
  end
  local scale = icon:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local right = x * scale > UIParent:GetWidth() / 2
  local top = y * scale > UIParent:GetHeight() / 2
  local side = right and "RIGHT" or "LEFT"
  tray:SetPoint((top and "TOP" or "BOTTOM") .. side, icon, (top and "BOTTOM" or "TOP") .. side, 0, top and -18 or 18) -- clear of the line ends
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
  refresh()
  badge()
end

-- The icon ----------------------------------------------------------------

-- Puts the icon where it was left: free on the screen, or on the minimap's ring.
local function placeIcon()
  local free = GN.db.icon
  if type(free) ~= "table" or type(free.x) ~= "number" or type(free.y) ~= "number" then free = nil end
  local parent = (free or not Minimap) and UIParent or Minimap
  icon:SetParent(parent)
  icon:SetFrameStrata("MEDIUM")
  icon:SetFrameLevel(8)
  icon:ClearAllPoints()
  if free then
    icon:SetPoint("CENTER", UIParent, "BOTTOMLEFT", free.x, free.y)
  elseif Minimap then
    local angle = math.rad(GN.db.minimapAngle)
    local radius = Minimap:GetWidth() / 2 + 5
    icon:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
  else
    icon:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end

-- While dragging: near the minimap the icon sticks to its ring, elsewhere it goes where you put it.
local function dragIcon()
  local x, y = GetCursorPosition()
  if Minimap then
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
  GN.db.icon = { x = x / scale, y = y / scale }
  placeIcon()
end

-- Shows or hides the icon.
function GN.SetIconShown(shown)
  GN.db.minimap = shown
  if icon then icon:SetShown(shown) end
end

-- The addon menu's click handler: left for notifications, right for settings.
function GrandNotifier_Click(_, button)
  if button == "RightButton" then
    GrandNotifier_Toggle()
  else
    GN.ToggleTray()
  end
end

GN.On("PLAYER_LOGIN", function()
  local b = CreateFrame("Button", "GrandNotifierIcon", UIParent)
  icon = b
  b:SetSize(31, 31)
  b:SetClampedToScreen(true)
  -- Sizes and offsets are those of LibDBIcon, which most addons' minimap buttons use.
  local modern = AddonCompartmentFrame ~= nil
  -- One layer of the button, at a size and either centred or offset from the top left.
  local function layer(drawLayer, texture, size, x, y)
    local tex = b:CreateTexture(nil, drawLayer)
    tex:SetTexture(texture)
    tex:SetSize(size, size)
    if x then tex:SetPoint("TOPLEFT", x, y) else tex:SetPoint("CENTER") end
    return tex
  end
  local back = "Interface\\Minimap\\UI-Minimap-Background"
  local image
  if modern then
    layer("BACKGROUND", back, 24)
    image = layer("ARTWORK", "Interface\\Icons\\INV_Misc_Bell_01", 18)
  else
    layer("BACKGROUND", back, 20, 7, -5)
    image = layer("ARTWORK", "Interface\\Icons\\INV_Misc_Bell_01", 17, 7, -6)
  end
  image:SetTexCoord(0.05, 0.95, 0.05, 0.95)
  if b.CreateMaskTexture and image.AddMaskTexture then -- cuts the square item art to a circle
    local mask = b:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(image)
    image:AddMaskTexture(mask)
  end
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  ring:SetSize(modern and 50 or 53, modern and 50 or 53)
  ring:SetPoint("TOPLEFT")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  b.badge = b:CreateTexture(nil, "OVERLAY", nil, 2)
  b.badge:SetSize(13, 13)
  b.badge:SetPoint("CENTER", b, "TOPRIGHT", -6, -6)
  b.badge:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") -- a white disc
  b.badge:SetVertexColor(0.85, 0.12, 0.10)
  b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.count:SetDrawLayer("OVERLAY", 3)
  b.count:SetPoint("CENTER", b.badge)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnClick", GN.Guard("icon click", GrandNotifier_Click))
  b:SetScript("OnDragStart", function(self)
    GameTooltip:Hide()
    self:SetScript("OnUpdate", GN.Guard("icon drag", dragIcon))
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Grand Notifier", 1, 1, 1)
    GameTooltip:AddLine("Left-click: recent notifications", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Right-click: settings", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Drag: move anywhere. Drop on the minimap to reattach.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  placeIcon()
  b:SetShown(GN.db.minimap)
  badge()
end)
