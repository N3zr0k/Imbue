local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Live-Vorschau oben auf den Optionsseiten (Svens Mockup „Imbue Optionen im Spiel“).
-- Zeigt echte Frames mit den Grafiken aus dem Spiel: ein Namensschild in der Größe, die die
-- Spieleinstellungen (Oberfläche › Namen) ergeben, das Classic-Zielfenster und einen Aktionsknopf.
-- Kontrollbalken, Kombopunkte und Aufleuchten kommen aus den Modulen selbst, damit die Vorschau
-- genau so aussieht wie im Spiel. Eingebunden als dialogControl einer "description";
-- deren Name wählt die Szene: "cc", "combo", "weapons" oder "stealth".
local AceGUI = LibStub("AceGUI-3.0", true)
if not AceGUI then return end

local Type, Version = "ImbuePreview", 1
local HEIGHT = 170
local EFFECT_SECONDS, PAUSE_SECONDS = 4, 1.5
local SPELL_COOLDOWN = 10        -- Abklingzeit des Beispielzaubers für den Uhr-Wischer
local COMBO_STEP, COMBO_HOLD = 0.8, 2.4
local BAR_FILE = "Interface\\TargetingFrame\\UI-StatusBar"
local QUICKSLOT = "Interface\\Buttons\\UI-Quickslot2"
local FALLBACK_ICON = 134400

local function Module(name)
	return Imbue:GetModule(name, true)
end

local function SpellIcon(id)
	local get = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
	local ok, icon = pcall(get, id)
	if ok and icon and not (issecretvalue and issecretvalue(icon)) then return icon end
	return FALLBACK_ICON
end

local function Caption(parent, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	fs:SetText(text)
	return fs
end

-- Bühne ----------------------------------------------------------------------

-- Rahmen wie die Blöcke im Blizzard-Optionsmenü (Svens Vorgabe): derselbe Hintergrund und Rand
-- wie AceGUIs InlineGroup (Tooltip-Rand, 16 px).
local PANE_BACKDROP = {
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 3, right = 3, top = 5, bottom = 3 },
}

local function CreateStage(frame)
	if frame.SetBackdrop then
		frame:SetBackdrop(PANE_BACKDROP)
		frame:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
		frame:SetBackdropBorderColor(0.4, 0.4, 0.4)
		return
	end
	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.1, 0.1, 0.1, 0.5)
end

-- Namensschild ---------------------------------------------------------------

-- Hinweis: Ein echtes Blizzard-Namensschild wie in Blizzards eigener Vorschau
-- (NamePlatePreviewMixin) lässt sich aus einem Addon nicht bauen: der Namensschild-Code läuft
-- dann „tainted“ und bekommt Lebenspunkte als Secret-Werte, TextStatusBar.lua wirft beim
-- Vergleichen (0.1.45, Svens Fehlermeldung). Darum baut die Vorschau das Namensschild mit
-- eigenen Frames nach Blizzards Bauplan (NamePlateSetupOptions) nach; Rückfälle: Abbild eines
-- sichtbaren Namensschilds (Snapshot) oder Schätzung aus den Spieleinstellungen.

-- Abbild eines echten Namensschilds (Svens Vorgabe: so wie im Spiel, mit jeder Darstellung aus
-- dem Blizzard-Menü und Änderungen anderer Addons). Jede sichtbare Textur und Schrift des
-- UnitFrames wird mit Grafik, Farbe, Ebene und ihrer Lage auf dem Bildschirm übernommen, relativ
-- zum UnitFrame umgerechnet. Nur lesend: am echten Namensschild ändert sich nichts.
local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

-- Teile, die nicht ins Abbild gehören (wechselnder Inhalt); Auren zeigt die Vorschau selbst.
local SKIP_KEYS = { "AurasFrame", "castBar", "CastBar", "WidgetContainer", "SoftTargetFrame", "BuffFrame", "DebuffFrame" }
local MAX_DEPTH = 6

-- Allgemeiner Kopierer: übernimmt jede sichtbare Textur und Schrift eines Frames samt Kindern mit
-- Grafik, Farbe, Ebene und Bildschirmlage auf eine eigene Leinwand (canvas). Nur lesend.
-- canvas = { host = Frame, levels = {}, textures = {}, texts = {}, map = {} }
-- opts: boost (Zusatzgröße), maxWidth/maxHeight (verkleinert bei Bedarf), skip (Frames), skipName,
-- recolor (Region -> {r,g,b}), rename (Region -> Text), onFrame(frame) zum Einsammeln.
local function NewCanvas(parent)
	local host = CreateFrame("Frame", nil, parent)
	host:SetSize(1, 1)
	return { host = host, levels = {}, textures = {}, texts = {}, map = {} }
end

-- Zwischen zwei Ebenen der Leinwand bleiben Frame-Ebenen frei (LEVEL_STEP). Dort liegen eigene
-- Frames wie CC-Leiste und Uhr-Wischer: über dem Balken bzw. Porträt, aber unter allem, was im
-- echten Frame auf höherer Ebene liegt (Rahmen, Porträt-Ring) – wie im Spiel, wo Blizzards
-- TargetFrameContainer mit Rahmen und Porträt über TargetFrameContent mit den Balken liegt.
local LEVEL_STEP = 5

local function CanvasLevel(canvas, offset)
	offset = math.max(0, math.min(15, offset or 0))
	local frame = canvas.levels[offset]
	if not frame then
		frame = CreateFrame("Frame", nil, canvas.host)
		frame:SetAllPoints()
		frame:SetFrameLevel(canvas.host:GetFrameLevel() + offset * LEVEL_STEP)
		canvas.levels[offset] = frame
	end
	return frame
end

local function ClearCanvas(canvas)
	for _, tex in ipairs(canvas.textures) do tex:Hide() end
	for _, fs in ipairs(canvas.texts) do fs:Hide() end
	canvas.map = {}
end

-- opts.skipName: Liste von Mustern; Frames, deren globaler Name passt, werden übersprungen.
local function KeyedSkip(frame, patterns)
	if not patterns then return false end
	local name = frame.GetName and Plain(frame:GetName())
	if type(name) ~= "string" then return false end
	for _, pattern in ipairs(patterns) do
		if name:find(pattern) then return true end
	end
	return false
end

-- Zeichnen eines Abbild-Eintrags (item) auf die Leinwand. Einträge sind reine Werte (keine Frames).
local function DrawTexture(canvas, item, index)
	local tex = canvas.textures[index]
	local layerFrame = CanvasLevel(canvas, item.level)
	if not tex then
		tex = layerFrame:CreateTexture(nil, "ARTWORK")
		canvas.textures[index] = tex
	end
	tex:SetParent(layerFrame)
	tex:SetDrawLayer(item.layer or "ARTWORK", item.sub or 0)
	if item.atlas then
		tex:SetAtlas(item.atlas)
	else
		tex:SetTexture(item.file)
	end
	if item.coords then pcall(tex.SetTexCoord, tex, unpack(item.coords)) end
	local c = item.color
	if c then pcall(tex.SetVertexColor, tex, c[1], c[2], c[3], c[4] or 1) end
	tex:SetAlpha(item.alpha or 1)
	if item.blend then pcall(tex.SetBlendMode, tex, item.blend) end
	pcall(tex.SetDesaturated, tex, item.desat and true or false)
	tex:ClearAllPoints()
	tex:SetPoint("BOTTOMLEFT", canvas.host, "BOTTOMLEFT", item.x, item.y)
	tex:SetSize(item.w, item.h)
	tex:SetShown(not item.hidden)
	return tex
end

local function DrawText(canvas, item, index)
	local fs = canvas.texts[index]
	local layerFrame = CanvasLevel(canvas, item.level)
	if not fs then
		fs = layerFrame:CreateFontString(nil, "OVERLAY")
		canvas.texts[index] = fs
	end
	fs:SetParent(layerFrame)
	fs:SetFont(item.font, item.size, item.flags)
	fs:SetText(item.text or "")
	local c = item.color
	if c then pcall(fs.SetTextColor, fs, c[1], c[2], c[3], c[4] or 1) end
	local sc = item.shadow
	if sc then pcall(fs.SetShadowColor, fs, sc[1], sc[2], sc[3], sc[4] or 1) end
	if item.sx and item.sy then fs:SetShadowOffset(item.sx, item.sy) end
	fs:ClearAllPoints()
	fs:SetPoint("CENTER", canvas.host, "BOTTOMLEFT", item.cx, item.cy)
	fs:SetShown(not item.hidden)
	return fs
end

local function Values(...)
	local out = {}
	for i = 1, select("#", ...) do
		local v = Plain((select(i, ...)))
		if type(v) ~= "number" then return nil end
		out[i] = v
	end
	return out
end

