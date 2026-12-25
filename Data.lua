-------------------------------------------------------------------------------
-- Raid and dungeon list, and the saved buttons. Every raid or dungeon has
-- NSLOTS buttons. A button is { name, icon, text } where text is macro style:
-- one chat line per row, starting with /raid, /rw, /p and so on.
-------------------------------------------------------------------------------
local S = SHRO

S.COLS, S.ROWS = 8, 4
S.NSLOTS = S.COLS * S.ROWS
S.DEFAULT_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
S.SKULL_ICON = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"

S.GROUPS = {
	{ "raid", "Raids" },
	{ "dungeon", "Dungeons" },
	{ "world", "World Bosses" },
	{ "personal", "Personal" },
}

-- key, name, group
S.INSTANCES = {
	{ "ubrs", "Upper Blackrock Spire", "raid" },
	{ "lkh", "Lower Karazhan Halls", "raid" },
	{ "aq20", "Ruins of Ahn'Qiraj", "raid" },
	{ "zg", "Zul'Gurub", "raid" },
	{ "mc", "Molten Core", "raid" },
	{ "ony", "Onyxia's Lair", "raid" },
	{ "es", "Emerald Sanctum", "raid" },
	{ "bwl", "Blackwing Lair", "raid" },
	{ "tmh", "Timbermaw Hold", "raid" },
	{ "aq40", "Temple of Ahn'Qiraj", "raid" },
	{ "naxx", "Naxxramas", "raid" },
	{ "kara", "Tower of Karazhan", "raid" },
	{ "ros", "Ruins of Silvermoon", "raid" },

	{ "rfc", "Ragefire Chasm (13-19)", "dungeon" },
	{ "fh", "Frostmane Hollow (13-20)", "dungeon" },
	{ "vc", "The Deadmines (16-24)", "dungeon" },
	{ "wc", "Wailing Caverns (16-25)", "dungeon" },
	{ "sfk", "Shadowfang Keep (20-28)", "dungeon" },
	{ "bfd", "Blackfathom Deeps (22-31)", "dungeon" },
	{ "stock", "The Stockade (23-32)", "dungeon" },
	{ "wcan", "Windhorn Canyon (25-33)", "dungeon" },
	{ "dr", "Dragonmaw Retreat (26-35)", "dungeon" },
	{ "gnome", "Gnomeregan (28-37)", "dungeon" },
	{ "rfk", "Razorfen Kraul (29-36)", "dungeon" },
	{ "smg", "Scarlet Monastery: Graveyard (30-37)", "dungeon" },
	{ "swr", "Stormwrought Ruins (32-40)", "dungeon" },
	{ "sml", "Scarlet Monastery: Library (32-40)", "dungeon" },
	{ "cg", "Crescent Grove (33-39)", "dungeon" },
	{ "sma", "Scarlet Monastery: Armory (34-42)", "dungeon" },
	{ "rfd", "Razorfen Downs (35-44)", "dungeon" },
	{ "smc", "Scarlet Monastery: Cathedral (35-45)", "dungeon" },
	{ "ulda", "Uldaman (41-50)", "dungeon" },
	{ "zf", "Zul'Farrak (42-51)", "dungeon" },
	{ "gil", "Gilneas City (43-52)", "dungeon" },
	{ "mara", "Maraudon (43-54)", "dungeon" },
	{ "st", "Temple of Atal'Hakkar (46-54)", "dungeon" },
	{ "brd", "Blackrock Depths (50-60)", "dungeon" },
	{ "hq", "Hateforge Quarry (51-60)", "dungeon" },
	{ "dme", "Dire Maul: East (55-60)", "dungeon" },
	{ "dmw", "Dire Maul: West (57-60)", "dungeon" },
	{ "dmn", "Dire Maul: North (57-60)", "dungeon" },
	{ "scholo", "Scholomance (58-60)", "dungeon" },
	{ "strat", "Stratholme (58-60)", "dungeon" },
	{ "lbrs", "Lower Blackrock Spire (60)", "dungeon" },
	{ "kc", "Karazhan Crypt (60)", "dungeon" },
	{ "bm", "Caverns of Time: Black Morass (60)", "dungeon" },
	{ "sv", "Stormwind Vault (60)", "dungeon" },

	{ "azu", "Azuregos (Azshara)", "world" },
	{ "cla", "Cla'ckora (Azshara)", "world" },
	{ "con", "Concavius (Desolace)", "world" },
	{ "eme", "Emeriss (Ashenvale, Duskwood, Feralas, or The Hinterlands)", "world" },
	{ "let", "Lethon (Ashenvale, Duskwood, Feralas, or The Hinterlands)", "world" },
	{ "kaz", "Lord Kazzak (Blasted Lands)", "world" },
	{ "nov", "Nerubian Overseer (Eastern Plaguelands)", "world" },
	{ "ost", "Ostarius (Tanaris)", "world" },
	{ "snb", "Snowball (Winter Veil Vale)", "world" },
	{ "tae", "Taerar (Ashenvale, Duskwood, Feralas, or The Hinterlands)", "world" },
	{ "cow", "The Cow King (Mumu Grove / Elwynn Forest)", "world" },
	{ "yso", "Ysondre (Ashenvale, Duskwood, Feralas, or The Hinterlands)", "world" },

	-- your own buttons, not tied to a raid
	{ "pgen", "General", "personal" },
	{ "pcls", "Class", "personal" },
	{ "ppvp", "PvP", "personal" },
	{ "pmisc", "Misc", "personal" },
}

