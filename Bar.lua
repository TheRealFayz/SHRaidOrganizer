-------------------------------------------------------------------------------
-- The action bar: a small movable bar of buttons with one page per raid,
-- dungeon or boss. Drag a button from the grid onto it, then click it to post.
-- It uses no game macro slots. Drag a bar button to another bar slot to move
-- it, or off the bar to remove it. While the bar is unlocked a handle on its
-- left edge moves it, and - / + in its header change how many buttons it has.
-- It can fade out three seconds after the mouse leaves it.
-------------------------------------------------------------------------------
local S = SHRO

S.Try("Bar.lua", function()

local BTN, SP, PAD = 32, 0, 4
local HEAD = 16
local DEFAULT_ICON = S.DEFAULT_ICON
local MAXB = 15
local FADE_DELAY = 3        -- seconds of mouse-away before it fades
local FADE_ALPHA = .25
local FADE_TIME = .6        -- seconds the fade itself takes

local BOX_BACKDROP = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 12,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local bar = CreateFrame("Frame", "SHRaidOrganizerBar", UIParent)
bar:SetFrameStrata("MEDIUM")
bar:SetBackdrop(BOX_BACKDROP)
bar:SetBackdropColor(0, 0, 0, .6)
bar:SetBackdropBorderColor(.5, .5, .5, 1)
bar:SetMovable(true)
bar:SetClampedToScreen(true)
bar:EnableMouse(true)
bar:EnableMouseWheel(true)
bar:Hide()

-- handle on the left edge, only there while the bar is unlocked
local handle = CreateFrame("Frame", nil, bar)
handle:SetWidth(8)
handle:SetPoint("TOPLEFT", bar, "TOPLEFT", 3, -3)
handle:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 3, 3)
handle:EnableMouse(true)
handle:RegisterForDrag("LeftButton")
local ht = handle:CreateTexture(nil, "ARTWORK")
ht:SetAllPoints(handle)
ht:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
ht:SetVertexColor(S.BLUE[1], S.BLUE[2], S.BLUE[3], .9)
handle:SetScript("OnEnter", function()
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText("Drag to move the bar")
	GameTooltip:Show()
end)
handle:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function SavePosition()
	local left, top = bar:GetLeft(), bar:GetTop()
	if left and top then
		S.db.bar.x, S.db.bar.y = left, top
	end
end

local function ApplyPosition()
	bar:SetScale(S.db.bar.scale or 1)
	bar:ClearAllPoints()
	local b = S.db.bar
	if b.x and b.y then
		bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", b.x, b.y)
	else
		bar:SetPoint("CENTER", UIParent, "CENTER", 0, -220)
	end
end

handle:SetScript("OnDragStart", function() bar:StartMoving() end)
handle:SetScript("OnDragStop", function()
	bar:StopMovingOrSizing()
	SavePosition()
end)

function S.BarResetPosition()
	S.db.bar.x, S.db.bar.y = nil, nil
	ApplyPosition()
end

-- change the size, keeping the top-left corner where it is on screen
function S.BarSetScale(s)
	if s < .5 then s = .5 end
	if s > 2 then s = 2 end
	s = math.floor(s * 100 + .5) / 100
	local left, top = bar:GetLeft(), bar:GetTop()
	local eff = bar:GetEffectiveScale()
	S.db.bar.scale = s
	bar:SetScale(s)
	if left and top then
		local neff = bar:GetEffectiveScale()
		S.db.bar.x, S.db.bar.y = left * eff / neff, top * eff / neff
		ApplyPosition()
	end
	return s
end

local ghost = CreateFrame("Frame", nil, UIParent)
ghost:SetFrameStrata("TOOLTIP")
ghost:SetWidth(BTN - 4); ghost:SetHeight(BTN - 4)
ghost.tex = ghost:CreateTexture(nil, "OVERLAY")
ghost.tex:SetAllPoints(ghost)
ghost.tex:SetTexCoord(.07, .93, .07, .93)
ghost:SetAlpha(.8)
ghost:Hide()
ghost:SetScript("OnUpdate", function()
	local x, y = GetCursorPosition()
	local s = this:GetEffectiveScale()
	this:ClearAllPoints()
	this:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end)
