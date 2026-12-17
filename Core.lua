-------------------------------------------------------------------------------
-- SHRaidOrganizer core: namespace, saved variables, helpers, events, timers,
-- slash commands. Written for the 1.12 client (Lua 5.0): no # operator, no
-- string.match, no select/varargs, no % operator.
-------------------------------------------------------------------------------
SHRO = SHRO or {}
local S = SHRO

S.MEDIA = "Interface\\AddOns\\SHRaidOrganizer\\Textures\\"
S.TAG = "|cff69ccf0SHRaidOrganizer|r: "
S.BLUE = { .41, .8, .94 }   -- the mage class color, used to tint the logo

-- raid target index 1..8 -> chat name. The chat token is "{Skull}" and so on.
S.MARKS = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }

function S.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(S.TAG .. tostring(msg))
end

-- Runs a chunk of setup code. If it errors, the message is shown in chat at
-- login (1.12 hides Lua errors by default), so a broken part never fails silently.
function S.Try(label, fn)
	local ok, err = pcall(fn)
	if not ok then
		S.loadErrors = S.loadErrors or {}
		table.insert(S.loadErrors, label .. ": " .. tostring(err))
	end
	return ok
end

-------------------------------------------------------------------------------
-- Events and timers run off one hidden frame
-------------------------------------------------------------------------------
local driver = CreateFrame("Frame")
local handlers = {}
local timers = {}

function S.On(ev, fn)
	if not handlers[ev] then
		handlers[ev] = {}
		driver:RegisterEvent(ev)
	end
	table.insert(handlers[ev], fn)
end

function S.After(delay, fn)
	table.insert(timers, { t = GetTime() + delay, fn = fn })
end

driver:SetScript("OnEvent", function()
	local list = handlers[event]
	if list then
		for i = 1, table.getn(list) do list[i](arg1) end
	end
end)

driver:SetScript("OnUpdate", function()
	if table.getn(timers) > 0 then
		local now = GetTime()
		local i = 1
		while i <= table.getn(timers) do
			local tm = timers[i]
			if now >= tm.t then
				table.remove(timers, i)
				tm.fn()
			else
				i = i + 1
			end
		end
	end
end)

-------------------------------------------------------------------------------
-- Saved variables
-------------------------------------------------------------------------------
local DEFAULTS = {
	minimapPos = 225,
	minimapHidden = false,
	minimapSpin = true,       -- the logo on the minimap button does its quick spin
	clickPosts = false,       -- left-click on a button posts it (right-click then selects)
	preview = false,          -- print to your own chat instead of sending
	scale = 1,
	last = "aq40",            -- the raid or dungeon that is open
}

S.On("ADDON_LOADED", function(name)
	if not name or not string.find(string.lower(name), "^shraidorganizer") then return end
	if type(SHRaidOrganizerDB) ~= "table" then SHRaidOrganizerDB = {} end
	local db = SHRaidOrganizerDB
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	S.db = db
	if S.InitData then S.InitData() end
end)

S.On("PLAYER_LOGIN", function()
	if S.loadErrors then
		for i = 1, table.getn(S.loadErrors) do S.Print("|cffff5555error|r " .. S.loadErrors[i]) end
	end
end)

-------------------------------------------------------------------------------
-- Small helpers
-------------------------------------------------------------------------------
function S.Trim(s)
	s = tostring(s or "")
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

-- "gueze" -> "Gueze"
function S.NiceName(s)
	s = S.Trim(s)
	if s == "" or string.find(s, "%s") then return s end
	return string.upper(string.sub(s, 1, 1)) .. string.lower(string.sub(s, 2))
end

function S.InGroup()
	return GetNumRaidMembers() > 0 or GetNumPartyMembers() > 0
end

-- everyone in the group right now: { name =, class = (english token) }, sorted by name
function S.Roster()
	local list = {}
	local n = GetNumRaidMembers()
	if n > 0 then
		for i = 1, n do
			local name, rank, subgroup, level, class, fileName = GetRaidRosterInfo(i)
			if name then table.insert(list, { name = name, class = fileName or "" }) end
		end
	else
		local _, token = UnitClass("player")
		table.insert(list, { name = UnitName("player"), class = token or "" })
		for i = 1, GetNumPartyMembers() do
			local name = UnitName("party" .. i)
			if name then
				local _, tk = UnitClass("party" .. i)
				table.insert(list, { name = name, class = tk or "" })
			end
		end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

-- lowercase name -> true, for checking who is in the group
function S.RosterSet()
	local set = {}
	local list = S.Roster()
	for i = 1, table.getn(list) do set[string.lower(list[i].name)] = true end
	return set
end

function S.ClassColor(token)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------
SLASH_SHRO1 = "/shro"
SLASH_SHRO2 = "/raidorganizer"
SlashCmdList["SHRO"] = function(msg)
	-- "/shro att ..." is the attendance commands (same as /shatt), names keep their case
	local _, _, attRest = string.find(msg or "", "^%s*[aA][tT][tT]%s*(.-)%s*$")
	if attRest and S.Att and S.Att.Run then
		local ok, err = pcall(S.Att.Run, attRest)
		if not ok then S.Print("|cffff5555error|r " .. tostring(err)) end
		return
	end
	msg = string.lower(S.Trim(msg))
	local _, _, n = string.find(msg, "^post%s+(%d+)$")
	if n then
		S.PostSlot(S.db.last, tonumber(n))
	elseif msg == "preview" then
		S.db.preview = not S.db.preview
		S.Print("preview " .. (S.db.preview and "on, posts go to your own chat" or "off, posts go to the group"))
		if S.UI and S.UI.Refresh then S.UI.Refresh() end
	elseif msg == "bar" then
		S.db.bar.shown = not S.db.bar.shown
		if S.BarRefresh then S.BarRefresh() end
		if S.UI and S.UI.Refresh then S.UI.Refresh() end
	elseif msg == "icons" then
		if S.UI and S.UI.IconReport then S.UI.IconReport() end
	elseif msg == "" or msg == "show" or msg == "toggle" then
		S.UI.Toggle()
	else
		S.Print("/shro opens the window. /shro post <number> posts that button of the open raid or dungeon. /shro preview toggles preview mode. /shro bar shows or hides the action bar. /shro att (or /shatt) is attendance: /shro att opens it, /shro att help lists the commands.")
	end
end
