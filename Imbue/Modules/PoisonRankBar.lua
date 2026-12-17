local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue = ns.Imbue

-- Rangleiste im Berufsfenster beim Beruf Gifte (Sven 2026-12-11): Blizzard kennt für Gifte keine
-- eigene Füllgrafik (Skillbar_Fill_Flipbook_<Beruf>) und fällt auf „DefaultBlue“ zurück. Statt
-- dessen die Füllung des Angelns, entsättigt und giftgrün eingefärbt.
-- Nur Texturen der Leiste werden geändert, über hooksecurefunc nach Blizzards Update; die Leiste
-- ist kein geschützter Frame, daher auch im Kampf ohne Taint-Folgen. Keine Library nötig.

local POISONS_SKILL = 40
local FILL_FORMAT, FLARE_FORMAT = "Skillbar_Fill_Flipbook_%s", "Skillbar_Flare_%s"
local SOURCE_KIT = "Fishing"
-- Höhe eines Flipbook-Bilds, wie in Blizzards ProfessionsRankBarMixin:Update.
local FRAME_HEIGHT = 34
local TINT = { Imbue.Hex(Imbue.COLORS and Imbue.COLORS.primary or "5fff4f") }

local poisonsName

-- Gifte über die Fertigkeitslinie erkennen; der Name dient nur als Rückfall, falls der Client
-- in professionInfo eine andere ID meldet (Kindlinie o. Ä.).
local function IsPoisons(info)
	if type(info) ~= "table" then return false end
	if info.professionID == POISONS_SKILL or info.parentProfessionID == POISONS_SKILL then return true end
	if poisonsName == nil and C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
		local ok, base = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, POISONS_SKILL)
		poisonsName = ok and type(base) == "table" and base.professionName or false
	end
	return poisonsName and info.professionName == poisonsName or false
end

local function AtlasExists(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function Tint(tex, on)
	if not tex then return end
	if tex.SetDesaturated then tex:SetDesaturated(on) end
	if on then tex:SetVertexColor(TINT[1], TINT[2], TINT[3]) else tex:SetVertexColor(1, 1, 1) end
end

local function ApplyPoisonArt(bar)
	local fill = FILL_FORMAT:format(SOURCE_KIT)
	local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(fill)
	-- Ohne Angeln-Grafik im Client bleibt Blizzards Füllung, wird aber trotzdem eingefärbt.
	if info and bar.Fill then
		bar.Fill:SetAtlas(fill, TextureKitConstants and TextureKitConstants.IgnoreAtlasSize or false)
		local flipbook = bar.BarAnimation and bar.BarAnimation.Flipbook
		if flipbook and flipbook.SetFlipBookRows then
			local rows = math.max(1, math.floor(info.height / FRAME_HEIGHT + 0.5))
			flipbook:SetFlipBookRows(rows)
			flipbook:SetFlipBookFrames(rows * flipbook:GetFlipBookColumns())
		end
		if bar.BarAnimation then bar.BarAnimation:Restart() end
	end
	local flare = FLARE_FORMAT:format(SOURCE_KIT)
	if bar.Flare and AtlasExists(flare) then
		bar.Flare:SetAtlas(flare, TextureKitConstants and TextureKitConstants.IgnoreAtlasSize or false)
		bar.Flare:Show()
	end
end

local function OnUpdate(bar, info)
	if IsPoisons(info) then
		-- Blizzard setzt die Füllgrafik nur bei Berufswechsel neu; einmal getauscht, bleibt sie.
		if not bar.imbuePoisonArt then
			bar.imbuePoisonArt = true
			ApplyPoisonArt(bar)
		end
		Tint(bar.Fill, true)
		Tint(bar.Flare, true)
		return
	end
	if not bar.imbuePoisonArt then return end
	bar.imbuePoisonArt = nil
	Tint(bar.Fill, false)
	Tint(bar.Flare, false)
	-- Hat der neue Beruf denselben professionInfo.profession-Wert wie Gifte, hätte Blizzard die
	-- Grafik nicht neu gesetzt: Wechsel erzwingen und noch einmal zeichnen lassen.
	if bar.lastProfession == info.profession then
		bar.lastProfession = false
		bar:Update(info)
	end
end

local function HookBar(bar)
	if not (bar and bar.Update) or bar.imbuePoisonHooked then return end
	bar.imbuePoisonHooked = true
	hooksecurefunc(bar, "Update", OnUpdate)
end

-- Blizzard_Professions lädt erst beim ersten Öffnen eines Berufs.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_LOADED")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name ~= "Blizzard_Professions" then return end
	local pf = ProfessionsFrame
	if not (pf and pf.CraftingPage) then return end
	if not Imbue.IsRogue() then
		self:UnregisterAllEvents()
		return
	end
	HookBar(pf.CraftingPage.RankBar)
	self:UnregisterAllEvents()
end)