local dragFrom, dragTime = nil, 0

-------------------------------------------------------------------------------
-- Header: page arrows, the page name, and (unlocked) the button count
-------------------------------------------------------------------------------
local function TextButton(text, onclick)
	local a = CreateFrame("Button", nil, bar)
	a:SetWidth(14); a:SetHeight(14)
	local t = a:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	t:SetAllPoints(a)
	t:SetText(text)
	a:SetScript("OnEnter", function() t:SetTextColor(1, 1, 1) end)
	a:SetScript("OnLeave", function() t:SetTextColor(1, .82, 0) end)
	a:SetScript("OnClick", onclick)
	return a
end

local function Page(dir)
	S.SetInstance(S.NeighborInstance(dir))
	if S.UI then
		S.UI.sel = 1
		if S.UI.Refresh then S.UI.Refresh() end
	end
	S.BarRefresh()
end

-- lock toggle: click the padlock (or right-click the bar) to lock or unlock it
local lockBtn = CreateFrame("Button", nil, bar)
lockBtn:SetWidth(14); lockBtn:SetHeight(14)
-- a small padlock drawn from plain squares (no game texture, so a UI skin can't change it)
local function Block(w, h, x, y)
	local t = lockBtn:CreateTexture(nil, "ARTWORK")
	t:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	t:SetVertexColor(1, .82, 0)
	t:SetWidth(w); t:SetHeight(h)
	t:SetPoint("BOTTOMLEFT", lockBtn, "BOTTOMLEFT", x, y)
	return t
end
Block(10, 7, 2, 1)        -- body
Block(2, 4, 3, 8)         -- shackle, left side
Block(6, 2, 3, 11)        -- shackle, top
Block(2, 2, 7, 9)         -- shackle, right side lifted: open
lockBtn:SetScript("OnEnter", function()
	GameTooltip:SetOwner(this, "ANCHOR_TOP")
	if S.db.bar.locked then
		GameTooltip:SetText("Bar is locked")
		GameTooltip:AddLine("Click to unlock, so it can be moved and its buttons rearranged.", 1, 1, 1, 1)
	else
		GameTooltip:SetText("Bar is unlocked")
		GameTooltip:AddLine("Click to lock it in place.", 1, 1, 1, 1)
	end
	GameTooltip:Show()
end)
lockBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
function S.BarSetLocked(on)
	on = on and true or false
	if on ~= (S.db.bar.locked and true or false) then
		-- the header and handle come and go, so shift the bar to keep the buttons where they are
		local left, top = bar:GetLeft(), bar:GetTop()
		if left and top then
			local dx, dy = 16, 0
			if on then S.db.bar.x, S.db.bar.y = left + dx, top - dy
			else S.db.bar.x, S.db.bar.y = left - dx, top + dy end
		end
	end
	S.db.bar.locked = on
	if S.db.bar.x then
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", S.db.bar.x, S.db.bar.y)
	end
	S.BarRefresh()
	if S.UI and S.UI.Refresh then S.UI.Refresh() end
end
lockBtn:SetScript("OnClick", function()
	S.BarSetLocked(not S.db.bar.locked)
	GameTooltip:Hide()
end)
bar:SetScript("OnMouseUp", function()
	if arg1 == "RightButton" then S.BarSetLocked(not S.db.bar.locked) end
end)

bar:SetScript("OnMouseWheel", function()
	if arg1 > 0 then Page(-1) else Page(1) end
end)

local prevBtn = TextButton("<", function() Page(-1) end)
local nextBtn = TextButton(">", function() Page(1) end)
local pageText = bar:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
pageText:SetHeight(12)

-------------------------------------------------------------------------------
-- Right-click the name for a flyout: Raids / World Bosses / Dungeons, each
-- opening its list, to jump straight to any page.
-------------------------------------------------------------------------------
local MROWS, MROW_H = 16, 20

-- shortens text with ".." until it fits the given width
local function FitText(fs, text, maxw)
	fs:SetText(text)
	if (fs:GetStringWidth() or 0) <= maxw then return end
	local t = text
	while string.len(t) > 4 do
		t = string.sub(t, 1, string.len(t) - 1)
		fs:SetText(t .. "..")
		if (fs:GetStringWidth() or 0) <= maxw then return end
	end
end

local nameBtn = CreateFrame("Button", nil, bar)
nameBtn:SetHeight(14)
nameBtn:SetFrameLevel(bar:GetFrameLevel() + 3)
nameBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

local function MenuFrame(parent, w, h)
	local f = CreateFrame("Frame", nil, parent)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetWidth(w); f:SetHeight(h)
	f:SetBackdrop(BOX_BACKDROP)
	f:SetBackdropColor(0, 0, 0, 1)
	f:SetBackdropBorderColor(.6, .6, .6, 1)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:Hide()
	return f
end

local M1W, M1H = 112, 20
local menu1 = MenuFrame(UIParent, M1W + 12, table.getn(S.CATS) * M1H + 12)
local menu2 = MenuFrame(UIParent, 230, MROWS * MROW_H + 12)
menu2:EnableMouseWheel(true)
local catRows = {}
local m2data, m2off = {}, 0

local function BuildMenuData(cat)
	local list = {}
	local groups
	for c = 1, table.getn(S.CATS) do
		if S.CATS[c][1] == cat then groups = S.CATS[c][3] end
	end
	for gi = 1, table.getn(groups) do
		local rows = {}
		for i = 1, table.getn(S.INSTANCES) do
			local ins = S.INSTANCES[i]
			if ins[3] == groups[gi] then table.insert(rows, { key = ins[1], text = ins[2] }) end
		end
		if table.getn(groups) > 1 then
			local gname = groups[gi]
			for g = 1, table.getn(S.GROUPS) do
				if S.GROUPS[g][1] == groups[gi] then gname = S.GROUPS[g][2] end
			end
			table.insert(list, { header = true, text = gname })
		end
		for i = 1, table.getn(rows) do table.insert(list, rows[i]) end
	end
	return list
end

local m2rows = {}
local function FillMenu2()
	for i = 1, MROWS do
		local row, d = m2rows[i], m2data[m2off + i]
		if d then
			row.data = d
			FitText(row.text, d.text, 204)
			if d.header then
				row.text:SetTextColor(1, .82, 0)
				row.hl:Hide()
			elseif d.key == S.db.last then
				row.text:SetTextColor(S.BLUE[1], S.BLUE[2], S.BLUE[3])
			else
				row.text:SetTextColor(1, 1, 1)
			end
			row:Show()
		else
			row.data = nil
			row:Hide()
		end
	end
end

local function CloseMenus() menu1:Hide() end

local function Wheel()
	local max = table.getn(m2data) - MROWS
	if max < 0 then max = 0 end
	m2off = m2off - arg1
	if m2off < 0 then m2off = 0 elseif m2off > max then m2off = max end
	FillMenu2()
end
menu2:SetScript("OnMouseWheel", Wheel)

for i = 1, MROWS do
	local r = CreateFrame("Button", nil, menu2)
	r:SetWidth(218); r:SetHeight(MROW_H)
	r:SetPoint("TOPLEFT", menu2, "TOPLEFT", 6, -6 - (i - 1) * MROW_H)
	r.hl = r:CreateTexture(nil, "HIGHLIGHT")
	r.hl:SetAllPoints(r)
	r.hl:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	r.hl:SetVertexColor(1, 1, 1, .12)
	r.text = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	r.text:SetPoint("LEFT", r, "LEFT", 6, 0)
	r.text:SetWidth(206); r.text:SetHeight(12)
	r.text:SetJustifyH("LEFT")
	r:EnableMouseWheel(true)
	r:SetScript("OnMouseWheel", Wheel)
	r:SetScript("OnClick", function()
		local d = this.data
		if d and d.key then
			S.SetInstance(d.key)
			CloseMenus()
			if S.UI then
				S.UI.sel = 1
				if S.UI.Refresh then S.UI.Refresh() end
			end
			S.BarRefresh()
		end
	end)
	m2rows[i] = r
end

local function OpenCat(cat, row)
	row = row or catRows[cat]
	for k, r in pairs(catRows) do
		if k == cat then r.sel:Show() else r.sel:Hide() end
	end
	m2data = BuildMenuData(cat)
	m2off = 0
	-- start with the open page in view
	for i = 1, table.getn(m2data) do
		if m2data[i].key == S.db.last then
			m2off = i - 3
			local max = table.getn(m2data) - MROWS
			if m2off > max then m2off = max end
			if m2off < 0 then m2off = 0 end
		end
	end
	local rows = table.getn(m2data)
	if rows > MROWS then rows = MROWS end
	local h = rows * MROW_H + 12
	menu2:SetHeight(h)
	-- beside the category menu with a small gap, bottoms level, growing upward
	menu2:ClearAllPoints()
	menu2:SetPoint("BOTTOMLEFT", menu1, "BOTTOMRIGHT", 3, 0)
	menu2:Show()
	FillMenu2()
end

for i = 1, table.getn(S.CATS) do
	local r = CreateFrame("Button", nil, menu1)
	r:SetWidth(M1W); r:SetHeight(M1H)
	r:SetPoint("TOPLEFT", menu1, "TOPLEFT", 6, -6 - (i - 1) * M1H)
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetAllPoints(r)
	r.sel:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	r.sel:SetVertexColor(S.BLUE[1], S.BLUE[2], S.BLUE[3], .22)
	r.sel:Hide()
	catRows[S.CATS[i][1]] = r
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints(r)
	hl:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	hl:SetVertexColor(1, 1, 1, .12)
	local t = r:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	t:SetPoint("LEFT", r, "LEFT", 6, 0)
	t:SetText(S.CATS[i][2])
	r.cat = S.CATS[i][1]
	r:SetScript("OnEnter", function() OpenCat(this.cat, this) end)
	r:SetScript("OnClick", function() OpenCat(this.cat, this) end)
end

-- close when the mouse has been away from the flyout for a moment
local away = 0
menu1:SetScript("OnUpdate", function()
	if MouseIsOver(menu1) or MouseIsOver(menu2) or MouseIsOver(nameBtn) then
		away = 0
	else
		away = away + (arg1 or 0)
		if away > 1.2 then menu1:Hide() end
	end
end)
menu1:SetScript("OnHide", function() menu2:Hide() end)

nameBtn:SetScript("OnClick", function()
	if arg1 ~= "RightButton" then return end
	if menu1:IsShown() then menu1:Hide(); return end
	menu1:ClearAllPoints()
	menu1:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 4)
	away = 0
	menu1:Show()
	OpenCat(S.CatOf(S.db.last))
	S.After(.05, function() if menu1:IsShown() and menu2:IsShown() then OpenCat(S.CatOf(S.db.last)) end end)
end)
nameBtn:SetScript("OnEnter", function()
	GameTooltip:SetOwner(this, "ANCHOR_TOP")
	GameTooltip:SetText("Right-click to pick a raid, dungeon or world boss")
	GameTooltip:Show()
end)
nameBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

