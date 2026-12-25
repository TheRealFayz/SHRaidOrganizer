-------------------------------------------------------------------------------
-- SHRaidOrganizer window. Same frame as SHAlts: 400x514 dialog box, a logo in
-- the top-left corner with a ring that turns nonstop, spellbook-style icon tabs
-- down the right edge and a grip in the bottom-right corner that scales the
-- window. The Strategies tab works like the game's macro window: a grid of
-- small buttons, then an editor under it.
-------------------------------------------------------------------------------
local S = SHRO
local UI = {}
S.UI = UI

S.Try("UI.lua", function()

local W, H = 400, 514
local COLS, NSLOTS = S.COLS, S.NSLOTS
local BTN, SP = 38, 3
local DEFAULT_ICON = S.DEFAULT_ICON
local MIN_SCALE, MAX_SCALE = .6, 1.6
local RAID_ICONS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

UI.sel = 1
UI.rowOff = 0
UI.tab = "macros"

local TABS = {
	{ key = "macros", tip = "Strategies", icon = "Interface\\Icons\\INV_Misc_Note_01" },
	{ key = "roster", tip = "Roster: invite and arrange groups", icon = "Interface\\Icons\\INV_Letter_15" },
	-- attendance (merged in from SHAttendance); its panes are built in AttUI.lua
	{ key = "att_standings", tip = "Attendance for the chosen raid", icon = "Interface\\Icons\\Ability_Warrior_RallyingCry" },
	{ key = "att_tonight", tip = "Raid night: who is here now", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
	{ key = "att_history", tip = "Past raid nights", icon = "Interface\\Icons\\INV_Misc_Book_09" },
	{ key = "settings", tip = "Settings: strategies, attendance, guild sync", icon = "Interface\\Icons\\INV_Misc_Gear_01" },
}

local BOX_BACKDROP = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local function AddBlend(tex)
	if tex and tex.SetBlendMode then tex:SetBlendMode("ADD") end
end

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

local function Tint(tex)
	tex:SetVertexColor(S.BLUE[1], S.BLUE[2], S.BLUE[3])
end

local function MarkCoords(i)
	local col = math.mod(i - 1, 4)
	local row = math.floor((i - 1) / 4)
	return col * .25, col * .25 + .25, row * .25, row * .25 + .25
end

-------------------------------------------------------------------------------
-- Spinning logo (same as SHAlts). 1.12 has no texture rotation, so a turn moves
-- the texture coordinates. The ring turns nonstop on the window; the logo does
-- one quick spin at the start of every ring turn. The minimap button reuses the
-- logo spin and keeps its ring still.
-------------------------------------------------------------------------------
local RING_TURN = 3
local SPIN_TIME = .6
local SPIN_K = .35355
local ringList, spinList = {}, {}
local ringClock = 0
local spinResting = false

function S.SetSpinAngle(tex, a)
	local c, s = math.cos(a), math.sin(a)
	local k = SPIN_K
	tex:SetTexCoord(
		.5 + k * (s - c), .5 - k * (s + c),
		.5 - k * (c + s), .5 + k * (c - s),
		.5 + k * (c + s), .5 + k * (s - c),
		.5 + k * (c - s), .5 + k * (s + c))
end

-- kind "ring": turns nonstop. kind "logo": spins once per ring turn.
-- minimap = true marks the minimap button's logo, which has its own on/off setting.
function S.AddSpin(tex, owner, kind, minimap)
	S.SetSpinAngle(tex, 0)
	local list = spinList
	if kind == "ring" then list = ringList end
	table.insert(list, { tex = tex, owner = owner, minimap = minimap })
end

local spinFrame = CreateFrame("Frame")
spinFrame:SetScript("OnUpdate", function()
	ringClock = math.mod(ringClock + (arg1 or 0), RING_TURN)
	local ringAngle = -2 * math.pi * ringClock / RING_TURN
	for i = 1, table.getn(ringList) do
		local e = ringList[i]
		if e.owner:IsVisible() then S.SetSpinAngle(e.tex, ringAngle) end
	end
	local t = ringClock / SPIN_TIME
	if t < 1 then
		local eased = t * t * (3 - 2 * t)
		local angle = -2 * math.pi * eased
		local mmSpin = not (S.db and S.db.minimapSpin == false)
		for i = 1, table.getn(spinList) do
			local e = spinList[i]
			if e.minimap and not mmSpin then
				if not e.still then S.SetSpinAngle(e.tex, 0); e.still = true end
			else
				e.still = nil
				if e.owner:IsVisible() then S.SetSpinAngle(e.tex, angle) end
			end
		end
		spinResting = false
	elseif not spinResting then
		for i = 1, table.getn(spinList) do S.SetSpinAngle(spinList[i].tex, 0) end
		spinResting = true
	end
end)

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local Config = CreateFrame("Frame", "SHRaidOrganizerFrame", UIParent)
Config:Hide()
Config:SetWidth(W); Config:SetHeight(H)
Config:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
Config:SetFrameStrata("HIGH")
Config:SetMovable(true)
Config:EnableMouse(true)
Config:SetClampedToScreen(true)
Config:RegisterForDrag("LeftButton")
Config:SetScript("OnDragStart", function() this:StartMoving() end)
Config:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
Config:SetBackdrop({
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 32, edgeSize = 32,
	insets = { left = 11, right = 12, top = 12, bottom = 11 },
})
Config:SetBackdropColor(0, 0, 0, .9)
table.insert(UISpecialFrames, "SHRaidOrganizerFrame")

local logoFrame = CreateFrame("Frame", nil, Config)
logoFrame:SetWidth(72); logoFrame:SetHeight(72)
logoFrame:SetPoint("TOPLEFT", Config, "TOPLEFT", -12, 12)
logoFrame:SetFrameLevel(Config:GetFrameLevel() + 5)
local logo = logoFrame:CreateTexture(nil, "ARTWORK")
logo:SetAllPoints(logoFrame)
logo:SetTexture(S.MEDIA .. "Logo")
Tint(logo)
S.AddSpin(logo, logoFrame, "logo")
local logoRing = logoFrame:CreateTexture(nil, "OVERLAY")
logoRing:SetAllPoints(logoFrame)
logoRing:SetTexture(S.MEDIA .. "LogoRing")
Tint(logoRing)
S.AddSpin(logoRing, logoFrame, "ring")

local title = Config:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOP", Config, "TOP", 16, -18)
title:SetWidth(280); title:SetHeight(20)
title:SetJustifyH("CENTER")
title:SetText("SHRaidOrganizer")
local byline = Config:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
byline:SetPoint("TOP", title, "BOTTOM", 0, -2)
byline:SetWidth(200); byline:SetHeight(12)   -- fixed size: an auto-sized line can wrap and lose the name when the window is scaled
byline:SetJustifyH("CENTER")
byline:SetText("by Fayz")
local statusLine = Config:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
statusLine:SetPoint("TOP", byline, "BOTTOM", 0, -4)
statusLine:SetWidth(W - 110); statusLine:SetHeight(12)

local close = CreateFrame("Button", "SHRaidOrganizerFrameClose", Config, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", Config, "TOPRIGHT", -6, -6)

local inset = CreateFrame("Frame", nil, Config)
inset:SetPoint("TOPLEFT", Config, "TOPLEFT", 14, -104)
inset:SetPoint("BOTTOMRIGHT", Config, "BOTTOMRIGHT", -14, 28)
inset:SetBackdrop(BOX_BACKDROP)
inset:SetBackdropColor(0, 0, 0, .5)
inset:SetBackdropBorderColor(.4, .4, .4, 1)
inset:EnableMouse(true)

-- handles the attendance panes (AttUI.lua) build on
UI.Config = Config
UI.inset = inset
UI.statusLine = statusLine
UI.BOX_BACKDROP = BOX_BACKDROP

-------------------------------------------------------------------------------
-- Widget helpers
-------------------------------------------------------------------------------
local function MakeButton(name, parent, text, x, y, w, fn)
	local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
	b:SetWidth(w); b:SetHeight(22)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	b:SetText(text)
	-- a smaller label, and never narrower than its text (a UI skin can enlarge the default font)
	local fs = b:GetFontString()
	if fs then
		fs:SetFont("Fonts\\FRIZQT__.TTF", 11)
		-- tie the label to the button's edges, so its width follows the button at any window scale
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", b, "LEFT", 3, 0)
		fs:SetPoint("RIGHT", b, "RIGHT", -3, 0)
		fs:SetJustifyH("CENTER")
		local need = (fs:GetStringWidth() or 0) * 1.2 + 22   -- slack: glyphs get wider at some window scales
		if need > w then b:SetWidth(need) end
	end
	b:SetScript("OnClick", fn)
	return b
end

local function MakeEdit(name, parent, x, y, w, maxl, onchange)
	local e = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
	e:SetWidth(w); e:SetHeight(20)
	e:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	e:SetAutoFocus(false)
	e:SetMaxLetters(maxl)
	e:SetScript("OnEscapePressed", function() this:ClearFocus() end)
	e:SetScript("OnEnterPressed", function() this:ClearFocus() end)
	if onchange then
		e:SetScript("OnTextChanged", function() onchange(this:GetText()) end)
	end
	return e
end

local function MakeCheck(name, parent, label, x, y, fn)
	local c = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
	c:SetWidth(24); c:SetHeight(24)
	c:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	getglobal(name .. "Text"):SetText(label)
	c:SetScript("OnClick", function() fn(this:GetChecked() and true or false) end)
	return c
end

local function MakeLabel(parent, text, x, y, font)
	local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormalSmall")
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	fs:SetText(text)
	return fs
end

-- a button that asks for a second click before it does something destructive
local function ConfirmClick(btn, label, fn)
	btn:SetScript("OnClick", function()
		if this.armed then
			this.armed = nil
			this:SetText(label)
			fn()
		else
			this.armed = true
			this:SetText("Click again")
			local b = this
			S.After(3, function()
				if b.armed then b.armed = nil; b:SetText(label) end
			end)
		end
	end)
end

local function MakeOverlay(name, extra)
	local f = CreateFrame("Frame", name, inset)
	f:SetAllPoints(inset)
	f:SetFrameLevel(inset:GetFrameLevel() + extra)
	f:SetBackdrop(BOX_BACKDROP)
	f:SetBackdropColor(0, 0, 0, 1)
	f:SetBackdropBorderColor(.4, .4, .4, 1)
	f:EnableMouse(true)
	f:EnableMouseWheel(true)
	f:Hide()
	return f
end

local function MakePane()
	local f = CreateFrame("Frame", nil, inset)
	f:SetAllPoints(inset)
	f:SetFrameLevel(inset:GetFrameLevel() + 1)
	f:Hide()
	return f
end

local function ScrollBarOf(sf)
	return getglobal(sf:GetName() .. "ScrollBar")
end

local function FauxOffset(sf)
	if FauxScrollFrame_GetOffset then return FauxScrollFrame_GetOffset(sf) or 0 end
	return sf.offset or 0
end

local function ScrollTo0(sf)
	local sb = ScrollBarOf(sf)
	if sb then sb:SetValue(0) end
	sf.offset = 0
end

local function WheelOf(sf, step)
	return function()
		local sb = ScrollBarOf(sf)
		if sb then sb:SetValue(sb:GetValue() - arg1 * step) end
	end
end

-- the game's own scroll bar (arrow buttons and knob), the same one the text box uses. Counts in rows.
local barCount = 0
local function StdBar(parent, name)
	local bar = CreateFrame("Slider", name, parent, "UIPanelScrollBarTemplate")
	-- the template scrolls its parent as a scroll frame; ours is not one, so drop that first
	bar:SetScript("OnValueChanged", function() end)
	bar:SetMinMaxValues(0, 0)
	bar:SetValueStep(1)
	bar:SetValue(0)
	bar.up = getglobal(name .. "ScrollUpButton")
	bar.down = getglobal(name .. "ScrollDownButton")
	return bar
end

-- the up/down buttons and the knob show what can still be scrolled
local function BarState(bar, off, max)
	if max > 0 then
		if off > 0 then bar.up:Enable() else bar.up:Disable() end
		if off < max then bar.down:Enable() else bar.down:Disable() end
		bar:GetThumbTexture():Show()
	else
		bar.up:Disable(); bar.down:Disable()
		bar:GetThumbTexture():Hide()
	end
end

local function MakeBar(parent, top, bottom)
	barCount = barCount + 1
	local bar = StdBar(parent, "SHROBar" .. barCount)
	bar:SetWidth(16)
	bar:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -6, -(top + 16))
	bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -6, bottom + 16)
	bar.off = 0
	bar.max = 0
	function bar:Setup(total, visible)
		local max = total - visible
		if max < 0 then max = 0 end
		if self.off > max then self.off = max end
		if self.off < 0 then self.off = 0 end
		self.busy = true
		self:SetMinMaxValues(0, max)
		self:SetValue(self.off)
		self.busy = false
		self.max = max
		BarState(self, self.off, max)
	end
	function bar:Wheel(rows)
		local v = self.off - rows
		if v < 0 then v = 0 end
		if v > (self.max or 0) then v = self.max or 0 end
		if v == self.off then return end
		self.off = v
		self.busy = true
		self:SetValue(v)
		self.busy = false
		BarState(self, v, self.max or 0)
		if self.onchange then self.onchange() end
	end
	bar.up:SetScript("OnClick", function() bar:Wheel(1) end)
	bar.down:SetScript("OnClick", function() bar:Wheel(-1) end)
	bar:SetScript("OnValueChanged", function()
		if this.busy then return end
		this.off = math.floor(arg1 + .5)
		BarState(this, this.off, this.max or 0)
		if this.onchange then this.onchange() end
	end)
	return bar
end

-- put the scroll bar of a text box scroll frame 6 from the box's right edge, arrows inside its top and bottom
local function PlaceBoxBar(scrollName, box)
	local sb = getglobal(scrollName .. "ScrollBar")
	if not sb then return end
	sb:ClearAllPoints()
	sb:SetPoint("TOPRIGHT", box, "TOPRIGHT", -6, -22)
	sb:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -6, 22)
