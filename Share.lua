-------------------------------------------------------------------------------
-- SHRaidOrganizer sharing: send one button, or every button of a raid, dungeon
-- or world boss, to another player who runs the addon. The data travels as
-- tagged whispers that are hidden from the chat windows. The other player is
-- asked first, and what they accept is ADDED to their buttons, never replacing
-- any. Lua 5.0 rules apply.
-------------------------------------------------------------------------------
local S = SHRO

local TAG = "SHRO~"
local CHUNK = 200          -- characters of data per whisper
local GAP = .6             -- seconds between whispers
local MAX_ITEMS = 500
local MAX_CHUNKS = 800
local STALE = 120          -- seconds without data before a transfer is dropped

-------------------------------------------------------------------------------
-- Escaping: % ~ ^ | and line breaks never appear raw inside the data
-------------------------------------------------------------------------------
local function Esc(s)
	s = string.gsub(s or "", "[%%~%^|\r\n]", function(c)
		return string.format("%%%02X", string.byte(c))
	end)
	return s
end

local function Unesc(s)
	s = string.gsub(s, "%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end)
	return s
end

local function Split(s, sep)
	local out = {}
	local pos = 1
	while true do
		local a = string.find(s, sep, pos, true)
		if not a then
			table.insert(out, string.sub(s, pos))
			break
		end
		table.insert(out, string.sub(s, pos, a - 1))
		pos = a + 1
	end
	return out
end

local function KnownKey(key)
	for i = 1, table.getn(S.INSTANCES) do
		if S.INSTANCES[i].key == key then return true end
	end
	return false
end

-------------------------------------------------------------------------------
-- Sending
-------------------------------------------------------------------------------
local outQ = {}      -- { to, msg }
local sending = false
local nextId = 0
S.shareStatus = ""

local function SetStatus(msg)
	S.shareStatus = msg or ""
	if S.UI and S.UI.ShareStatus then S.UI.ShareStatus(S.shareStatus) end
end

local function Pump()
	if sending then return end
	sending = true
	local function step()
		local item = outQ[1]
		if not item then
			sending = false
			return
		end
		table.remove(outQ, 1)
		if item.status then SetStatus(item.status) end
		SendChatMessage(item.msg, "WHISPER", nil, item.to)
		S.After(GAP, step)
	end
	step()
end

local function Queue(to, items, kind, key)
	-- items: list of {name, icon, text}
	local parts = {}
	for i = 1, table.getn(items) do
		local m = items[i]
		table.insert(parts, Esc(m.name) .. "^" .. Esc(m.icon or "") .. "^" .. Esc(m.text))
	end
	local data = table.concat(parts, "~")
	local n = math.ceil(string.len(data) / CHUNK)
	if n < 1 then n = 1 end
	if n > MAX_CHUNKS then
		SetStatus("That is too much to send in one go.")
		return false
	end
	nextId = nextId + 1
	local id = math.floor(GetTime() * 10) + nextId
	-- a sender may only run one transfer per player at a time
	table.insert(outQ, { to = to, msg = TAG .. "H~" .. kind .. "~" .. id .. "~" .. n .. "~" .. (key or "") .. "~" .. table.getn(items),
		status = "Sending to " .. to .. "..." })
	for c = 1, n do
		table.insert(outQ, { to = to, msg = TAG .. "D~" .. id .. "~" .. c .. "~" .. string.sub(data, (c - 1) * CHUNK + 1, c * CHUNK),
			status = "Sending to " .. to .. " (" .. c .. "/" .. n .. ")..." })
	end
	table.insert(outQ, { to = to, msg = TAG .. "Z~" .. id, status = "Sent to " .. to .. ". Waiting for them to answer." })
	S.shareWaiting = S.shareWaiting or {}
	S.shareWaiting[id] = to
	Pump()
	return true
end

local function CleanTarget(name)
	name = S.Trim(name or "")
	name = string.gsub(name, "%s", "")
	if name == "" then return nil end
	return string.upper(string.sub(name, 1, 1)) .. string.lower(string.sub(name, 2))
end

function S.ShareMacro(target, m)
	target = CleanTarget(target)
	if not target then SetStatus("Type a player name first."); return false end
	if not S.SlotUsed(m) then SetStatus("That button is empty."); return false end
	if string.lower(target) == string.lower(UnitName("player") or "") then
		SetStatus("You can't send to yourself."); return false
	end
	return Queue(target, { { name = m.name or "", icon = m.icon, text = m.text or "" } }, "M", "")
end

function S.ShareInstance(target, key)
	target = CleanTarget(target)
	if not target then SetStatus("Type a player name first."); return false end
	if string.lower(target) == string.lower(UnitName("player") or "") then
		SetStatus("You can't send to yourself."); return false
	end
	local t = S.db.macros[key]
	local list = {}
	if t then
		local keys = {}
		for k, m in pairs(t) do
			if type(k) == "number" and S.SlotUsed(m) then table.insert(keys, k) end
		end
		table.sort(keys)
		for i = 1, table.getn(keys) do
			local m = t[keys[i]]
			table.insert(list, { name = m.name or "", icon = m.icon, text = m.text or "" })
		end
	end
	if table.getn(list) == 0 then SetStatus("There are no buttons here to send."); return false end
	return Queue(target, list, "R", key)
end

-------------------------------------------------------------------------------
-- Receiving
-------------------------------------------------------------------------------
local inbox = {}     -- [sender] = { id, kind, key, n, count, got, parts, last }
local offers = {}    -- complete offers waiting for an answer
local dlg

local function Accept(o)
	local added = 0
	local key = o.key
	if o.kind == "M" then key = S.db.last end
	if not key or not KnownKey(key) then
		S.Print("Could not add the shared buttons: unknown raid.")
		return
	end
	for i = 1, table.getn(o.items) do
		local m = o.items[i]
		S.AddMacro(key, m.name, m.icon, m.text)
		added = added + 1
	end
	S.Print("Added " .. added .. " button" .. (added == 1 and "" or "s") .. " to " .. S.InstanceName(key) .. ".")
	if S.UI and S.UI.Refresh then S.UI.Refresh() end
end

local function Reply(o, yes)
	SendChatMessage(TAG .. "A~" .. o.id .. "~" .. (yes and "1" or "0"), "WHISPER", nil, o.from)
end

local function ShowNext()
	if not dlg or dlg:IsShown() then return end
	local o = offers[1]
	if not o then return end
	dlg.offer = o
	if o.kind == "M" then
		dlg.title:SetText(o.from .. " wants to share a SHRO Macro with you.")
		dlg.sub:SetText("It will be added to " .. S.InstanceName(S.db.last) .. ". Nothing is replaced.")
	else
		dlg.title:SetText(o.from .. " wants to share an SHRO raid with you.")
		dlg.sub:SetText(table.getn(o.items) .. " buttons for " .. S.InstanceName(o.key) .. ". They are added; nothing is replaced.")
	end
	dlg:Show()
end

local function Finish(yes)
	local o = dlg.offer
	dlg.offer = nil
	dlg:Hide()
	table.remove(offers, 1)
	if o then
		if yes then Accept(o) end
		Reply(o, yes)
	end
	ShowNext()
end

function S.ShareAnswer(yes) if dlg and dlg.offer then Finish(yes) end end

local function MakeDialog()
	dlg = CreateFrame("Frame", "SHROShareOffer", UIParent)
	dlg:SetFrameStrata("DIALOG")
	dlg:SetWidth(380); dlg:SetHeight(120)
	dlg:SetPoint("TOP", UIParent, "TOP", 0, -180)
	dlg:SetBackdrop({
		bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	dlg:SetBackdropColor(0, 0, 0, .92)
	dlg:SetBackdropBorderColor(S.BLUE[1], S.BLUE[2], S.BLUE[3], 1)
	dlg:EnableMouse(true)
	dlg:Hide()
	dlg.title = dlg:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	dlg.title:SetPoint("TOP", dlg, "TOP", 0, -16)
	dlg.title:SetWidth(350)
	dlg.sub = dlg:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	dlg.sub:SetPoint("TOP", dlg.title, "BOTTOM", 0, -8)
	dlg.sub:SetWidth(350)
	local a = CreateFrame("Button", "SHROShareAccept", dlg, "UIPanelButtonTemplate")
	a:SetWidth(110); a:SetHeight(22)
	a:SetPoint("BOTTOMRIGHT", dlg, "BOTTOM", -6, 14)
	a:SetText("Accept")
	a:SetScript("OnClick", function() Finish(true) end)
	local d = CreateFrame("Button", "SHROShareDecline", dlg, "UIPanelButtonTemplate")
	d:SetWidth(110); d:SetHeight(22)
	d:SetPoint("BOTTOMLEFT", dlg, "BOTTOM", 6, 14)
	d:SetText("Decline")
	d:SetScript("OnClick", function() Finish(false) end)
end

local function Complete(from, t)
	inbox[from] = nil
	local data = table.concat(t.parts, "")
	local items = {}
	local rows = Split(data, "~")
	for i = 1, table.getn(rows) do
		if rows[i] ~= "" and table.getn(items) < MAX_ITEMS then
			local f = Split(rows[i], "^")
			local name = string.sub(Unesc(f[1] or ""), 1, 16)
			local icon = Unesc(f[2] or "")
			local text = string.sub(Unesc(f[3] or ""), 1, 1500)
			if string.sub(icon, 1, 10) ~= "Interface\\" or string.len(icon) > 200 then icon = nil end
			if S.Trim(name) ~= "" or S.Trim(text) ~= "" then
				table.insert(items, { name = name, icon = icon, text = text })
			end
		end
	end
	if table.getn(items) == 0 then return end
	if t.kind == "M" then
		items = { items[1] }
	elseif not KnownKey(t.key) then
		return
	end
	-- one open offer per sender
	for i = 1, table.getn(offers) do
		if offers[i].from == from then return end
	end
	table.insert(offers, { from = from, id = t.id, kind = t.kind, key = t.key, items = items })
	S.Print(from .. (t.kind == "M" and " wants to share a SHRO Macro with you." or " wants to share an SHRO raid with you."))
	ShowNext()
end

local function Incoming(msg, from)
	local k = string.sub(msg, 6, 6)
	if k == "H" then
		local _, _, kind, id, n, key, cnt = string.find(msg, "^SHRO~H~(%a)~(%d+)~(%d+)~([^~]*)~(%d+)$")
		if not kind or (kind ~= "M" and kind ~= "R") then return end
		n = tonumber(n)
		if n < 1 or n > MAX_CHUNKS then return end
		inbox[from] = { id = id, kind = kind, key = key, n = n, got = 0, parts = {}, last = GetTime() }
	elseif k == "D" then
		local _, _, id, seq, chunk = string.find(msg, "^SHRO~D~(%d+)~(%d+)~(.*)$")
		local t = inbox[from]
		if not t or t.id ~= id then return end
		seq = tonumber(seq)
		if seq < 1 or seq > t.n or t.parts[seq] then return end
		t.parts[seq] = chunk
		t.got = t.got + 1
		t.last = GetTime()
	elseif k == "Z" then
		local _, _, id = string.find(msg, "^SHRO~Z~(%d+)$")
		local t = inbox[from]
		if not t or t.id ~= id then return end
		if t.got == t.n then Complete(from, t) else inbox[from] = nil end
	elseif k == "A" then
		local _, _, id, yes = string.find(msg, "^SHRO~A~(%d+)~([01])$")
		if not id or not S.shareWaiting then return end
		local who = S.shareWaiting[tonumber(id)]
		if not who then return end
		S.shareWaiting[tonumber(id)] = nil
		if yes == "1" then
			SetStatus(from .. " accepted.")
			S.Print(from .. " added what you sent.")
		else
			SetStatus(from .. " declined.")
			S.Print(from .. " declined what you sent.")
		end
	end
end

S.On("CHAT_MSG_WHISPER", function()
	local msg, from = arg1, arg2
	if type(msg) == "string" and string.sub(msg, 1, 5) == TAG and from then
		Incoming(msg, from)
	end
end)

-- stale half-received transfers are dropped
local function Sweep()
	local now = GetTime()
	for from, t in pairs(inbox) do
		if now - t.last > STALE then inbox[from] = nil end
	end
	S.After(30, Sweep)
end
S.After(30, Sweep)

-- the other player is not online
S.On("CHAT_MSG_SYSTEM", function()
	local msg = arg1
	if type(msg) ~= "string" then return end
	if string.find(msg, "No player named", 1, true) and (table.getn(outQ) > 0 or sending) then
		local _, _, who = string.find(msg, "No player named '?([^']-)'? is currently playing")
		-- drop what is still waiting to be sent to that player
		local i = 1
		while i <= table.getn(outQ) do
			if not who or string.lower(outQ[i].to) == string.lower(who) then
				table.remove(outQ, i)
			else
				i = i + 1
			end
		end
		SetStatus((who or "That player") .. " is not online.")
	end
end)

S.On("PLAYER_ENTERING_WORLD", function()
	if not dlg then MakeDialog() end
end)
if not dlg and CreateFrame then MakeDialog() end

-------------------------------------------------------------------------------
-- Keep the tagged whispers out of the chat windows
-------------------------------------------------------------------------------
local function Hidden(text)
	return type(text) == "string" and string.find(text, "SHRO~%a~%d") ~= nil
end

local function Wrap(frame)
	if not frame or not frame.AddMessage or frame.SHROWrapped == frame.AddMessage then return end
	local orig = frame.AddMessage
	local function wrapped(self, text, a, b, c, d, e)
		if Hidden(text) then return end
		return orig(self, text, a, b, c, d, e)
	end
	frame.AddMessage = wrapped
	frame.SHROWrapped = wrapped
end

local function WrapAll()
	for i = 1, (NUM_CHAT_WINDOWS or 7) do
		Wrap(getglobal("ChatFrame" .. i))
	end
	Wrap(DEFAULT_CHAT_FRAME)
end

local function Rewrap()
	WrapAll()
	S.After(5, Rewrap)   -- some UI skins replace the chat frames' functions
end
WrapAll()
S.After(5, Rewrap)
