-------------------------------------------------------------------------------
-- Guild master approval for manual attendance changes.
--
-- In a guild, anyone other than the guild master who edits attendance by hand
-- (add or take off a player, set a count, add or delete a raid night, delete a
-- raid's history) does not change anything directly. After a confirmation the
-- change is sent to the guild master only, and shown as pending to the person
-- who made it. The guild master gets it in a saved queue (db.inbox), alerted
-- at login or as it arrives, and approves or rejects each one. Approving
-- applies it on the guild master's addon, which then shares it with everyone
-- as usual. Rejecting drops it. Recording who is present during a raid is not
-- a manual change and works as before.
--
-- Saved: db.pending (my changes waiting), db.inbox (guild master: changes to
-- review), db.decided (id -> approved or not, so a repeat is answered again).
-------------------------------------------------------------------------------
local S = SHRO.Att

S.Try("AttApprove.lua", function()

local MAX_CHUNK = 110

local function Tables()
	local db = S.db
	if not db then return end
	if type(db.pending) ~= "table" then db.pending = {} end
	if type(db.inbox) ~= "table" then db.inbox = {} end
	if type(db.decided) ~= "table" then db.decided = {} end
	return db
end

-- true when this client's manual changes must be approved: in a guild, sharing
-- with it, and not the guild master
function S.NeedsApproval()
	return S.db and IsInGuild and IsInGuild() and S.SharingOn() and not S.IsGuildMaster() and S.SyncActive() and true or false
end

-------------------------------------------------------------------------------
-- Describing a change
-------------------------------------------------------------------------------
local function NightWhen(ch)
	if ch.t then return S.FormatDate(ch.t) end
	return "tonight"
end

local function Count(text)
	return table.getn(S.SplitNames(text or ""))
end

function S.Describe(ch)
	local k = ch.kind
	if k == "add" then
		local names = S.SplitNames(ch.names)
		local list = table.concat(names, ", ")
		if string.len(list) > 70 then list = string.sub(list, 1, 67) .. "..." end
		return "Add " .. table.getn(names) .. " (" .. list .. ") to the " .. ch.raid .. " raid night of " .. NightWhen(ch)
	elseif k == "remove" then
		return "Take " .. ch.name .. " off the " .. ch.raid .. " raid night of " .. NightWhen(ch)
	elseif k == "count" then
		if S.Trim(ch.value or "") == "" then
			return "Clear " .. ch.name .. "'s " .. ch.raid .. " count set by hand"
		end
		return "Set " .. ch.name .. "'s " .. ch.raid .. " count to " .. S.Trim(ch.value)
	elseif k == "pastnight" then
		return "Add a " .. ch.raid .. " raid night on " .. ch.date .. " with " .. Count(ch.names) .. " player(s)"
	elseif k == "deletenight" then
		return "DELETE the " .. ch.raid .. " raid night of " .. NightWhen(ch)
	elseif k == "deleteraid" then
		return "DELETE every " .. ch.raid .. " raid night"
	end
	return "Unknown change"
end

-- is this change well formed? returns true, or nil and why
function S.CheckChange(ch)
	local k = ch.kind
	if not ch.raid or ch.raid == "" then return nil, "Pick a raid first." end
	if k == "count" then
		if S.ProperName(ch.name) == "" then return nil, "Type a player name first." end
		local v = S.Trim(ch.value or "")
		if v ~= "" then
			local n = tonumber(v)
			if not n or n < 0 or n > 999 then return nil, "The count must be a number, like 3." end
		end
	elseif k == "add" then
		if Count(ch.names) == 0 then return nil, "Type at least one player name." end
		if not ch.t then return nil, "No raid night is going. Start one first." end
	elseif k == "remove" then
		if S.ProperName(ch.name) == "" then return nil, "Type a player name first." end
		if not ch.t then return nil, "No raid night is going." end
	elseif k == "pastnight" then
		local t, why = S.ParseDate(ch.date)
		if not t then return nil, why end
		if Count(ch.names) == 0 then return nil, "Type at least one player name." end
	elseif k == "deletenight" then
		if not ch.t then return nil, "No raid night is going." end
	end
	return true
end

-------------------------------------------------------------------------------
-- Making the change for real (done by whoever may: the guild master, or
-- anyone when there is no guild to ask)
-------------------------------------------------------------------------------
local function NightFor(ch, create)
	local night = S.MatchNight(ch.raid, ch.t)
	if not night and create then
		night = S.NewNight(ch.raid, ch.t)
		night.closed = true
		S.NightChanged(ch.raid, night, {})
	end
	return night
end

-- returns a line saying what happened
function S.ApplyChange(ch)
	local k = ch.kind
	if k == "add" then
		local night = NightFor(ch, true)
		return S.AddManyToNight(ch.names, ch.raid, night.t)
	elseif k == "remove" then
		local night = NightFor(ch)
		if not night then return "that raid night is not on record here." end
		local ok, why = S.RemoveFromNight(ch.name, ch.raid, night.t)
		return ok and ("took " .. S.ProperName(ch.name) .. " off") or why
	elseif k == "count" then
		local ok, why = S.SetCount(ch.raid, ch.name, ch.value or "")
		if not ok then return why end
		if S.Trim(ch.value or "") == "" then
			return S.ProperName(ch.name) .. "'s " .. ch.raid .. " count is from the recorded raid nights again."
		end
		return S.ProperName(ch.name) .. "'s " .. ch.raid .. " count set to " .. S.Trim(ch.value) .. "."
	elseif k == "pastnight" then
		local night, why = S.AddPastNight(ch.raid, ch.date)
		if not night then return why end
		return S.AddManyToNight(ch.names, ch.raid, night.t)
	elseif k == "deletenight" then
		local night = NightFor(ch)
		if not night then return "that raid night is not on record here." end
		S.DeleteNight(ch.raid, night.t)
		return "deleted the " .. ch.raid .. " raid night."
	elseif k == "deleteraid" then
		S.DeleteRaid(ch.raid)
		return "deleted every " .. ch.raid .. " raid night."
	end
	return "unknown change"
end

-------------------------------------------------------------------------------
-- Asking: the entry point for every manual change
-------------------------------------------------------------------------------
local askChange

StaticPopupDialogs["SHRO_ATT_PROPOSE"] = {
	text = "%s",
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		local ch = askChange
		askChange = nil
		if ch then S.Submit(ch) end
	end,
	OnCancel = function() askChange = nil end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

-- Applies the change now when this client may; otherwise asks first, then
-- sends it to the guild master. Returns true when it was applied now.
function S.Request(ch)
	local ok, why = S.CheckChange(ch)
	if not ok then S.Print(why); return false end
	if not S.NeedsApproval() then
		S.Print(S.ApplyChange(ch))
		return true
	end
	askChange = ch
	StaticPopup_Show("SHRO_ATT_PROPOSE", S.Describe(ch) .. "\n\nA notification will be sent to the Guild Master to confirm and approve this change. Nothing changes for the guild until they do.\n\nDo you still wish to continue?")
	return false
end

-- convenience entry points used by the window and the commands
function S.DoAdd(text, raid, t)
	if not raid then
		local night, r = S.ActiveNight()
		if night then raid, t = r, night.t end
	end
	if not raid then S.Print("no raid night is going. Start one first."); return false end
	return S.Request({ kind = "add", raid = raid, t = t, names = text })
end

function S.DoRemove(name, raid, t)
	if not raid then
		local night, r = S.ActiveNight()
		if night then raid, t = r, night.t end
	end
	if not raid then S.Print("no raid night is going."); return false end
	return S.Request({ kind = "remove", raid = raid, t = t, name = name })
end

function S.DoCount(raid, name, value)
	return S.Request({ kind = "count", raid = raid, name = name, value = value or "" })
end

function S.DoPastNight(raid, date, names)
	return S.Request({ kind = "pastnight", raid = raid, date = date, names = names })
end

function S.DoDeleteNight(raid, t)
	if not raid then
		local night, r = S.ActiveNight()
		if not night then S.Print("no raid night is going."); return false end
		raid, t = r, night.t
		-- a pug: tonight's night is not started again by itself, as before
		if not S.NeedsApproval() then
			S.DeleteOpenNight()
			return true
		end
	end
	return S.Request({ kind = "deletenight", raid = raid, t = t })
end

function S.DoDeleteRaid(raid)
	return S.Request({ kind = "deleteraid", raid = raid })
end

-------------------------------------------------------------------------------
-- Sending my pending changes to the guild master
-------------------------------------------------------------------------------
local function Clean(s)
	return string.gsub(tostring(s or ""), "%^", " ")
end

-- the names are cut into chunks that fit in one message each
local function Chunks(text)
	local out = {}
	local names = S.SplitNames(text or "")
	local line = ""
	for i = 1, table.getn(names) do
		if line ~= "" and string.len(line) + string.len(names[i]) + 1 > MAX_CHUNK then
			table.insert(out, line)
			line = ""
		end
		if line == "" then line = names[i] else line = line .. "," .. names[i] end
	end
	table.insert(out, line)
	return out
end

local function SendProposal(entry)
	local ch = entry.ch
	local chunks = Chunks(ch.names)
	for i = 1, table.getn(chunks) do
		S.QueueMessage("X^" .. entry.id .. "^" .. ch.kind .. "^" .. S.Code(ch.raid) .. "^" .. (ch.t or 0) .. "^" .. Clean(ch.date)
			.. "^" .. Clean(ch.name) .. "^" .. Clean(ch.value) .. "^" .. i .. "^" .. table.getn(chunks) .. "^" .. chunks[i])
	end
end

function S.Submit(ch)
	local db = Tables()
	if not db then return end
	local id = time() .. "-" .. math.random(1000, 9999)
	local entry = { id = id, t = time(), by = UnitName("player"), ch = ch }
	table.insert(db.pending, entry)
	if S.SyncActive() then SendProposal(entry) end
	S.Print("sent to the guild master for approval: " .. S.Describe(ch) .. " |cffffd100(pending)|r")
	S.UIChanged()
end

function S.PendingList()
	local db = Tables()
	return db and db.pending or {}
end

function S.CancelPending(id)
	local db = Tables()
	if not db then return end
	for i = 1, table.getn(db.pending) do
		if db.pending[i].id == id then
			table.remove(db.pending, i)
			S.QueueMessage("W^" .. id)
			break
		end
	end
	S.UIChanged()
end

-- resend what is still waiting (the guild master may have been offline)
local lastResend = -1000
function S.ResendPending()
	local db = Tables()
	if not db or table.getn(db.pending) == 0 or not S.SyncActive() then return end
	if GetTime() - lastResend < 20 then return end
	lastResend = GetTime()
	for i = 1, table.getn(db.pending) do SendProposal(db.pending[i]) end
end

local gmSeenAt = -1000
function S.GMSeen()
	if GetTime() - gmSeenAt < 60 then return end
	gmSeenAt = GetTime()
	S.After(3 + math.random() * 4, S.ResendPending)
end

local resendClock = 0
S.AddTick(function(elapsed)
	resendClock = resendClock + elapsed
	if resendClock < 180 then return end
	resendClock = 0
	if S.db and S.db.pending and table.getn(S.db.pending) > 0 then S.ResendPending() end
end)

-- the guild master's answer
function S.OnDecision(rank, parts)
	if rank ~= 0 then return end
	local db = Tables()
	local id, yes = parts[2], parts[3]
	if not db or not id then return end
	for i = 1, table.getn(db.pending) do
		local e = db.pending[i]
		if e.id == id then
			table.remove(db.pending, i)
			if yes == "1" then
				S.Print("|cff40ff40the guild master approved|r: " .. S.Describe(e.ch))
			else
				S.Print("|cffff6060the guild master rejected|r: " .. S.Describe(e.ch))
			end
			S.UIChanged()
			return
		end
	end
end

-------------------------------------------------------------------------------
-- The guild master's side
-------------------------------------------------------------------------------
local partial = {}   -- id -> { n =, got =, chunks = {}, ... } for changes still arriving

-- Review window for the guild master: shows the oldest waiting change with Approve / Deny.
-- A plain movable frame (not a StaticPopup), so the rest of the UI stays usable while it is open.
local rv
local function ReviewRefresh()
	if not rv or not rv:IsShown() then return end
	local list = S.InboxList()
	local n = table.getn(list)
	if n == 0 or not S.IsGuildMaster() then rv:Hide(); return end
	local e = list[1]
	rv.id = e.id
	rv.head:SetText(e.by .. " wants to change attendance")
	rv.count:SetText(n > 1 and (n .. " changes waiting (this is 1 of " .. n .. ")") or "1 change waiting")
	rv.body:SetText(S.Describe(e.ch))
end

local function ReviewShow()
	if not rv then
		local f = CreateFrame("Frame", "SHROAttReview", UIParent)
		f:SetWidth(330); f:SetHeight(200)
		f:SetPoint("CENTER", UIParent, "CENTER", 330, 120)
		f:SetFrameStrata("DIALOG")
		f:SetMovable(true); f:EnableMouse(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", function() this:StartMoving() end)
		f:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
		f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		f.head:SetPoint("TOP", f, "TOP", 0, -20)
		f.count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		f.count:SetPoint("TOP", f.head, "BOTTOM", 0, -3)
		f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -58)
		f.body:SetWidth(286); f.body:SetHeight(80)
		f.body:SetJustifyH("LEFT"); f.body:SetJustifyV("TOP")
		local function Btn(label, x, fn, tip)
			local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
			b:SetWidth(84); b:SetHeight(22)
			b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 20)
			b:SetText(label)
			b:SetScript("OnClick", fn)
			return b
		end
		Btn("Approve", 22, function() if rv.id then S.Approve(rv.id) end end)
		Btn("Deny", 123, function() if rv.id then S.Reject(rv.id) end end)
		Btn("Later", 224, function() rv:Hide() end)
		rv = f
	end
	rv:Show()
	ReviewRefresh()
end
S.ReviewRefresh = ReviewRefresh

local function Alert()
	local db = Tables()
	if not db or not S.IsGuildMaster() then return end
	local n = table.getn(db.inbox)
	if n == 0 then return end
	S.Print("|cffffd100" .. n .. " attendance change(s) are waiting for your approval.|r")
	ReviewShow()
end
S.ShowReview = function() ReviewShow() end

local function Decide(id, yes)
	S.QueueMessage("Y^" .. id .. "^" .. (yes and "1" or "0"))
end

function S.OnProposal(sender, parts)
	local db = Tables()
	if not db or not S.IsGuildMaster() then return end
	local id, kind = parts[2], parts[3]
	if not id or id == "" or not kind then return end
	-- already answered (the officer missed it): answer again
	if db.decided[id] ~= nil then Decide(id, db.decided[id]); return end
	for i = 1, table.getn(db.inbox) do
		if db.inbox[i].id == id then return end
	end
	local n, i = tonumber(parts[10]) or 1, tonumber(parts[9]) or 1
	if n < 1 or n > 40 or i < 1 or i > n then return end
	local p = partial[id]
	if not p then
		p = { n = n, got = 0, chunks = {}, kind = kind, raid = S.Uncode(parts[4] or ""), t = tonumber(parts[5]) or 0,
			date = parts[6] or "", name = parts[7] or "", value = parts[8] or "" }
		partial[id] = p
	end
	if not p.chunks[i] then
		p.chunks[i] = parts[11] or ""
		p.got = p.got + 1
	end
	if p.got < p.n then return end
	partial[id] = nil
	local names = {}
	for k = 1, p.n do table.insert(names, p.chunks[k] or "") end
	local ch = { kind = p.kind, raid = p.raid, date = p.date, name = p.name, value = p.value, names = table.concat(names, ",") }
	if p.t > 0 then ch.t = p.t end
	if not S.CheckChange(ch) then return end
	table.insert(db.inbox, { id = id, by = sender, t = time(), ch = ch })
	S.Print("|cffffd100" .. sender .. " wants an attendance change:|r " .. S.Describe(ch))
	Alert()
	S.UIChanged()
end

function S.OnWithdraw(sender, parts)
	local db = Tables()
	if not db or not parts[2] then return end
	for i = 1, table.getn(db.inbox) do
		if db.inbox[i].id == parts[2] and db.inbox[i].by == sender then
			table.remove(db.inbox, i)
			S.UIChanged()
			ReviewRefresh()
			return
		end
	end
end

function S.InboxList()
	local db = Tables()
	return db and db.inbox or {}
end

function S.Approve(id)
	local db = Tables()
	if not db or not S.IsGuildMaster() then return end
	for i = 1, table.getn(db.inbox) do
		local e = db.inbox[i]
		if e.id == id then
			table.remove(db.inbox, i)
			local ok, res = pcall(S.ApplyChange, e.ch)
			db.decided[id] = true
			Decide(id, true)
			S.Print("approved (" .. e.by .. "): " .. (ok and res or tostring(res)))
			S.UIChanged()
			ReviewRefresh()
			return
		end
	end
end

function S.Reject(id)
	local db = Tables()
	if not db or not S.IsGuildMaster() then return end
	for i = 1, table.getn(db.inbox) do
		if db.inbox[i].id == id then
			local e = table.remove(db.inbox, i)
			db.decided[id] = false
			Decide(id, false)
			S.Print("rejected (" .. e.by .. "): " .. S.Describe(e.ch))
			S.UIChanged()
			ReviewRefresh()
			return
		end
	end
end

-- at login: remind the guild master what is waiting
S.On("PLAYER_LOGIN", function()
	S.After(40, function()
		if S.db and S.IsGuildMaster() and table.getn(S.InboxList()) > 0 then Alert() end
	end)
end)

end)
