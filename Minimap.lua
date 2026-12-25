-------------------------------------------------------------------------------
-- SHRaidOrganizer minimap button. Left-click opens the window, right-click and
-- drag moves it around the minimap. The logo (tinted mage blue) does its quick
-- spin on the same beat as the window logo, but the ring stays still here. The
-- spin can be switched off in Settings.
-------------------------------------------------------------------------------
local S = SHRO

S.Try("Minimap.lua", function()

local button = CreateFrame("Button", "SHRaidOrganizerMinimapButton", Minimap)
button:SetWidth(31); button:SetHeight(31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetWidth(28); icon:SetHeight(28)
icon:SetPoint("CENTER", button, "CENTER", 0, 0)
icon:SetTexture(S.MEDIA .. "Logo")
icon:SetVertexColor(S.BLUE[1], S.BLUE[2], S.BLUE[3])
S.AddSpin(icon, button, "logo", true)

local ring = button:CreateTexture(nil, "OVERLAY")
ring:SetAllPoints(icon)
ring:SetTexture(S.MEDIA .. "LogoRing")
ring:SetVertexColor(S.BLUE[1], S.BLUE[2], S.BLUE[3])
S.SetSpinAngle(ring, 0)

function S.UpdateMinimapButton()
	local db = S.db or {}
	local angle = math.rad(db.minimapPos or 225)
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * 80, math.sin(angle) * 80)
	if db.minimapHidden then button:Hide() else button:Show() end
end

button:RegisterForClicks("LeftButtonUp")
button:SetScript("OnClick", function() S.UI.Toggle() end)

button:SetScript("OnEnter", function()
	GameTooltip:SetOwner(this, "ANCHOR_LEFT")
	GameTooltip:SetText("SHRaidOrganizer")
	if S.db then
		GameTooltip:AddLine(S.InstanceName(S.db.last) .. ": " .. S.CountUsed(S.db.last) .. " buttons", 1, 1, 1)
		if S.db.preview then GameTooltip:AddLine("Preview mode is on", 1, 1, 0) end
	end
	if S.Att and S.Att.db and S.Att.InboxList and S.Att.IsGuildMaster() and table.getn(S.Att.InboxList()) > 0 then
		GameTooltip:AddLine("Attendance: " .. table.getn(S.Att.InboxList()) .. " change(s) waiting for your approval", 1, .82, 0)
	end
	if S.Att and S.Att.db and S.Att.ActiveNight then
		local night, raid = S.Att.ActiveNight()
		if night then
			GameTooltip:AddLine("Attendance: tracking " .. raid .. ", " .. S.Att.NightSize(night) .. " present", .25, 1, .25)
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Click to open", .6, .6, .6)
	GameTooltip:AddLine("Right-click and drag to move", .6, .6, .6)
	GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

button:RegisterForDrag("RightButton")
button:SetScript("OnDragStart", function()
	this:SetScript("OnUpdate", function()
		local mx, my = Minimap:GetCenter()
		local px, py = GetCursorPosition()
		local scale = Minimap:GetEffectiveScale()
		px, py = px / scale, py / scale
		S.db.minimapPos = math.deg(math.atan2(py - my, px - mx))
		S.UpdateMinimapButton()
	end)
end)
button:SetScript("OnDragStop", function() this:SetScript("OnUpdate", nil) end)

S.On("PLAYER_LOGIN", function() S.UpdateMinimapButton() end)

end)