end
UI.PlaceBoxBar = PlaceBoxBar

-- a small down arrow drawn from solid lines, so no game texture (which a UI skin may change) is needed
local function GoldHover(b)
	b:SetScript("OnEnter", function() this:SetBackdropBorderColor(1, .82, 0, 1) end)
	b:SetScript("OnLeave", function() this:SetBackdropBorderColor(.6, .6, .6, 1) end)
end

local function MakeArrow(parent)
	for i = 1, 5 do
		local t = parent:CreateTexture(nil, "OVERLAY")
		t:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
		t:SetVertexColor(1, .82, 0)
		t:SetWidth(11 - (i - 1) * 2); t:SetHeight(2)
		t:SetPoint("RIGHT", parent, "RIGHT", -10 - (i - 1), 3 - (i - 1) * 2)
	end
end

-------------------------------------------------------------------------------
-- Raid / dungeon picker button at the top
-------------------------------------------------------------------------------
local dd = CreateFrame("Frame", "SHROInstanceButton", Config)
dd:EnableMouse(true)
dd:SetPoint("TOPLEFT", Config, "TOPLEFT", 148, -72)
dd:SetWidth(W - 36 - 130); dd:SetHeight(26)
dd:SetBackdrop(BOX_BACKDROP)
dd:SetBackdropColor(0, 0, 0, .7)
dd:SetBackdropBorderColor(.6, .6, .6, 1)
local ddText = dd:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
ddText:SetPoint("LEFT", dd, "LEFT", 10, 0)
ddText:SetWidth(W - 36 - 130 - 40); ddText:SetHeight(14)
ddText:SetJustifyH("LEFT")
MakeArrow(dd)
GoldHover(dd)
UI.dd = dd

-- first dropdown: Raids / World Bosses / Dungeons
local cat = CreateFrame("Frame", "SHROCategoryButton", Config)
cat:EnableMouse(true)
cat:SetPoint("TOPLEFT", Config, "TOPLEFT", 18, -72)
cat:SetWidth(126); cat:SetHeight(26)
cat:SetBackdrop(BOX_BACKDROP)
cat:SetBackdropColor(0, 0, 0, .7)
cat:SetBackdropBorderColor(.6, .6, .6, 1)
local catText = cat:CreateFontString(nil, "ARTWORK", "GameFontNormal")
catText:SetPoint("LEFT", cat, "LEFT", 10, 0)
catText:SetWidth(90); catText:SetHeight(14)
catText:SetJustifyH("LEFT")
MakeArrow(cat)
GoldHover(cat)
UI.cat = cat

local catMenu = CreateFrame("Frame", "SHROCategoryMenu", Config)
catMenu:SetFrameStrata("FULLSCREEN_DIALOG")
catMenu:SetPoint("TOPLEFT", cat, "BOTTOMLEFT", 0, 2)
catMenu:SetWidth(126); catMenu:SetHeight(table.getn(S.CATS) * 22 + 12)
catMenu:SetBackdrop(BOX_BACKDROP)
catMenu:SetBackdropColor(0, 0, 0, 1)
catMenu:SetBackdropBorderColor(.6, .6, .6, 1)
catMenu:EnableMouse(true)
catMenu:Hide()
for i = 1, table.getn(S.CATS) do
	local b = CreateFrame("Button", nil, catMenu)
	b:SetWidth(114); b:SetHeight(22)
	b:SetPoint("TOPLEFT", catMenu, "TOPLEFT", 6, -6 - (i - 1) * 22)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	local t = b:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	t:SetPoint("LEFT", b, "LEFT", 6, 0)
	t:SetText(S.CATS[i][2])
	b.cat = S.CATS[i][1]
	b:SetScript("OnClick", function()
		catMenu:Hide()
		S.SetCategory(this.cat)
		UI.sel = 1; UI.rowOff = 0
		if UI.ClosePickers then UI.ClosePickers() end
		UI.Refresh()
	end)
end
cat:SetScript("OnMouseUp", function()
	if arg1 ~= "LeftButton" then return end
	if catMenu:IsShown() then catMenu:Hide() else catMenu:Show() end
end)

-------------------------------------------------------------------------------
-- Strategies tab: the button grid and the editor
-------------------------------------------------------------------------------
local macros = MakePane()
local slots = {}
local nameEdit, textEdit, iconBtn, iconTex, counter, textScroll

local function Key() return S.db.last end

local function SlotTip(b)
	local m = S.GetSlot(Key(), b.idx)
	GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	if S.SlotUsed(m) then
		local nm = S.Trim(m.name)
		GameTooltip:SetText(nm ~= "" and nm or ("Button " .. b.idx))
		local n = 0
		for line in string.gfind(m.text, "[^\n]+") do
			n = n + 1
			if n > 4 then GameTooltip:AddLine("...", .6, .6, .6); break end
			GameTooltip:AddLine(line, .8, .8, .8)
		end
	else
		GameTooltip:SetText("Empty button " .. b.idx)
	end
	if S.db.clickPosts then
		GameTooltip:AddLine("|cff888888Click: post   Right-click: edit   Drag: move, or onto the action bar|r")
	else
		GameTooltip:AddLine("|cff888888Click: edit   Right-click: post   Drag: move, or onto the action bar|r")
	end
	GameTooltip:Show()