-- the first dropdown: category, and which groups of the list it holds
S.CATS = {
	{ "raid", "Raids", { "raid" } },
	{ "dungeon", "Dungeons", { "dungeon" } },
	{ "world", "World Bosses", { "world" } },
	{ "personal", "Personal", { "personal" } },
}

function S.CatOf(key)
	for i = 1, table.getn(S.INSTANCES) do
		if S.INSTANCES[i][1] == key then
			local g = S.INSTANCES[i][3]
			for c = 1, table.getn(S.CATS) do
				for j = 1, table.getn(S.CATS[c][3]) do
					if S.CATS[c][3][j] == g then return S.CATS[c][1] end
				end
			end
		end
	end
	return "raid"
end

function S.CatName(cat)
	for c = 1, table.getn(S.CATS) do
		if S.CATS[c][1] == cat then return S.CATS[c][2] end
	end
	return "Raids"
end

-- first instance of a category
local function FirstOf(cat)
	for i = 1, table.getn(S.INSTANCES) do
		if S.CatOf(S.INSTANCES[i][1]) == cat then return S.INSTANCES[i][1] end
	end
end

-- open a category: comes back to the raid or dungeon last used in it
function S.SetCategory(cat)
	local k = S.db.lastBy[cat]
	if not k or S.CatOf(k) ~= cat then k = FirstOf(cat) end
	S.db.last = k
end

-- open an instance and remember it for its category
function S.SetInstance(key)
	S.db.last = key
	S.db.lastBy[S.CatOf(key)] = key
end

local byKey = {}
for i = 1, table.getn(S.INSTANCES) do byKey[S.INSTANCES[i][1]] = S.INSTANCES[i] end

function S.InstanceName(key)
	return (byKey[key] and byKey[key][2]) or "?"
end

-- the macro-style starting text, the same layout as the old hand-made macros
function S.Template(boss)
	boss = S.Trim(boss or "")
	if boss == "" then boss = "Boss" end
	return "/raid ***ASSIGNMENTS - " .. boss .. "***\n"
		.. "/raid Boss= | {Skull}= | {Cross}= | {Square}= | {Moon}= | {Triangle}= | {Diamond}= | {Circle}= | {Star}=\n"
		.. "/rw ***KILL ORDER***\n"
		.. "/rw {Skull}>{Cross}>{Star}>{Diamond}>{Circle}>{Moon}>{Square}>{Triangle}"
end

-- the starter buttons older versions made, only used to clean them up
local AQ40 = {
	{ "Skeram", "The Prophet Skeram" },
	{ "Bugs", "Bug Trio" },
	{ "Sartura", "Battleguard Sartura" },
	{ "Fankriss", "Fankriss" },
	{ "Visc", "Viscidus" },
	{ "Huhu", "Princess Huhuran" },
	{ "Twins", "Twin Emperors" },
	{ "Ouro", "Ouro" },
	{ "C'Thun", "C'Thun" },
	{ "Trash", "AQ40 Trash" },
}

