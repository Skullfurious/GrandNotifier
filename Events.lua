local _, GN = ...

-- Notifications that come straight from client events: messages, auctions, PvP, group and character.

-- Adds a notification with a sample for the Test button.
local function define(key, category, title, help, sound, on, sampleWho, sampleText)
  GN.Define({
    key = key, category = category, title = title, help = help,
    sound = sound, on = on, chat = false, flash = true,
    test = function() GN.Notify(key, sampleWho, sampleText, true) end,
  })
end

define("pvpQueue", "pvp", "Battleground is ready", "Your battleground queue popped.",
  "ready", true, "Warsong Gulch", "Accept from the queue window")
define("pvpStart", "pvp", "Match starting soon", "The countdown before a battleground or arena opens.",
  "raid", true, nil, "Gates open in 30 seconds")
define("duel", "pvp", "Duel request", "Someone challenged you to a duel.",
  "raid", true, "Somebody", nil)
define("pvpFlag", "pvp", "You are flagged for PvP", "Fires when your PvP flag turns on.",
  "alarm", true, nil, "Other players can attack you")

define("whisper", "social", "Whisper", "A character or Battle.net whisper.",
  "tell", true, "Somebody", "Are you still selling that?")
define("mention", "social", "Your name was mentioned", "Your character's first name in say, guild, group or channel chat. Not readable inside instances.",
  "ping", true, "Somebody", "Has anyone seen them?")
define("mail", "social", "New mail", "Says what arrived when it is known (sales, mail from your own characters), else who sent it.",
  "invite", true, "Linen Cloth", "Listed for 2s, now in your mail")

define("auctionSold", "auction", "Auction sold", "A buyer took one of your auctions.",
  "coin", true, "Linen Cloth", "About 1s 90c, mailed within an hour")
define("auctionWon", "auction", "Auction won", "You won an auction.",
  "auction", true, "Linen Cloth", "Waiting in your mailbox")
define("auctionOutbid", "auction", "Outbid", "Someone bid more than you.",
  "auction", true, "Linen Cloth", "Your bid is back in your mailbox")
define("auctionExpired", "auction", "Auction expired", "One of your auctions ran out without a buyer.",
  "auction", true, "Linen Cloth", "No sale. Returned to your mailbox")

define("readyCheck", "group", "Ready check", "A ready check started.",
  "ready", true, "Somebody", nil)
define("partyInvite", "group", "Group invite", "Someone invited you to a group.",
  "invite", true, "Somebody", nil)
define("guildInvite", "group", "Guild invite", "Someone invited you to a guild.",
  "invite", true, "Somebody", "A Guild")
define("summon", "group", "Summon waiting", "A summon is waiting for you to accept.",
  "ready", true, "Somebody", "Stormwind")
define("resurrect", "group", "Resurrection offered", "Someone is resurrecting you.",
  "ready", true, "Somebody", nil)

define("durability", "character", "Gear needs repair", "An equipped item dropped below 25% durability.",
  "invite", true, nil, "Lowest item at 20%")
define("bags", "character", "Bags almost full", "Two or fewer free bag slots.",
  "invite", true, nil, "2 slots free")

-- Messages -----------------------------------------------------------------

-- Raises "whisper". Messages from one person are one alert, found by the sender's name when it is readable.
local function whisper(msg, sender)
  local group
  if not GN.Secret(sender) and type(sender) == "string" and sender ~= "" then group = "whisper:" .. sender:lower() end
  GN.Notify("whisper", sender, msg, false, false, nil, group)
end

GN.On("CHAT_MSG_WHISPER", whisper)
GN.On("CHAT_MSG_BN_WHISPER", whisper)

-- True when word stands on its own in msg (both already lower case). Bytes above 127 count as letters.
local function hasWord(msg, word)
  local from = 1
  while true do
    local a, b = msg:find(word, from, true)
    if not a then return false end
    local before, after = msg:sub(a - 1, a - 1), msg:sub(b + 1, b + 1)
    if a == 1 then before = "" end
    if not before:find("[%w\128-\255]") and not after:find("[%w\128-\255]") then return true end
    from = a + 1
  end
end