end

-- dragging a button to another slot moves it there (or swaps with what is there)
local ghost = CreateFrame("Frame", "SHRODragGhost", UIParent)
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

local function SlotClick(b, btn)
	local post = (btn == "RightButton")
	if S.db.clickPosts then post = (btn == "LeftButton") end
	if GetTime() - dragTime < .25 then return end   -- the click that ends a drag
	if post then
		S.PostSlot(Key(), b.idx)
	else
		UI.sel = b.idx
		UI.Refresh()
	end
end

for i = 1, NSLOTS do
	local col = math.mod(i - 1, COLS)
	local row = math.floor((i - 1) / COLS)
	local b = CreateFrame("CheckButton", "SHROSlot" .. i, macros)
	b:SetWidth(BTN); b:SetHeight(BTN)
	b:SetPoint("TOPLEFT", macros, "TOPLEFT", 10 + col * (BTN + SP), -10 - row * (BTN + SP))
	b:SetBackdrop({
		bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 10,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	b:SetBackdropColor(0, 0, 0, .6)
	b:SetBackdropBorderColor(.5, .5, .5, 1)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
	b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
	b.icon:SetTexCoord(.07, .93, .07, .93)
	b.label = b:CreateFontString(nil, "OVERLAY")
	b.label:SetFont("Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
	b.label:SetPoint("BOTTOM", b, "BOTTOM", 0, 4)
	b.label:SetWidth(BTN); b.label:SetHeight(10)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	AddBlend(b:GetHighlightTexture())
	b:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
	AddBlend(b:GetCheckedTexture())
	b.idx = i
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function() SlotClick(this, arg1) end)
	b:SetScript("OnEnter", function() SlotTip(this) end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function()
		local m = S.GetSlot(Key(), this.idx)
		if not S.SlotUsed(m) then return end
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
		local bi = S.BarSlotUnderMouse and S.BarSlotUnderMouse()
		if bi then
			local bm = S.GetSlot(Key(), from)
			if S.SlotUsed(bm) then S.BarSet(bi, S.EnsureId(bm)) end
			return
		end
		for i = 1, NSLOTS do
			local n = slots[i].idx
			if n ~= from and MouseIsOver(slots[i]) then
				local t = S.Macros(Key())
				t[from], t[n] = t[n], t[from]
				UI.sel = n
				UI.Refresh()
				return
			end
		end
	end)
	slots[i] = b
end

local gridBar
local gridBusy = false

local function RefreshGrid()
	local key = Key()
	-- rows: always one spare row after the last used button, never fewer than 4
	local maxIdx = UI.sel
	local t = S.db.macros[key]
	if t then
		for k, m in pairs(t) do
			if type(k) == "number" and k > maxIdx and S.SlotUsed(m) then maxIdx = k end
		end
	end
	local total = math.ceil(maxIdx / COLS) + 1
	if total < S.ROWS then total = S.ROWS end
	local maxOff = total - S.ROWS
	if not UI.rowOff or UI.rowOff < 0 then UI.rowOff = 0 end
	if UI.rowOff > maxOff then UI.rowOff = maxOff end
	gridBusy = true
	gridBar:SetMinMaxValues(0, maxOff)
	gridBar:SetValue(UI.rowOff)
	gridBusy = false
	-- the bar is always there; under a full page it just does nothing
	gridBar:Show()
	BarState(gridBar, UI.rowOff, maxOff)
	for i = 1, NSLOTS do
		local b = slots[i]
		local n = UI.rowOff * COLS + i
		b.idx = n
		local m = S.GetSlot(key, n)
		if S.SlotUsed(m) then
			b.icon:SetTexture(m.icon or DEFAULT_ICON)
			b.icon:Show()
			b.label:SetText(string.sub(S.Trim(m.name), 1, 8))
		else
			b.icon:Hide()
			b.label:SetText("")
		end
		b:SetChecked(n == UI.sel and 1 or nil)
	end
	if S.BarRefresh then S.BarRefresh() end
end

local function GridWheel()
	local _, maxOff = gridBar:GetMinMaxValues()
	local v = (UI.rowOff or 0) - arg1
	if v < 0 then v = 0 end
	if v > maxOff then v = maxOff end
	UI.rowOff = v
	RefreshGrid()
	if GameTooltip:IsOwned(this) then SlotTip(this) end
end

-- scroll bar: the game's own, with arrow buttons
gridBar = StdBar(macros, "SHROGridBar")
gridBar:SetWidth(16)
gridBar:SetPoint("TOPRIGHT", macros, "TOPRIGHT", -6, -(10 + 16))
gridBar:SetHeight(4 * (BTN + SP) - SP - 32)
gridBar:SetScript("OnValueChanged", function()
	if gridBusy then return end
	UI.rowOff = math.floor(arg1 + .5)
	RefreshGrid()
end)
gridBar.up:SetScript("OnClick", function() UI.rowOff = (UI.rowOff or 0) - 1; RefreshGrid() end)
gridBar.down:SetScript("OnClick", function() UI.rowOff = (UI.rowOff or 0) + 1; RefreshGrid() end)
gridBar:EnableMouseWheel(true)
gridBar:SetScript("OnMouseWheel", GridWheel)
macros:EnableMouseWheel(true)
macros:SetScript("OnMouseWheel", GridWheel)
for i = 1, NSLOTS do
	slots[i]:EnableMouseWheel(true)
	slots[i]:SetScript("OnMouseWheel", GridWheel)
end

local function UpdateCounter()
	if counter then counter:SetText(string.len(textEdit:GetText() or "") .. " / 1500") end
end

-- called when the name or the text is typed in
local function EditorChanged()
	if UI.loading then return end
	local key = Key()
	local m = S.Slot(key, UI.sel)
	m.name = nameEdit:GetText()
	m.text = textEdit:GetText()
	if m.name == "" and m.text == "" then
		S.db.macros[key][UI.sel] = nil
		iconTex:SetTexture(DEFAULT_ICON)
	elseif not m.icon then
		m.icon = DEFAULT_ICON
	end
	UpdateCounter()
	RefreshGrid()
end

local function LoadEditor()
	local m = S.GetSlot(Key(), UI.sel)
	UI.loading = true
	nameEdit:SetText(m and m.name or "")
	textEdit:SetText(m and m.text or "")
	UI.loading = false
	-- show the top of the text, not the end where the cursor lands after SetText
	textEdit:SetCursorPosition(0)
	textScroll:SetVerticalScroll(0)
	S.After(.05, function()
		if not textEdit:HasFocus() then textScroll:SetVerticalScroll(0) end
	end)
	iconTex:SetTexture((m and m.icon) or DEFAULT_ICON)
	UpdateCounter()
end

-- icon button
iconBtn = CreateFrame("Button", "SHROIconButton", macros)
iconBtn:SetWidth(38); iconBtn:SetHeight(38)
iconBtn:SetPoint("TOPLEFT", macros, "TOPLEFT", 10, -181)
iconBtn:SetBackdrop({
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 10,
	insets = { left = 2, right = 2, top = 2, bottom = 2 },
})
iconBtn:SetBackdropColor(0, 0, 0, .6)
iconBtn:SetBackdropBorderColor(.7, .7, .7, 1)
iconTex = iconBtn:CreateTexture(nil, "ARTWORK")
iconTex:SetPoint("TOPLEFT", iconBtn, "TOPLEFT", 3, -3)
iconTex:SetPoint("BOTTOMRIGHT", iconBtn, "BOTTOMRIGHT", -3, 3)
iconTex:SetTexCoord(.07, .93, .07, .93)
iconBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
AddBlend(iconBtn:GetHighlightTexture())
iconBtn:SetScript("OnEnter", function()
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText("Choose an icon")
	GameTooltip:Show()
end)
iconBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

nameEdit = MakeEdit("SHRONameEdit", macros, 60, -183, 140, 16, function() EditorChanged() end)

local shareBtn = MakeButton("SHROShareButton", macros, "Share", 212, -181, 76, function()
	if UI.OpenShare then UI.OpenShare() end
end)
StaticPopupDialogs["SHRO_DELETE_BUTTON"] = {
	text = "Delete the button \"%s\"? This cannot be undone.",
	button1 = "Delete",
	button2 = "Cancel",
	OnAccept = function()
		local key, n = UI.delKey, UI.delIdx
		if key and n and S.db.macros[key] then
			S.db.macros[key][n] = nil
			UI.Refresh()
		end
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

MakeButton("SHRODeleteButton", macros, "Delete", 286, -181, 76, function()
	local m = S.GetSlot(Key(), UI.sel)
	if not S.SlotUsed(m) then return end
	local nm = S.Trim(m.name)
	if nm == "" then nm = "(no name)" end
	UI.delKey, UI.delIdx = Key(), UI.sel
	StaticPopup_Show("SHRO_DELETE_BUTTON", nm)
end)

-- helpers row: marks, player, template
for n = 1, 8 do
	local m = 9 - n   -- skull first
	local b = CreateFrame("Button", nil, macros)
	b:SetWidth(18); b:SetHeight(18)
	b:SetPoint("TOPLEFT", macros, "TOPLEFT", 46 + (n - 1) * 20, -211)
	local t = b:CreateTexture(nil, "ARTWORK")
	t:SetAllPoints(b)
	t:SetTexture(RAID_ICONS)
	local l, r, tp, bt = MarkCoords(m)
	t:SetTexCoord(l, r, tp, bt)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	AddBlend(b:GetHighlightTexture())
	b.mark = m
	b:SetScript("OnClick", function()
		textEdit:SetFocus()
		textEdit:Insert("{" .. S.MARKS[this.mark] .. "}")
	end)
	b:SetScript("OnEnter", function()
		GameTooltip:SetOwner(this, "ANCHOR_TOP")
		GameTooltip:SetText("{" .. S.MARKS[this.mark] .. "}")
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local playerPick  -- the roster popup, made further down
MakeButton("SHROInsertPlayer", macros, "Player", 212, -205, 76, function()
	if playerPick then playerPick.Open(function(name)
		textEdit:SetFocus()
		textEdit:Insert(name)
	end) end
end)
MakeButton("SHROInsertTemplate", macros, "Template", 212, -229, 76, function()
	local line = "/raid ***ASSIGNMENTS***"
	local cur = textEdit:GetText() or ""
	-- already the first line: nothing to add
	if string.sub(cur, 1, string.len(line)) == line then textEdit:SetFocus(); return end
	if S.Trim(cur) == "" then
		textEdit:SetText(line)
	else
		textEdit:SetText(line .. "\n" .. cur)
	end
	textEdit:SetFocus()
end)

MakeLabel(macros, "Commands, one per line (/raid, /rw, /p, /s, /g):", 10, -239, "GameFontNormalSmall")
counter = macros:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
counter:SetPoint("TOPRIGHT", macros, "TOPRIGHT", -12, -240)
counter:SetWidth(120); counter:SetHeight(12); counter:SetJustifyH("RIGHT")

local box = CreateFrame("Frame", nil, macros)
box:SetPoint("TOPLEFT", macros, "TOPLEFT", 10, -255)
box:SetPoint("BOTTOMRIGHT", macros, "BOTTOMRIGHT", -10, 10)
box:SetBackdrop(BOX_BACKDROP)
box:SetBackdropColor(0, 0, 0, .8)
box:SetBackdropBorderColor(.5, .5, .5, 1)

textScroll = CreateFrame("ScrollFrame", "SHROEditScroll", box, "UIPanelScrollFrameTemplate")
textScroll:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -6)
textScroll:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -26, 6)
PlaceBoxBar("SHROEditScroll", box)
textEdit = CreateFrame("EditBox", "SHROEditText", textScroll)
textEdit:SetMultiLine(true)
textEdit:SetAutoFocus(false)
textEdit:SetMaxLetters(1500)
textEdit:SetFontObject(GameFontHighlightSmall)
textEdit:SetWidth(316); textEdit:SetHeight(80)
textScroll:SetScrollChild(textEdit)
textScroll:EnableMouse(true)
textScroll:SetScript("OnMouseDown", function() textEdit:SetFocus() end)
textEdit:SetScript("OnEscapePressed", function() this:ClearFocus() end)
textEdit:SetScript("OnTextChanged", function()
	textScroll:UpdateScrollChildRect()
	EditorChanged()
end)
textEdit:SetScript("OnCursorChanged", function()
	-- keep the cursor in view while typing
	local y, h = arg2 or 0, arg4 or 12
	local top = -y
	local scroll = textScroll:GetVerticalScroll()
	local height = textScroll:GetHeight()
	local want = scroll
	if top < scroll then
		want = top
	elseif top + h > scroll + height then
		want = top + h - height
	end
	-- never past the ends of what can scroll, or the bar has to be dragged back first
	local range = textScroll:GetVerticalScrollRange() or 0
	if want > range then want = range end
	if want < 0 then want = 0 end
	if want ~= scroll then textScroll:SetVerticalScroll(want) end
end)

-------------------------------------------------------------------------------
-- Roster grid, used by the player popup and the Players tab
-------------------------------------------------------------------------------
local function RosterGrid(parent, x, y, cols, rowsMax, colW, onPick)
	local g = { btns = {} }
	for i = 1, cols * rowsMax do
		local b = CreateFrame("Button", nil, parent)
		b:SetWidth(colW - 2); b:SetHeight(17)
		local col = math.floor((i - 1) / rowsMax)
		local row = math.mod(i - 1, rowsMax)
		b:SetPoint("TOPLEFT", parent, "TOPLEFT", x + col * colW, y - row * 18)
		b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		b.text:SetPoint("LEFT", b, "LEFT", 4, 0)
		b.text:SetWidth(colW - 8); b.text:SetHeight(12)
		b.text:SetJustifyH("LEFT")
		b:SetScript("OnClick", function() onPick(this.pname) end)
		g.btns[i] = b
	end
	function g.Refresh()
		local list = S.Roster()
		for i = 1, table.getn(g.btns) do
			local b, r = g.btns[i], list[i]
			if r then
				b.pname = r.name
				b.text:SetText(r.name)
				b.text:SetTextColor(S.ClassColor(r.class))
				b:Show()
			else
				b:Hide()
			end
		end
		return table.getn(list)
	end
	return g
end

-- popup for picking someone from the group
local pp = CreateFrame("Frame", "SHROPlayerPick", Config)
pp:SetFrameStrata("FULLSCREEN_DIALOG")
pp:SetFrameLevel(Config:GetFrameLevel() + 30)
pp:SetWidth(380); pp:SetHeight(250)
pp:SetPoint("CENTER", Config, "CENTER", 0, 0)
pp:SetBackdrop({
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 32, edgeSize = 32,
	insets = { left = 11, right = 12, top = 12, bottom = 11 },
})
pp:SetBackdropColor(0, 0, 0, 1)
pp:EnableMouse(true)
pp:Hide()
table.insert(UISpecialFrames, "SHROPlayerPick")
local ppTitle = pp:CreateFontString(nil, "ARTWORK", "GameFontNormal")
ppTitle:SetPoint("TOP", pp, "TOP", 0, -16)
ppTitle:SetText("Pick a player")
local ppHint = pp:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
ppHint:SetPoint("TOP", ppTitle, "BOTTOM", 0, -2)
local ppGrid = RosterGrid(pp, 18, -48, 4, 10, 85, function(name)
	pp:Hide()
	if pp.cb then pp.cb(name) end
end)
local ppClose = CreateFrame("Button", nil, pp, "UIPanelButtonTemplate")
ppClose:SetWidth(80); ppClose:SetHeight(22)
ppClose:SetPoint("BOTTOM", pp, "BOTTOM", 0, 16)
ppClose:SetText("Cancel")
ppClose:SetScript("OnClick", function() pp:Hide() end)
playerPick = {}
function playerPick.Open(cb)
	pp.cb = cb
	local n = ppGrid.Refresh()
	if S.InGroup() then ppHint:SetText("") else ppHint:SetText("You are not in a group, so only you are listed. You can type names too.") end
	pp:Show()
end

-------------------------------------------------------------------------------
-- Swap players: replace someone in every button (covers the window, like the icon picker)
-------------------------------------------------------------------------------
local players = MakeOverlay("SHROSwapPane", 13)
MakeLabel(players, "Someone is absent? Swap them out of every button's text.", 10, -36, "GameFontNormalSmall")
MakeLabel(players, "From", 10, -64, "GameFontHighlight")
local fromEdit = MakeEdit("SHROFromEdit", players, 56, -60, 140, 24)
MakeLabel(players, "To", 10, -92, "GameFontHighlight")
local toEdit = MakeEdit("SHROToEdit", players, 56, -88, 140, 24)
local swapResult = players:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
swapResult:SetPoint("TOPLEFT", players, "TOPLEFT", 10, -150)
swapResult:SetWidth(350); swapResult:SetJustifyH("LEFT")

local function DoSwap(onlyKey)
	local from, to = S.Trim(fromEdit:GetText()), S.Trim(toEdit:GetText())
	if from == "" or to == "" then swapResult:SetText("Fill in both names first."); return end
	local n = S.ReplacePlayer(from, to, onlyKey)
	if n == 0 then
		swapResult:SetText("|cffff8888" .. from .. " was not found in any button text.|r")
	else
		swapResult:SetText("|cff66ff66Replaced " .. from .. " with " .. S.NiceName(to) .. " " .. n .. " time(s).|r")
	end
	UI.Refresh()
end

MakeButton("SHROSwapAll", players, "Replace everywhere", 206, -58, 150, function() DoSwap(nil) end)
MakeButton("SHROSwapOne", players, "Only in this one", 206, -86, 150, function() DoSwap(Key()) end)
MakeButton("SHROSwapPick", players, "Pick...", 56, -116, 80, function()
	playerPick.Open(function(name)
		if S.Trim(fromEdit:GetText()) == "" then fromEdit:SetText(name) else toEdit:SetText(name) end
	end)
end)

MakeLabel(players, "In your group (click a name to fill From, then To)", 10, -174, "GameFontNormalSmall")
local playerGrid = RosterGrid(players, 10, -192, 4, 10, 88, function(name)
	if S.Trim(fromEdit:GetText()) == "" then
		fromEdit:SetText(name)
	elseif S.Trim(toEdit:GetText()) == "" then
		toEdit:SetText(name)
	else
		fromEdit:SetText(name); toEdit:SetText("")
	end
end)

-------------------------------------------------------------------------------
MakeButton("SHROSwapClose", players, "Close", 304, -9, 58, function() players:Hide() end)

-- the button in the strategy editor that opens it, in the gap beside the character counter
MakeButton("SHROSwapOpen", macros, "Swap", 286, -205, 76, function()
	players:Show()
	playerGrid.Refresh()
end)

-------------------------------------------------------------------------------
-- Roster tab: paste a roster, invite everyone, arrange the raid groups
-------------------------------------------------------------------------------
local rosterPane = MakePane()
local rosterHelp = rosterPane:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
rosterHelp:SetPoint("TOPLEFT", rosterPane, "TOPLEFT", 10, -8)
rosterHelp:SetWidth(352); rosterHelp:SetHeight(60)
rosterHelp:SetJustifyH("LEFT"); rosterHelp:SetJustifyV("TOP")
rosterHelp:SetText("From Raid-Helper: on the Discord signup click Comp, then Visit Site. Export the comp as \"Groups as columns, players side by side\" with a comma delimiter and paste it here. A \"-\" is an empty slot. \"A / B\" is two characters for one person: the one already in your raid is used, otherwise the first.")

local rosterBox = CreateFrame("Frame", nil, rosterPane)
rosterBox:SetPoint("TOPLEFT", rosterPane, "TOPLEFT", 10, -62)
rosterBox:SetWidth(352); rosterBox:SetHeight(94)
rosterBox:SetBackdrop(BOX_BACKDROP)
rosterBox:SetBackdropColor(0, 0, 0, .8)
rosterBox:SetBackdropBorderColor(.5, .5, .5, 1)
local rosterScroll = CreateFrame("ScrollFrame", "SHRORosterScroll", rosterBox, "UIPanelScrollFrameTemplate")
rosterScroll:SetPoint("TOPLEFT", rosterBox, "TOPLEFT", 6, -6)
rosterScroll:SetPoint("BOTTOMRIGHT", rosterBox, "BOTTOMRIGHT", -26, 6)
PlaceBoxBar("SHRORosterScroll", rosterBox)
local rosterEdit = CreateFrame("EditBox", "SHRORosterEdit", rosterScroll)
rosterEdit:SetMultiLine(true)
rosterEdit:SetAutoFocus(false)
rosterEdit:SetMaxLetters(6000)
rosterEdit:SetFontObject(GameFontHighlightSmall)
rosterEdit:SetWidth(316); rosterEdit:SetHeight(70)
rosterScroll:SetScrollChild(rosterEdit)
rosterScroll:EnableMouse(true)
rosterScroll:SetScript("OnMouseDown", function() rosterEdit:SetFocus() end)
rosterEdit:SetScript("OnEscapePressed", function() this:ClearFocus() end)
rosterEdit:SetScript("OnCursorChanged", function()
	local y, h = arg2 or 0, arg4 or 12
	local top = -y
	local scroll = rosterScroll:GetVerticalScroll()
	local height = rosterScroll:GetHeight()
	if top < scroll then
		rosterScroll:SetVerticalScroll(top)
	elseif top + h > scroll + height then
		rosterScroll:SetVerticalScroll(top + h - height)
	end
end)

local rosterStatus = rosterPane:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
rosterStatus:SetPoint("TOPLEFT", rosterPane, "TOPLEFT", 10, -192)
rosterStatus:SetWidth(352); rosterStatus:SetHeight(12); rosterStatus:SetJustifyH("LEFT")
local rosterPreview = rosterPane:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
rosterPreview:SetPoint("TOPLEFT", rosterPane, "TOPLEFT", 10, -210)
rosterPreview:SetWidth(352); rosterPreview:SetJustifyH("LEFT"); rosterPreview:SetJustifyV("TOP")

local rosterParsed
local function RefreshRoster()
	local text = S.db.rosterText or ""
	local groups, err, total, extra = S.ParseRoster(text)
	rosterParsed = groups
	if not groups then
		rosterStatus:SetText(text == "" and "|cff999999Paste a roster above.|r" or ("|cffff6666" .. err .. ".|r"))
		rosterPreview:SetText("")
		return
	end
	local n, inRaid = S.RosterStatus(groups)
	local used = 0
	for g = 1, 8 do if table.getn(groups[g]) > 0 then used = used + 1 end end
	local msg = n .. " players in " .. used .. " groups"
	if S.InGroup() then msg = msg .. ", " .. inRaid .. " already in your group" end
	if extra and extra > 0 then msg = msg .. " (|cffff6666" .. extra .. " did not fit in 8 groups of 5|r)" end
	rosterStatus:SetText(msg)
	local here = S.RosterSet()
	local lines = {}
	for g = 1, 8 do
		local list = groups[g]
		if table.getn(list) > 0 then
			local parts = {}
			for i = 1, table.getn(list) do
				local label = table.concat(list[i], "/")
				local _, present = S.RosterPick(list[i], here)
				if S.InGroup() then
					label = (present and "|cff66ff66" or "|cffff6666") .. label .. "|r"
				end
				table.insert(parts, label)
			end
			table.insert(lines, "|cffffd100G" .. g .. "|r  " .. table.concat(parts, ", "))
		end
	end
	rosterPreview:SetText(table.concat(lines, "\n"))
end

rosterEdit:SetScript("OnTextChanged", function()
	rosterScroll:UpdateScrollChildRect()
	if UI.loading then return end
	S.db.rosterText = this:GetText()
	RefreshRoster()
end)

-- one row of four, equal width and spacing; the tooltips carry the full names
local function RosterBtn(name, text, x, w, tip, fn)
	local b = MakeButton(name, rosterPane, text, x, -162, w, fn)
	b:SetScript("OnEnter", function()
		GameTooltip:SetOwner(this, "ANCHOR_BOTTOM")
		GameTooltip:SetText(tip)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end
RosterBtn("SHROInviteRoster", "Invite", 10, 82, "Invite everyone on the roster", function()
	if rosterParsed then S.RosterInvite(rosterParsed) end
end)
RosterBtn("SHROArrangeRoster", "Arrange", 98, 82, "Arrange the raid groups", function()
	if rosterParsed then S.RosterArrange(rosterParsed) end
end)
RosterBtn("SHROClearRoster", "Clear", 186, 82, "Clear the pasted roster", function()
	rosterEdit:SetText("")
end)
RosterBtn("SHRONickButton", "Nicknames", 274, 88, "Names the roster uses for characters", function()
	if UI.OpenNicknames then UI.OpenNicknames() end
end)

local function LoadRoster()
	local text = S.db.rosterText or ""
	if rosterEdit:GetText() ~= text then
		UI.loading = true
		rosterEdit:SetText(text)
		UI.loading = false
	end
	RefreshRoster()
end

-------------------------------------------------------------------------------
-- Nicknames: translate names in the export to character names
-------------------------------------------------------------------------------
local nickPane = MakeOverlay("SHRONickPane", 14)
MakeLabel(nickPane, "Nicknames", 10, -10, "GameFontNormal")
local nickHelp = nickPane:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
nickHelp:SetPoint("TOPLEFT", nickPane, "TOPLEFT", 10, -28)
nickHelp:SetWidth(350); nickHelp:SetHeight(40)
nickHelp:SetJustifyH("LEFT"); nickHelp:SetJustifyV("TOP")
nickHelp:SetText("If the export has someone's Discord name instead of their character, add it here. Adding the same name again adds another character (an alt). Inviting tries them in order until one is online, and all of them count as one player for attendance.")
MakeLabel(nickPane, "Name in the export", 10, -72, "GameFontNormalSmall")
MakeLabel(nickPane, "Character (or alt)", 190, -72, "GameFontNormalSmall")
local nickFrom = MakeEdit("SHRONickFrom", nickPane, 14, -84, 160, 30)
local nickTo = MakeEdit("SHRONickTo", nickPane, 194, -84, 110, 30)

local nickRefresh
MakeButton("SHRONickAdd", nickPane, "Add", 308, -83, 52, function()
	if S.AddNickname(nickFrom:GetText(), nickTo:GetText()) then
		nickFrom:SetText(""); nickTo:SetText("")
		nickRefresh()
		if rosterParsed ~= nil or (S.db.rosterText or "") ~= "" then LoadRoster() end
	end
end)

MakeLabel(nickPane, "Not in your group yet (click one to fill the first box)", 10, -118, "GameFontNormalSmall")
local nickMiss = {}
for i = 1, 12 do
	local b = CreateFrame("Button", nil, nickPane)
	b:SetWidth(86); b:SetHeight(17)
	b:SetPoint("TOPLEFT", nickPane, "TOPLEFT", 10 + math.mod(i - 1, 4) * 88, -134 - math.floor((i - 1) / 4) * 18)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	b.text:SetPoint("LEFT", b, "LEFT", 4, 0)
	b.text:SetWidth(80); b.text:SetHeight(12); b.text:SetJustifyH("LEFT")
	b.text:SetTextColor(1, .45, .45)
	b:SetScript("OnClick", function()
		nickFrom:SetText(this.pname or "")
		nickTo:SetFocus()
	end)
	nickMiss[i] = b
end

MakeLabel(nickPane, "Saved nicknames (click one to add an alt)", 10, -196, "GameFontNormalSmall")
local nickRows = {}
for i = 1, 11 do
	local row = CreateFrame("Button", nil, nickPane)
	row:SetWidth(340); row:SetHeight(18)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	row:SetScript("OnClick", function()
		if this.from then
			nickFrom:SetText(this.from)
			nickTo:SetText("")
			nickTo:SetFocus()
		end
	end)
	row:SetPoint("TOPLEFT", nickPane, "TOPLEFT", 10, -212 - (i - 1) * 18)
	row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.text:SetWidth(280); row.text:SetHeight(12); row.text:SetJustifyH("LEFT")
	row.del = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	row.del:SetWidth(22); row.del:SetHeight(18)
	row.del:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.del:SetText("x")
	row.del:SetScript("OnClick", function()
		if row.key then
			S.RemoveNickname(row.key)
			nickRefresh()
			LoadRoster()
		end
	end)
	nickRows[i] = row
end
local nickMore = nickPane:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
nickMore:SetPoint("TOPLEFT", nickPane, "TOPLEFT", 14, -212 - 11 * 18)

nickRefresh = function()
	local miss = S.RosterUnmatched(rosterParsed)
	for i = 1, 12 do
		local b = nickMiss[i]
		if miss[i] then
			b.pname = miss[i]
			b.text:SetText(miss[i])
			b:Show()
		else
			b:Hide()
		end
	end
	local list = S.NicknameList()
	for i = 1, 11 do
		local row, m = nickRows[i], list[i]
		if m then
			row.key = m.key
			row.from = m.from
			row.text:SetText(m.from .. "  =  " .. string.gsub(m.to, "/", ", "))
			row:Show()
		else
			row.key = nil
			row.from = nil
			row:Hide()
		end
	end
	nickMore:SetText(table.getn(list) > 11 and ("and " .. (table.getn(list) - 11) .. " more") or "")
end

MakeButton("SHRONickClose", nickPane, "Done", 150, -356, 70, function() nickPane:Hide() end)

function UI.OpenNicknames()
	nickRefresh()
	nickPane:Show()
end

-------------------------------------------------------------------------------
-- Settings tab
-------------------------------------------------------------------------------
local settings = MakePane()
local minimapCheck = MakeCheck("SHROMinimapCheck", settings, "Minimap button", 14, -14, function(on)
	S.db.minimapHidden = not on
	if S.UpdateMinimapButton then S.UpdateMinimapButton() end
end)
local spinCheck = MakeCheck("SHROMinimapSpinCheck", settings, "Minimap button spin", 14, -40, function(on)
	S.db.minimapSpin = on
end)
local clickCheck = MakeCheck("SHROClickCheck", settings, "Click a button to post it (right-click edits)", 14, -66, function(on)
	S.db.clickPosts = on
end)
local previewCheck = MakeCheck("SHROPreviewCheck", settings, "Preview mode: print to my own chat, send nothing", 14, -92, function(on)
	S.db.preview = on
	UI.Refresh()
end)

MakeLabel(settings, "Action bar (one page per raid or dungeon)", 14, -120, "GameFontNormal")
local barShowCheck = MakeCheck("SHROBarShowCheck", settings, "Show bar", 14, -140, function(on)
	S.db.bar.shown = on
	if S.BarRefresh then S.BarRefresh() end
end)
local barLockCheck = MakeCheck("SHROBarLockCheck", settings, "Lock bar", 100, -140, function(on)
	if S.BarSetLocked then S.BarSetLocked(on) end
end)
local barFadeCheck = MakeCheck("SHROBarFadeCheck", settings, "Fade when idle", 186, -140, function(on)
	S.db.bar.fade = on
end)
local barCountText = settings:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
barCountText:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, -176)
local function ShowBarCount()
	barCountText:SetText("Buttons on the bar (1-15): " .. (S.db.bar.count or 6))
end
MakeButton("SHROBarLess", settings, "-", 190, -171, 26, function() if S.BarSetCount then S.BarSetCount((S.db.bar.count or 6) - 1) end end)
MakeButton("SHROBarMore", settings, "+", 220, -171, 26, function() if S.BarSetCount then S.BarSetCount((S.db.bar.count or 6) + 1) end end)
MakeButton("SHROBarReset", settings, "Reset position", 256, -171, 100, function()
	if S.BarResetPosition then S.BarResetPosition() end
end)
local barScaleText = settings:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
barScaleText:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, -208)
local function ShowBarScale()
	barScaleText:SetText("Bar size: " .. math.floor((S.db.bar.scale or 1) * 100 + .5) .. "%")
end
local function ScaleBar(delta)
	if S.BarSetScale then S.BarSetScale((S.db.bar.scale or 1) + delta) end
	ShowBarScale()
end
MakeButton("SHROBarSmaller", settings, "-", 190, -203, 26, function() ScaleBar(-.1) end)
MakeButton("SHROBarBigger", settings, "+", 220, -203, 26, function() ScaleBar(.1) end)

MakeLabel(settings, "This raid or dungeon", 14, -236, "GameFontNormal")
local resetBtn = MakeButton("SHROResetInst", settings, "Delete all its buttons", 14, -256, 170, function() end)
ConfirmClick(resetBtn, "Delete all its buttons", function()
	S.ClearInstance(Key())
	UI.sel = 1; UI.rowOff = 0
	UI.Refresh()
end)

MakeLabel(settings, "How posting works", 14, -290, "GameFontNormal")
local help = settings:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
help:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, -308)
help:SetWidth(340); help:SetJustifyH("LEFT"); help:SetJustifyV("TOP")
help:SetText("Each line of a button is one chat line, starting with /raid, /rw, /p, /s, /y, /g or /o. No command means raid chat. Without raid warning rights, /rw goes to raid chat. Long lines are split for you.\n\n/shro post 3 posts button 3 of the open raid or dungeon.")