function S.InitData()
	local db = S.db
	if type(db.macros) ~= "table" then db.macros = {} end
	if not byKey[db.last] then db.last = "aq40" end
	if type(db.lastBy) ~= "table" then db.lastBy = {} end
	if type(db.bar) ~= "table" then db.bar = {} end
	local bar = db.bar
	if bar.shown == nil then bar.shown = true end
	if bar.locked == nil then bar.locked = false end
	if type(bar.count) ~= "number" or bar.count < 1 or bar.count > 15 then bar.count = 6 end
	if type(bar.pages) ~= "table" then bar.pages = {} end
	if type(bar.slots) == "table" then
		-- older versions had one set of bar slots; they become the open raid or dungeon's page
		if next(bar.slots) and not bar.pages[db.last] then bar.pages[db.last] = bar.slots end
		bar.slots = nil
	end
	db.nextId = tonumber(db.nextId) or 0
	if type(db.nicknames) ~= "table" then db.nicknames = {} end
	db.lastBy[S.CatOf(db.last)] = db.last
	-- earlier versions filled Temple of Ahn'Qiraj with starter buttons. Remove the ones that
	-- were never edited, so every raid and dungeon starts empty.
	if not db.unseeded then
		db.unseeded = true
		local t = db.macros.aq40
		if type(t) == "table" then
			for i = 1, table.getn(AQ40) do
				local m = t[i]
				if type(m) == "table" and m.name == AQ40[i][1] and m.text == S.Template(AQ40[i][2]) then t[i] = nil end
			end
		end
	end
	-- clean up anything odd in the saved data
	-- A place that is not in this version's list keeps its macros (they show up again
	-- when the place is back), so an older or changed list never costs anyone their text.
	for key, t in pairs(db.macros) do
		if type(t) ~= "table" then
			db.macros[key] = nil
		else
			for i, m in pairs(t) do
				if type(m) ~= "table" then
					t[i] = nil
				else
					if type(m.name) ~= "string" then m.name = "" end
					if type(m.text) ~= "string" then m.text = "" end
					if type(m.icon) ~= "string" then m.icon = nil end
					if type(m.id) ~= "number" then m.id = nil elseif m.id > db.nextId then db.nextId = m.id end
					if m.icon == "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" then m.icon = S.SKULL_ICON end
				end
			end
		end
	end
	S.BackupMacros()
end

-- A dated copy of every macro, taken when the game loads and the macros have changed
-- since the last copy. The newest 5 are kept in the saved data (db.macroBackups).
local function Fingerprint(macros)
	local keys = {}
	for key in pairs(macros) do table.insert(keys, key) end
	table.sort(keys)
	local parts = {}
	for _, key in ipairs(keys) do
		local t = macros[key]
		local idx = {}
		for i in pairs(t) do table.insert(idx, i) end
		table.sort(idx)
		for _, i in ipairs(idx) do
			local m = t[i]
			if S.SlotUsed(m) then
				table.insert(parts, key .. "#" .. i .. "#" .. (m.name or "") .. "#" .. (m.text or "") .. "#" .. (m.icon or ""))
			end
		end
	end
	return table.concat(parts, "\n")
end

local function CopyMacros(macros)
	local out = {}
	for key, t in pairs(macros) do
		out[key] = {}
		for i, m in pairs(t) do
			if S.SlotUsed(m) then out[key][i] = { name = m.name, text = m.text, icon = m.icon, id = m.id } end
		end
	end
	return out
end

function S.BackupMacros()
	local db = S.db
	if type(db.macroBackups) ~= "table" then db.macroBackups = {} end
	local list = db.macroBackups
	local text = Fingerprint(db.macros)
	if text == "" then return end
	local print_ = 5381
	for j = 1, string.len(text) do print_ = math.mod(print_ * 33 + string.byte(text, j), 16777213) end
	local last = list[table.getn(list)]
	if last and last.print == print_ then return end
	local stamp = date and date("%Y-%m-%d %H:%M") or tostring(time())
	table.insert(list, { date = stamp, print = print_, macros = CopyMacros(db.macros) })
	while table.getn(list) > 5 do table.remove(list, 1) end
end

function S.Macros(key)
	local t = S.db.macros[key]
	if not t then t = {}; S.db.macros[key] = t end
	return t
