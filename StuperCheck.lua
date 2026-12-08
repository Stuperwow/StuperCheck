-- StuperCheck
-- Price checks from your Auctionator scan data, right from chat.
--   !SC <item name or link>   in guild, party, raid, instance or a whisper - answered in the same place
--   /sc <item name or link>   private check, only you see the answer
-- Prices come from Auctionator's public API (by item ID or link). Item names are matched against an
-- index of everything Auctionator has scanned, built once in the background and saved.

local ADDON_NAME = ...
local db
local IsSecret = issecretvalue or function() return false end
local CALLER = "StuperCheck"

local function Print(msg) print("|cff4fc3f7StuperCheck|r: " .. msg) end

------------------------------------------------------------------------
-- Formatting
------------------------------------------------------------------------

local function Money(c)
	c = math.floor(c or 0)
	local g, s, cp = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. "g" end
	if s > 0 then parts[#parts + 1] = s .. "s" end
	if cp > 0 or #parts == 0 then parts[#parts + 1] = cp .. "c" end
	return table.concat(parts, " ")
end

local function Ago(days)
	if days == nil then return nil end
	if days <= 0 then return "today" end
	if days == 1 then return "yesterday" end
	return days .. " days ago"
end

local function Num(n)
	local s = tostring(math.floor(n or 0))
	while true do
		local r, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		s = r
		if k == 0 then break end
	end
	return s
end

local function Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

------------------------------------------------------------------------
-- Auctionator access
------------------------------------------------------------------------

-- Forever's random-enchant suffixes, in Auctionator's own order ("gr:<itemID>:<index>" keys).
local SUFFIX_LABELS = {
	"of Intellect", "of Spirit", "of Stamina", "of the Owl", "of the Eagle", "of the Whale", "of the Bear",
	"of the Gorilla", "of the Falcon", "of the Boar", "of the Wolf", "of the Tiger", "of Agility", "of Intellect",
	"of Spirit", "of Stamina", "of Strength", "of Power", "of Magic", "of Healing", "of Defense", "of Regeneration",
	"of Concentration", "of Eluding", "of Arcane Protection", "of Fire Protection", "of Frost Protection",
	"of Nature Protection", "of Shadow Protection", "of the Sorcerer", "of the Elder", "of the Channeler",
	"of the Physician", "of the Hierophant", "of the Bandit", "of the Beast", "of the Champion", "of the Defender",
	"of the Knight", "of Arcane Wrath", "of Fiery Wrath", "of Frozen Wrath", "of Holy Wrath", "of Nature's Wrath",
	"of Shadow Wrath", "of Arcane Resistance", "of Fire Resistance", "of Frost Resistance", "of Nature Resistance",
	"of Shadow Resistance", "of the Monkey", "of the Prophet",
}
local function SuffixLabel(i)
	local A = Auctionator and Auctionator.Utilities and Auctionator.Utilities.SuffixLabels
	return (A and A[i]) or SUFFIX_LABELS[i]
end

local function ADB()
	local D = Auctionator and Auctionator.Database
	if D and type(D.db) == "table" then return D end
end

local function Ready()
	return Auctionator and Auctionator.API and Auctionator.API.v1 and ADB() and true
end

-- Everything we can say about one Auctionator price entry.
local function EntryInfo(key)
	local D = ADB()
	local e = D and D.db[key]
	if not e or not e.m or e.m <= 0 then return nil end
	local info = { key = key, price = e.m }
	local ok, age = pcall(D.GetPriceAge, D, key)
	if ok then info.age = age end
	local okM, mean = pcall(D.GetMeanPrice, D, key, 7)
	if okM and mean and mean > 0 then info.mean = mean end
	-- Most listed on the latest day it was seen
	local latest, qty
	for day, n in pairs(e.a or {}) do
		local d = tonumber(day)
		if d and (not latest or d > latest) then latest, qty = d, n end
	end
	info.qty = qty
	return info
end

local function PriceByID(id)
	if Auctionator and Auctionator.API and Auctionator.API.v1 then
		local ok, p = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, CALLER, id)
		if ok and p then return p end
	end
end

------------------------------------------------------------------------
-- Name index: itemID -> name, for everything Auctionator has a price for
------------------------------------------------------------------------

local lowerToID = {}    -- "runecloth" -> 14047
local variants = {}     -- [itemID] = { suffixIndex, ... } for random-enchant gear
local hasPlain = {}     -- [itemID] = true when there's a plain price key
local pendingLoad = {}  -- [itemID] = true while waiting for the server
local indexing, indexTotal, indexDone = false, 0, 0

local function AddName(id, name)
	if not name or name == "" or IsSecret(name) then return end
	db.names[id] = name
	lowerToID[name:lower()] = id
end