-------------------------------------------------------------------------------
-- Raid / dungeon list (overlay over the panel)
-------------------------------------------------------------------------------
local PROWS, PROW_H = 16, 21
local pick = MakeOverlay("SHROPicker", 10)
local pickData = {}
local pickFilter

local pickBar = MakeBar(pick, 40, 6)

local function BuildPickData()
	pickData = {}
	local f = string.lower(S.Trim(pickFilter and pickFilter:GetText() or ""))
	local catKey = S.CatOf(Key())
	local catGroups
	for c = 1, table.getn(S.CATS) do
		if S.CATS[c][1] == catKey then catGroups = S.CATS[c][3] end
	end
	local showHeaders = table.getn(catGroups) > 1
	for gi = 1, table.getn(catGroups) do
		local g
		for n = 1, table.getn(S.GROUPS) do
			if S.GROUPS[n][1] == catGroups[gi] then g = n end
		end
		local rows = {}
		for i = 1, table.getn(S.INSTANCES) do
			local ins = S.INSTANCES[i]
			if ins[3] == S.GROUPS[g][1] then
				if f == "" or string.find(string.lower(ins[2]), f, 1, true) then
					table.insert(rows, { key = ins[1], text = ins[2] })
				end
			end
		end
		if table.getn(rows) > 0 then
			if showHeaders then table.insert(pickData, { header = true, text = S.GROUPS[g][2] }) end
			for i = 1, table.getn(rows) do table.insert(pickData, rows[i]) end
		end
	end
