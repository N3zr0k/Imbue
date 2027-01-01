std = "lua51"
max_line_length = false
exclude_files = { "Imbue/Libs/", ".release/" }
ignore = {
	"212/self", -- unbenutztes self in Ace-Callbacks
	-- Stilwarnungen (unbenutzt, Verschattung) brechen die CI nicht; aufräumen bei Gelegenheit.
	-- Unbekannte globale Namen (113) bleiben scharf, die fangen echte Tippfehler und Reihenfolgefehler.
	"211", "212", "431", "432",
}
globals = {
	"Imbue",
}
read_globals = {
	"LibStub",
	"PixelUtil",
	"UnitThreatSituation", "UnitAffectingCombat", "UnitIsUnit",
	"ScrollUtil", "CreateScrollBoxListLinearView", "CreateDataProvider", "ScrollBoxConstants",
	"CreateColor",
	"GetItemIcon", "SpellIsTargeting", "GetLootSourceInfo", "MenuUtil", "UseContainerItem", "GetContainerItemInfo", "FILTER",
	"C_AddOns", "GetAddOnMetadata", "GetBuildInfo", "GetWeaponEnchantInfo",
	"InCombatLockdown", "Settings", "InterfaceOptionsFrame_OpenToCategory",
	"GameTooltip", "TooltipDataProcessor", "C_TooltipInfo",
	-- LockboxClick.lua
	"IsModifiedClick", "HandleModifiedItemClick", "GetScreenWidth", "PickupContainerItem", "GetContainerItemLink", "LOCKED",
	"CreateFrame", "UIParent", "UnitClass", "UnitIsUnit", "UnitPower", "UnitPowerMax",
	"GetComboPoints", "UnitIsDead", "C_Timer", "IsPlayerSpell", "IsSpellKnown", "GetActionInfo", "GetSpellInfo", "IsUsableSpell", "GetSpellCooldown", "SetPortraitToTexture", "SetPortraitTexture", "C_NamePlate", "Enum", "unpack", "C_Texture", "C_UnitAuras", "UnitAura", "UnitCanAttack", "GetTime", "issecretvalue", "WOW_PROJECT_ID", "UnitExists", "UnitGUID", "UnitChannelInfo", "C_Spell", "GetSpellDescription", "GetSpellTexture", "C_CVar", "GetCVar", "NamePlateSetupOptions", "NamePlateEnemyFrameOptions", "NamePlateConstants", "CVarCallbackRegistry", "NamePlateDriverFrame", "UnitLevel", "EnumerateFrames", "C_XMLUtil", "GetSkillLineInfo", "GetNumSkillLines", "Professions", "ProfessionsRankBarMixin", "ShowProfessionsFrame", "HideUIPanel", "IsAddOnLoaded", "C_AddOns", "hooksecurefunc", "ProfessionsFrame", "PanelTemplates_TabResize", "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "SetTextureWithAddressModeOptions",
	"UnitName", "GetRealmName", "GetRealZoneText", "C_Item", "GetItemInfo", "GetNumLootItems", "GetLootSlotLink", "GetLootSlotInfo", "GetMoney", "IsStealthed", "SPELL_FAILED_TARGET_NO_POCKETS", "ERR_ALREADY_PICKPOCKETED", "time", "date", "wipe", "tinsert", "UISpecialFrames", "BackdropTemplateMixin", "ITEM_QUALITY_COLORS", "RAID_CLASS_COLORS", "IsShiftKeyDown", "Minimap", "GetCursorPosition",
	-- Nachgetragen für die CI (luacheck lief vorher nur lokal)
	"C_TradeSkillUI", "C_Container", "C_QuestLog", "MinimalSliderWithSteppersMixin", "CreateMinimalSliderFormatter",
	"TextureKitConstants", "PortraitFrameMixin", "SecureActionButtonMixin", "RegisterStateDriver", "UnregisterStateDriver",
	"UIErrorsFrame", "RaidWarningFrame", "RaidNotice_AddMessage", "IsAltKeyDown", "GetMouseFocus", "GetMouseFoci",
	"bit", "WorldFrame", "UnitIsTapDenied", "UnitIsDeadOrGhost", "SetCVar", "STANDARD_TEXT_FONT",
	"GetItemInfoInstant", "strsplit", "TradeFrame", "WorldMapFrame", "PlaySound", "SOUNDKIT", "GameTooltip_Hide", "ChatFontNormal", "C_Map", "GetItemCount", "GetInventoryItemTexture", "GetInventoryItemID",
	"UnitPowerType", "PowerBarColor",
	-- ChestFinder.lua
	"GetPlayerFacing", "GetMacroIndexByName", "EditMacro", "CreateMacro", "PickupMacro",
	"UnitFramePortrait_Update", "ClearOverrideBindings", "SetOverrideBindingClick", "GetBindingText", "GetBindingAction",
}

