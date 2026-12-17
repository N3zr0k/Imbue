local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- AceGUI-Widgets der Optionsseite Taschendiebstahl: Vorschau des Statistikfensters, Spalten.
local PickPocket = Imbue:GetModule("PickPocket")
local db = PickPocket.db
local UI = PickPocket.UI
local TEMPLATE, COLOR, Font = UI.TEMPLATE, UI.COLOR, UI.Font
local BuildFace, DrawFace = UI.BuildFace, UI.DrawFace

local AceGUI = LibStub("AceGUI-3.0", true)

-- Vorschau des Statistikfensters im Block „Statistikfenster“ der Optionen (Svens Wunsch 2026-12-07).
-- Zieht bei Häkchen und Reglern sofort mit; Werte sind die der laufenden Sitzung.
PickPocket.previews = {}

function PickPocket:UpdatePreviews()
	for widget in pairs(self.previews) do widget:Draw() end
end

if AceGUI then
	local Type, Version = "ImbuePickPocketPreview", 1
	local HEIGHT = 180

	local methods = {
		OnAcquire = function(self)
			self:SetFullWidth(true)
			self.frame:SetHeight(HEIGHT)
			PickPocket.previews[self] = true
		end,
		OnRelease = function(self) PickPocket.previews[self] = nil end,
		Draw = function(self)
			local opts = db()
			local on = opts.window
			self.face:SetShown(on)
			self.off:SetShown(not on)
			if not on then return end
			-- Größe wie im Spiel (DrawFace setzt die Skalierung); Mitte der Bühne.
			DrawFace(self.face, opts, PickPocket:GetStats("session"))
			-- Passt das Fenster bei großer Einstellung nicht in die Spalte, wird es verkleinert gezeigt.
			local scale = opts.scale or 1
			local w, h = self.stage:GetWidth() - 8, self.stage:GetHeight() - 8
			local fw, fh = self.face:GetWidth() * scale, self.face:GetHeight() * scale
			if w > 0 and h > 0 and fw > 0 and fh > 0 then
				self.face:SetScale(scale * math.min(1, w / fw, h / fh))
			end
			self.face:ClearAllPoints()
			self.face:SetPoint("CENTER", self.stage, "CENTER", 0, 0)
		end,
		SetText = function(self) self:Draw() end,
		OnWidthSet = function(self) self:Draw() end,
		SetFontObject = function() end,
		SetImage = function() end,
		SetImageSize = function() end,
		SetDisabled = function() end,
	}

	local function Constructor()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:Hide()
		local caption = Font(frame, "GameFontHighlightSmall", COLOR.muted)
		caption:SetPoint("TOPLEFT", 2, -2)
		caption:SetText(L["Preview"])
		-- Bühne: dunkle Fläche wie die Spielwelt, damit Deckkraft und Rahmen sichtbar werden.
		local stage = CreateFrame("Frame", nil, frame)
		stage:SetPoint("TOPLEFT", 0, -16)
		stage:SetPoint("BOTTOMRIGHT", 0, 0)
		if stage.SetClipsChildren then stage:SetClipsChildren(true) end
		local bg = stage:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.18, 0.22, 0.14, 1)
		local face = CreateFrame("Frame", nil, stage, TEMPLATE)
		BuildFace(face)
		local off = Font(stage, "GameFontHighlight", COLOR.muted, "CENTER")
		off:SetPoint("CENTER")
		off:SetText(L["PP_PREVIEW_OFF"])
		local widget = { frame = frame, type = Type, stage = stage, face = face, off = off }
		for name, fn in pairs(methods) do widget[name] = fn end
		return AceGUI:RegisterAsWidget(widget)
	end

	AceGUI:RegisterWidgetType(Type, Constructor, Version)
end

-- Spalten im Block „Statistikfenster“ (Sven 2026-12-07: Häkchen untereinander, daneben Regler,
-- rechts Vorschau). AceConfigDialog legt Inline-Gruppen über die volle Breite; dieses unsichtbare
-- Widget als erster Eintrag setzt seine Gruppe auf die Breite aus dem Namen (z. B. "0.32") und
-- blendet ihren Rahmen aus, damit die drei Spalten wie ein Block wirken. Beim Freigeben zurück.
if AceGUI then
	local Type, Version = "ImbuePPColumn", 1

	local function Apply(self)
		local group = self.group
		if not group then return end
		group.width = "relative"
		group.relWidth = self.relWidth or 0.33
		local border = group.content and group.content:GetParent()
		if border and border.SetBackdropColor then
			border:SetBackdropColor(0, 0, 0, 0)
			border:SetBackdropBorderColor(0, 0, 0, 0)
			self.border = border
		end
	end

	local function Constructor()
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:SetHeight(1)
		frame:Hide()
		local widget = { frame = frame, type = Type }
		widget.OnAcquire = function(self) self:SetHeight(1); self:SetFullWidth(true); self.frame:Show() end
		widget.OnRelease = function(self)
			self.frame:Hide()
			-- Gruppen werden wiederverwendet: Rahmen wie bei AceGUIs InlineGroup zurücksetzen.
			if self.border then
				self.border:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
				self.border:SetBackdropBorderColor(0.4, 0.4, 0.4)
			end
			self.group, self.border, self.relWidth = nil, nil, nil
		end
		widget.SetText = function(self, text)
			self.relWidth = tonumber(text) or 0.33
			Apply(self)
		end
		widget.SetParent = function(self, parent)
			AceGUI.WidgetBase.SetParent(self, parent)
			if parent and parent.type == "InlineGroup" then
				self.group = parent
				Apply(self)
			end
		end
		for _, name in ipairs({ "SetFontObject", "SetImage", "SetImageSize", "SetJustifyH", "SetJustifyV", "SetDisabled" }) do
			widget[name] = function() end
		end
		return AceGUI:RegisterAsWidget(widget)
	end

	AceGUI:RegisterWidgetType(Type, Constructor, Version)
end