end

local pickRows = {}
local function UpdatePick()
	local n = table.getn(pickData)
	pickBar:Setup(n, PROWS)
	local off = pickBar.off
	for i = 1, PROWS do
		local row, d = pickRows[i], pickData[off + i]
		if d then
			row.data = d
			FitText(row.text, d.text, 225)
			if d.header then
				row.text:SetTextColor(1, .82, 0)
				row.bg:SetVertexColor(1, .82, 0, .12)
				row.bg:Show()
				row.right:SetText("")
			else
				if d.key == Key() then
					row.text:SetTextColor(S.BLUE[1], S.BLUE[2], S.BLUE[3])
				else
					row.text:SetTextColor(1, 1, 1)
				end
				row.bg:Hide()
				local c = S.CountUsed(d.key)
				row.right:SetText(c > 0 and (c .. " saved") or "")
			end
			row:Show()
		else
			row.data = nil
			row:Hide()
		end
	end
end

pickBar.onchange = UpdatePick

for i = 1, PROWS do
	local b = CreateFrame("Button", nil, pick)
	b:SetWidth(330); b:SetHeight(PROW_H)
	b:SetPoint("TOPLEFT", pick, "TOPLEFT", 6, -38 - (i - 1) * PROW_H)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	b:EnableMouseWheel(true)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints(b)
	b.bg:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	b.bg:Hide()
	b.text = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	b.text:SetPoint("LEFT", b, "LEFT", 8, 0)
	b.text:SetWidth(230); b.text:SetHeight(12); b.text:SetJustifyH("LEFT")
	b.right = b:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	b.right:SetPoint("RIGHT", b, "RIGHT", -6, 0)
	b.right:SetWidth(80); b.right:SetHeight(12); b.right:SetJustifyH("RIGHT")
	b:SetScript("OnMouseWheel", function() pickBar:Wheel(arg1 * 3) end)
	b:SetScript("OnClick", function()
		local d = this.data
		if d and d.key then
			S.SetInstance(d.key)
			UI.sel = 1; UI.rowOff = 0
			pick:Hide()
			UI.Refresh()
		end
	end)
	pickRows[i] = b
