-------------------------------------------------------------------------------
-- Roster: paste a signup roster (JSON export or a plain list of names), then
-- invite everyone on it and move people into their raid groups.
-------------------------------------------------------------------------------
local S = SHRO

-------------------------------------------------------------------------------
-- A small JSON reader (Lua 5.0 has none). Raises an error on bad input.
-------------------------------------------------------------------------------
local function SkipSpace(s, i)
	local _, e = string.find(s, "^[ \t\r\n]*", i)
	return (e or (i - 1)) + 1
end

local ReadValue

local function ReadString(s, i)
	-- s[i] is the opening quote
	local out = ""
	i = i + 1
	while true do
		local a = string.find(s, '["\\]', i)
		if not a then error("unterminated string") end
		out = out .. string.sub(s, i, a - 1)
		local c = string.sub(s, a, a)
		if c == '"' then return out, a + 1 end
		local n = string.sub(s, a + 1, a + 1)
		if n == "n" then out = out .. "\n"
		elseif n == "t" then out = out .. "\t"
		elseif n == "u" then
			local code = tonumber(string.sub(s, a + 2, a + 5), 16) or 63
			if code < 128 then out = out .. string.char(code) else out = out .. "?" end
			a = a + 4
		else out = out .. n end
		i = a + 2
	end
end

ReadValue = function(s, i)
	i = SkipSpace(s, i)
	local c = string.sub(s, i, i)
	if c == "{" then
		local obj = {}
		i = SkipSpace(s, i + 1)
		if string.sub(s, i, i) == "}" then return obj, i + 1 end
		while true do
			i = SkipSpace(s, i)
			if string.sub(s, i, i) ~= '"' then error("expected a key") end
			local k
			k, i = ReadString(s, i)
			i = SkipSpace(s, i)
			if string.sub(s, i, i) ~= ":" then error("expected :") end
			local v
			v, i = ReadValue(s, i + 1)
			obj[k] = v
			i = SkipSpace(s, i)
			local d = string.sub(s, i, i)
			if d == "}" then return obj, i + 1 end
			if d ~= "," then error("expected , or }") end
			i = i + 1
		end
	elseif c == "[" then
		local arr = {}
		i = SkipSpace(s, i + 1)
		if string.sub(s, i, i) == "]" then return arr, i + 1 end
		while true do
			local v
			v, i = ReadValue(s, i)
			table.insert(arr, v)
			i = SkipSpace(s, i)
			local d = string.sub(s, i, i)
			if d == "]" then return arr, i + 1 end
			if d ~= "," then error("expected , or ]") end
			i = i + 1
		end
	elseif c == '"' then
		return ReadString(s, i)
	elseif string.sub(s, i, i + 3) == "true" then return true, i + 4
	elseif string.sub(s, i, i + 4) == "false" then return false, i + 5
	elseif string.sub(s, i, i + 3) == "null" then return false, i + 4
	else
		local a, e = string.find(s, "^-?%d+%.?%d*[eE]?[+-]?%d*", i)
		if not a then error("unexpected character") end
		return tonumber(string.sub(s, a, e)) or 0, e + 1
	end
end

-------------------------------------------------------------------------------
-- Pulling names and groups out of whatever layout the export has
-------------------------------------------------------------------------------
local NAME_KEYS = { "name", "Name", "character", "charName", "charname", "player", "playerName", "playername", "ign" }
local GROUP_KEYS = { "groups", "Groups", "parties", "party", "raidGroups", "columns", "Columns" }
local MEMBER_KEYS = { "slots", "members", "players", "characters", "units", "Slots", "Members", "Players", "entries" }
local NUM_KEYS = { "group", "party", "subgroup", "column", "groupNumber", "groupId", "partyId" }

local function CleanName(n)
	n = S.Trim(n)
	local _, _, first = string.find(n, "^([^%s%-%(%[,;]+)")
	if not first then return nil end
	local low = string.lower(first)
	if low == "empty" or low == "none" or low == "open" or low == "-" then return nil end
	return first