-- Gibt Rect(region) in Leinwand-Koordinaten zurück oder nil, wenn nichts kopiert wurde.
-- opts.record = Tabelle: sammelt die Einträge (record.items, record.byRegion) fürs Abbild;
-- opts.dry = nur sammeln, nichts zeichnen.
local function CopyFrame(canvas, root, opts)
	opts = opts or {}
	if not opts.dry then ClearCanvas(canvas) end
	local host = canvas.host
	local hostScale = host:GetEffectiveScale()
	local rootScale = Plain(root:GetEffectiveScale())
	local rootLeft, rootBottom = Plain(root:GetLeft()), Plain(root:GetBottom())
	local rootWidth, rootHeight = Plain(root:GetWidth()), Plain(root:GetHeight())
	if not (rootScale and rootLeft and rootBottom and rootWidth and rootHeight and hostScale and hostScale > 0) then return nil end
	local boost = opts.boost or 1
	local natural = rootScale / hostScale
	if opts.maxWidth then boost = math.min(boost, opts.maxWidth / (rootWidth * natural)) end
	if opts.maxHeight then boost = math.min(boost, opts.maxHeight / (rootHeight * natural)) end
	local hostW, hostH = rootWidth * rootScale / hostScale * boost, rootHeight * rootScale / hostScale * boost
	if not opts.dry then host:SetSize(hostW, hostH) end
	local record = opts.record
	if record then
		record.items, record.byRegion, record.w, record.h = {}, {}, hostW, hostH
	end

	local function Rect(region, scale)
		scale = scale or Plain(region:GetEffectiveScale()) or rootScale
		local l, b = Plain(region:GetLeft()), Plain(region:GetBottom())
		local w, h = Plain(region:GetWidth()), Plain(region:GetHeight())
		if not (l and b and w and h) then return nil end
		local k = scale / hostScale * boost
		return (l * scale - rootLeft * rootScale) / hostScale * boost, (b * scale - rootBottom * rootScale) / hostScale * boost, w * k, h * k, k
	end

	local skip = opts.skip or {}
	local recolor, rename = opts.recolor or {}, opts.rename or {}
	local baseLevel = Plain(root:GetFrameLevel()) or 0
	local nTex, nText = 0, 0

	local function Keep(region, item, object)
		if record then
			record.items[#record.items + 1] = item
			record.byRegion[region] = item
		end
		if object then canvas.map[region] = object end
	end

	local function CopyTexture(region, scale, levelOffset)
		local x, y, w, h = Rect(region, scale)
		if not x or w <= 0 or h <= 0 then return end
		local layer, sublayer = region:GetDrawLayer()
		local atlas = region.GetAtlas and Plain(region:GetAtlas())
		local item = {
			t = "tex", x = x, y = y, w = w, h = h, level = math.max(0, math.min(15, levelOffset or 0)),
			layer = Plain(layer) or "ARTWORK", sub = Plain(sublayer) or 0,
			coords = Values(region:GetTexCoord()),
			alpha = Plain(region:GetAlpha()) or 1,
			blend = Plain(region:GetBlendMode()),
			desat = region.IsDesaturated and Plain(region:IsDesaturated()) or false,
		}
		if type(atlas) == "string" and atlas ~= "" then item.atlas = atlas else item.file = Plain(region:GetTexture()) end
		local color = recolor[region]
		item.color = color and { color[1], color[2], color[3], 1 } or Values(region:GetVertexColor())
		nTex = nTex + 1
		Keep(region, item, not opts.dry and DrawTexture(canvas, item, nTex))
	end

	local function CopyText(region, scale, levelOffset)
		local x, y, w, h, k = Rect(region, scale)
		if not x then return end
		local file, size, flags = region:GetFont()
		size = Plain(size)
		if not (file and size) then return end
		local sx, sy = region:GetShadowOffset()
		sx, sy = Plain(sx), Plain(sy)
		local item = {
			t = "text", cx = x + w / 2, cy = y + h / 2, level = math.max(0, math.min(15, levelOffset or 0)),
			font = file, size = size * k, flags = Plain(flags),
			text = rename[region] or Plain(region:GetText()) or "",
			color = Values(region:GetTextColor()), shadow = Values(region:GetShadowColor()),
			sx = sx and sx * k, sy = sy and sy * k,
		}
		nText = nText + 1
		Keep(region, item, not opts.dry and DrawText(canvas, item, nText))
	end

	local function Walk(frame, depth)
		if skip[frame] or depth > MAX_DEPTH or not Plain(frame:IsVisible()) then return end
		if depth > 0 and KeyedSkip(frame, opts.skipName) then return end
		if opts.onFrame then pcall(opts.onFrame, frame) end
		local scale = Plain(frame:GetEffectiveScale()) or rootScale
		local levelOffset = (Plain(frame:GetFrameLevel()) or baseLevel) - baseLevel
		for _, region in ipairs({ frame:GetRegions() }) do
			if Plain(region:IsVisible()) then
				if region:IsObjectType("Texture") then
					pcall(CopyTexture, region, scale, levelOffset)
				elseif region:IsObjectType("FontString") then
					pcall(CopyText, region, scale, levelOffset)
				end
			end
		end
		for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
	end
	pcall(Walk, root, 0)
	if nTex == 0 then return nil end
	return Rect
end

local function Snapshot(plate, metrics)
	local canvas = plate.snap
	plate.snapAnchor:Hide()
	local uf, bar = metrics.unitFrame, metrics.source
	if not (uf and bar) then ClearCanvas(canvas) return false end
	local skip = {}
	for _, key in ipairs(SKIP_KEYS) do
		local part = uf[key]
		if type(part) == "table" then skip[part] = true end
	end
	local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	-- Der Vorschau-Gegner ist feindlich: Füllung rot wie bei Blizzard, Name erfunden.
	local recolor, rename = {}, {}
	if fill then recolor[fill] = { 1, 0, 0 } end
	if uf.name then rename[uf.name] = L["PREVIEW_ENEMY"] end
	-- Nicht-Ziel-Namensschilder sind um nameplateSelectedScale kleiner als das Ziel.
	local Rect = CopyFrame(canvas, uf, { boost = metrics.boost or 1, skip = skip, recolor = recolor, rename = rename })
	if not Rect then return false end
	-- Unsichtbarer Stellvertreter genau auf dem Lebensbalken: Anker für CC-Leiste und Kombopunkte.
	local x, y, w, h = Rect(bar)
	if not x then return false end
	local anchor = plate.snapAnchor
	anchor:ClearAllPoints()
	anchor:SetPoint("BOTTOMLEFT", canvas.host, "BOTTOMLEFT", x, y)
	anchor:SetSize(w, h)
	anchor:Show()
	plate:SetWidth(math.max(140, canvas.host:GetWidth() + 20))
	return true
end

local function CreatePlate(parent)
	local plate = CreateFrame("Frame", nil, parent)
	plate:SetSize(220, 120)
	local health = CreateFrame("StatusBar", nil, plate)
	health:SetMinMaxValues(0, 1)
	health:SetValue(0.72)
	health:SetPoint("CENTER", plate, "CENTER", 0, 8)
	local border = health:CreateTexture(nil, "BACKGROUND", nil, -1)
	border:SetPoint("TOPLEFT", -1, 1)
	border:SetPoint("BOTTOMRIGHT", 1, -1)
	border:SetColorTexture(0, 0, 0, 1)
	local bg = health:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.25, 0.03, 0.03, 0.9)
	plate.health = health
	plate.border, plate.bg = border, bg
	plate.ownHealth = health
	plate.blueprint = false -- Nachbau nach Blizzards Bauplan, entsteht beim ersten Layout
	-- Abbild eines echten Namensschilds (Snapshot).
	plate.snap = NewCanvas(plate)
	plate.snapHost = plate.snap.host
	plate.snapHost:SetPoint("CENTER", plate, "CENTER", 0, 8)
	plate.snapAnchor = CreateFrame("Frame", nil, plate.snapHost)
	plate.snapAnchor:SetFrameLevel(plate.snapHost:GetFrameLevel() + 2)

	local name = plate:CreateFontString(nil, "OVERLAY", _G.SystemFont_NamePlate and "SystemFont_NamePlate" or "GameFontNormalSmall")
	name:SetPoint("BOTTOM", health, "TOP", 0, 3)
	name:SetTextColor(1, 0.13, 0.13)
	name:SetText(L["PREVIEW_ENEMY"])
	plate.name = name
	plate.nameFont = { name:GetFont() }

	-- Zwei Beispiel-Debuffs unter dem Lebensbalken; sie rutschen wie im Spiel unter die CC-Leiste.
	plate.auras = {}
	for i, id in ipairs({ 703, 1943 }) do -- Erdrosseln, Blutung (Beispiele)
		local aura = plate:CreateTexture(nil, "ARTWORK")
		aura:SetTexture(SpellIcon(id))
		aura:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		plate.auras[i] = aura
	end

	plate.caption = Caption(plate, L["Nameplate"])
	plate.caption:SetPoint("BOTTOM", plate, "BOTTOM", 0, 4)
	-- Ohne sichtbares Namensschild kann die Vorschau nur Größe und Grundgrafik schätzen.
	plate.hint = plate:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	plate.hint:SetPoint("TOP", plate.caption, "BOTTOM", 0, -2)
	plate.hint:SetWidth(170)
	plate.hint:SetText(L["PREVIEW_PLATE_HINT"])

	return plate
end