end
pick:SetScript("OnMouseWheel", function() pickBar:Wheel(arg1 * 3) end)

MakeLabel(pick, "Search", 10, -14, "GameFontNormalSmall")
pickFilter = MakeEdit("SHROPickFilter", pick, 54, -10, 200, 30, function()
	BuildPickData()
	pickBar.off = 0
	UpdatePick()
end)
MakeButton("SHROPickClose", pick, "Close", 292, -9, 66, function() pick:Hide() end)

local function OpenPicker()
	if pick:IsShown() then pick:Hide(); return end
	pickFilter:SetText("")
	BuildPickData()
	pickBar.off = 0
	UpdatePick()
	players:Hide()
	pick:Show()
end
dd:SetScript("OnMouseUp", function() if arg1 == "LeftButton" then OpenPicker() end end)

-------------------------------------------------------------------------------
-- Icon picker (overlay): every icon the game's macro window offers
-------------------------------------------------------------------------------
local IROWS, ICOLS, ISIZE, IPITCH = 8, 9, 36, 38
-------------------------------------------------------------------------------
-- Share window: send a button, or all buttons of this raid, to a player
-------------------------------------------------------------------------------
local sharePane = MakeOverlay("SHROSharePane", 15)
MakeLabel(sharePane, "Share with another player", 14, -14, "GameFontNormal")
local shareHelp = sharePane:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
shareHelp:SetPoint("TOPLEFT", sharePane, "TOPLEFT", 14, -36)
shareHelp:SetWidth(340); shareHelp:SetJustifyH("LEFT")
shareHelp:SetText("They need SHRaidOrganizer too. They are asked first, and what they accept is added to their buttons. Nothing of theirs is replaced.")
MakeLabel(sharePane, "Player name", 14, -88, "GameFontNormalSmall")
local shareName = MakeEdit("SHROShareName", sharePane, 18, -104, 150, 24)
local shareTarget = MakeButton("SHROShareTarget", sharePane, "My target", 176, -102, 90, function()
	if UnitExists("target") and UnitIsPlayer("target") then
		shareName:SetText(UnitName("target"))
	end
end)
local shareOne = MakeButton("SHROShareOne", sharePane, "Send this button", 14, -140, 150, function()
	S.ShareMacro(shareName:GetText(), S.GetSlot(Key(), UI.sel))
end)
local shareAll = MakeButton("SHROShareAll", sharePane, "Send all buttons here", 168, -140, 170, function()
	S.ShareInstance(shareName:GetText(), Key())
end)
local shareInfo = sharePane:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
shareInfo:SetPoint("TOPLEFT", sharePane, "TOPLEFT", 14, -176)
shareInfo:SetWidth(340); shareInfo:SetJustifyH("LEFT")
local shareStatus = sharePane:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
shareStatus:SetPoint("TOPLEFT", sharePane, "TOPLEFT", 14, -212)
shareStatus:SetWidth(340); shareStatus:SetJustifyH("LEFT")
MakeButton("SHROShareClose", sharePane, "Close", 14, -250, 80, function() sharePane:Hide() end)