end

local function NameOf(t)
	if type(t) == "string" then return CleanName(t) end
	if type(t) ~= "table" then return nil end
	for i = 1, table.getn(NAME_KEYS) do
		local v = t[NAME_KEYS[i]]
		if type(v) == "string" and v ~= "" then return CleanName(v) end
	end
	return nil
end

local function MembersOf(t)
	if type(t) ~= "table" then return nil end
	for i = 1, table.getn(MEMBER_KEYS) do
		if type(t[MEMBER_KEYS[i]]) == "table" then return t[MEMBER_KEYS[i]] end
	end
	return nil
end

local function PlayersIn(node)
	local list = {}
	if type(node) ~= "table" then return list end
	local arr = node
	if node[1] == nil then arr = MembersOf(node) or {} end
	for i = 1, table.getn(arr) do
		local n = NameOf(arr[i])
		if n then table.insert(list, n) end
	end
	return list
end

-- an array whose items are groups (arrays, or objects holding a member list)
local function AsGroups(arr)
	if type(arr) ~= "table" or arr[1] == nil then return nil end
	local groups, any = {}, false
	for i = 1, table.getn(arr) do
		local e = arr[i]
		if type(e) ~= "table" then return nil end
		if e[1] == nil and not MembersOf(e) then return nil end   -- a player, not a group
		local p = PlayersIn(e)
		if table.getn(p) > 0 then any = true end
		table.insert(groups, p)
	end
	if not any then return nil end
	return groups
end

local function FindGroups(node, depth)
	if type(node) ~= "table" or depth > 6 then return nil end
	if node[1] ~= nil then
		local g = AsGroups(node)
		if g then return g end
	else
		for i = 1, table.getn(GROUP_KEYS) do
			local g = AsGroups(node[GROUP_KEYS[i]])
			if g then return g end
		end
	end
	for _, child in pairs(node) do
		local g = FindGroups(child, depth + 1)
		if g then return g end
	end
	return nil
end

-- a flat array of players, put into groups by a number field or five at a time
local function FindFlat(node, depth)
	if type(node) ~= "table" or depth > 6 then return nil end
	if node[1] ~= nil and type(node[1]) == "table" and NameOf(node[1]) then
		return node
	end
	for _, child in pairs(node) do
		local f = FindFlat(child, depth + 1)
		if f then return f end
	end
	return nil
end

local function Bucket(flat)
	local groups, byNum = {}, false
	for i = 1, table.getn(flat) do
		local e = flat[i]
		local n = NameOf(e)
		if n then
			local g
			for k = 1, table.getn(NUM_KEYS) do
				local v = e[NUM_KEYS[k]]
				if type(v) == "number" then g = v; break end
			end
			if g then
				byNum = true
				if g < 1 then g = g + 1 end
				groups[g] = groups[g] or {}
				table.insert(groups[g], n)
			end
		end
	end
	if not byNum then
		groups = {}
		local g, c = 1, 0
		for i = 1, table.getn(flat) do
			local n = NameOf(flat[i])
			if n then
				if c >= 5 then g = g + 1; c = 0 end
				groups[g] = groups[g] or {}
				table.insert(groups[g], n)
				c = c + 1
			end
		end
	end
	return groups
end