local function NameOf(id)
	local n = db.names[id]
	if n then return n end
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
	if name and not IsSecret(name) then AddName(id, name) return name end
end

-- Walk Auctionator's keys, note which items have plain prices and which have suffix variants,
-- then fill in any names we don't have yet, a batch at a time.
local function BuildIndex(quiet)
	local D = ADB()
	if not D or indexing then return end
	indexing = true
	wipe(variants); wipe(hasPlain)
	local need = {}
	for key in pairs(D.db) do
		if type(key) == "string" then
			local id = tonumber(key)
			if id then
				hasPlain[id] = true
			else
				local gid, idx = key:match("^gr:(%d+):(%d+)$")
				gid, idx = tonumber(gid), tonumber(idx)
				if gid then
					id = gid
					variants[gid] = variants[gid] or {}
					table.insert(variants[gid], idx)
				end
			end
			if id and not db.names[id] and not need[id] then need[id] = true end
		end
	end
	for id, name in pairs(db.names) do lowerToID[name:lower()] = id end
	local list = {}
	for id in pairs(need) do list[#list + 1] = id end
	indexTotal, indexDone = #list, 0
	if #list == 0 then indexing = false return end
	if not quiet then Print(("indexing %d item names from your Auctionator data..."):format(#list)) end
	local i = 1
	local ticker
	ticker = C_Timer.NewTicker(0.05, function()
		for _ = 1, 150 do
			local id = list[i]
			if not id then
				ticker:Cancel()
				indexing = false
				if not quiet then Print(("index ready - %d items."):format(indexTotal)) end
				return
			end
			if not NameOf(id) then
				pendingLoad[id] = true
				if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
			end
			indexDone = indexDone + 1
			i = i + 1
		end
	end)
end

------------------------------------------------------------------------
-- Matching a query to Auctionator entries
------------------------------------------------------------------------

-- Variants of a gear item that have prices, cheapest first.
local function VariantInfos(id)
	local out = {}
	for _, idx in ipairs(variants[id] or {}) do
		local info = EntryInfo("gr:" .. id .. ":" .. idx)
		if info then info.label = SuffixLabel(idx); out[#out + 1] = info end
	end
	table.sort(out, function(a, b) return a.price < b.price end)
	return out
end

local function Describe(name, info)
	local bits = { ("%s: %s"):format(name, Money(info.price)) }
	local extra = {}
	if info.age then extra[#extra + 1] = "seen " .. Ago(info.age) end
	if info.mean and info.mean ~= info.price then extra[#extra + 1] = "7d avg " .. Money(info.mean) end
	if info.qty and info.qty > 1 then extra[#extra + 1] = Num(info.qty) .. " listed" end
	if #extra > 0 then bits[#bits + 1] = "(" .. table.concat(extra, ", ") .. ")" end
	return table.concat(bits, " ")
end

local function DescribeGear(name, id)
	local vs = VariantInfos(id)
	local plain = hasPlain[id] and EntryInfo(tostring(id))
	if #vs == 0 then
		return plain and Describe(name, plain) or nil
	end
	local parts = {}
	for k = 1, math.min(3, #vs) do parts[#parts + 1] = ("%s %s"):format(vs[k].label, Money(vs[k].price)) end
	return ("%s: %d version%s scanned - cheapest %s%s"):format(name, #vs, #vs == 1 and "" or "s",
		table.concat(parts, ", "), #vs > 3 and " ..." or "")
end

-- Returns a one-line answer (plain text, chat-safe).
local function Lookup(query)
	if not Ready() then return "Auctionator data isn't loaded yet." end
	query = Trim(query or "")
	if query == "" then return "usage: !SC <item name or link>" end

	-- An item link: Auctionator works out the exact key itself (including suffixes).
	local link = query:match("|H(item:[^|]+)|h")
	local linkName = query:match("|h%[(.-)%]|h")
	if link then
		local id = tonumber(link:match("^item:(%d+)"))
		local ok, price = pcall(Auctionator.API.v1.GetAuctionPriceByItemLink, CALLER, query)
		if ok and price then
			local okA, age = pcall(Auctionator.API.v1.GetAuctionAgeByItemLink, CALLER, query)
			local info = { price = price, age = okA and age or nil }
			if id and hasPlain[id] then
				local e = EntryInfo(tostring(id))
				if e and e.price == price then info = e end
			end
			return Describe(linkName or NameOf(id) or "That item", info)
		end
		query = linkName or query
	end
	query = query:gsub("^%[", ""):gsub("%]$", "")
	local q = query:lower()

	-- 1. Exact name
	local id = lowerToID[q]
	if not id and C_Item and C_Item.GetItemInfo then
		local name, ilink = C_Item.GetItemInfo(query)
		if ilink and not IsSecret(ilink) then
			id = tonumber(ilink:match("item:(%d+)"))
			if id and name then AddName(id, name) end
		end
	end
	if id then
		local name = NameOf(id) or query
		if variants[id] then
			local d = DescribeGear(name, id)
			if d then return d end
		end
		local info = EntryInfo(tostring(id))
		if info then return Describe(name, info) end
		local p = PriceByID(id)
		if p then return Describe(name, { price = p }) end
		return ("No scan data for %s yet."):format(name)
	end

	-- 2. "<gear name> of the <suffix>"
	for idx, label in pairs(SUFFIX_LABELS) do
		local l = " " .. label:lower()
		if #q > #l and q:sub(-#l) == l then
			local base = lowerToID[q:sub(1, #q - #l)]
			if base and variants[base] then
				-- Several indexes share a label ("of Intellect"): take the cheapest that has data.
				local best
				for _, vi in ipairs(variants[base]) do
					if SuffixLabel(vi):lower() == label:lower() then
						local info = EntryInfo("gr:" .. base .. ":" .. vi)
						if info and (not best or info.price < best.price) then best = info end
					end
				end
				if best then return Describe(NameOf(base) .. " " .. label, best) end
				return ("No scan data for %s %s yet."):format(NameOf(base), label)
			end
		end
	end

	-- 3. Partial name
	local hits = {}
	for lname, hid in pairs(lowerToID) do
		if lname:find(q, 1, true) and (hasPlain[hid] or variants[hid]) then hits[#hits + 1] = hid end
	end
	if #hits == 1 then
		local hid = hits[1]
		if variants[hid] then return DescribeGear(NameOf(hid), hid) or ("No scan data for %s yet."):format(NameOf(hid)) end
		local info = EntryInfo(tostring(hid))
		if info then return Describe(NameOf(hid), info) end
	elseif #hits > 1 then
		-- Shortest names first: "Runecloth" before "Runecloth Bag"
		table.sort(hits, function(a, b)
			local na, nb = NameOf(a) or "", NameOf(b) or ""
			if #na ~= #nb then return #na < #nb end
			return na < nb
		end)
		local parts = {}
		for k = 1, math.min(4, #hits) do
			local info = EntryInfo(tostring(hits[k]))
			parts[#parts + 1] = info and ("%s %s"):format(NameOf(hits[k]), Money(info.price)) or NameOf(hits[k])
		end
		return ("%d matches for \"%s\": %s%s"):format(#hits, query, table.concat(parts, ", "), #hits > 4 and " ... (be more specific)" or "")
	end

	if indexing then
		return ("No match for \"%s\" yet - still indexing (%d of %d), try again in a moment."):format(query, indexDone, indexTotal)
	end
	return ("No scan data for \"%s\"."):format(query)
end

------------------------------------------------------------------------
-- Chat
------------------------------------------------------------------------

-- Event -> the chat type we'd answer in (nil = can't answer there from an addon)
local CHANNELS = {
	CHAT_MSG_GUILD = "GUILD", CHAT_MSG_OFFICER = "OFFICER",
	CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY",
	CHAT_MSG_RAID = "RAID", CHAT_MSG_RAID_LEADER = "RAID", CHAT_MSG_RAID_WARNING = "RAID",
	CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT", CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
	CHAT_MSG_WHISPER = "WHISPER", CHAT_MSG_WHISPER_INFORM = "WHISPER",
	CHAT_MSG_SAY = false, CHAT_MSG_YELL = false, CHAT_MSG_CHANNEL = false, -- addons can't post here
}

local lastSent = {}   -- [chatType..target] = GetTime()
local recent = {}     -- [chatType..target..query] = GetTime() (don't answer the same thing twice in a row)

local function Send(text, chatType, target)
	text = "[StuperCheck] " .. text
	if #text > 255 then text = text:sub(1, 252) .. "..." end
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	local ok = send and pcall(send, text, chatType, nil, target)
	if not ok then Print(text:gsub("^%[StuperCheck%] ", "") .. " |cff888888(couldn't post to chat here)|r") end
end

local function IsMe(author, guid)
	if guid and not IsSecret(guid) and guid == UnitGUID("player") then return true end
	if type(author) ~= "string" or IsSecret(author) then return false end
	local first, surname = UnitName("player")
	local full = (surname and surname ~= "") and (first .. " " .. surname) or first
	local a = author:gsub("%-.*$", "")
	return a == full or a == first
end

local function OnChat(event, msg, author, guid)
	if type(msg) ~= "string" or IsSecret(msg) then return end
	local query = msg:match("^%s*![Ss][Cc]%s+(.+)$")
	if not query then return end
	if not db.enabled then return end
	local chatType = CHANNELS[event]
	local mine = IsMe(author, guid) or event == "CHAT_MSG_WHISPER_INFORM"
	if not mine and not db.others then return end

	local answer = Lookup(query)
	-- Where the answer goes
	if db.private or chatType == false or chatType == nil then
		if mine then Print(answer) end -- someone else asking in say/trade: we can't answer there, so stay quiet
		return
	end
	local target = chatType == "WHISPER" and author or nil
	if chatType == "WHISPER" and (type(author) ~= "string" or IsSecret(author)) then Print(answer) return end
	local now = GetTime()
	local dupe = chatType .. (target or "") .. query:lower()
	if recent[dupe] and now - recent[dupe] < 20 then return end
	recent[dupe] = now
	-- Space replies out a little so a flood of questions can't spam the channel.
	local slot = chatType .. (target or "")
	local wait = math.max(0.3, ((lastSent[slot] or 0) + 1.5) - now)
	lastSent[slot] = now + wait
	C_Timer.After(wait, function() Send(answer, chatType, target) end)
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local function Listen(e) pcall(ev.RegisterEvent, ev, e) end
Listen("ADDON_LOADED"); Listen("PLAYER_LOGIN"); Listen("ITEM_DATA_LOAD_RESULT")
Listen("AUCTION_HOUSE_CLOSED")
for e in pairs(CHANNELS) do Listen(e) end

ev:SetScript("OnEvent", function(self, event, a1, a2, ...)
	if event == "ADDON_LOADED" then
		if a1 ~= ADDON_NAME then return end
		StuperCheckDB = StuperCheckDB or {}
		db = StuperCheckDB
		db.names = db.names or {}
		if db.enabled == nil then db.enabled = true end
		if db.others == nil then db.others = true end
		for id, name in pairs(db.names) do lowerToID[name:lower()] = id end
		return
	end
	if not db then return end
	if event == "PLAYER_LOGIN" then
		-- Give Auctionator a moment to load its database, then index quietly.
		C_Timer.After(8, function()
			if Ready() then BuildIndex(next(db.names) ~= nil) end
		end)
	elseif event == "AUCTION_HOUSE_CLOSED" then
		-- A scan may have added items: index the new ones once Auctionator has processed it.
		C_Timer.After(15, function() BuildIndex(true) end)
	elseif event == "ITEM_DATA_LOAD_RESULT" then
		local id, ok = a1, a2
		if pendingLoad[id] then
			pendingLoad[id] = nil
			if ok then NameOf(id) end
		end
	elseif CHANNELS[event] ~= nil then
		local msg, author = a1, a2
		local guid = select(10, ...) -- arg12
		OnChat(event, msg, author, guid)
	end
end)

------------------------------------------------------------------------
-- Slash
------------------------------------------------------------------------

local function OnOff(v) return v and "|cff60ff60on|r" or "|cffff6060off|r" end

SLASH_STUPERCHECK1 = "/sc"
SLASH_STUPERCHECK2 = "/stupercheck"
SlashCmdList.STUPERCHECK = function(msg)
	msg = Trim(msg or "")
	local cmd, rest = msg:match("^(%S+)%s*(.-)$")
	cmd = (cmd or ""):lower()
	if not db then return end
	if msg == "" or cmd == "help" then
		Print("type |cffffd200!SC <item>|r in guild, party, raid or a whisper to post a price there. |cffffd200/sc <item>|r checks privately.")
		Print(("  /sc on|off - StuperCheck %s.   /sc others - answer other people's !SC (%s).   /sc private - only show answers to you (%s)."):format(
			OnOff(db.enabled), OnOff(db.others), OnOff(db.private)))
		Print("  /sc status - index status.   /sc reindex - rebuild the item name index.")
	elseif cmd == "on" or cmd == "off" then
		db.enabled = cmd == "on"
		Print("!SC in chat is " .. OnOff(db.enabled) .. ".")
	elseif cmd == "others" then
		db.others = not db.others
		Print("answering other people's !SC is " .. OnOff(db.others) .. ".")
	elseif cmd == "private" then
		db.private = not db.private
		Print("private mode is " .. OnOff(db.private) .. (db.private and " - your !SC answers only show to you, and others' are ignored." or "."))
	elseif cmd == "status" then
		local n = 0
		for _ in pairs(db.names) do n = n + 1 end
		local D = ADB()
		local keys = 0
		if D then for _ in pairs(D.db) do keys = keys + 1 end end
		Print(("%d item names indexed, %d Auctionator price entries%s."):format(n, keys,
			indexing and (" - indexing %d of %d"):format(indexDone, indexTotal) or ""))
	elseif cmd == "reindex" then
		wipe(db.names); wipe(lowerToID)
		BuildIndex(false)
	else
		Print(Lookup(msg))
	end
end