function UI.ShareStatus(msg) shareStatus:SetText(msg or "") end
function UI.OpenShare()
	if UI.ClosePickers then UI.ClosePickers() end
	local m = S.GetSlot(Key(), UI.sel)
	local nm = S.Trim(m and m.name or "")
	shareInfo:SetText("This button: " .. (S.SlotUsed(m) and (nm ~= "" and nm or "(no name)") or "(empty)") ..
		"\nAll buttons: " .. S.CountUsed(Key()) .. " in " .. S.InstanceName(Key()))
	shareStatus:SetText(S.shareStatus or "")
	sharePane:Show()
end

local ipick = MakeOverlay("SHROIconPicker", 12)
local iconList, iconLower, iconView = nil, nil, {}

local FALLBACK_ICONS = {
	"INV_Misc_QuestionMark", "Spell_Holy_HolyBolt", "Spell_Nature_Earthquake", "Spell_Shadow_ShadowBolt",
	"Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Spell_Nature_HealingTouch", "Ability_Warrior_Charge",
	"Ability_Rogue_Sprint", "Ability_Hunter_SniperShot", "Spell_Holy_PowerWordShield", "Ability_Stealth",
	"INV_Misc_Bag_08", "INV_Misc_Note_01", "INV_Misc_Gear_01", "INV_Misc_Map_01", "INV_Misc_Bone_HumanSkull_01",
	"INV_Sword_04", "INV_Shield_05", "INV_Misc_Head_Dragon_01", "INV_Misc_Orb_01", "INV_Potion_54",
}

local function BuildIcons()
	if iconList then return end
	iconList, iconLower = {}, {}
	local seen = {}
	local function Add(t)
		if type(t) ~= "string" or t == "" then return end   -- skip numeric file ids
		if not string.find(t, "\\", 1, true) then t = "Interface\\Icons\\" .. t end
		local k = string.lower(t)
		if seen[k] then return end
		seen[k] = true
		table.insert(iconList, t)
		table.insert(iconLower, k)
	end

	-- the icons of your own spellbook and talents first, like the game's macro window
	if GetNumSpellTabs and GetSpellTabInfo and GetSpellTexture then
		for tab = 1, GetNumSpellTabs() do
			local _, _, offset, num = GetSpellTabInfo(tab)
			if offset and num then
				for slot = offset + 1, offset + num do Add(GetSpellTexture(slot, "spell")) end
			end
		end
	end
	if GetNumTalentTabs then
		for tab = 1, GetNumTalentTabs() do
			for i = 1, GetNumTalents(tab) do
				local _, icon = GetTalentInfo(tab, i)
				Add(icon)
			end
		end
	end

	-- the full icon set, from the same ClassicAPI calls the macro window uses.
	-- Each call fills a table we hand it; read it with pairs in case it isn't a plain list.
	local report = {}
	local called = false
	local names = { "GetLooseMacroIcons", "GetMacroIcons", "GetLooseMacroItemIcons", "GetMacroItemIcons" }
	for n = 1, 4 do
		local fn = getglobal(names[n])
		if type(fn) == "function" then
			called = true
			local t = {}
			local ok, err = pcall(fn, t)
			local count, strs = 0, 0
			for k, v in pairs(t) do
				count = count + 1
				if type(v) == "string" then strs = strs + 1; Add(v) end
			end
			table.insert(report, names[n] .. ": " .. (ok and (count .. " entries, " .. strs .. " names") or ("error " .. tostring(err))))
		else
			table.insert(report, names[n] .. ": missing")
		end
	end
	if not called and GetNumMacroIcons then
		for i = 1, (GetNumMacroIcons() or 0) do Add(GetMacroIconInfo(i)) end
		table.insert(report, "GetMacroIconInfo: " .. (GetNumMacroIcons() or 0))
	end
	UI.iconReport = report

	if table.getn(iconList) == 0 then
		for i = 1, table.getn(FALLBACK_ICONS) do Add(FALLBACK_ICONS[i]) end
	end
end

local ipBar = MakeBar(ipick, 40, 6)
local ipCount = ipick:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
ipCount:SetPoint("BOTTOMLEFT", ipick, "BOTTOMLEFT", 10, 8)
local ipBtns = {}

local function UpdateIcons()
	local rows = math.ceil(table.getn(iconView) / ICOLS)
	ipBar:Setup(rows, IROWS)
	local off = ipBar.off
	for i = 1, IROWS * ICOLS do
		local b = ipBtns[i]
		local idx = iconView[off * ICOLS + i]
		if idx then
			b.path = iconList[idx]
			b.tex:SetTexture(b.path)
			b:Show()
		else
			b.path = nil
			b:Hide()
		end
	end
	ipCount:SetText(table.getn(iconView) .. " icons")
end

local function FilterIcons()
	BuildIcons()
	iconView = {}
	local f = string.lower(S.Trim(ipick.filter and ipick.filter:GetText() or ""))
	for i = 1, table.getn(iconList) do
		if f == "" or string.find(iconLower[i], f, 1, true) then table.insert(iconView, i) end
	end
	ipBar.off = 0
	UpdateIcons()
end

local function ChooseIcon(path)
	local m = S.Slot(Key(), UI.sel)
	m.icon = path
	ipick:Hide()
	UI.Refresh()
end

ipBar.onchange = UpdateIcons
ipick:SetScript("OnMouseWheel", function() ipBar:Wheel(arg1 * 2) end)