end

function S.GetSlot(key, i)
	local t = S.db.macros[key]
	return t and t[i]
end

-- gets the button, making an empty one if there is none yet
function S.Slot(key, i)
	local t = S.Macros(key)
	if not t[i] then t[i] = { name = "", text = "" } end
	return t[i]
end

function S.SlotUsed(m)
	return m and (S.Trim(m.name) ~= "" or S.Trim(m.text) ~= "")
end

function S.CountUsed(key)
	local t = S.db.macros[key]
	local n = 0
	if t then
		for k, m in pairs(t) do
			if type(k) == "number" and S.SlotUsed(m) then n = n + 1 end
		end
	end
	return n
end

-- first empty slot number (the lowest one not used)
function S.FirstFree(key)
	local t = S.db.macros[key]
	local i = 1
	while t and S.SlotUsed(t[i]) do i = i + 1 end
	return i
end

-- adds a button in the first free slot; never replaces an existing one
function S.AddMacro(key, name, icon, text)
	local t = S.Macros(key)
	local i = S.FirstFree(key)
	t[i] = { name = name, icon = icon, text = text }
	return i
end

function S.ClearInstance(key)
	S.db.macros[key] = nil
end

-------------------------------------------------------------------------------
-- Replace a player's name in the text of the buttons. Matches whole names only,
-- ignoring case, so "Sut" does not change "Sutrius".
-------------------------------------------------------------------------------
local function IsLetter(c)
	return c ~= "" and (string.find(c, "^%a$") ~= nil or string.byte(c) > 127)
end

local function ReplaceWord(text, from, to)
	local lower = string.lower(text)
	local f = string.lower(from)
	local out, pos, count = "", 1, 0
	local flen = string.len(f)
	while true do
		local s, e = string.find(lower, f, pos, true)
		if not s then break end
		local before = (s > 1) and string.sub(text, s - 1, s - 1) or ""
		local after = string.sub(text, e + 1, e + 1)
		if IsLetter(before) or IsLetter(after) then
			out = out .. string.sub(text, pos, e)
		else
			out = out .. string.sub(text, pos, s - 1) .. to
			count = count + 1
		end
		pos = e + 1
	end
	out = out .. string.sub(text, pos)
	return out, count
end

-- onlyKey: limit to one raid or dungeon. Returns how many names changed.
function S.ReplacePlayer(from, to, onlyKey)
	from = S.Trim(from); to = S.NiceName(to)
	if from == "" or to == "" then return 0 end
	local total = 0
	for key, t in pairs(S.db.macros) do
		if not onlyKey or onlyKey == key then
			for i, m in pairs(t) do
				local new, n = ReplaceWord(m.text, from, to)
				if n > 0 then m.text = new; total = total + n end
			end
		end
	end
	return total
end

-------------------------------------------------------------------------------
-- Every button gets a number the first time the action bar wants it, so the bar
-- can find it again after it is moved around the grid.
-------------------------------------------------------------------------------
function S.EnsureId(m)
	if not m.id then
		S.db.nextId = (S.db.nextId or 0) + 1
		m.id = S.db.nextId
	end
	return m.id
end

-- returns the button, and the raid or dungeon and slot number it sits in
function S.FindById(id)
	if not id then return nil end
	for key, t in pairs(S.db.macros) do
		for i, m in pairs(t) do
			if m.id == id then return m, key, i end
		end
	end
	return nil
end

-- the bar has one page per raid, dungeon or boss, and shows the open one
function S.BarPage()
	local pages = S.db.bar.pages
	local p = pages[S.db.last]
	if not p then p = {}; pages[S.db.last] = p end
	return p
end

-- the raid, dungeon or boss before (-1) or after (1) the open one, within its category
function S.NeighborInstance(dir)
	local cat = S.CatOf(S.db.last)
	local list = {}
	local at = 1
	for i = 1, table.getn(S.INSTANCES) do
		local k = S.INSTANCES[i][1]
		if S.CatOf(k) == cat then
			table.insert(list, k)
			if k == S.db.last then at = table.getn(list) end
		end
	end
	local n = table.getn(list)
	at = at + dir
	if at < 1 then at = n elseif at > n then at = 1 end
	return list[at]
end
