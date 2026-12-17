-------------------------------------------------------------------------------
-- Posting a button to chat. The text is read like a macro: every line starts
-- with a chat command (/raid, /rw, /p, /s, /g ...). A line with no command
-- goes to raid chat. Lines go out one at a time with a short gap so the
-- game's chat throttle never eats one. Preview mode prints to your own chat.
-------------------------------------------------------------------------------
local S = SHRO

local MAXLEN = 240          -- chat allows 255, leave some room
local GAP = .3              -- seconds between lines
local queue = {}
local clock = 0
local pump = CreateFrame("Frame")

local function Pump()
	pump:SetScript("OnUpdate", function()
		clock = clock + (arg1 or 0)
		if clock < GAP then return end
		clock = 0
		local m = table.remove(queue, 1)
		if m then SendChatMessage(m.msg, m.chan) end
		if table.getn(queue) == 0 then pump:SetScript("OnUpdate", nil) end
	end)
end

local CMD = {
	raid = "RAID", ra = "RAID",
	rw = "RW", raidwarning = "RW",
	p = "PARTY", party = "PARTY",
	s = "SAY", say = "SAY",
	y = "YELL", yell = "YELL",
	g = "GUILD", guild = "GUILD",
	o = "OFFICER", officer = "OFFICER",
	bg = "BATTLEGROUND", battleground = "BATTLEGROUND",
}

-- turns a command tag into a real chat channel, or nil when it can't be used right now
local function Resolve(tag)
	local raid, party = GetNumRaidMembers(), GetNumPartyMembers()
	if tag == "RAID" then
		if raid > 0 then return "RAID" end
		if party > 0 then return "PARTY" end
		return nil
	elseif tag == "RW" then
		if raid > 0 then
			if (IsRaidLeader and IsRaidLeader()) or (IsRaidOfficer and IsRaidOfficer()) then
				return "RAID_WARNING"
			end
			return "RAID"
		end
		if party > 0 then return "PARTY" end
		return nil
	elseif tag == "PARTY" then
		if party > 0 or raid > 0 then return "PARTY" end
		return nil
	end
	return tag
end

-- cut a long line into pieces that fit in chat, at spaces where possible
local function Wrap(msg)
	local parts = {}
	while string.len(msg) > MAXLEN do
		local cut = MAXLEN
		local i = MAXLEN
		while i > MAXLEN - 60 do
			if string.sub(msg, i, i) == " " then cut = i; break end
			i = i - 1
		end
		table.insert(parts, string.sub(msg, 1, cut))
		msg = S.Trim(string.sub(msg, cut + 1))
	end
	if msg ~= "" then table.insert(parts, msg) end
	return parts
end

-- reads the text into { tag =, msg = } entries
function S.ParseText(text)
	local out = {}
	for line in string.gfind(text or "", "[^\n]+") do
		line = S.Trim(string.gsub(line, "\r", ""))
		if line ~= "" then
			local tag, msg
			local _, _, cmd, rest = string.find(line, "^/(%a+)%s*(.*)$")
			if cmd then
				tag = CMD[string.lower(cmd)]
				msg = rest
				if not tag then
					S.Print("skipped a line, |cffffff00/" .. cmd .. "|r is not a chat command SHRaidOrganizer can send.")
					msg = nil
				end
			else
				tag, msg = "RAID", line
			end
			if msg and S.Trim(msg) ~= "" then
				local parts = Wrap(S.Trim(msg))
				for i = 1, table.getn(parts) do table.insert(out, { tag = tag, msg = parts[i] }) end
			end
		end
	end
	return out
end

function S.PostSlot(key, i)
	return S.PostMacro(S.GetSlot(key, i), "button " .. i)
end

function S.PostMacro(m, fallback)
	if not m or S.Trim(m.text) == "" then
		S.Print("that button has nothing to post.")
		return false
	end
	local lines = S.ParseText(m.text)
	if table.getn(lines) == 0 then return false end


	if S.db.preview then
		for n = 1, table.getn(lines) do
			local chan = Resolve(lines[n].tag) or lines[n].tag
			DEFAULT_CHAT_FRAME:AddMessage("|cff69ccf0[" .. chan .. "]|r " .. lines[n].msg)
		end
		return true
	end

	local sent, blocked, downgraded = 0, 0, false
	for n = 1, table.getn(lines) do
		local chan = Resolve(lines[n].tag)
		if chan then
			if lines[n].tag == "RW" and chan ~= "RAID_WARNING" then downgraded = true end
			table.insert(queue, { msg = lines[n].msg, chan = chan })
			sent = sent + 1
		else
			blocked = blocked + 1
		end
	end
	if sent > 0 then Pump() end
	if blocked > 0 then
		S.Print("you are not in a party or raid, so " .. blocked .. " line(s) were not sent. Turn on Preview mode to test.")
	end
	if downgraded then
		S.Print("you are not leader or assistant, so /rw lines went to raid chat instead.")
	end
	return sent > 0
end