-- plain text: "Group 2" headings, or blank lines between groups, or just names five at a time
local function ParseText(text)
	local groups, cur, curN = {}, nil, 0
	local sawHeading, sawBlank = false, false
	local blocks = { {} }
	local explicit = {}
	local heading
	for line in string.gfind(text .. "\n", "([^\n]*)\n") do
		line = S.Trim(string.gsub(line, "\r", ""))
		local _, _, num = string.find(string.lower(line), "^group%s*(%d+)")
		if not num then _, _, num = string.find(string.lower(line), "^party%s*(%d+)") end
		if line == "" then
			if table.getn(blocks[table.getn(blocks)]) > 0 then
				table.insert(blocks, {})
				sawBlank = true
			end
		elseif num then
			sawHeading = true
			heading = tonumber(num)
			explicit[heading] = explicit[heading] or {}
			blocks.current = heading
		else
			for tok in string.gfind(line, "[^%s,;]+") do
				local n = CleanName(tok)
				if n and not string.find(tok, "^%d+$") then
					if sawHeading and blocks.current then
						table.insert(explicit[blocks.current], n)
					else
						table.insert(blocks[table.getn(blocks)], n)
					end
				end
			end
		end
	end
	if sawHeading then return explicit end
	if sawBlank then
		local g = 0
		for i = 1, table.getn(blocks) do
			if table.getn(blocks[i]) > 0 then g = g + 1; groups[g] = blocks[i] end
		end
		return groups
	end
	local flat = blocks[1]
	local g, c = 1, 0
	for i = 1, table.getn(flat) do
		if c >= 5 then g = g + 1; c = 0 end
		groups[g] = groups[g] or {}
		table.insert(groups[g], flat[i])
		c = c + 1
	end
	return groups
end

-- One line per group, players separated by commas: "-" is an empty slot and
-- "A / B" lists two characters for the same person.
local function ParseColumns(text)
	local groups = {}
	for line in string.gfind(text .. "\n", "([^\n]*)\n") do
		line = S.Trim(string.gsub(line, "\r", ""))
		if line ~= "" then
			local g = {}
			for tok in string.gfind(line, "[^,;\t]+") do
				tok = S.Trim(tok)
				if tok ~= "" and tok ~= "-" then
					local slot = {}
					for alt in string.gfind(tok, "[^/]+") do
						local n = CleanName(alt)
						if n then table.insert(slot, n) end
					end
					if table.getn(slot) > 0 then table.insert(g, slot) end
				end
			end
			table.insert(groups, g)
		end
	end
	return groups
end

local function HasHeading(text)
	for line in string.gfind(text .. "\n", "([^\n]*)\n") do
		local l = string.lower(S.Trim(line))
		if string.find(l, "^group%s*%d") or string.find(l, "^party%s*%d") then return true end
	end
	return false
end

-- wraps plain names into slots, so every roster entry is a list of characters
local function AsSlots(groups)
	local out = {}
	for g, list in pairs(groups) do
		local o = {}
		for i = 1, table.getn(list) do
			if type(list[i]) == "string" then table.insert(o, { list[i] }) else table.insert(o, list[i]) end
		end
		out[g] = o
	end
	return out
end

-- Saved nicknames: a name in the export -> the character name(s) to use. The
-- value may list two characters with a slash.
local function ApplyNicknames(groups)
	local map = S.db and S.db.nicknames
	for g, list in pairs(groups) do
		for i = 1, table.getn(list) do
			local slot = list[i]
			local orig, new = {}, {}
			for a = 1, table.getn(slot) do
				orig[a] = slot[a]
				local m = map and map[string.lower(slot[a])]
				if m then
					for part in string.gfind(m.to, "[^/%s,]+") do table.insert(new, part) end
				else
					table.insert(new, slot[a])
				end
			end
			new.orig = orig
			list[i] = new
		end
	end
	return groups
end

function S.AddNickname(from, to)
	from, to = S.Trim(from), S.Trim(to)
	if from == "" or to == "" then return false end
	S.db.nicknames[string.lower(from)] = { from = from, to = to }
	return true
end

function S.RemoveNickname(key)
	S.db.nicknames[key] = nil
end

-- the saved nicknames, sorted by name
function S.NicknameList()
	local list = {}
	for key, m in pairs(S.db.nicknames) do table.insert(list, { key = key, from = m.from, to = m.to }) end
	table.sort(list, function(a, b) return a.key < b.key end)
	return list