-------------------------------------------------------------------------------
-- Buttons
-------------------------------------------------------------------------------
local btns = {}

local function Tip(b)
	local m, key = S.FindById(S.BarPage()[b.idx])
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	if m then
		local nm = S.Trim(m.name)
		GameTooltip:SetText(nm ~= "" and nm or "Button")
		GameTooltip:AddLine(S.InstanceName(key), .6, .8, 1)
		local n = 0
		for line in string.gfind(m.text, "[^\n]+") do
			n = n + 1
			if n > 4 then GameTooltip:AddLine("...", .6, .6, .6); break end
			GameTooltip:AddLine(line, .8, .8, .8)
		end
		GameTooltip:AddLine("|cff888888Click: post   Right-click: lock or unlock|r")
	else
		GameTooltip:SetText("Empty slot")
		GameTooltip:AddLine("Drag a button from the SHRaidOrganizer window here. This page shows with the raid, dungeon or boss named above.", 1, 1, 1, 1)
	end
	GameTooltip:Show()
end

for i = 1, MAXB do
	local b = CreateFrame("Button", "SHROBarButton" .. i, bar)
	b:SetWidth(BTN); b:SetHeight(BTN)
	-- flat square: dark fill, thin dark border
	b:SetBackdrop({
		bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
		edgeFile = "Interface\\ChatFrame\\ChatFrameBackground",
		tile = true, tileSize = 16, edgeSize = 1,
		insets = { left = 1, right = 1, top = 1, bottom = 1 },
	})
	b:SetBackdropColor(0, 0, 0, .75)
	b:SetBackdropBorderColor(.15, .15, .15, 1)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
	b.icon:SetTexCoord(.08, .92, .08, .92)
	b.label = b:CreateFontString(nil, "OVERLAY")
	b.label:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
	b.label:SetPoint("BOTTOM", b, "BOTTOM", 0, 2)
	b.label:SetWidth(200); b.label:SetHeight(10)
	b.idx = i
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnClick", function()
		if GetTime() - dragTime < .25 then return end
		if arg1 == "RightButton" then
			S.BarSetLocked(not S.db.bar.locked)
			return
		end
		local m = S.FindById(S.BarPage()[this.idx])
		if m then S.PostMacro(m, "button") end
	end)
	b:SetScript("OnEnter", function()
		this:SetBackdropBorderColor(1, .82, 0, 1)
		Tip(this)
	end)
	b:SetScript("OnLeave", function()
		this:SetBackdropBorderColor(.15, .15, .15, 1)
		GameTooltip:Hide()
	end)
	b:SetScript("OnDragStart", function()
		if S.db.bar.locked then return end
		local m = S.FindById(S.BarPage()[this.idx])
		if not m then return end
		GameTooltip:Hide()
		dragFrom = this.idx
		ghost.tex:SetTexture(m.icon or DEFAULT_ICON)
		ghost:Show()
	end)
	b:SetScript("OnDragStop", function()
		ghost:Hide()
		dragTime = GetTime()
		local from = dragFrom
		dragFrom = nil
		if not from then return end
		local slots = S.BarPage()
		for n = 1, S.db.bar.count do
			if MouseIsOver(btns[n]) then
				slots[from], slots[n] = slots[n], slots[from]
				S.BarRefresh()
				return
			end
		end
		slots[from] = nil       -- dropped off the bar
		S.BarRefresh()
	end)
	btns[i] = b
