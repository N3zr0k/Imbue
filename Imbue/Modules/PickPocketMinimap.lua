local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Minimap-Symbol und LibDataBroker-Starter.
local PickPocket = Imbue:GetModule("PickPocket")
local db, FormatMoney = PickPocket.db, PickPocket.FormatMoney
local UI = PickPocket.UI
local PerHourText, AddStatsLines = UI.PerHourText, UI.AddStatsLines

-- Minimap-Symbol und LibDataBroker ------------------------------------------------
-- LibDBIcon-1.0 wäre die übliche Library dafür, ist aber nicht eingebunden; das Symbol ist
-- deshalb ein eigener, schlanker Knopf. Für Broker-Leisten (Titan, ChocolateBar) zusätzlich
-- ein LDB-Starter über das vorhandene LibDataBroker-1.1.

local function TooltipLines(tooltip)
	local s = PickPocket:GetStats("session")
	tooltip:AddLine(Imbue:ColoredName())
	local opts = db()
	if not (opts.enabled and opts.window) or opts.compact then
		-- Kein ausführliches Fenster zu sehen: die vollen Werte stehen im Tooltip.
		AddStatsLines(tooltip)
	else
		tooltip:AddDoubleLine(L["Session"], FormatMoney(s.money + s.itemValue), 1, 0.82, 0, 1, 1, 1)
		tooltip:AddDoubleLine(L["Successes"], ("%d / %d"):format(s.success, s.attempts), 1, 0.82, 0, 1, 1, 1)
		tooltip:AddDoubleLine(L["Gold per hour"], PerHourText(s), 1, 0.82, 0, 1, 1, 1)
	end
	tooltip:AddLine(" ")
	tooltip:AddLine(L["PP_MINIMAP_LEFT"], 0.12, 1, 0)
	tooltip:AddLine(L["PP_MINIMAP_RIGHT"], 0.12, 1, 0)
	tooltip:AddLine(L["PP_MINIMAP_DRAG"], 0.12, 1, 0)
end

local function OnIconClick(button)
	if button == "RightButton" then
		Imbue:OpenOptions("pickPocket")
	else
		PickPocket:ToggleMainWindow()
	end
end

local function PlaceMinimapButton(b)
	local angle = math.rad(db().minimap.angle or 200)
	local radius = (Minimap:GetWidth() / 2) + 5
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function PickPocket:CreateMinimapButton()
	local b = CreateFrame("Button", "ImbueMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	-- Schwarzer runder Grund hinter dem Giftsymbol (Svens Wunsch), sonst scheint die Karte durch.
	local back = b:CreateTexture(nil, "BACKGROUND")
	back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	back:SetVertexColor(0, 0, 0, 1)
	back:SetSize(24, 24)
	back:SetPoint("CENTER", 0, 1)
	local icon = b:CreateTexture(nil, "ARTWORK")
	Imbue:SetIcon(icon)
	icon:SetSize(20, 20)
	icon:SetPoint("CENTER", 0, 1)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	b:SetScript("OnClick", function(_, button) OnIconClick(button) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		TooltipLines(GameTooltip)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- Ziehen dreht das Symbol um die Minimap; der Winkel wird im Profil gemerkt.
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local scale = Minimap:GetEffectiveScale()
			local cx, cy = GetCursorPosition()
			db().minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx)) % 360
			PlaceMinimapButton(self)
		end)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	self.minimapButton = b
	return b
end

function PickPocket:UpdateMinimap()
	if not Minimap then return end
	local b = self.minimapButton or self:CreateMinimapButton()
	PlaceMinimapButton(b)
	b:SetShown(not db().minimap.hide)
end

local function RegisterBroker()
	local ldb = LibStub("LibDataBroker-1.1", true)
	if not ldb or ldb:GetDataObjectByName("Imbue") then return end
	ldb:NewDataObject("Imbue", {
		type = "launcher",
		label = "Imbue",
		icon = Imbue.ICON_FALLBACK,
		OnClick = function(_, button) OnIconClick(button) end,
		OnTooltipShow = TooltipLines,
	})
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function()
	RegisterBroker()
	PickPocket:UpdateMinimap()
end)