-- Cached player first name (lower case) and GUID for mention checks so chat events avoid repeated API/string work.
local cachedFirst, cachedGuid
local function refreshIdentity()
  local name = GN.Call(UnitName, "player")
  if not GN.Secret(name) and type(name) == "string" and name ~= "" then
    local first = name:match("^%S+")
    if first then cachedFirst = first:lower() end
  end
  local guid = GN.Call(UnitGUID, "player")
  if not GN.Secret(guid) and type(guid) == "string" and guid ~= "" then cachedGuid = guid end
end
GN.On("PLAYER_LOGIN", refreshIdentity)
GN.On("PLAYER_ENTERING_WORLD", refreshIdentity)

-- Raises "mention" for another player's readable message that contains your first name.
local function onChat(msg, sender, ...)
  if not GN.Enabled("mention") then return end
  local guid = select(10, ...) -- the event's 12th argument
  if GN.Secret(msg) or type(msg) ~= "string" then return end
  if not cachedFirst then refreshIdentity() end
  if not cachedFirst then return end
  if not GN.Secret(guid) and cachedGuid and guid == cachedGuid then return end
  if hasWord(msg:lower(), cachedFirst) then GN.Notify("mention", sender, msg) end
end

for _, event in ipairs({ "SAY", "YELL", "GUILD", "OFFICER", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER",
  "INSTANCE_CHAT", "CHANNEL" }) do
  GN.On("CHAT_MSG_" .. event, onChat)
end

-- Auctions -----------------------------------------------------------------

-- The client's sentence for each result (one %s for the item) and the matching auction notice.
local AUCTION = {
  { key = "auctionSold", text = "ERR_AUCTION_SOLD_S", notice = "AuctionSold" },
  { key = "auctionWon", text = "ERR_AUCTION_WON_S", notice = "AuctionWon" },
  { key = "auctionOutbid", text = "ERR_AUCTION_OUTBID_S", notice = "AuctionOutbid" },
  { key = "auctionExpired", text = "ERR_AUCTION_EXPIRED_S", notice = "AuctionExpired" },
}

-- The item named in msg when msg is the client's sentence for this entry, else nil. A second value
-- gives the stack size when the sentence ends in "(x30)". Ending punctuation is optional, because the
-- server's wording differs from the client's string.
local function itemIn(entry, msg)
  if entry.pattern == nil then
    local s = _G[entry.text]
    local a, b
    if type(s) == "string" then a, b = s:find("%%[%d%$]*s") end
    if a then
      local function escape(x) return (x:gsub("%p", "%%%0")) end
      local tail = s:sub(b + 1)
      entry.loose = tail:match("^%p*$") ~= nil
      entry.pattern = "^" .. escape(s:sub(1, a - 1)) .. "(.+)" .. (entry.loose and "" or escape(tail) .. "$")
    else
      entry.pattern = false
    end
  end
  local name = entry.pattern and msg:match(entry.pattern)
  if not name then return nil end
  if entry.loose then name = name:gsub("[%.!]+$", "") end
  local count = name:match("%s%(x(%d+)%)$")
  if count then name = name:gsub("%s%(x%d+%)$", "") end
  return name, count
end

-- The auction house keeps 5% at faction auction houses.
local CUT = 0.05

-- Remembers what an item was posted for, so a later sale can show the money and the icon.
local function remember(location, price, each)
  if not GN.db or type(price) ~= "number" or price <= 0 then return end
  local id = GN.Call(C_Item and C_Item.GetItemID, location)
  local name = id and GN.Call(C_Item.GetItemNameByID, id)
  if name then GN.db.posts[name] = { id = id, price = price, each = each } end
end

-- A secure hook only watches the call: posting itself is unchanged.
if hooksecurefunc and C_AuctionHouse then
  if C_AuctionHouse.PostItem then
    hooksecurefunc(C_AuctionHouse, "PostItem", GN.Guard("post item", function(location, _, _, _, buyout)
      remember(location, buyout, false)
    end))
  end
  if C_AuctionHouse.PostCommodity then
    hooksecurefunc(C_AuctionHouse, "PostCommodity", GN.Guard("post commodity", function(location, _, _, unit)
      remember(location, unit, true)
    end))
  end
