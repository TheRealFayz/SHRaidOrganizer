-------------------------------------------------------------------------------
-- Attendance (merged in from SHAttendance): namespace, saved variables,
-- helpers and slash commands. Everything lives in SHRO.Att so nothing here can
-- clash with the strategy code. Data is kept in SHRaidOrganizerDB.att.
-- Written for the 1.12 client (Lua 5.0): no # operator, no string.match,
-- no select/varargs, no % operator.
-------------------------------------------------------------------------------
local R = SHRO
R.Att = R.Att or {}
local S = R.Att

S.MEDIA = R.MEDIA
S.TAG = R.TAG
S.VERSION = "1.1"

function S.Tint(tex)
	tex:SetVertexColor(R.BLUE[1], R.BLUE[2], R.BLUE[3])
end

S.Print = R.Print
S.Try = R.Try
S.On = R.On
S.After = R.After

-- runs fn(elapsed) every frame
local ticks = {}
local tickFrame = CreateFrame("Frame")
function S.AddTick(fn)
	table.insert(ticks, fn)
end
tickFrame:SetScript("OnUpdate", function()
	for i = 1, table.getn(ticks) do ticks[i](arg1 or 0) end
end)

-------------------------------------------------------------------------------
-- Saved variables: SHRaidOrganizerDB.att
-------------------------------------------------------------------------------
local DEFAULTS = {
	useThreshold = true,   -- false: no loot requirement at all
	threshold = 3,         -- raids attended needed to roll on that raid's restricted loot
	useMissReset = true,   -- false: missed raids never wipe the count
	missReset = 4,         -- this many missed raids in a row puts the count back to 0
	autoTrack = true,      -- start a raid night by itself on entering a raid with a raid group
	insideOnly = false,    -- true: only players inside the raid count, not the whole raid group
	askFirst = true,       -- ask "Is this a guild raid?" before recording a new raid night
	tooltip = true,        -- add the count to player tooltips while in a raid
	sort = "count",        -- "count" or "name"
	syncOn = true,         -- share raid nights with guild members of the chosen ranks
	syncRanks = "0,1",     -- rank numbers that share (0 is the guild master); set by the guild master
	syncVersion = 0,       -- when the guild master last changed the shared settings
	fileSync = true,       -- share with your other accounts on this PC (needs SuperWoW)
	rulesT = 0,            -- when the loot rule or ranks last changed here
}

S.On("ADDON_LOADED", function(name)
	if not name or not string.find(string.lower(name), "^shraidorganizer") then return end
	if not R.db then return end
	if type(R.db.att) ~= "table" then R.db.att = {} end
	local db = R.db.att
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	if type(db.raids) ~= "table" then db.raids = {} end       -- raid name -> { nights = { ... } }
	if type(db.classes) ~= "table" then db.classes = {} end   -- player name -> class token
	if type(db.deleted) ~= "table" then db.deleted = {} end   -- { raid, t } of deleted raid nights
	if db.active and not db.active.t then db.active = nil end
	S.db = db
end)

-------------------------------------------------------------------------------
-- One-time import of the standalone SHAttendance data (SHAttendanceDB). It is
-- only there when the old addon is still enabled, which is why the old addon
-- steps aside by itself when SHRaidOrganizer is enabled. Runs at login, once
-- every addon has loaded, and only when there is nothing recorded here yet.
-------------------------------------------------------------------------------
local function DeepCopy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = DeepCopy(x) end
	return out
end

local IMPORT_KEYS = { "useThreshold", "threshold", "useMissReset", "missReset", "autoTrack", "insideOnly",
	"askFirst", "tooltip", "sort", "syncOn", "syncRanks", "syncVersion", "fileSync", "rulesT",
	"active", "skipRaid" }

function S.ImportOld()
	local db = S.db
	local old = SHAttendanceDB
	if not db or type(old) ~= "table" or type(old.raids) ~= "table" then return false, "no SHAttendance data is loaded (enable the SHAttendance addon for one login)" end
	for _ in pairs(db.raids) do return false, "attendance data already exists here, nothing imported" end
	db.raids = DeepCopy(old.raids)
	if type(old.classes) == "table" then db.classes = DeepCopy(old.classes) end
	if type(old.deleted) == "table" then db.deleted = DeepCopy(old.deleted) end
	for i = 1, table.getn(IMPORT_KEYS) do
		local k = IMPORT_KEYS[i]
		if old[k] ~= nil then db[k] = DeepCopy(old[k]) end
	end
	db.imported = time()
	return true
end

S.On("PLAYER_LOGIN", function()
	if not S.db or S.db.imported then return end
	local ok = S.ImportOld()
	if ok then
		local n = 0
		for _ in pairs(S.db.raids) do n = n + 1 end
		S.Print("imported your SHAttendance records (" .. n .. " raids). You can disable the SHAttendance addon now.")
	end
end)