-- Nachbau nach Blizzards Bauplan (Svens Vorschlag: Werte erfinden, nur die Mechanik übernehmen).
-- Blizzard berechnet alle Maße der Namensschilder in NamePlateDriverMixin:UpdateNamePlateOptions
-- und legt sie in der globalen Tabelle NamePlateSetupOptions ab; NamePlateUnitFrameMixin:
-- UpdateAnchors ordnet damit Balken, Rahmen, Name und Stufe an. Die Vorschau liest diese Werte
-- nur und wiederholt dieselbe Anordnung mit eigenen Frames und erfundenen Werten (72 % Leben,
-- Name, Stufe). Kein Blizzard-Code läuft in unserem Kontext, darum kein Taint und keine
-- Secret-Werte (anders als 0.1.45).
local function Num(value, fallback)
	value = Plain(value)
	return type(value) == "number" and value or fallback
end

local function NamePlateStyleInfo()
	local style, scale
	pcall(function()
		style = CVarCallbackRegistry:GetCVarNumberOrDefault(NamePlateConstants.STYLE_CVAR)
		scale = NamePlateDriverFrame:GetNamePlateScale(style)
	end)
	return style, scale
end

local function CreateBlueprint(plate)
	local bp = CreateFrame("Frame", nil, plate)
	bp:SetPoint("CENTER", plate, "CENTER", 0, 8)
	bp:SetSize(1, 1)
	local container = CreateFrame("Frame", nil, bp)
	local bar = CreateFrame("StatusBar", nil, container)
	bar:SetMinMaxValues(0, 100)
	bar:SetValue(72)
	bar.bgTexture = bar:CreateTexture(nil, "BACKGROUND")
	bar.levelText = bar:CreateFontString(nil, "OVERLAY", _G.SystemFont_NamePlateLevel and "SystemFont_NamePlateLevel" or "GameFontNormalSmall")
	bp.name = bp:CreateFontString(nil, "OVERLAY", _G.SystemFont_NamePlate and "SystemFont_NamePlate" or "GameFontNormalSmall")
	bp.container, bp.bar = container, bar
	bp:Hide()
	return bp
end

local function Blueprint(plate)
	local o = _G.NamePlateSetupOptions
	if type(o) ~= "table" or not Num(o.healthBarHeight) then return false end
	local bp = plate.blueprint or CreateBlueprint(plate)
	plate.blueprint = bp
	local h, v = Num(o.horizontalScale, 1), Num(o.verticalScale, 1)
	local style, scale = NamePlateStyleInfo()
	local width
	if style and scale then
		pcall(function() width = Num(NamePlateDriverFrame:GetNamePlateWidth(style, scale)) end)
	end
	width = width or 110 * h
	local inset = Num(o.insetWidth, 12 * h)
	local barHeight = Num(o.healthBarHeight, 10)
	local classic = o.useClassicHealthBar and true or false
	local anchors = NamePlateConstants and NamePlateConstants.NAME_ANCHOR_STYLES or {}
	local nameStyle = o.unitNameAnchorStyle

	-- Wie im Spiel: globale Namensschild-Skalierung (CVar) wirkt auf den ganzen Frame.
	local settings = Imbue:GetNameplateSettings()
	local frameScale = math.max(0.3, settings.global)
	bp:SetScale(frameScale)
	bp:SetSize(width, barHeight)

	local container, bar = bp.container, bp.bar
	container:ClearAllPoints()
	container:SetPoint("LEFT", bp, "LEFT", inset, 0)
	container:SetPoint("RIGHT", bp, "RIGHT", -inset, 0)
	container:SetHeight(barHeight)

	bar:ClearAllPoints()
	local bg = bar.bgTexture
	bg:ClearAllPoints()
	if classic then
		bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-TargetingFrame-BarFill")
		bar:SetPoint("TOPLEFT", container, "TOPLEFT", 3.5 * h, 0.5 * v)
		bar:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -20.75 * h, 0.5 * v)
		bg:SetTexture("Interface\\Tooltips\\Nameplate-Border")
		bg:SetTexCoord(0, 1, 0.5, 1)
		bg:SetDrawLayer("ARTWORK", 1)
		bg:SetPoint("CENTER", container, "CENTER", 0, 0)
		bg:SetSize(Num(o.healthBarBorderWidth, 128 * h), Num(o.healthBarBorderHeight, 16 * v))
	else
		if not pcall(bar.SetStatusBarTexture, bar, "UI-HUD-CoolDownManager-Bar") then
			bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-TargetingFrame-BarFill")
		end
		bar:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
		bar:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)
		pcall(bg.SetAtlas, bg, "UI-HUD-CoolDownManager-Bar-BG")
		bg:SetTexCoord(0, 1, 0, 1)
		bg:SetDrawLayer("BACKGROUND")
		bg:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 3)
		bg:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 6, -6)
	end
	bar:SetStatusBarColor(1, 0, 0) -- feindlich

	-- Name: drei Anordnungen wie in UpdateAnchors.
	local name = bp.name
	local inside = nameStyle == anchors.InsideHealthBar
	local font = inside and "SystemFont_NamePlate_Outlined" or "SystemFont_NamePlate"
	if _G[font] then name:SetFontObject(font) end
	pcall(name.SetTextHeight, name, Num(o.healthBarFontHeight, 10))
	name:ClearAllPoints()
	if inside then
		name:SetJustifyH("LEFT")
		name:SetPoint("LEFT", container, "LEFT", 4, 0)
		name:SetPoint("RIGHT", container, "RIGHT", -4, 0)
	elseif nameStyle == anchors.CenteredAboveHealthBar then
		name:SetJustifyH("CENTER")
		name:SetPoint("BOTTOM", container, "TOP", 0, Num(o.healthBarToNameAboveSpacing, 4))
	else
		name:SetJustifyH("LEFT")
		name:SetPoint("BOTTOMLEFT", container, "TOPLEFT", 4, Num(o.healthBarToNameAboveSpacing, 2))
		name:SetPoint("BOTTOMRIGHT", container, "TOPRIGHT", -4, 0)
	end
	local enemy = _G.NamePlateEnemyFrameOptions
	if type(enemy) == "table" and enemy.colorNameBySelection then
		name:SetTextColor(1, 0.13, 0.13)
	else
		name:SetTextColor(1, 1, 1)
	end
	name:SetText(L["PREVIEW_ENEMY"])

	-- Stufe: nur der Classic-Rahmen hat dafür Platz (ShouldShowLevel).
	local level = bar.levelText
	level:ClearAllPoints()
	if classic then
		pcall(level.SetTextHeight, level, Num(o.levelFontHeight, 10))
		level:SetPoint("CENTER", bg, "RIGHT", -11 * h, 0)
		level:SetTextColor(1, 0.82, 0)
		level:SetText(UnitLevel and UnitLevel("player") or 60)
		level:Show()
	else
		level:Hide()
	end

	bp:Show()
	plate:SetWidth(math.max(140, width * frameScale + 20))
	Imbue:Debug("Preview: nameplate blueprint", "style", style, "classic", classic, width, barHeight)
	return true
end

-- Größe aus den Spieleinstellungen bzw. einem sichtbaren Namensschild.
local function LayoutPlate(plate)
	local metrics = Imbue:GetNameplateMetrics()
	-- 1. Nachbau nach Blizzards Bauplan, 2. Abbild eines sichtbaren Namensschilds, 3. Schätzung.
	local okBp, built = pcall(Blueprint, plate)
	if not okBp then
		Imbue:Debug("Preview: nameplate blueprint failed", built)
		built = false
	end
	if plate.blueprint then plate.blueprint:SetShown(built) end
	if built then
		plate.snapped = false
		plate.ownHealth:Hide()
		plate.name:Hide()
		plate.hint:Hide()
		plate.snapHost:Hide()
		plate.health = plate.blueprint.bar
		local size = math.floor(16 * metrics.scale + 0.5)
		for _, aura in ipairs(plate.auras) do aura:SetSize(size, size) end
		return
	end
	plate.snapHost:Show()
	-- Sichtbares Namensschild: dessen Abbild; sonst eigene Nachbildung aus den Spieleinstellungen.
	local ok, snapped = pcall(Snapshot, plate, metrics)
	if not ok then
		Imbue:Debug("Preview: nameplate copy failed", snapped)
		snapped = false
	end
	plate.snapped = snapped
	local own = plate.ownHealth
	own:SetShown(not snapped)
	plate.name:SetShown(not snapped)
	plate.hint:SetShown(not snapped)
	if snapped then
		plate.health = plate.snapAnchor
	else
		plate.health = own
		own:SetSize(metrics.width, math.max(2, metrics.height))
		plate:SetWidth(math.max(140, metrics.width + 20))
		local okAtlas = metrics.atlas and pcall(own.SetStatusBarTexture, own, metrics.atlas)
		if not okAtlas then pcall(own.SetStatusBarTexture, own, metrics.texture) end
		own:SetStatusBarColor(1, 0, 0)
		local font = plate.nameFont
		if font[1] then pcall(plate.name.SetFont, plate.name, font[1], (font[2] or 10) * metrics.scale, font[3]) end
	end
	local size = math.floor(16 * metrics.scale + 0.5)
	for _, aura in ipairs(plate.auras) do aura:SetSize(size, size) end
	Imbue:Debug("Preview: nameplate", snapped and "copied from game" or "estimated", metrics.width, metrics.height)