end

-- Seconds the auction house holds sale money before it is mailed. Unsold and won items come at once.
local SALE_DELAY = 3600

local lastAuctionMail = 0 -- when an alert last told you about auction mail
local AUCTION_MAIL_SPAN = 60 -- seconds after such an alert during which auction house mail is not announced again

-- The icon for an item name, or nil.
local function itemIcon(name)
  local post = GN.db.posts[name]
  local icon = post and GN.Call(C_Item and C_Item.GetItemIconByID, post.id)
  return icon or select(10, GN.Call(C_Item and C_Item.GetItemInfo, name))
end

-- Coins as the client draws them, or nil.
local function coins(amount)
  return GN.Call(C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString or GetCoinTextureString, amount)
end

-- What an item was listed for and what a sale pays after the cut, both as coin text, or nothing when
-- the listing was not seen. The sale message gives no quantity, so stackable goods are priced singly.
local function prices(name)
  local post = GN.db.posts[name]
  if not post then return end
  local listed, paid = coins(post.price), coins(math.floor(post.price * (1 - CUT) + 0.5))
  if not (listed and paid) then return end
  local each = post.each and " each" or ""
  return listed .. each, paid .. each
end

-- The second line of each auction alert.
local function describe(key, name)
  local listed, paid = prices(name)
  if key == "auctionSold" then
    return paid and ("About " .. paid .. ", mailed within an hour") or "The money is mailed within an hour"
  elseif key == "auctionExpired" then
    return listed and ("No sale at " .. listed .. ". Back in your mail") or "No sale. Returned to your mailbox"
  elseif key == "auctionWon" then
    return "Waiting in your mailbox"
  end
  return "Your bid is back in your mailbox"
end

-- The same result can arrive as a system message and as an auction notice: report it once.
local function auction(entry, item, count)
  local now = GetTime()
  local name = item:match("|h%[(.-)%]|h") or item -- one source may send a link, the other a name
  if entry.item == name and entry.at and now - entry.at < 2 then return end
  entry.item, entry.at = name, now
  if entry.key == "auctionSold" then
    table.insert(GN.db.due, { name = name, listed = prices(name), at = time() + SALE_DELAY, who = GN.Me() })
  else
    lastAuctionMail = now
  end
  GN.Notify(entry.key, count and (item .. " x" .. count) or item, describe(entry.key, name), false, false, itemIcon(name))
end

GN.On("CHAT_MSG_SYSTEM", function(msg)
  if GN.Secret(msg) or type(msg) ~= "string" then return end
  for _, entry in ipairs(AUCTION) do
    local item, count = itemIn(entry, msg)
    if item then return auction(entry, item, count) end
  end
end)

GN.On("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", function(notice, text)
  local kinds = Enum and Enum.AuctionHouseNotification
  if not kinds or GN.Secret(notice) or GN.Secret(text) or type(text) ~= "string" then return end
  for _, entry in ipairs(AUCTION) do
    if notice == kinds[entry.notice] then
      local item, count = itemIn(entry, text)
      return auction(entry, item or text, count)
    end
  end
end)

-- Mail ---------------------------------------------------------------------
-- The client does not say what a new letter holds until the mailbox is opened, only who sent it. What
-- can be known beforehand is tracked here: sale money, and letters your own characters sent each other.

-- Said when nothing is known about a letter.
local QUIPS = {
  "You've got mail!",
  "You've got mail! What's inside?",
  "I wonder what's inside?",
  "Mail time!",
  "Special delivery!",
  "A wild letter appears!",
  "Hey! Listen! You have mail.",
  "All your mail are belong to us.",
  "The postman always rings twice.",
  "Neither snow nor rain...",
}