-------------------------------------------------------------------------------
function S.Trim(s)
	s = string.gsub(s or "", "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

-- "fayz" -> "Fayz", the way the game spells names
function S.ProperName(s)
	s = S.Trim(s)
	if s == "" then return "" end
	return string.upper(string.sub(s, 1, 1)) .. string.lower(string.sub(s, 2))
end

function S.ClassHex(class)
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if not c then return "|cffffffff" end
	return string.format("|cff%02x%02x%02x",
		math.floor(c.r * 255 + .5), math.floor(c.g * 255 + .5), math.floor(c.b * 255 + .5))
end

function S.ClassName(class)
	if not class then return "" end
	return string.upper(string.sub(class, 1, 1)) .. string.lower(string.sub(class, 2))
end

-- "|cffRRGGBBName|r" in the player's class color, when we know it
function S.ColoredName(name)
	local class = S.db and S.db.classes[name]
	return S.ClassHex(class) .. (name or "?") .. "|r"
end

function S.FormatDate(t)
	if not t or t <= 0 then return "never" end
	return date("%m/%d/%Y", t)
end

function S.FormatDateTime(t)
	if not t or t <= 0 then return "?" end
	return date("%m/%d/%Y  %H:%M", t)
end



-- the window opens on the attendance tabs of the SHRaidOrganizer window
function S.OpenWindow(tab)
	if R.UI and R.UI.Open then R.UI.Open(tab or "att_standings") end
end

function S.UIChanged()
	if R.UI and R.UI.AttChanged then R.UI.AttChanged() end
end

-------------------------------------------------------------------------------
-- Slash commands: /shatt, /shattendance, /attendance, or /shro att ...
-------------------------------------------------------------------------------
local function Help()
	S.Print("commands (/shatt, or /shro att):")
	S.Print("  (nothing)          open the attendance tabs")
	S.Print("  start [raid]       start a raid night (the raid you are in if no name)")
	S.Print("  take               record everyone in the raid group now")
	S.Print("  end                end the raid night")
	S.Print("  delete             delete tonight's raid night (a pug)")
	S.Print("  add <names>        mark players present at this raid night")
	S.Print("  set <raid> <name> <count>   set a player's count by hand")
	S.Print("  remove <name>      take a player off this raid night")
	S.Print("  check <name>       show a player's counts for every raid")
	S.Print("  report [raid]      post who meets the loot requirement in raid chat")
	S.Print("  import             copy the records of the old SHAttendance addon (once)")
	S.Print("  ping               see which guild members have the addon and are sharing")
	S.Print("  debug              show guild sync details, for troubleshooting")
	S.Print("Everything else is in the attendance Settings tab of the window.")
end


local function Run(msg)
	if not S.db then return end
	local _, _, cmd, rest = string.find(msg or "", "^%s*(%S*)%s*(.-)%s*$")
	cmd = string.lower(cmd or "")
	rest = rest or ""

	if cmd == "" or cmd == "show" or cmd == "toggle" then
		S.OpenWindow()
	elseif cmd == "start" then
		local raid = S.Trim(rest)
		if raid == "" then raid = S.CurrentRaidZone() end
		if not raid then
			S.Print("you are not in a raid. Use /shatt start <raid name>.")
		else
			S.StartNight(S.MatchRaidName(raid), true)
		end
	elseif cmd == "take" or cmd == "snapshot" then
		S.TakeAttendance(true)
	elseif cmd == "end" or cmd == "stop" then
		S.EndNight(true)
	elseif cmd == "delete" then
		if not S.DeleteOpenNight() then
			S.Print("no raid night is going. Delete past raid nights on the History tab.")
		end
	elseif cmd == "add" then
		S.Print(S.AddManyToNight(rest))
	elseif cmd == "remove" or cmd == "del" then
		local ok, why = S.RemoveFromNight(rest)
		S.Print(ok and ("removed " .. S.ProperName(rest)) or why)
	elseif cmd == "set" then
		local _, _, raidText, name, n = string.find(rest, "^(.-)%s+(%S+)%s+(%d*)$")
		if not raidText then _, _, raidText, name = string.find(rest, "^(.-)%s+(%S+)$") end
		if not raidText or raidText == "" then
			S.Print("use /shatt set bwl Fayz 3 (leave the number off to clear it)")
		else
			local raid = S.MatchRaidName(raidText)
			local ok, why = S.SetCount(raid, name, n or "")
			S.Print(ok and (raid .. ": " .. S.ProperName(name) .. " set to " .. ((n and n ~= "") and n or "the recorded count")) or why)
		end
	elseif cmd == "import" then
		local ok, why = S.ImportOld()
		S.Print(ok and "imported the SHAttendance records." or why)
		S.UIChanged()
	elseif cmd == "ping" then
		S.SyncPing()
	elseif cmd == "debug" then
		S.SyncDebug()
	elseif cmd == "sync" then
		S.Print((S.SyncNow and S.SyncNow()) and "asked the guild for anything new" or "sharing is off, or your rank does not share")
	elseif cmd == "check" then
		local rows = S.CheckReport(rest)
		for i = 1, table.getn(rows) do S.Print(rows[i]) end
	elseif cmd == "report" then
		S.PostReport(S.Trim(rest))
	else
		Help()
	end
end

S.Run = Run

SLASH_SHATTENDANCE1 = "/shattendance"
SLASH_SHATTENDANCE2 = "/shatt"
SLASH_SHATTENDANCE3 = "/attendance"
SlashCmdList["SHATTENDANCE"] = function(msg)
	local ok, err = pcall(Run, msg)
	if not ok then S.Print("|cffff5555error|r " .. tostring(err)) end
end