end

-- export names that have no character in your group yet (while you are in one)
function S.RosterUnmatched(groups)
	local out, seen = {}, {}
	if not S.InGroup() or not groups then return out end
	local here = S.RosterSet()
	for g = 1, 8 do
		local list = groups[g] or {}
		for i = 1, table.getn(list) do
			local _, present = S.RosterPick(list[i], here)
			local o = list[i].orig and list[i].orig[1] or list[i][1]
			if not present and o and not seen[string.lower(o)] then
				seen[string.lower(o)] = true
				table.insert(out, o)
			end
		end
	end
	return out
end

-- returns { [1..8] = { slot, ... } } where a slot is a list of character names,
-- or nil and a reason. Also the player count and how many did not fit.
function S.ParseRoster(text)
	text = S.Trim(text or "")
	if text == "" then return nil, "nothing pasted yet" end
	local groups
	local first = string.sub(text, 1, 1)
	if first == "{" or first == "[" then
		local ok, tree = pcall(ReadValue, text, 1)
		if not ok then return nil, "that doesn't read as JSON" end
		local g = FindGroups(tree, 0)
		if g then
			groups = AsSlots(g)
		else
			local flat = FindFlat(tree, 0)
			if flat then groups = AsSlots(Bucket(flat)) end
		end
		if not groups then return nil, "no players with names were found in that JSON" end
	elseif string.find(text, "[,;\t/]") and not HasHeading(text) then
		groups = ParseColumns(text)
	else
		groups = AsSlots(ParseText(text))
	end
	groups = ApplyNicknames(groups)
	local out, extra, max = {}, 0, 0
	for g in pairs(groups) do if g > max then max = g end end
	for g = 1, max do
		local list = groups[g] or {}
		local o = {}
		for i = 1, table.getn(list) do
			if g <= 8 and table.getn(o) < 5 then table.insert(o, list[i]) else extra = extra + 1 end
		end
		if g <= 8 then out[g] = o else extra = extra + table.getn(list) end
	end
	local total = 0
	for g = 1, 8 do
		out[g] = out[g] or {}
		total = total + table.getn(out[g])
	end
	if total == 0 then return nil, "no names were found" end
	return out, nil, total, extra
end

-------------------------------------------------------------------------------
-- Who is where right now
-------------------------------------------------------------------------------
local function RaidState()
	local st = {}
	for i = 1, GetNumRaidMembers() do
		local name, rank, sub = GetRaidRosterInfo(i)
		if name then table.insert(st, { idx = i, name = name, l = string.lower(name), sub = sub }) end
	end
	return st
end

local function CanLead()
	return (IsRaidLeader and IsRaidLeader()) or (IsRaidOfficer and IsRaidOfficer())
end

-- The character used for a slot: one already in the group if there is one,
-- otherwise the first one listed.
local function Pick(slot, here)
	for i = 1, table.getn(slot) do
		if here[string.lower(slot[i])] then return slot[i], true end
	end
	return slot[1], false
end
S.RosterPick = Pick

-- lowercase character name -> wanted group
local function WantMap(groups)
	local here = S.RosterSet()
	local want, n = {}, 0
	for g = 1, 8 do
		local list = groups[g] or {}
		for i = 1, table.getn(list) do
			local name = Pick(list[i], here)
			want[string.lower(name)] = g
			n = n + 1
		end
	end
	return want, n
end

-- how many roster slots there are, and how many already have a character in the group
function S.RosterStatus(groups)
	local here = S.RosterSet()
	local n, inRaid = 0, 0
	for g = 1, 8 do
		local list = groups[g] or {}
		for i = 1, table.getn(list) do
			n = n + 1
			local _, present = Pick(list[i], here)
			if present then inRaid = inRaid + 1 end
		end
	end
	return n, inRaid
end