end

local function PlaceAuras(plate, shift)
	for i, aura in ipairs(plate.auras) do
		aura:ClearAllPoints()
		aura:SetPoint("TOP", plate.health, "BOTTOM", (i - 1.5) * (aura:GetWidth() + 2), -2 - shift)
	end
end

-- Spieler- und Zielfenster: feste Blizzard-Attrappe ------------------------------
-- Svens Vorgabe (2026-12-21): keine Kopie des echten Frames mehr (war nicht stabil: Ebenen,
-- durchsichtige Flächen, gesperrte Werte), sondern ein vorgefertigtes Frame, das wie Blizzards
-- Classic-Ziel- bzw. Spielerfenster aussieht (Maße aus TargetFrame.xml/PlayerFrame.xml, Grafiken
-- aus dem Spiel). Von den echten Frames im Spiel – auch wenn ein Addon sie umgebaut hat – wird
-- nur die Größe auf dem Bildschirm übernommen (Breite inkl. Skalierung). Stilvarianten für
-- bekannte Addons (ReFrame …) können später als eigener Stil der Attrappe dazukommen.

-- Restzeit wie im Modul (CrowdControl CreatePortrait/UpdatePortrait): eigener Frame genau über dem
-- Porträt, Zahl mittig, Schriftgröße 42 % des Porträts (mindestens 14), THICKOUTLINE.
local function PlaceTime(tf, portrait, size)
	tf.top:ClearAllPoints()
	tf.top:SetAllPoints(portrait)
	tf.time:ClearAllPoints()
	tf.time:SetPoint("CENTER", tf.top, "CENTER", 0, 0)
	if tf.timeFont then
		pcall(tf.time.SetFont, tf.time, tf.timeFont, math.max(14, math.floor((size or 64) * 0.42)), "THICKOUTLINE")
	end
end

