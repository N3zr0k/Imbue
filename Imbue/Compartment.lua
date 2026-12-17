local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Eintrag in Blizzards Addon-Sammelknopf oben rechts an der Minimap (AddonCompartmentFrame),
-- Svens Wunsch: Version und Maus-Bedienung im Tooltip, Logo links neben dem Tooltip wie bei ATT.
-- Zur Laufzeit statt über TOC-Felder, weil der Forever-Client TOC-Symbolfelder nicht auswertet.

local function MouseButton(...)
	-- 11.x: func(button, menuInputData, menu) mit menuInputData.buttonName; 10.x: func(addonName, mouseButton).
	for i = 1, select("#", ...) do
		local arg = select(i, ...)
		if type(arg) == "table" and type(arg.buttonName) == "string" then return arg.buttonName end
		if arg == "LeftButton" or arg == "RightButton" or arg == "MiddleButton" then return arg end
	end
	return "LeftButton"
end

local function OwnerFrame(...)
	for i = 1, select("#", ...) do
		local arg = select(i, ...)
		if type(arg) == "table" and arg.IsObjectType and arg:IsObjectType("Frame") then return arg end
	end
end

local logo
local function ShowLogo()
	if not logo then
		logo = CreateFrame("Frame", nil, GameTooltip)
		logo:SetSize(48, 48)
		logo.icon = logo:CreateTexture(nil, "ARTWORK")
		logo.icon:SetAllPoints()
		Imbue:SetIcon(logo.icon)
		-- Verschwindet mit dem Tooltip; fremde Tooltips sollen es nie erben.
		GameTooltip:HookScript("OnHide", function() logo:Hide() end)
	end
	logo:ClearAllPoints()
	logo:SetPoint("TOPRIGHT", GameTooltip, "TOPLEFT", -2, 0)
	logo:Show()
end

local function OnEnter(...)
	local owner = OwnerFrame(...) or UIParent
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:AddLine(Imbue:ColoredName())
	GameTooltip:AddDoubleLine(L["Version"], Imbue.version or "?", 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L["COMPARTMENT_LEFT"], 0.12, 1, 0)
	GameTooltip:AddLine(L["COMPARTMENT_RIGHT"], 0.12, 1, 0)
	GameTooltip:Show()
	ShowLogo()
end

local function OnLeave()
	GameTooltip:Hide()
end

local function OnClick(...)
	if MouseButton(...) == "RightButton" then
		Imbue:OpenOptions()
	else
		local pp = Imbue:GetModule("PickPocket", true)
		if pp and pp.ToggleMainWindow then pp:ToggleMainWindow() else Imbue:OpenOptions() end
	end
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function()
	local frame = _G.AddonCompartmentFrame
	if not (frame and frame.RegisterAddon) then
		Imbue:Debug("AddonCompartmentFrame: missing")
		return
	end
	pcall(frame.RegisterAddon, frame, {
		text = Imbue:ColoredName(),
		icon = Imbue.ICON_FALLBACK,
		notCheckable = true,
		registerForAnyClick = true,
		func = OnClick,
		funcOnEnter = OnEnter,
		funcOnLeave = OnLeave,
	})
end)