-------------------------------------------------------------------------------
-- Invite everyone who is not in the group yet
-------------------------------------------------------------------------------
local convertUntil = 0

function S.RosterInvite(groups)
	local invite = InviteByName or InviteUnit
	if not invite then S.Print("this client has no invite function."); return end
	local here = S.RosterSet()
	local me = string.lower(UnitName("player"))
	local names = {}
	for g = 1, 8 do
		local list = groups[g] or {}
		for i = 1, table.getn(list) do
			local name, present = Pick(list[i], here)
			-- one of the characters may be me
			local mine = false
			for a = 1, table.getn(list[i]) do
				if string.lower(list[i][a]) == me then mine = true end
			end
			if not present and not mine then table.insert(names, name) end
		end
	end
	if table.getn(names) == 0 then S.Print("everyone on the roster is already in your group."); return end
	if S.db.preview then
		S.Print("preview: would invite " .. table.concat(names, ", "))
		return
	end
	if GetNumRaidMembers() > 0 and not CanLead() then
		S.Print("you need to be raid leader or an assistant to invite.")
		return
	end
	convertUntil = GetTime() + 180
	for i = 1, table.getn(names) do
		local nm = names[i]
		S.After((i - 1) * .7, function() invite(nm) end)
	end
	S.Print("inviting " .. table.getn(names) .. " player(s). Where two characters are listed, the first one is invited.")
end

-- once the first invite is accepted, turn the party into a raid so the rest can join
S.On("PARTY_MEMBERS_CHANGED", function()
	if GetTime() < convertUntil and GetNumRaidMembers() == 0 and GetNumPartyMembers() >= 1
		and IsPartyLeader and IsPartyLeader() and ConvertToRaid then
		ConvertToRaid()
	end
end)

-------------------------------------------------------------------------------
-- Move people into their groups, one move at a time
-------------------------------------------------------------------------------
local arranging = false

function S.RosterArrange(groups)
	if arranging then return end
	if GetNumRaidMembers() == 0 then S.Print("you are not in a raid."); return end
	if not CanLead() then S.Print("you need to be raid leader or an assistant to move people."); return end
	local want = WantMap(groups)
	if S.db.preview then S.Print("preview: groups would be arranged to match the roster."); return end

	arranging = true
	local steps = 0
	local blocked = {}

	local function Finish()
		arranging = false
		local here = S.RosterSet()
		local missing = {}
		for g = 1, 8 do
			local list = groups[g] or {}
			for i = 1, table.getn(list) do
				local name, present = Pick(list[i], here)
				if not present then table.insert(missing, name) end
			end
		end
		local msg = "groups arranged."
		if table.getn(missing) > 0 then msg = msg .. " Not in the raid: " .. table.concat(missing, ", ") .. "." end
		S.Print(msg)
		if S.UI and S.UI.Refresh then S.UI.Refresh() end
	end

	local function Step()
		steps = steps + 1
		if steps > 80 or GetNumRaidMembers() == 0 then Finish(); return end
		local st = RaidState()
		local count = {}
		for i = 1, table.getn(st) do count[st[i].sub] = (count[st[i].sub] or 0) + 1 end
		for i = 1, table.getn(st) do
			local m = st[i]
			local g = want[m.l]
			if g and m.sub ~= g and not blocked[m.l] then
				if (count[g] or 0) < 5 then
					SetRaidSubgroup(m.idx, g)
					S.After(.7, Step)
					return
				end
				-- the group is full: swap with someone who does not belong there
				local best, any
				for j = 1, table.getn(st) do
					local o = st[j]
					if o.sub == g and want[o.l] ~= g then
						if want[o.l] == m.sub then best = o; break end
						any = any or o
					end
				end
				local cand = best or any
				if cand then
					SwapRaidSubgroup(m.idx, cand.idx)
					S.After(.7, Step)
					return
				end
				blocked[m.l] = true
			end
		end
		Finish()
	end
	Step()
end