for i = 1, IROWS * ICOLS do
	local col = math.mod(i - 1, ICOLS)
	local row = math.floor((i - 1) / ICOLS)
	local b = CreateFrame("Button", nil, ipick)
	b:SetWidth(ISIZE); b:SetHeight(ISIZE)
	b:SetPoint("TOPLEFT", ipick, "TOPLEFT", 8 + col * IPITCH, -40 - row * IPITCH)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints(b)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	AddBlend(b:GetHighlightTexture())
	b:EnableMouseWheel(true)
	b:SetScript("OnMouseWheel", function() ipBar:Wheel(arg1 * 2) end)
	b:SetScript("OnClick", function() if this.path then ChooseIcon(this.path) end end)
	b:SetScript("OnEnter", function()
		if not this.path then return end
		GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
		local short = string.gsub(this.path, "^.*\\", "")
		GameTooltip:SetText(short)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ipBtns[i] = b
end

MakeLabel(ipick, "Search", 10, -14, "GameFontNormalSmall")
ipick.filter = MakeEdit("SHROIconFilter", ipick, 54, -10, 200, 40, function() FilterIcons() end)
MakeButton("SHROIconClose", ipick, "Close", 278, -9, 66, function() ipick:Hide() end)

iconBtn:SetScript("OnClick", function()
	if ipick:IsShown() then ipick:Hide(); return end
	ipick.filter:SetText("")
	FilterIcons()
	players:Hide()
	ipick:Show()
end)

function UI.IconReport()
	iconList = nil
	BuildIcons()
	S.Print("icon list: " .. table.getn(iconList) .. " icons")
	for i = 1, table.getn(UI.iconReport or {}) do S.Print(UI.iconReport[i]) end
end

function UI.ClosePickers() pick:Hide(); ipick:Hide(); nickPane:Hide(); sharePane:Hide(); players:Hide() end

-------------------------------------------------------------------------------
-- Side tabs, spellbook style, down the right edge
-------------------------------------------------------------------------------
local tabs = {}
for i = 1, table.getn(TABS) do
	local info = TABS[i]
	local t = CreateFrame("CheckButton", "SHROTab" .. i, Config)
	t:SetWidth(32); t:SetHeight(32)
	t:SetPoint("TOPLEFT", Config, "TOPLEFT", W - 4, -48 - (i - 1) * 44)
	local bg = t:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
	bg:SetWidth(64); bg:SetHeight(64)
	bg:SetPoint("TOPLEFT", t, "TOPLEFT", -3, 11)
	t:SetNormalTexture(info.icon)
	t.edge = {}
	for e = 1, 4 do
		local x = t:CreateTexture(nil, "OVERLAY")
		x:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
		x:SetVertexColor(1, .82, 0, 1)
		x:Hide()
		t.edge[e] = x
	end
	t.edge[1]:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0); t.edge[1]:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0); t.edge[1]:SetHeight(2)
	t.edge[2]:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0); t.edge[2]:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0); t.edge[2]:SetHeight(2)
	t.edge[3]:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0); t.edge[3]:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0); t.edge[3]:SetWidth(2)
	t.edge[4]:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0); t.edge[4]:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0); t.edge[4]:SetWidth(2)
	t:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
	AddBlend(t:GetCheckedTexture())
	t.key = info.key
	t.tip = info.tip
	t:SetScript("OnClick", function()
		UI.tab = this.key
		pick:Hide(); ipick:Hide(); catMenu:Hide(); nickPane:Hide(); players:Hide()
		UI.Refresh()
	end)
	t:SetScript("OnEnter", function()
		for e = 1, 4 do this.edge[e]:Show() end
		GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
		GameTooltip:SetText(this.tip)
		GameTooltip:Show()
	end)
	t:SetScript("OnLeave", function()
		for e = 1, 4 do this.edge[e]:Hide() end
		GameTooltip:Hide()
	end)
	tabs[i] = t
end

-------------------------------------------------------------------------------
-- Scale grip (bottom-right corner), the same as SHAlts. Drag to scale the
-- whole window, right-click to reset to 100%.
-------------------------------------------------------------------------------
local function SetWindowScale(s, absLeft, absTop)
	if s < MIN_SCALE then s = MIN_SCALE end
	if s > MAX_SCALE then s = MAX_SCALE end
	s = math.floor(s * 100 + .5) / 100
	if not absLeft then
		local eff = Config:GetEffectiveScale()
		absLeft = Config:GetLeft() * eff
		absTop = Config:GetTop() * eff
	end
	Config:SetScale(s)
	local eff = Config:GetEffectiveScale()
	Config:ClearAllPoints()
	Config:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", absLeft / eff, absTop / eff)
	if S.db then S.db.scale = s end
end

local grip = CreateFrame("Button", "SHROScaleGrip", Config)
grip:SetWidth(16); grip:SetHeight(16)
grip:SetPoint("BOTTOMRIGHT", Config, "BOTTOMRIGHT", -10, 10)
grip:SetFrameLevel(Config:GetFrameLevel() + 10)
grip:EnableMouse(true)
grip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
grip:SetNormalTexture(S.MEDIA .. "SizeGrabber-Up")
grip:SetPushedTexture(S.MEDIA .. "SizeGrabber-Down")
grip:SetHighlightTexture(S.MEDIA .. "SizeGrabber-Highlight")
grip:SetScript("OnEnter", function()
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText("Drag to resize")
	GameTooltip:AddLine("Right-click to reset", 1, 1, 1)
	GameTooltip:Show()
end)
grip:SetScript("OnLeave", function()
	if not this.sizing then GameTooltip:Hide() end
end)
grip:SetScript("OnMouseDown", function()
	if arg1 == "LeftButton" then
		local eff = Config:GetEffectiveScale()
		this.left = Config:GetLeft() * eff
		this.top = Config:GetTop() * eff
		this.sizing = true
		this:SetButtonState("PUSHED", 1)
	elseif arg1 == "RightButton" then
		SetWindowScale(1)
	end
end)
grip:SetScript("OnMouseUp", function()
	if this.sizing then
		this.sizing = false
		this:SetButtonState("NORMAL")
		GameTooltip:Hide()
	end
end)
grip:SetScript("OnUpdate", function()
	if not this.sizing then return end
	local cx, cy = GetCursorPosition()
	local wantEff = ((cx - this.left) / W + (this.top - cy) / H) / 2
	SetWindowScale(wantEff / UIParent:GetEffectiveScale(), this.left, this.top)
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	GameTooltip:SetText("Scale: " .. math.floor((S.db.scale or 1) * 100 + .5) .. "%")
	GameTooltip:Show()
end)

S.On("PLAYER_LOGIN", function()
	if S.db and S.db.scale and S.db.scale ~= 1 then
		local s = S.db.scale
		Config:SetScale(s)
	end
end)

-------------------------------------------------------------------------------
-- Refresh and public functions
-------------------------------------------------------------------------------
local function UpdateStatus()
	if S.db.preview then
		statusLine:SetText("|cffffff00Preview mode: nothing is sent|r")
	else
		statusLine:SetText("")
	end
end

-- the Settings tab holds three pages: strategies, attendance and attendance guild sync
local setNav = {}
do
	local pages = { { "strategies", "Strategies", 100 }, { "att_settings", "Attendance", 100 }, { "att_sync", "Guild sync", 100 } }
	for i = 1, table.getn(pages) do
		local pg = pages[i]
		local b = MakeButton("SHROSettingsNav" .. i, Config, pg[2], 18 + (i - 1) * 106, -72, pg[3], function()
			UI.setSub = this.sub
			UI.Refresh()
		end)
		b.sub = pg[1]
		b:Hide()
		setNav[i] = b
	end
end

function UI.Refresh()
	if not Config:IsShown() or not S.db then return end
	FitText(ddText, S.InstanceName(Key()), W - 36 - 130 - 44)
	catText:SetText(S.CatName(S.CatOf(Key())))
	UpdateStatus()

	macros:Hide(); settings:Hide(); rosterPane:Hide()
	if UI.tab ~= "macros" and UI.tab ~= nil then sharePane:Hide(); players:Hide() end
	local isAtt = UI.tab and string.find(UI.tab, "^att_")
	local attTab = isAtt and UI.tab or nil
	local isSet = (UI.tab == "settings")
	if isSet and UI.setSub and UI.setSub ~= "strategies" then attTab = UI.setSub end
	if isAtt or isSet then
		cat:Hide(); dd:Hide(); catMenu:Hide(); pick:Hide(); ipick:Hide(); nickPane:Hide()
	else
		cat:Show(); dd:Show()
	end
	for i = 1, table.getn(setNav) do
		if isSet then
			setNav[i]:Show()
			if setNav[i].sub == (UI.setSub or "strategies") then setNav[i]:Disable() else setNav[i]:Enable() end
		else
			setNav[i]:Hide()
		end
	end
	if UI.AttRefresh then UI.AttRefresh(attTab) end
	if attTab then
		-- the attendance panes show themselves
	elseif UI.tab == "roster" then
		rosterPane:Show()
		LoadRoster()
	elseif UI.tab == "settings" then
		settings:Show()
		minimapCheck:SetChecked(not S.db.minimapHidden and 1 or nil)
		spinCheck:SetChecked(S.db.minimapSpin ~= false and 1 or nil)
		clickCheck:SetChecked(S.db.clickPosts and 1 or nil)
		previewCheck:SetChecked(S.db.preview and 1 or nil)
		barShowCheck:SetChecked(S.db.bar.shown and 1 or nil)
		barLockCheck:SetChecked(S.db.bar.locked and 1 or nil)
		barFadeCheck:SetChecked(S.db.bar.fade ~= false and 1 or nil)
		ShowBarCount()
		ShowBarScale()
	else
		macros:Show()
		if UI.sel < 1 then UI.sel = 1 end
		RefreshGrid()
		LoadEditor()
	end
	for i = 1, table.getn(tabs) do
		tabs[i]:SetChecked(tabs[i].key == UI.tab and 1 or nil)
	end
	if pick:IsShown() then UpdatePick() end
	if S.BarRefresh then S.BarRefresh() end
end

local function RosterChanged()
	if not Config:IsShown() then return end
	UpdateStatus()
	if players:IsShown() then playerGrid.Refresh() end
	if rosterPane:IsShown() then RefreshRoster() end
end
S.On("RAID_ROSTER_UPDATE", RosterChanged)
S.On("PARTY_MEMBERS_CHANGED", RosterChanged)

Config:SetScript("OnShow", function() UI.Refresh() end)
Config:SetScript("OnHide", function() players:Hide(); pick:Hide(); ipick:Hide(); pp:Hide(); catMenu:Hide(); nickPane:Hide(); if UI.AttHide then UI.AttHide() end end)

function UI.Toggle()
	if Config:IsShown() then Config:Hide() else Config:Show() end
end

-- open the window on a given tab
function UI.Open(tab)
	if tab then
		UI.tab = tab
		pick:Hide(); ipick:Hide(); catMenu:Hide(); nickPane:Hide(); players:Hide()
	end
	if Config:IsShown() then UI.Refresh() else Config:Show() end
end

-- the attendance data changed: redraw when an attendance tab is showing
function UI.AttChanged()
	if UI.tab and (string.find(UI.tab, "^att_") or UI.tab == "settings") then UI.Refresh() end
end

end)
