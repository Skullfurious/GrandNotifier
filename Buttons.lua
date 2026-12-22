local _, GN = ...

-- Accept and decline buttons on alerts that ask something.
--
-- Answering is reserved for the game's own code in several cases, so each button is one of the client's
-- secure buttons that presses the matching button in the game's window. Nothing is answered by addon code.
-- Secure buttons cannot be shown, moved or hidden in combat, and neither can a frame they are attached to,
-- so they stand on their own over the alert and are put away when combat starts.

local SIZE, STEP = 30, 36
local ICONS = { "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-NotReady" }
local FALLBACK = { "Accept", "Decline" }
local sets = {} -- alert frame -> its two buttons
local pool = {} -- all sets, for combat

-- Declares how to find the two buttons in the game's window for a notification. find returns the accept
-- button and the decline button (either may be nil), or nothing while the window is closed.
local function ask(key, find)
  GN.byKey[key].ask = find
end

-- The two buttons of a shown pop-up of one of the given kinds.
local function popup(...)
  local kinds = {}
  for _, kind in ipairs({ ... }) do kinds[kind] = true end
  return function()
    for i = 1, 4 do
      local f = _G["StaticPopup" .. i]
      if type(f) == "table" and GN.Yes(GN.Call(f.IsShown, f)) and not GN.Secret(f.which) and f.which and kinds[f.which] then
        return GN.Call(f.GetButton, f, 1) or _G["StaticPopup" .. i .. "Button1"],
          GN.Call(f.GetButton, f, 2) or _G["StaticPopup" .. i .. "Button2"]
      end
    end
  end
end

-- f when it is a button that can be seen, else nil.
local function visible(f)
  return type(f) == "table" and GN.Yes(GN.Call(f.IsVisible, f)) and f or nil
end

ask("partyInvite", popup("PARTY_INVITE"))
ask("duel", popup("DUEL_REQUESTED"))
ask("resurrect", popup("RESURRECT", "RESURRECT_NO_SICKNESS", "RESURRECT_NO_TIMER"))
ask("summon", popup("CONFIRM_SUMMON", "CONFIRM_SUMMON_SCENARIO", "CONFIRM_SUMMON_STARTING_AREA"))
ask("guildInvite", function() return visible(GuildInviteFrameJoinButton), visible(GuildInviteFrameDeclineButton) end)
ask("readyCheck", function() return visible(ReadyCheckFrameYesButton), visible(ReadyCheckFrameNoButton) end)
ask("pvpQueue", function()
  local f = PVPReadyDialog
  if type(f) == "table" then return visible(f.enterButton), visible(f.leaveButton) end
end)

ask("listingInvite", function()
  local f = LFGListInviteDialog
  if type(f) == "table" then return visible(f.AcceptButton), visible(f.DeclineButton) end
end)

-- Builds one secure button. index 1 accepts, 2 declines.
local function build(t, index)
  local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
  b:SetSize(SIZE, SIZE)
  b:SetFrameStrata("FULLSCREEN_DIALOG")
  b:SetFrameLevel(t:GetFrameLevel() + 20)
  b:RegisterForClicks("LeftButtonUp")
  b:SetAttribute("useOnKeyDown", false) -- a mouse click acts when released, whatever the key setting is
  b:SetAttribute("type", "click")
  local edge = b:CreateTexture(nil, "BACKGROUND", nil, -1)
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  local back = b:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0.05, 0.05, 0.05, 1)
  if index == 1 then edge:SetColorTexture(0.25, 0.75, 0.25, 1) else edge:SetColorTexture(0.8, 0.2, 0.15, 1) end
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("CENTER")
  icon:SetSize(SIZE - 8, SIZE - 8)
  icon:SetTexture(ICONS[index])
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local text = self.target and GN.Call(self.target.GetText, self.target)
    GameTooltip:SetText(text or FALLBACK[index], 1, 1, 1) -- the words of the game's own button
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("PostClick", function() if t.sample then t:Hide() end end)
  b:Hide()
  return b
end

-- Puts away the buttons of alert t. Combat already did so when it has started.
function GN.HideButtons(t)
  t.width(280)
  local set = sets[t]
  if not set or InCombatLockdown() then return end
  for _, b in ipairs(set) do b:Hide() end
end

-- Matches the buttons of alert t to the game's window: shows them while it is open, and lets the alert go
-- once it closes. Alerts call this when they move and four times a second.
function GN.UpdateButtons(t)
  if not t.ask then return end
  local found = {}
  found[1], found[2] = t.ask()
  local open = found[1] ~= nil or found[2] ~= nil
  if t.asking and not open then t.left = math.min(t.left, 0.6) end -- answered or withdrawn
  t.asking = open
  if InCombatLockdown() then return end
  if not (open or t.sample) then return GN.HideButtons(t) end
  local set = sets[t]
  if not set then
    set = { build(t, 1), build(t, 2) }
    sets[t], pool[#pool + 1] = set, set
  end
  local right, bottom, scale = t:GetRight(), t:GetBottom(), t:GetScale()
  if not (right and bottom) then return end
  t.width(280 - 2 * STEP)
  for i, b in ipairs(set) do
    b.target = found[i]
    b:SetAttribute("clickbutton", found[i])
    b:ClearAllPoints()
    b:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (right - 26 - (2 - i) * STEP) * scale, (bottom + 26) * scale)
    b:SetScale(1)
    b:SetShown(t.sample or found[i] ~= nil)
    b:SetAlpha((t.sample or GN.Yes(GN.Call(found[i] and found[i].IsEnabled, found[i]))) and 1 or 0.4)
  end
end

-- This event comes just before the client locks secure frames.
GN.On("PLAYER_REGEN_DISABLED", function()
  for _, set in ipairs(pool) do
    for _, b in ipairs(set) do b:Hide() end
  end
end)