-- Runde Porträts: Symbol und Porträt über eine runde Maske, passend zum runden Uhr-Wischer.
local PORTRAIT_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function RoundMask(tex)
	if not (tex and tex.AddMaskTexture) then return end
	local parent = tex:GetParent()
	local ok, mask = pcall(parent.CreateMaskTexture, parent)
	if not ok or not mask then return end
	pcall(mask.SetTexture, mask, PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(tex)
	pcall(tex.AddMaskTexture, tex, mask)
end

-- Runde Maske am Porträt (nicht an der Textur): größerer Rauch wird am Porträtrand abgeschnitten.
local function PortraitMask(tex, portrait)
	if not (tex and tex.AddMaskTexture) then return end
	local parent = tex:GetParent()
	local ok, mask = pcall(parent.CreateMaskTexture, parent)
	if not ok or not mask then return end
	pcall(mask.SetTexture, mask, PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(portrait)
	pcall(tex.AddMaskTexture, tex, mask)
end

local UnitFramePreview = {}
Imbue.UnitFramePreview = UnitFramePreview

UnitFramePreview.VALUES = {
	player = { health = 1, power = 1 }, -- Svens Vorgabe: Spielerfenster voll
	target = { health = 0.72, power = 0.6 },
}

local BASE_W, BASE_H = 232, 100
local MIN_SCALE, MAX_SCALE = 0.6, 1.4 -- Grenzen, damit die Attrappe in die Vorschau passt
local GEOMETRY_VERSION = 3 -- 3: nur Maße (bis 0.2.35 lag hier ein vollständiges Abbild)
local FRAME_FILE = "Interface\\TargetingFrame\\UI-TargetingFrame"
local NAME_BG_FILE = "Interface\\TargetingFrame\\UI-TargetingFrame-LevelBackground"

-- Classic-Maße. Ziel: Porträt rechts, Balken links. Spieler: gespiegelt (Blizzard dreht dieselbe
-- Rahmengrafik über die Texturkoordinaten um).
local LAYOUTS = {
	target = { corner = "TOPRIGHT", dir = -1, coords = { 0.09375, 1, 0, 0.78125 }, nameX = -50, levelX = 63, nameBg = true,
		blizzard = "TargetFrameTextureFrameTexture" },
	player = { corner = "TOPLEFT", dir = 1, coords = { 1, 0.09375, 0, 0.78125 }, nameX = 50, levelX = -63,
		blizzard = "PlayerFrameTexture" },
}

-- Rahmengrafik wie Blizzards eigenes Fenster im Client (Sven: Stufenkreis war oval): Datei und
-- Texturkoordinaten werden vom echten Blizzard-Rahmen gelesen, nur lesend. Fehlt er, gilt die
-- Classic-Datei mit den festen Koordinaten.
local function ApplyFrameArt(border, layout)
	local real = layout.blizzard and _G[layout.blizzard]
	if real and real.GetTexture and real.GetTexCoord then
		local ok, file = pcall(real.GetTexture, real)
		local coords = { pcall(real.GetTexCoord, real) }
		file = ok and Plain(file) or nil
		if file and coords[1] and #coords == 9 then
			local plain = true
			for i = 2, 9 do if Plain(coords[i]) == nil then plain = false end end
			if plain then
				border:SetTexture(file)
				border:SetTexCoord(unpack(coords, 2, 9))
				return
			end
		end
	end
	border:SetTexture(FRAME_FILE)
	border:SetTexCoord(unpack(layout.coords))
end

-- Tote Einheiten nicht ausmessen: manche Addons verkleinern oder blenden ihr Fenster dann aus.
function UnitFramePreview.IsDead(unit)
	local ok, dead = pcall(UnitIsDeadOrGhost or UnitIsDead, unit)
	if not ok or (issecretvalue and issecretvalue(dead)) then return false end
	return dead and true or false
end

-- Maße des echten Frames (Blizzard oder Addon) in Einheiten von UIParent. Nur lesend.
-- Rückgabe { version, scale, w, h, name } oder nil, wenn kein Frame zu sehen ist.
function UnitFramePreview.Measure(unit)
	local root = Imbue:FindUnitFrame(unit)
	if not root then return nil end
	local ok, w, h, eff = pcall(function() return root:GetWidth(), root:GetHeight(), root:GetEffectiveScale() end)
	w, h, eff = Plain(w), Plain(h), Plain(eff)
	local ui = UIParent and Plain(UIParent:GetEffectiveScale())
	if not (ok and w and h and eff and ui and ui > 0 and w > 0 and h > 0) then return nil end
	local rel = eff / ui
	-- Die Breite trägt die Größe: Höhe und Form eines Addon-Fensters (ohne Porträt, flach) passen
	-- nicht zum Blizzard-Bauplan, die Breite liest man auf dem Bildschirm als „so groß“.
	return {
		version = GEOMETRY_VERSION, scale = w * rel / BASE_W, w = w * rel, h = h * rel,
		name = root.GetName and Plain(root:GetName()) or nil,
	}
end

-- Gemerkte Maße (SavedVariables, alle Charaktere). Alte Abbilder (Version 2) werden verworfen.
function UnitFramePreview.GetGeometry(unit)
	local store = Imbue.db and Imbue.db.global.unitFrames
	local geo = store and store[unit]
	if type(geo) ~= "table" then return nil end
	if geo.version ~= GEOMETRY_VERSION then store[unit] = nil return nil end
	return geo
end

local function SaveGeometry(unit, geo)
	if not Imbue.db then return end
	Imbue.db.global.unitFrames = Imbue.db.global.unitFrames or {}
	Imbue.db.global.unitFrames[unit] = geo
end

-- Misst das Frame jetzt (wenn es zu sehen ist) und merkt die Maße. Ohne Ziel kein Zielfenster:
-- dann gelten die zuletzt gemerkten Maße.
function UnitFramePreview.Capture(unit)
	if unit == "target" and not (UnitExists and UnitExists("target")) then return UnitFramePreview.GetGeometry(unit) end
	if UnitFramePreview.IsDead(unit) then return UnitFramePreview.GetGeometry(unit) end
	local ok, geo = pcall(UnitFramePreview.Measure, unit)
	if ok and geo then
		SaveGeometry(unit, geo)
		Imbue:Debug("Preview:", unit, "frame measured", tostring(geo.name), ("%.0fx%.0f scale %.2f"):format(geo.w, geo.h, geo.scale))
		return geo
	end
	return UnitFramePreview.GetGeometry(unit)
end

local function PowerColor(unit)
	if unit == "target" then return 0, 0, 1 end
	local ok, _, token = pcall(UnitPowerType, unit)
	local color = ok and token and PowerBarColor and PowerBarColor[token]
	if color then return color.r, color.g, color.b end
	return 1, 1, 0 -- Energie
end

-- Fertige Attrappe eines Unit-Frames: frame:Refresh() setzt Größe und Inhalt neu,
-- frame.k = Skalierung (Vorschau-Pixel je Pixel des Blizzard-Frames), frame.health/.mana
-- (StatusBars), frame.portrait (Textur), frame.geometry (übernommene Maße oder nil).
-- opts: caption, values ({ health, power }), portrait (Einheit für das Porträt; Standard: Ziel,
-- sonst du selbst).
function UnitFramePreview.New(parent, unit, opts)
	opts = opts or {}
	local layout = LAYOUTS[unit] or LAYOUTS.player
	local corner, dir = layout.corner, layout.dir
	-- Außen ein unskaliertes Frame (Lage, Beschriftung, Größe = Bildschirmgröße), innen der
	-- skalierte Körper mit Blizzards Maßen. So bleiben Offsets und Beschriftung unabhängig von k.
	local outer = CreateFrame("Frame", nil, parent)
	outer:SetSize(BASE_W, BASE_H)
	outer.unit, outer.k = unit, 1
	local f = CreateFrame("Frame", nil, outer)
	f:SetSize(BASE_W, BASE_H)
	f:SetPoint("CENTER")
	outer.body = f

	local portrait = f:CreateTexture(nil, "BACKGROUND", nil, 1)
	portrait:SetSize(64, 64)
	portrait:SetPoint(corner, f, corner, 42 * dir, -12)
	outer.portrait = portrait

	-- Dunkler Grund hinter Name und Balken wie Blizzards Frame-Hintergrund.
	local back = f:CreateTexture(nil, "BACKGROUND")
	back:SetColorTexture(0, 0, 0, 0.5)
	back:SetSize(119, layout.nameBg and 23 or 41)
	back:SetPoint(corner, f, corner, 106 * dir, layout.nameBg and -41 or -22)

	if layout.nameBg then
		local nameBg = f:CreateTexture(nil, "BORDER")
		nameBg:SetTexture(NAME_BG_FILE)
		nameBg:SetSize(119, 19)
		nameBg:SetPoint(corner, f, corner, 106 * dir, -22)
		nameBg:SetVertexColor(1, 0, 0) -- feindlich
	end

	local function Bar(y)
		local bar = CreateFrame("StatusBar", nil, f)
		bar:SetSize(119, 12)
		bar:SetPoint(corner, f, corner, 106 * dir, y)
		bar:SetStatusBarTexture(BAR_FILE)
		bar:SetMinMaxValues(0, 1)
		bar:SetFrameLevel(f:GetFrameLevel() + 1)
		return bar
	end
	outer.health = Bar(-41)
	outer.health:SetStatusBarColor(0, 1, 0)
	outer.mana = Bar(-52)

	-- Rahmen liegt wie bei Blizzard über den Balken (eigener Frame, höhere Ebene).
	local art = CreateFrame("Frame", nil, f)
	art:SetAllPoints()
	art:SetFrameLevel(f:GetFrameLevel() + 10)
	outer.art = art
	local border = art:CreateTexture(nil, "BORDER")
	ApplyFrameArt(border, layout)
	border:SetAllPoints()
	outer.border = border
	outer.name = art:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	outer.name:SetPoint("CENTER", f, "CENTER", layout.nameX, 19)
	outer.level = art:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	outer.level:SetPoint("CENTER", f, "CENTER", layout.levelX, -16)

	if opts.caption then
		outer.caption = Caption(outer, opts.caption)
		outer.caption:SetPoint("TOP", outer, "BOTTOM", 0, -2)
	end

	-- Kombopunkte am Spielerfenster: Lage wie ComboPoints:GetPlayerFrameAnchor am Classic-Frame
	-- (Mitte des Lebensbalkens, 15 px über der Unterkante), in Pixeln der Attrappe.
	outer.anchor = { "TOP", "BOTTOM", dir * (106 + 119 / 2 - BASE_W / 2), 15 }

	outer.SetPortraitUnit = function(self, portraitUnit)
		self.portrait:SetTexCoord(0, 1, 0, 1)
		if SetPortraitTexture then pcall(SetPortraitTexture, self.portrait, portraitUnit) end
	end

	outer.Refresh = function(self)
		local geo = UnitFramePreview.Capture(unit)
		local k = geo and geo.scale or 1
		k = math.max(MIN_SCALE, math.min(MAX_SCALE, k))
		self.geometry, self.k = geo, k
		self.body:SetScale(k)
		ApplyFrameArt(self.border, layout)
		self:SetSize(BASE_W * k, BASE_H * k)
		local values = opts.values or UnitFramePreview.VALUES[unit] or UnitFramePreview.VALUES.player
		self.health:SetValue(values.health)
		self.mana:SetValue(values.power)
		self.mana:SetStatusBarColor(PowerColor(unit))
		if unit == "target" then
			self.name:SetText(L["PREVIEW_ENEMY"])
			self.level:SetText("60")
		else
			self.name:SetText(UnitName and UnitName("player") or "")
			self.level:SetText(UnitLevel and tostring(UnitLevel("player") or "") or "")
		end
		local portraitUnit = opts.portrait
		if portraitUnit == nil then portraitUnit = (unit ~= "target" or (UnitExists and UnitExists("target"))) and unit or "player" end
		if portraitUnit then self:SetPortraitUnit(portraitUnit) end
		Imbue:Debug("Preview:", unit, "dummy scale", ("%.2f"):format(k), "from", geo and tostring(geo.name) or "default")
		return true
	end
	outer:Hide()
	return outer
end

-- Zielfenster der Kontrolleffekte-Vorschau: Attrappe plus Uhr-Wischer, Restzeit, Ring und CC-Leiste.
local function CreateTargetFrame(parent)
	local tf = UnitFramePreview.New(parent, "target", { caption = L["Target frame"], portrait = false })
	tf.PlaceTime = PlaceTime
	local portrait = tf.portrait
	pcall(RoundMask, portrait)

	-- Porträt: Uhr-Wischer, Restzeit und grüner Ring wie im Modul.
	local body = tf.body
	local pf = CreateFrame("Frame", nil, body)
	pf:SetAllPoints(portrait)
	pf:SetFrameLevel(body:GetFrameLevel() + 5)
	tf.portraitFrame = pf
	local cooldown = CreateFrame("Cooldown", nil, pf, "CooldownFrameTemplate")
	cooldown:SetAllPoints()
	pcall(cooldown.SetSwipeTexture, cooldown, PORTRAIT_MASK)
	pcall(cooldown.SetSwipeColor, cooldown, 0, 0, 0, 0.6)
	pcall(cooldown.SetDrawEdge, cooldown, false)
	pcall(cooldown.SetDrawBling, cooldown, false)
	pcall(cooldown.SetHideCountdownNumbers, cooldown, true)
	tf.cooldown = cooldown

	-- Effekt-Symbol als eigene, rund maskierte Textur im Porträt-Frame (ragte sonst eckig über den Ring).
	local ccIcon = pf:CreateTexture(nil, "BACKGROUND")
	ccIcon:SetAllPoints(pf)
	ccIcon:Hide()
	pcall(RoundMask, ccIcon)
	tf.ccIcon = ccIcon

	local ring = CreateFrame("Frame", nil, pf)
	ring:SetAllPoints()
	ring:SetAlpha(0)
	ring.dots = {}
	for i = 1, 36 do
		local dot = ring:CreateTexture(nil, "OVERLAY")
		dot:SetColorTexture(0.37, 0.95, 0.45, 1)
		ring.dots[i] = dot
	end
	local flash = ring:CreateAnimationGroup()
	local fadeIn = flash:CreateAnimation("Alpha")
	fadeIn:SetFromAlpha(0) fadeIn:SetToAlpha(1) fadeIn:SetDuration(0.12) fadeIn:SetOrder(1)
	local fadeOut = flash:CreateAnimation("Alpha")
	fadeOut:SetFromAlpha(1) fadeOut:SetToAlpha(0) fadeOut:SetDuration(0.45) fadeOut:SetOrder(2)
	flash:SetScript("OnFinished", function() ring:SetAlpha(0) end)
	ring.flash = flash
	local cc = Module("CrowdControl")
	if cc and cc.LayoutPreviewRing then cc.LayoutPreviewRing(ring, 64) end
	tf.ring = ring

	local top = CreateFrame("Frame", nil, body)
	top:SetAllPoints(portrait)
	top:SetFrameLevel(body:GetFrameLevel() + 12)
	tf.top = top
	local time = top:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	time:SetPoint("CENTER")
	time:SetTextColor(1, 1, 1)
	tf.timeFont = time:GetFont()
	tf.time = time
	PlaceTime(tf, portrait, 64)

	-- Wie im Spiel liegt die CC-Leiste unter dem Rahmen (art, +10) über dem Energiebalken.
	if cc and cc.CreatePreviewBar then tf.overlay = cc:CreatePreviewBar(body, false) end
	return tf
end

-- Normales Porträt (dein Ziel, sonst du selbst) statt Effekt-Symbol.
local function DefaultPortrait(tf)
	if tf.ccIcon then tf.ccIcon:Hide() end
	tf:SetPortraitUnit(UnitExists and UnitExists("target") and "target" or "player")
end

-- Füllung des Energiebalkens aus-/einblenden (wie im Spiel, solange die CC-Leiste läuft).
local function SetManaFill(tf, alpha)
	tf.mana:GetStatusBarTexture():SetAlpha(alpha)
end

local function CreatePlayerStage(parent)
	return UnitFramePreview.New(parent, "player", { caption = L["Player frame"] })
end

-- Aktionsknopf ---------------------------------------------------------------

local function CreateButton(parent, caption)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(36, 36)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	button.icon = icon
	local normal = button:CreateTexture(nil, "OVERLAY")
	normal:SetTexture(QUICKSLOT)
	normal:SetSize(66, 66)
	normal:SetPoint("CENTER", 0, -1)
	local glow = button:CreateTexture(nil, "OVERLAY", nil, 1)
	glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	glow:SetBlendMode("ADD")
	glow:SetAllPoints()
	glow:Hide()
	button.glow = glow
	local time = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	time:SetPoint("BOTTOM", button, "BOTTOM", 0, 2)
	button.time = time
	button.caption = Caption(button, caption)
	button.caption:SetPoint("TOP", button, "BOTTOM", 0, -8)
	return button
end

-- Szenen ---------------------------------------------------------------------

local scenes = {}

scenes.cc = {
	Start = function(self)
		local cc = Module("CrowdControl")
		if not cc then return end
		local settings = cc:GetSettings()
		local group = cc.previewGroup or "stun"
		local spellId = cc.PREVIEW_SPELL[group] or 1833
		local icon = SpellIcon(spellId)
		local now = GetTime()
		local control = { group = group, own = true, icon = icon, duration = EFFECT_SECONDS, expiration = now + EFFECT_SECONDS }
		local active = settings.enabled and settings.groups[group] and settings.groups[group].enabled

		local plate = self.plate
		LayoutPlate(plate)
		if active then
			cc:ApplyPreviewBar(self.plateBar, plate.health, control, false)
			PlaceAuras(plate, math.max(2, plate.health:GetHeight() / 2) + 1)
		else
			cc:ApplyPreviewBar(self.plateBar, plate.health, nil)
			PlaceAuras(plate, 0)
		end

		local tf = self.target
		scenes.cc.Layout(self, self.frame:GetWidth())
		local onTarget = active and settings.targetFrame
		tf:SetAlpha(settings.targetFrame and 1 or 0.35)
		if tf.overlay then
			cc:ApplyPreviewBar(tf.overlay, tf.mana, onTarget and control or nil, true)
		end
		SetManaFill(tf, onTarget and 0 or 1)
		if onTarget and settings.portrait and tf.portrait then
			-- Wie im Modul: rundes Symbol, wo der Client SetPortraitToTexture kennt, sonst die
			-- Textur direkt (0.1.62: ohne SetPortraitToTexture blieb das Porträt ohne Symbol und Uhr).
			tf.ccIcon:SetTexture(icon)
			tf.ccIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			tf.ccIcon:Show()
			tf.cooldown:SetCooldown(now, SPELL_COOLDOWN)
			tf.time:Show()
			self.portraitSwapped = true
		else
			DefaultPortrait(tf)
			tf.time:Hide()
			self.portraitSwapped = false
		end
		self.button.icon:SetTexture(icon)
		Imbue:Debug("Preview: cc start", group, "active", tostring(active), "targetFrame", tostring(onTarget), "portrait", tostring(self.portraitSwapped))
		self.effectEnd = now + EFFECT_SECONDS
		self.cycleEnd = now + EFFECT_SECONDS + PAUSE_SECONDS
		-- Auch an den echten Frames im Spiel (Zielfenster, Namensschild des Ziels).
		pcall(cc.SetLiveControl, cc, active and control or nil)
	end,
	Tick = function(self, now)
		if self.effectEnd and now < self.effectEnd then
			if self.portraitSwapped then self.target.time:SetFormattedText("%.1f", self.effectEnd - now) end
		elseif self.effectEnd then
			-- Effekt vorbei: normales Porträt und Manabalken kommen zurück.
			self.effectEnd = nil
			local tf = self.target
			DefaultPortrait(tf)
			pcall(tf.cooldown.Clear, tf.cooldown)
			tf.time:Hide()
			SetManaFill(tf, 1)
			PlaceAuras(self.plate, 0)
			local cc = Module("CrowdControl")
			if cc and cc.SetLiveControl then pcall(cc.SetLiveControl, cc, nil) end
		end
		if now >= (self.cycleEnd or 0) then scenes.cc.Start(self) end
	end,
	-- Svens Vorgabe: Zielfenster genau in der Mitte, Namensschild mittig im linken Rest,
	-- Aktionsknopf mittig im rechten Rest.
	Layout = function(self, width)
		width = (type(width) == "number" and width > 0) and width or 600
		local side = (width - math.max(232, self.target:GetWidth() or 232)) / 2
		self.target:ClearAllPoints()
		self.target:SetPoint("CENTER", self.frame, "CENTER", 0, 8)
		self.plate:ClearAllPoints()
		self.plate:SetPoint("CENTER", self.frame, "LEFT", side / 2, 0)
		self.button:ClearAllPoints()
		self.button:SetPoint("CENTER", self.frame, "RIGHT", -side / 2, 8)
	end,
}

local function ComboOnPlayer()
	local combo = Module("ComboPoints")
	return combo and combo.IsOnPlayerFrame and combo:IsOnPlayerFrame()
end

-- Gemeinsamer Takt (ComboPoints.previewState): beide Vorschauen und die echten Frames zeigen
-- dieselben Punkte. Knöpfe 0–5 bzw. Anhalten setzen hold, sonst zählt die Animation 0..5.
local function ComboClock(combo, now)
	local state = combo.previewState
	if not state then return 0 end
	if state.hold then
		state.points = state.hold
	elseif now >= (state.nextStep or 0) then
		state.points = ((state.points or 0) + 1) % 6
		state.nextStep = now + (state.points == 5 and COMBO_HOLD or COMBO_STEP)
	end
	if combo.SetLivePoints and combo.livePoints ~= state.points then pcall(combo.SetLivePoints, combo, state.points) end
	return state.points
end

local function ComboPips(self, combo)
	if not self.pips then self.pips = combo:CreatePreview(self.frame) end
	return self.pips
end

-- Punkte am Namensschild per Ziehen verschieben: senkrechte Mausbewegung = Abstand in Pixeln.
-- Zustand am Widget (self.drag), nicht am Frame.
local function CursorY(self)
	local _, y = GetCursorPosition()
	return (y or 0) / (self.frame:GetEffectiveScale() or 1)
end

local function DragValue(self)
	local drag = self.drag
	return drag.start + CursorY(self) - drag.from
end

local function EnableDrag(self, pips)
	if self.dragReady == pips then return end
	self.dragReady = pips
	pips:EnableMouse(true)
	pips:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then return end
		self.drag = { from = CursorY(self), start = Imbue.db.profile.comboPoints.offsetY or 0 }
	end)
	pips:SetScript("OnMouseUp", function()
		if not self.drag then return end
		local value = DragValue(self)
		self.drag = nil
		Module("ComboPoints"):SetOffsetFromDrag(value, true)
	end)
end

local function DragTick(self, combo)
	if not self.drag then return end
	local value = DragValue(self)
	if math.floor(value + 0.5) ~= Imbue.db.profile.comboPoints.offsetY then combo:SetOffsetFromDrag(value, false) end
end

-- Eine Vorschau über beiden Spalten (Svens Vorgabe): links das Spielerfenster mit den Punkten
-- darunter (auch wenn die Option aus ist, dann ohne Punkte), rechts das Namensschild, dessen
-- Punkte sich ziehen lassen.
scenes.combo = {
	Start = function(self)
		self.player:Refresh()
		self.player:Show()
		self.onPlayer = ComboOnPlayer() and true or false
		self.plate:Show()
		scenes.combo.Layout(self, self.frame:GetWidth())
		LayoutPlate(self.plate)
		PlaceAuras(self.plate, 0)
		self.shown, self.shownOffset = nil, nil
	end,
	Tick = function(self, now)
		local combo = Module("ComboPoints")
		if not (combo and combo.ShowPreview) then return end
		local points = ComboClock(combo, now)
		DragTick(self, combo)
		local offset = Imbue.db.profile.comboPoints.offsetY
		if self.shown == points and self.shownOffset == offset then return end
		if points == 0 and self.shown ~= 0 then LayoutPlate(self.plate) end -- Spieleinstellungen können sich geändert haben
		self.shown, self.shownOffset = points, offset
		local pips = ComboPips(self, combo)
		EnableDrag(self, pips)
		combo:ShowPreview(pips, self.plate.health, points)
		if not self.playerPips then self.playerPips = combo:CreatePreview(self.frame) end
		if self.onPlayer then
			local stage, a = self.player, self.player.anchor
			self.playerPips:SetFrameLevel(stage.body:GetFrameLevel() + 15)
			combo:ShowPreviewOnPlayer(self.playerPips, stage.body, a[1], a[2], a[3], a[4], stage.k, points)
		else
			self.playerPips:Hide()
		end
	end,
	Layout = function(self, width)
		width = tonumber(width) or 600
		if width <= 0 then width = 600 end
		-- Mitte der linken bzw. rechten Hälfte, passend zu den Spalten darunter.
		self.player:ClearAllPoints()
		self.player:SetPoint("CENTER", self.frame, "CENTER", -width / 4, 22)
		self.plate:ClearAllPoints()
		self.plate:SetPoint("CENTER", self.frame, "CENTER", width / 4, 0)
	end,
}

-- Ablauf der Waffen-Vorschau (Sven): kein Gift vorhanden → Gift vorhanden → aufgelegt (Restzeit
-- läuft im Zeitraffer, bei wenig Restzeit Warnung) → abgelaufen. Zeiten in Sekunden ab Zyklusbeginn.
local WEAPON_PHASES = {
	{ key = "none", from = 0, to = 2.5, text = "PREVIEW_WEAPON_NONE" },
	{ key = "stock", from = 2.5, to = 5, text = "PREVIEW_WEAPON_STOCK" },
	{ key = "applied", from = 5, to = 12, text = "PREVIEW_WEAPON_APPLIED" },
	{ key = "expired", from = 12, to = 14.5, text = "PREVIEW_WEAPON_EXPIRED" },
}
local WEAPON_CYCLE, WEAPON_DURATION = 14.5, 30 * 60

local function WeaponIcon(weapons, db, hand)
	local entry = weapons.Effective and weapons.Effective(hand)
	if entry then return weapons.ItemIcon(entry.items[#entry.items]) end
	return weapons.ItemIcon(weapons.STONES.sharp[#weapons.STONES.sharp])
end

scenes.weapons = {
	Start = function(self)
		self.cycleStart = GetTime()
		self.weaponPhase = nil
		scenes.weapons.Tick(self, self.cycleStart)
	end,
	Tick = function(self, now)
		local weapons = Module("Weapons")
		if not (weapons and weapons.Paint and self.hands.mainHand.pulse) then return end
		local db = weapons.db()
		-- Abstand-Regler sofort sichtbar machen.
		if weapons.CurrentGap and weapons.CurrentGap() ~= self.weaponGap then scenes.weapons.Layout(self) end
		local t = (now - (self.cycleStart or now)) % WEAPON_CYCLE
		local phase = WEAPON_PHASES[1]
		for _, p in ipairs(WEAPON_PHASES) do
			if t >= p.from and t < p.to then phase = p end
		end
		if phase ~= self.weaponPhase then
			self.weaponPhase = phase
			self.weaponState:SetText(L[phase.text])
		end
		local remaining, low
		if phase.key == "applied" then
			-- Volle Dauer im Zeitraffer bis 0; das letzte Stück langsamer, damit die Warnung zu sehen ist.
			local f = (t - phase.from) / (phase.to - phase.from)
			local warn = (db.warnSeconds or 300)
			if f < 0.55 then
				remaining = WEAPON_DURATION - (WEAPON_DURATION - warn) * (f / 0.55)
			else
				remaining = warn * (1 - (f - 0.55) / 0.45)
			end
			remaining = math.max(1, remaining)
			low = remaining <= warn
		end
		local count = (phase.key == "none" and 0) or (phase.key == "stock" and 12) or 11
		for hand, button in pairs(self.hands) do
			weapons.Paint(button, {
				icon = WeaponIcon(weapons, db, hand),
				usable = count > 0,
				count = count,
				countable = true,
				remaining = remaining,
				poisoned = remaining ~= nil,
				low = low,
				-- Aufladungen sinken mit der Zeit; sie ersetzen den Vorrat, solange das Gift aufliegt.
				charges = remaining and math.max(1, math.floor(40 * remaining / WEAPON_DURATION + 0.5)) or nil,
			})
			button:SetAlpha(db.showButtons and 1 or 0.3)
		end
	end,
	Layout = function(self)
		local w = self.hands.mainHand:GetWidth()
		local weapons = Module("Weapons")
		local gap = weapons and weapons.CurrentGap and weapons.CurrentGap() or 6
		self.weaponGap = gap
		self.hands.mainHand:ClearAllPoints()
		self.hands.mainHand:SetPoint("CENTER", self.frame, "CENTER", -(w + gap) / 2, 14)
		self.hands.offHand:ClearAllPoints()
		self.hands.offHand:SetPoint("CENTER", self.frame, "CENTER", (w + gap) / 2, 14)
		self.weaponState:ClearAllPoints()
		self.weaponState:SetPoint("TOP", self.frame, "CENTER", 0, 14 - w / 2 - 30)
	end,
}

-- Schleichen: Spielerfenster-Attrappe wechselt zwischen normal und schleichend. Mit der Option
-- „Schleichen im Porträt“ zeigt das Porträt dann das Schleichen-Symbol, wie im Spiel.
local STEALTH_PHASE, STEALTH_CYCLE = 2.5, 8.5 -- Schleichen-Phase = zwei langsame Rauchdurchläufe

scenes.stealth = {
	Start = function(self)
		local pf = self.player
		pf:Refresh()
		if not pf.stealthIcon then
			-- Eigene runde Textur über dem Porträt der Attrappe (Ebene wie das Porträt, darüber).
			local icon = pf.body:CreateTexture(nil, "BACKGROUND", nil, 2)
			icon:SetAllPoints(pf.portrait)
			icon:SetTexture(SpellIcon(1856)) -- Verschwinden, wie im Spiel
			RoundMask(icon)
			icon:Hide()
			pf.stealthIcon = icon
			-- Rauch wie im Spiel: über dem Porträt, unter dem Rahmen (pf.art liegt höher).
			local smoke = pf.body:CreateTexture(nil, "BACKGROUND", nil, 3)
			smoke:SetPoint("CENTER", pf.portrait, "CENTER")
			local stealth = Module("Stealth")
			PortraitMask(smoke, pf.portrait)
			smoke:Hide()
			pf.smoke = smoke
			-- Zweite Lage für die weiche Überblendung (Stealth.SmokeBlend).
			local smoke2 = pf.body:CreateTexture(nil, "BACKGROUND", nil, 3)
			smoke2:SetPoint("CENTER", pf.portrait, "CENTER")
			PortraitMask(smoke2, pf.portrait)
			smoke2:Hide()
			pf.smoke2 = smoke2
		end
		-- Abklingzeit-Uhr wie im Spiel, über dem Rahmen der Attrappe (art liegt bei +10).
		local stealthModule = Module("Stealth")
		if not pf.cdClock and stealthModule and stealthModule.CreateCooldownClock then
			local clock = stealthModule.CreateCooldownClock(pf.body)
			clock:SetAllPoints(pf.portrait)
			-- Wie im Spiel: Uhr über dem Porträt, unter dem Rahmen der Attrappe (art +10), Zahl darüber.
			clock:SetLevels(pf.body:GetFrameLevel() + 8, pf.body:GetFrameLevel() + 12)
			clock:SetSize2(64)
			pf.cdClock = clock
		end
		if pf.cdClock then pf.cdClock:Hide() end
		self.cycleStart = GetTime()
		self.stealthPhase = nil
		scenes.stealth.Layout(self, self.frame:GetWidth())
		scenes.stealth.Tick(self, self.cycleStart)
	end,
	Tick = function(self, now)
		local stealth = Module("Stealth")
		local pf = self.player
		if not (stealth and pf.stealthIcon) then return end
		local opts = Imbue.db.profile.stealth
		local stealthed = ((now - (self.cycleStart or now)) % STEALTH_CYCLE) >= STEALTH_PHASE
		local active = stealthed and opts.enabled and opts.portraitIcon
		local style = opts.portraitStyle or "smoke"
		pf:SetAlpha((opts.enabled and (opts.portraitIcon or opts.portraitClick or opts.portraitGray)) and 1 or 0.35)
		pf.stealthIcon:SetShown(active and style ~= "smoke" or false)
		pf.portrait:SetDesaturated(stealthed and opts.enabled and opts.portraitGray and true or false)
		pf.stealthIcon:SetDesaturated(stealthed and opts.enabled and opts.portraitGray and true or false)
		local showSmoke = active and style ~= "icon" and stealth.SmokeBlend
		pf.smoke:SetShown(showSmoke and true or false)
		pf.smoke2:SetShown(showSmoke and true or false)
		if showSmoke then
			stealth.SmokeBlend(pf.smoke, pf.smoke2, now - (self.cycleStart or now) - STEALTH_PHASE, pf.portrait)
		end
		if stealthed ~= self.stealthPhase then
			self.stealthPhase = stealthed
			-- Nicht im Schleichen = gerade verlassen: die Uhr läuft über die ganze Phase ab.
			if pf.cdClock then
				if not stealthed and opts.enabled and opts.portraitCooldown then
					local phaseStart = now - ((now - (self.cycleStart or now)) % STEALTH_CYCLE)
					pf.cdClock:Start(phaseStart, STEALTH_PHASE)
				else
					pf.cdClock:Hide()
				end
			end
			local text = L[stealthed and "PREVIEW_STEALTH_ON" or "PREVIEW_STEALTH_OFF"]
			if opts.enabled and opts.portraitClick then text = text .. "\n|cff9aa3ad" .. L["PREVIEW_STEALTH_CLICK"] .. "|r" end
			self.weaponState:SetText(text)
		end
	end,
	Layout = function(self)
		self.player:ClearAllPoints()
		self.player:SetPoint("CENTER", self.frame, "CENTER", 0, 18)
		self.weaponState:ClearAllPoints()
		self.weaponState:SetPoint("TOP", self.player, "BOTTOM", 0, -18)
	end,
}

-- Widget ---------------------------------------------------------------------

-- Live-Vorschau an den echten Frames beenden (Seite geschlossen oder gewechselt).
local function StopLive(mode)
	local cc, combo = Module("CrowdControl"), Module("ComboPoints")
	if mode ~= "cc" and cc and cc.SetLiveControl then pcall(cc.SetLiveControl, cc, nil) end
	local comboMode = mode == "combo"
	if not comboMode and combo and combo.SetLivePoints and combo.livePoints then pcall(combo.SetLivePoints, combo, nil) end
end

local function ShowScene(self)
	local mode = self.mode
	StopLive(mode)
	self.plate:SetShown(mode == "cc" or mode == "combo")
	self.player:SetShown(mode == "stealth")
	if mode == "cc" then self.target:Refresh() end
	self.target:SetShown(mode == "cc")
	self.button:SetShown(mode == "cc")
	self.hands.mainHand:SetShown(mode == "weapons")
	self.hands.offHand:SetShown(mode == "weapons")
	self.weaponState:SetShown(mode == "weapons" or mode == "stealth")
	if self.pips then self.pips:Hide() end
	if self.playerPips then self.playerPips:Hide() end
	if mode ~= "cc" then
		local cc = Module("CrowdControl")
		if cc and self.plateBar then cc:ApplyPreviewBar(self.plateBar, self.plate.health, nil) end
	end
	local scene = scenes[mode]
	if scene then
		scene.Layout(self, self.frame:GetWidth() or 600)
		scene.Start(self)
	end
end

local methods = {
	OnAcquire = function(self)
		self:SetHeight(HEIGHT)
		self:SetFullWidth(true)
		self.frame:Show()
		local cc = Module("CrowdControl")
		if cc then cc.previews[self] = true end
	end,
	OnRelease = function(self)
		local cc = Module("CrowdControl")
		if cc then cc.previews[self] = nil end
		self.mode = nil
		self.frame:Hide()
	end,
	OnWidthSet = function(self, width)
		local scene = scenes[self.mode]
		if scene then scene.Layout(self, width) end
	end,
	-- Name der description = Szene.
	SetText = function(self, text)
		self.mode = scenes[text] and text or "cc"
		ShowScene(self)
	end,
	SetFontObject = function() end,
	SetImage = function() end,
	SetImageSize = function() end,
	SetDisabled = function() end,
	-- Aufleuchten testen: Knopf und Porträt-Ring der Vorschau leuchten mit.
	Flash = function(self)
		if self.mode ~= "cc" then return end
		local cc = Module("CrowdControl")
		if not cc then return end
		local settings = cc:GetSettings()
		if settings.actionBarFlash then cc:FlashPreviewButton(self.button) end
		if settings.portraitFlash and settings.targetFrame and settings.portrait then
			local ring = self.target.ring
			ring:SetAlpha(1)
			ring.flash:Stop()
			ring.flash:Play()
		end
	end,
}

local function Constructor()
	local frame = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetHeight(HEIGHT)
	frame:Hide()
	CreateStage(frame)

	local widget = { frame = frame, type = Type }
	for name, fn in pairs(methods) do widget[name] = fn end

	widget.plate = CreatePlate(frame)
	local cc = Module("CrowdControl")
	if cc and cc.CreatePreviewBar then widget.plateBar = cc:CreatePreviewBar(widget.plate, true) end
	widget.target = CreateTargetFrame(frame)
	widget.player = CreatePlayerStage(frame)
	widget.button = CreateButton(frame, L["Action bar"])
	-- Waffenknöpfe der Vorschau = dieselben Aktionsknöpfe wie im Spiel (aus dem Waffenmodul).
	local weapons = Module("Weapons")
	local function HandButton(caption)
		local button = weapons and weapons.CreatePreviewButton and weapons:CreatePreviewButton(frame) or CreateButton(frame, caption)
		if not button.caption then
			button.caption = Caption(button, caption)
			button.caption:SetPoint("TOP", button, "BOTTOM", 0, -6)
		end
		return button
	end
	widget.hands = { mainHand = HandButton(L["Main hand"]), offHand = HandButton(L["Off hand"]) }
	widget.weaponState = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	widget.weaponState:Hide()

	frame:SetScript("OnUpdate", function()
		local scene = scenes[widget.mode]
		if scene then scene.Tick(widget, GetTime()) end
	end)
	frame:SetScript("OnHide", function()
		-- Beim Verlassen der Seite keine hängenden Effekte zurücklassen.
		widget.effectEnd, widget.cycleEnd, widget.drag = nil, nil, nil
		StopLive()
	end)
	frame:SetScript("OnShow", function()
		if widget.mode then ShowScene(widget) end
	end)

	return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)

-- Spalten ----------------------------------------------------------------------

-- Zwei Spalten (Svens Vorgabe für die Kombopunkte): AceConfigDialog legt Inline-Gruppen immer
-- über die volle Breite. Ein unsichtbares ImbueColumn als erster Eintrag einer Inline-Gruppe setzt
-- die Gruppe beim Einhängen auf halbe Breite, so stehen zwei Gruppen nebeneinander.
-- AceGUI:Release setzt width/relWidth der Gruppe beim Freigeben wieder zurück.
do
	local ColumnType, ColumnVersion = "ImbueColumn", 1
	local function ColumnConstructor()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetHeight(1)
		frame:Hide()
		local widget = { frame = frame, type = ColumnType }
		widget.OnAcquire = function(self) self:SetHeight(1); self:SetFullWidth(true); self.frame:Show() end
		widget.OnRelease = function(self)
			self.frame:Hide()
			local group = self.group
			self.group = nil
			if not group then return end
			-- Gruppen werden wiederverwendet: eigene Höhenregel wieder entfernen.
			if group.imbueLayoutFinished then
				group.LayoutFinished = group.imbueLayoutFinished
				group.imbueLayoutFinished = nil
			end
			local list = group.imbueColumns
			group.imbueColumns = nil
			if list then
				for i = #list, 1, -1 do
					if list[i] == group then table.remove(list, i) end
				end
			end
		end
		widget.SetText = function() end
		widget.SetFontObject = function() end
		widget.SetImage = function() end
		widget.SetImageSize = function() end
		widget.SetJustifyH = function() end
		widget.SetJustifyV = function() end
		widget.SetDisabled = function() end
		widget.SetParent = function(self, parent)
			AceGUI.WidgetBase.SetParent(self, parent)
			if parent and parent.type == "InlineGroup" then
				parent.width = "relative"
				parent.relWidth = 0.5
				self.group = parent
				-- Gleich hoch (Svens Vorgabe): AceGUIs Flow-Layout richtet Nachbarn an ihrer Mitte aus,
				-- verschieden hohe Spalten begannen darum auf verschiedener Höhe. Alle Spalten eines
				-- Containers bekommen die Höhe der höchsten; dann beginnen und enden sie gleich.
				local outer = parent.parent
				if outer and not parent.imbueLayoutFinished then
					outer.imbueColumnList = outer.imbueColumnList or {}
					local list = outer.imbueColumnList
					list[#list + 1] = parent
					parent.imbueColumns = list
					parent.imbueLayoutFinished = parent.LayoutFinished
					parent.LayoutFinished = function(group, width, height)
						group.imbueLayoutFinished(group, width, height)
						group.imbueNatural = group.frame.height or group.frame:GetHeight()
						local tallest = 0
						for _, other in ipairs(group.imbueColumns or {}) do
							tallest = math.max(tallest, other.imbueNatural or 0)
						end
						for _, other in ipairs(group.imbueColumns or {}) do
							if (other.frame.height or 0) ~= tallest and tallest > 0 then other:SetHeight(tallest) end
						end
					end
				end
			end
		end
		return AceGUI:RegisterAsWidget(widget)
	end
	AceGUI:RegisterWidgetType(ColumnType, ColumnConstructor, ColumnVersion)
end

-- Maße des Zielfensters merken (die Vorschau übernimmt die Größe auch ohne Ziel). Bei jedem
-- Zielwechsel außerhalb des Kampfs, kurz verzögert (Addons bauen ihre Frames nach dem Wechsel
-- um), höchstens alle 5 Sekunden.
do
	local watcher = CreateFrame("Frame")
	local lastCapture, pending = 0, false
	pcall(watcher.RegisterEvent, watcher, "PLAYER_TARGET_CHANGED")
	watcher:SetScript("OnEvent", function()
		if pending or not (UnitExists and UnitExists("target")) then return end
		if InCombatLockdown and InCombatLockdown() then return end
		local now = GetTime()
		if now - lastCapture < 5 then return end
		pending = true
		local function capture()
			pending = false
			if InCombatLockdown and InCombatLockdown() then return end
			lastCapture = GetTime()
			UnitFramePreview.Capture("target")
		end
		if C_Timer and C_Timer.After then C_Timer.After(0.3, capture) else capture() end
	end)
end