end

function S.BarSlotUnderMouse()
	if not bar:IsShown() then return nil end
	for i = 1, S.db.bar.count do
		if MouseIsOver(btns[i]) then return i end
	end
	return nil
end

function S.BarSet(i, id)
	S.BarPage()[i] = id
	S.BarRefresh()
end

function S.BarSetCount(n)
	if n < 1 then n = 1 end
	if n > MAXB then n = MAXB end
	S.db.bar.count = n
	S.BarRefresh()
	if S.UI and S.UI.Refresh then S.UI.Refresh() end
end

function S.BarRefresh()
	local db = S.db
	if not db then return end
	local cfg = db.bar
	local n = cfg.count
	local open = not cfg.locked      -- unlocked: handle, padlock and a frame around the bar
	local left = open and 16 or 0
	local top = PAD + HEAD           -- the name and arrows are always there
	local page = S.BarPage()
	for i = 1, MAXB do
		local b = btns[i]
		if i <= n then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", bar, "TOPLEFT", left + (i - 1) * (BTN + SP), -top)
			local id = page[i]
			local m = S.FindById(id)
			if id and not m then page[i] = nil end   -- the button was deleted
			if m then
				b.icon:SetTexture(m.icon or DEFAULT_ICON)
				b.icon:Show()
				local nm = S.Trim(m.name)
				b.label:SetText(nm)
				-- trim the name until it fits inside the button
				while string.len(nm) > 1 and (b.label:GetStringWidth() or 0) > BTN - 2 do
					nm = string.sub(nm, 1, string.len(nm) - 1)
					b.label:SetText(nm)
				end
			else
				b.icon:Hide()
				b.label:SetText("")
			end
			b:Show()
		else
			b:Hide()
		end
	end

	local right = open and (PAD + 2) or 0
	local name = S.InstanceName(db.last)
	if string.len(name) > 30 then
		-- drop the location or levels in brackets first, so the name stays readable
		local short = string.gsub(name, "%s*%(.*$", "")
		if short ~= "" then name = short end
		if string.len(name) > 30 then name = string.sub(name, 1, 28) .. ".." end
	end
	pageText:SetText(name)
	pageText:SetTextColor(S.BLUE[1], S.BLUE[2], S.BLUE[3])
	local tw = (pageText:GetStringWidth() or 60) + 4
	local w = left + n * (BTN + SP) - SP + right
	local headNeed = left + tw + 44
	if w < headNeed then w = headNeed end
	bar:SetWidth(w)
	bar:SetHeight(top + BTN + (open and (PAD + 2) or 0))
	if open then
		bar:SetBackdropColor(0, 0, 0, .6)
		bar:SetBackdropBorderColor(.5, .5, .5, 1)
	else
		bar:SetBackdropColor(0, 0, 0, 0)
		bar:SetBackdropBorderColor(0, 0, 0, 0)
	end

	-- header: the arrows sit right beside the name and move with it
	local cx = (left + w - right) / 2
	pageText:ClearAllPoints()
	pageText:SetPoint("TOP", bar, "TOPLEFT", cx, -(PAD + 1))
	nameBtn:ClearAllPoints()
	nameBtn:SetPoint("CENTER", pageText, "CENTER", 0, 0)
	nameBtn:SetWidth(tw + 6)
	prevBtn:ClearAllPoints(); prevBtn:SetPoint("TOP", bar, "TOPLEFT", cx - tw / 2 - 9, -PAD)
	nextBtn:ClearAllPoints(); nextBtn:SetPoint("TOP", bar, "TOPLEFT", cx + tw / 2 + 9, -PAD)
	prevBtn:Show(); nextBtn:Show(); pageText:Show()
	lockBtn:ClearAllPoints(); lockBtn:SetPoint("TOPLEFT", bar, "TOPLEFT", left, -PAD)
	if open then lockBtn:Show() else lockBtn:Hide() end

	if cfg.locked then handle:Hide() else handle:Show() end
	if cfg.shown then bar:Show() else bar:Hide() end
end

-------------------------------------------------------------------------------
-- Fade: three seconds after the mouse leaves, the bar dims. It comes back the
-- moment the mouse returns. Turned off in Settings.
-------------------------------------------------------------------------------
local idle, alpha = 0, 1
bar:SetScript("OnUpdate", function()
	local dt = arg1 or 0
	local cfg = S.db and S.db.bar
	local target = 1
	if cfg and cfg.fade ~= false then
		if MouseIsOver(bar) or dragFrom or menu1:IsShown() or not cfg.locked then
			idle = 0
		else
			idle = idle + dt
		end
		if idle >= FADE_DELAY then target = FADE_ALPHA end
	else
		idle = 0
	end
	if alpha ~= target then
		local step = dt / FADE_TIME * (1 - FADE_ALPHA)
		if alpha < target then
			alpha = alpha + step * 3        -- comes back faster than it leaves
			if alpha > target then alpha = target end
		else
			alpha = alpha - step
			if alpha < target then alpha = target end
		end
		bar:SetAlpha(alpha)
	end
end)

S.On("PLAYER_LOGIN", function()
	ApplyPosition()
	S.BarRefresh()
end)

end)