local function quip()
  return QUIPS[math.random(#QUIPS)]
end

-- A name or realm with case, spaces and hyphens removed, for comparing.
local function plain(s)
  return (s:lower():gsub("[%s%-]", ""))
end

-- True when a letter addressed to name on realm is for this character.
local function forMe(name, realm)
  if name ~= plain(GN.Call(UnitName, "player") or "") then return false end
  if RegionalUniqueNamesEnabled and GN.Yes(GN.Call(RegionalUniqueNamesEnabled)) then return true end
  return realm == plain(GN.Call(GetRealmName) or "")
end

local outgoing -- the letter just sent, kept until the server accepts it

-- Notes what is being sent. The attachments are still readable right after SendMail is called.
local function sending(recipient, subject)
  outgoing = nil
  if type(recipient) ~= "string" or GN.Secret(recipient) then return end
  local name, realm = recipient:match("^%s*([^%-]+)%-?(.-)%s*$")
  if not name then return end
  if realm == "" then realm = GN.Call(GetRealmName) or "" end
  local letter = {
    name = plain(name), realm = plain(realm), from = GN.Call(UnitName, "player") or "?",
    subject = type(subject) == "string" and subject or "", items = {}, at = time(),
  }
  for i = 1, ATTACHMENTS_MAX_SEND or 12 do
    local item, _, texture, count = GN.Call(GetSendMailItem, i)
    if item then
      letter.items[#letter.items + 1] = { name = item, count = count or 1 }
      letter.icon = letter.icon or texture
    end
  end
  local money = GN.Call(GetSendMailMoney)
  if type(money) == "number" and money > 0 then letter.money = money end
  outgoing = letter
end

if hooksecurefunc and SendMail then
  hooksecurefunc("SendMail", GN.Guard("send mail", sending))
end

GN.On("MAIL_SEND_SUCCESS", function()
  if not outgoing then return end
  table.insert(GN.db.sent, outgoing)
  outgoing = nil
  while #GN.db.sent > 50 do table.remove(GN.db.sent, 1) end
end)

GN.On("MAIL_FAILED", function() outgoing = nil end)

-- What a letter from another of your characters holds, in one line.
local function contents(letter)
  local parts = {}
  local first = letter.items[1]
  if first then
    parts[1] = first.name .. (first.count > 1 and (" x" .. first.count) or "")
    if #letter.items > 1 then parts[1] = parts[1] .. " +" .. (#letter.items - 1) .. " more" end
  end
  if letter.money then parts[#parts + 1] = coins(letter.money) end
  if #parts == 0 then return letter.subject ~= "" and letter.subject or "A letter" end
  return table.concat(parts, ", ")
end

local lastSpecific = 0 -- when an alert last said what a letter was

-- Announces letters your characters sent to this one. Returns true when there was one.
local function announceSent()
  local mine = {}
  for i = #GN.db.sent, 1, -1 do
    local letter = GN.db.sent[i]
    if type(letter) ~= "table" or type(letter.items) ~= "table" or time() - (letter.at or 0) > 30 * 86400 then
      table.remove(GN.db.sent, i)
    elseif forMe(letter.name, letter.realm) then
      table.insert(mine, 1, table.remove(GN.db.sent, i))
    end
  end
  for _, letter in ipairs(mine) do
    GN.Notify("mail", "From " .. letter.from, contents(letter), false, false, letter.icon)
  end
  if #mine > 0 then lastSpecific = GetTime() end
  return #mine > 0
end

-- True when a queued sale belongs to this character.
local function mySale(sale)
  return sale.who == nil or sale.who == GN.Me()
end

-- Announces every sale whose money is due within early seconds. Returns true when there was one.
local function deliver(early)
  local any = false
  for i = #GN.db.due, 1, -1 do
    local sale = GN.db.due[i]
    if type(sale) ~= "table" or type(sale.name) ~= "string" or type(sale.at) ~= "number" then
      table.remove(GN.db.due, i)
    elseif mySale(sale) and time() >= sale.at - early then
      table.remove(GN.db.due, i)
      local line = sale.listed and ("Listed for " .. sale.listed .. ", now in your mail")
        or "Sold. The money is now in your mail"
      GN.Notify("mail", sale.name, line, false, false, itemIcon(sale.name))
      lastSpecific, any = GetTime(), true
    end
  end
  return any
end

-- Seconds within which auction house mail counts as the money of a sale that was just announced.
local JUST_SOLD = 90

-- True when a sender name is an auction house.
local function isAuctionHouse(name)
  return type(name) == "string" and name:find("Auction House", 1, true) ~= nil
end

-- Clears this character's sales announced within JUST_SOLD seconds, because their money has already
-- arrived and the hour-later notice would repeat it. Returns true when there was one.
local function settleJustSold()
  local any = false
  for i = #GN.db.due, 1, -1 do
    local sale = GN.db.due[i]
    if type(sale) == "table" and type(sale.at) == "number" and mySale(sale)
      and time() - (sale.at - SALE_DELAY) <= JUST_SOLD then
      table.remove(GN.db.due, i)
      any = true
    end
  end
  return any
end

local hadMail, lastSenders = false, ""
local quietUntil, atMailbox = 0, false

-- Seconds during which more auction house mail is counted on the first alert instead of raising another.
local REPEAT_SPAN = 90
local ahGroup, ahAt = nil, 0

-- Reads who has sent unread mail and raises "mail" when something new is there. reminder is true when
-- the client is only repeating itself: after a loading screen or closing the mailbox.
local function checkMail(reminder)
  if not GN.Yes(GN.Call(HasNewMail)) then
    hadMail, lastSenders = false, ""
    return
  end
  local names = {}
  local first, second, third = GN.Call(GetLatestThreeSenders)
  for _, name in ipairs({ first, second, third }) do
    if not GN.Secret(name) then names[#names + 1] = name end
  end
  local senders = table.concat(names, ", ")
  -- A second letter from the same sender leaves the list unchanged, so the event itself counts.
  local new = not hadMail or not reminder or senders ~= lastSenders
  hadMail, lastSenders = true, senders
  local sent = announceSent()
  local sold = deliver(120) -- a sale that is nearly due is what just arrived
  for _, name in ipairs(names) do
    if isAuctionHouse(name) then
      if settleJustSold() then sold = true end -- the sale alert already said it
      if GetTime() - lastAuctionMail < AUCTION_MAIL_SPAN then sold = true end -- so did a won, expired or outbid alert
    end
  end
  if sent or sold or GetTime() - lastSpecific < 5 or not new then return end
  local ahOnly = #names > 0
  for _, name in ipairs(names) do
    if not isAuctionHouse(name) then ahOnly = false end
  end
  local who, line = quip(), senders ~= "" and ("From " .. senders) or "Open a mailbox to see what it is"
  if not ahOnly then return GN.Notify("mail", who, line) end
  if ahGroup and GetTime() - ahAt < REPEAT_SPAN then return GN.Repeat("mail", who, line, ahGroup) end
  local group = "ahmail:" .. time()
  if GN.Notify("mail", who, line, false, false, nil, group) then ahGroup, ahAt = group, GetTime() end
end

GN.On("UPDATE_PENDING_MAIL", function()
  local reminder = atMailbox or GetTime() < quietUntil
  -- The wait lets the auction message and the sender list arrive first.
  C_Timer.After(1, GN.Guard("mail", function() checkMail(reminder) end))
end)

GN.On("PLAYER_ENTERING_WORLD", function()
  atMailbox, quietUntil = false, GetTime() + 5
end)

-- Opening the mailbox shows you everything, so what was waiting to be announced is dropped.
GN.On("MAIL_SHOW", function()
  atMailbox, ahGroup = true, nil
  for i = #GN.db.due, 1, -1 do
    local sale = GN.db.due[i]
    if type(sale) ~= "table" or (mySale(sale) and time() >= (sale.at or 0)) then table.remove(GN.db.due, i) end
  end
  for i = #GN.db.sent, 1, -1 do
    local letter = GN.db.sent[i]
    if type(letter) ~= "table" or forMe(letter.name, letter.realm) then table.remove(GN.db.sent, i) end
  end
end)

GN.On("MAIL_CLOSED", function()
  atMailbox, quietUntil = false, GetTime() + 3
end)

GN.On("PLAYER_LOGIN", function()
  C_Timer.After(3, GN.Guard("sent mail", announceSent))
  C_Timer.NewTicker(10, GN.Guard("sale mail", function() deliver(0) end))
end)

-- The Test button shows one of the lines used when nothing is known.
GN.byKey.mail.test = function() GN.Notify("mail", quip(), "From a friend", true) end

-- PvP ----------------------------------------------------------------------

local queueState = {}
GN.On("UPDATE_BATTLEFIELD_STATUS", function()
  for i = 1, GN.Call(GetMaxBattlefieldID) or 3 do
    local status, map = GN.Call(GetBattlefieldStatus, i)
    if not GN.Secret(status) then
      if status == "confirm" and queueState[i] ~= "confirm" then GN.Notify("pvpQueue", map) end
      queueState[i] = status
    end
  end
end)

local startWarned = 0
GN.On("START_TIMER", function(_, remaining)
  local _, kind = GN.Call(IsInInstance)
  if kind ~= "pvp" and kind ~= "arena" then return end
  if GN.Secret(remaining) or type(remaining) ~= "number" or GetTime() - startWarned < 90 then return end
  startWarned = GetTime()
  GN.Notify("pvpStart", nil, ("Gates open in %d seconds"):format(remaining))
end)

GN.On("DUEL_REQUESTED", function(name) GN.Notify("duel", name) end)

-- nil until first read, so logging in already flagged raises nothing.
local flagged
-- Reads your PvP flag and raises "pvpFlag" when it turns on.
local function checkFlag()
  local on = GN.Call(UnitIsPVP, "player")
  if GN.Secret(on) then return end
  on = on and true or false
  if on and flagged == false then GN.Notify("pvpFlag", nil, "Other players can attack you") end
  flagged = on
end

GN.On("UNIT_FACTION", function(unit) if unit == "player" then checkFlag() end end)
GN.On("PLAYER_FLAGS_CHANGED", function(unit) if unit == "player" then checkFlag() end end)

-- Group --------------------------------------------------------------------

GN.On("READY_CHECK", function(starter) GN.Notify("readyCheck", starter) end)
GN.On("PARTY_INVITE_REQUEST", function(name) GN.Notify("partyInvite", name) end)
GN.On("GUILD_INVITE_REQUEST", function(name, guild) GN.Notify("guildInvite", name, guild) end)
GN.On("RESURRECT_REQUEST", function(name) GN.Notify("resurrect", name) end)
GN.On("CONFIRM_SUMMON", function()
  local who = GN.Call(C_SummonInfo and C_SummonInfo.GetSummonConfirmSummoner)
  local where = GN.Call(C_SummonInfo and C_SummonInfo.GetSummonConfirmAreaName)
  GN.Notify("summon", who, where)
end)

-- Character ----------------------------------------------------------------

local gearWarned = false
-- Raises "durability" once when the worst equipped item drops below the limit.
local function checkGear()
  local worst = 100
  for slot = 1, 19 do
    local now, max = GN.Call(GetInventoryItemDurability, slot)
    if now and max and not GN.Secret(now) and not GN.Secret(max) and max > 0 then
      worst = math.min(worst, now / max * 100)
    end
  end
  if worst >= GN.db.durability then
    gearWarned = false
  elseif not gearWarned then
    gearWarned = true
    GN.Notify("durability", nil, ("Lowest item at %d%%"):format(worst))
  end
end

local bagsWarned = false
-- Raises "bags" once when the free slots in ordinary bags fall to the limit.
local function checkBags()
  local free, slots = 0, 0
  for bag = 0, 4 do
    local n, family = GN.Call(C_Container and C_Container.GetContainerNumFreeSlots, bag)
    if n and not GN.Secret(n) and family == 0 then free = free + n end
    slots = slots + (GN.Call(C_Container and C_Container.GetContainerNumSlots, bag) or 0)
  end
  if slots == 0 then return end -- bags not loaded yet
  if free > GN.db.bagSlots then
    bagsWarned = false
  elseif not bagsWarned then
    bagsWarned = true
    GN.Notify("bags", nil, ("%d slots free"):format(free))
  end
end

GN.On("UPDATE_INVENTORY_DURABILITY", checkGear)
GN.On("BAG_UPDATE_DELAYED", checkBags)
GN.On("PLAYER_ENTERING_WORLD", function()
  checkFlag()
  checkGear()
end)
