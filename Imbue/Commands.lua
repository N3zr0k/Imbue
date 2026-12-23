local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Bewusst wenige Befehle. Neue Einträge: Schlüssel = Unterbefehl, order bestimmt die Hilfe.
local commands = {
	debug = {
		order = 2,
		help = "CMD_DEBUG",
		run = function() Imbue:SetDebug(not Imbue:IsDebug()) end,
	},
	diag = {
		order = 3,
		help = "CMD_DIAG",
		run = function() Imbue:PrintDiagnostics() end,
	},
	flashtest = {
		order = 3.5,
		help = "CMD_FLASHTEST",
		run = function()
			local cc = Imbue:GetModule("CrowdControl", true)
			if cc and cc.TestFlash then cc:TestFlash() end
		end,
	},
	coords = {
		order = 3.7,
		help = "CMD_COORDS",
		run = function()
			local pp = Imbue:GetModule("PickPocket", true)
			if pp and pp.ShowCoordsExport then pp:ShowCoordsExport() end
		end,
	},
	help = {
		order = 4,
		help = "CMD_HELP",
		run = function() Imbue:PrintHelp() end,
	},
}

local function state(flag)
	return flag and ("|cff00ff00%s|r"):format(L["available"]) or ("|cffff4040%s|r"):format(L["missing"])
end

local function SortedCommands()
	local sorted = {}
	for name, cmd in pairs(commands) do sorted[#sorted + 1] = { name = name, cmd = cmd } end
	table.sort(sorted, function(a, b) return a.cmd.order < b.cmd.order end)
	return sorted
end

-- Befehlsliste für die Übersicht in den Optionen.
function Imbue:GetCommandList()
	local lines = { ("|cff8fb8ff/imbue|r  %s"):format(L["CMD_OPTIONS"]) }
	for _, entry in ipairs(SortedCommands()) do
		lines[#lines + 1] = ("|cff8fb8ff/imbue %s|r  %s"):format(entry.name, L[entry.cmd.help])
	end
	return table.concat(lines, "\n")
end

function Imbue:PrintHelp()
	self:Print(L["Available commands:"])
	print(("  /imbue - %s"):format(L["CMD_OPTIONS"]))
	for _, entry in ipairs(SortedCommands()) do
		print(("  /imbue %s - %s"):format(entry.name, L[entry.cmd.help]))
	end
end

-- Liefert die Antworten auf die offenen Client-Fragen in einem Rutsch.
function Imbue:PrintDiagnostics()
	self:Print(("%s (%s)"):format(L["Diagnostics"], self.version))
	local version, build, _, interface = GetBuildInfo()
	print(("  %s: %s (%s)"):format(L["Client build"], tostring(version), tostring(build)))
	print(("  %s: %s"):format(L["Interface version"], tostring(interface)))
	for _, api in ipairs({ "TooltipDataProcessor", "C_TooltipInfo", "C_AddOns", "Settings.OpenToCategory", "GetWeaponEnchantInfo",
		"C_NamePlate.GetNamePlateForUnit", "GetComboPoints", "UnitPower", "C_Texture.GetAtlasInfo" }) do
		print(("  %s: %s"):format(api, state(self:HasAPI(api))))
	end
	print(("  GameTooltip:HookScript: %s"):format(state(self:HasMethod(GameTooltip, "HookScript"))))
	-- Welche Kombopunkt-Events der Forever-Client kennt, ist unbestätigt; RegisterEvent wirft bei unbekannten.
	local probe = CreateFrame("Frame")
	for _, event in ipairs({ "PLAYER_COMBO_POINTS", "UNIT_POWER_FREQUENT", "NAME_PLATE_UNIT_ADDED" }) do
		print(("  Event %s: %s"):format(event, state(pcall(probe.RegisterEvent, probe, event))))
	end
	probe:UnregisterAllEvents()
	-- Entscheidet, ob die Kombopunkte im Retail- oder Classic-Stil gezeichnet werden.
	local atlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("uf-roguecp-icon-red")
	print(("  Atlas uf-roguecp-icon-red: %s"):format(state(atlas)))
	-- Giftrahmen der Waffenknöpfe: Retail-Atlanten; fehlen sie, greift ein schlichter grüner Rahmen.
	for _, name in ipairs({ "ui-debuff-border-poison-icon", "ui-debuff-border-poison-noicon", "RaidFrame-Icon-DebuffPoison" }) do
		local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
		print(("  Atlas %s: %s"):format(name, state(info)))
	end
	print(("  SecureActionButtonMixin: %s"):format(state(SecureActionButtonMixin)))
	-- Lebensbalken-Fundstellen (Anker für Kombopunkte und Kontrolleffekte).
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	print(("  %s: %s"):format(L["Nameplate health bar (target)"], plate and state(self:GetNameplateHealthBar(plate)) or "-"))
	print(("  %s: %s"):format(L["Target frame health bar"], state(self:GetTargetFrameHealthBar())))
	print(("  %s: %s"):format(L["Target frame mana bar"], state(self:GetTargetFrameManaBar())))
	print(("  %s: %s"):format(L["Target frame portrait"], state(self:GetTargetFramePortrait())))
	-- Für Kontrolleffekte: welche Spell-Liste DRList wählt und ob Aurawerte verborgen werden können.
	local drl = LibStub("DRList-1.0", true)
	print(("  WOW_PROJECT_ID: %s, DRList: %s"):format(tostring(WOW_PROJECT_ID), drl and tostring(drl.gameExpansion) or "-"))
	print(("  issecretvalue: %s, C_UnitAuras.GetAuraDataByIndex: %s"):format(state(issecretvalue), state(self:HasAPI("C_UnitAuras.GetAuraDataByIndex"))))
	if GetWeaponEnchantInfo then
		-- Rohwerte ausgeben: Anzahl und Reihenfolge der Rückgaben sind im Forever-Client noch unbestätigt.
		local values = { GetWeaponEnchantInfo() }
		local out = {}
		for i = 1, select("#", GetWeaponEnchantInfo()) do out[i] = tostring(values[i]) end
		print(("  %s: %s"):format(L["Weapon enchant info"], table.concat(out, ", ")))
	end
end

function Imbue:HandleSlash(input)
	local name = self:GetArgs(input or "", 1)
	if not name then
		self:OpenOptions()
		return
	end
	local cmd = commands[name:lower()]
	if cmd then
		cmd.run(input)
	else
		self:Print(L["Unknown command: %s"]:format(name))
		self:PrintHelp()
	end
end

function Imbue:SetupCommands()
	self:RegisterChatCommand("imbue", "HandleSlash")
end
