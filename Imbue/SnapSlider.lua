-- AceGUI-Widgets „ImbueSlider“/„ImbueSnapSlider“: Blizzards Schieberegler aus dem Optionsmenü, wahlweise mit Rasterpunkten (Svens Wunsch für den
-- vertikalen Abstand der Kombopunkte). Rasterpunkte kommen über `arg = { snap = { ... } }` der
-- Option (AceConfigDialog reicht `arg` an SetCustomData weiter). Sie erscheinen als goldene
-- Markierungen auf der Leiste; beim Ziehen rastet der Regler in ihrer Nähe ein. Eingetippte Werte
-- bleiben unverändert.
local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua

local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
if not AceGUI then return end

local Type, Version = "ImbueSnapSlider", 3
local base = AceGUI.WidgetRegistry and AceGUI.WidgetRegistry["Slider"]
if not base then return end

-- Svens Vorgabe (0.1.61): Rasterpunkte nicht anzeigen, der Regler rastet nur ein.
local SHOW_TICKS = false

local function SnapRange(widget)
	local span = (widget.max or 100) - (widget.min or 0)
	return math.max(1, span * 0.02)
end

-- Nächster Rasterpunkt im Einrastbereich oder nil.
local function Snap(widget, value)
	if not (widget.snaps and type(value) == "number") then return nil end
	local range, best, bestDistance = SnapRange(widget), nil, nil
	for _, point in ipairs(widget.snaps) do
		local distance = math.abs(value - point)
		if distance <= range and (not bestDistance or distance < bestDistance) then
			best, bestDistance = point, distance
		end
	end
	return best
end

local function LayoutTicks(widget)
	local slider = widget.slider
	local ticks = widget.ticks
	for _, tick in ipairs(ticks) do tick:Hide() end
	if not SHOW_TICKS then return end
	local snaps = widget.snaps
	local min, max = widget.min, widget.max
	local width = slider:GetWidth()
	if not (snaps and min and max and max > min and type(width) == "number" and width > 0) then return end
	local thumb = slider:GetThumbTexture()
	local thumbWidth = thumb and thumb:GetWidth() or 0
	if type(thumbWidth) ~= "number" then thumbWidth = 0 end
	-- Die Mitte des Reglerknopfs läuft von thumb/2 bis Breite - thumb/2.
	local inner = width - thumbWidth
	for i, point in ipairs(snaps) do
		if point >= min and point <= max then
			local tick = ticks[i]
			if not tick then
				tick = slider:CreateTexture(nil, "ARTWORK", nil, -1)
				tick:SetColorTexture(1, 0.82, 0, 0.9)
				tick:SetSize(2, 11)
				ticks[i] = tick
			end
			tick:ClearAllPoints()
			tick:SetPoint("CENTER", slider, "LEFT", thumbWidth / 2 + (point - min) / (max - min) * inner, 0)
			tick:Show()
		end
	end
end

-- Rückfall ohne Blizzards Vorlage: AceGUI-Regler mit Rasterpunkten.
local function AceConstructor()
	local widget = base()
	widget.type = Type
	widget.ticks = {}

	local slider = widget.slider
	local onValueChanged = slider:GetScript("OnValueChanged")
	slider:SetScript("OnValueChanged", function(frame, value)
		if not frame.setup then
			local point = Snap(widget, value)
			if point and point ~= value then
				frame:SetValue(point) -- löst OnValueChanged erneut mit dem Rasterpunkt aus
				return
			end
		end
		onValueChanged(frame, value)
	end)
	slider:HookScript("OnSizeChanged", function() LayoutTicks(widget) end)

	local onAcquire = widget.OnAcquire
	widget.OnAcquire = function(self)
		self.snaps = nil
		onAcquire(self)
		LayoutTicks(self)
	end
	local setSliderValues = widget.SetSliderValues
	widget.SetSliderValues = function(self, ...)
		setSliderValues(self, ...)
		LayoutTicks(self)
	end
	widget.SetCustomData = function(self, data)
		self.snaps = type(data) == "table" and type(data.snap) == "table" and data.snap or nil
		LayoutTicks(self)
	end
	return widget
end



-- Blizzard-Regler (Svens Vorgabe: dieselben Schieberegler wie Blizzards Optionsmenü) ---------------
-- Blizzards Einstellungen nutzen MinimalSliderWithSteppersTemplate (Blizzard_SharedXML/Shared/Slider):
-- schmale Leiste, Pfeile links und rechts, Wert rechts daneben. Das Widget verpackt die Vorlage für
-- AceConfigDialog (SetLabel, SetSliderValues, SetIsPercent, SetValue, OnValueChanged/OnMouseUp).
local function Round(value, step)
	if not step or step <= 0 then return value end
	return math.floor(value / step + 0.5) * step
end

local function FormatValue(widget, value)
	if widget.isPercent then
		return string.format("%d %%", math.floor(value * 100 + 0.5))
	end
	if widget.isTime then
		local s = math.floor(value + 0.5)
		return string.format("%d:%02d", math.floor(s / 60), s % 60)
	end
	local step = widget.step or 1
	if step >= 1 then return tostring(math.floor(value + 0.5)) end
	return string.format("%.2f", value)
end

local function BlizzardTicks(widget)
	local bar = widget.blizzard and widget.blizzard.Slider
	if not bar then return end
	local ticks = widget.ticks
	for _, tick in ipairs(ticks) do tick:Hide() end
	if not SHOW_TICKS then return end
	local snaps, min, max = widget.snaps, widget.min, widget.max
	local width = bar:GetWidth()
	if not (snaps and min and max and max > min and type(width) == "number" and width > 0) then return end
	local thumb = bar.Thumb or bar:GetThumbTexture()
	local thumbWidth = thumb and thumb:GetWidth() or 0
	if type(thumbWidth) ~= "number" then thumbWidth = 0 end
	local inner = width - thumbWidth
	for i, point in ipairs(snaps) do
		if point >= min and point <= max then
			local tick = ticks[i]
			if not tick then
				tick = bar:CreateTexture(nil, "OVERLAY")
				tick:SetColorTexture(1, 0.82, 0, 0.9)
				tick:SetSize(2, 10)
				ticks[i] = tick
			end
			tick:ClearAllPoints()
			tick:SetPoint("CENTER", bar, "LEFT", thumbWidth / 2 + (point - min) / (max - min) * inner, 0)
			tick:Show()
		end
	end
end

local function BlizzardInit(widget)
	local min, max, step = widget.min or 0, widget.max or 100, widget.step or 1
	if max <= min then max = min + 1 end
	if not step or step <= 0 then step = (max - min) / 100 end
	local steps = math.max(1, math.floor((max - min) / step + 0.5))
	local value = math.max(min, math.min(max, widget.value or min))
	local Label = MinimalSliderWithSteppersMixin.Label
	local formatters = { [Label.Right] = CreateMinimalSliderFormatter(Label.Right, function(v) return FormatValue(widget, v) end) }
	widget.setup = true
	widget.blizzard:Init(value, min, max, steps, formatters)
	widget.setup = false
	BlizzardTicks(widget)
end

local blizzardMethods = {
	OnAcquire = function(self)
		self:SetWidth(200)
		self:SetHeight(44)
		self:SetDisabled(false)
		self:SetIsPercent(nil)
		self.snaps, self.value = nil, nil
		self:SetSliderValues(0, 100, 1)
		self:SetValue(0)
		self.label:SetText("")
	end,
	OnRelease = function(self)
		self.snaps, self.isTime = nil, nil
	end,
	SetLabel = function(self, text)
		self.label:SetText(text or "")
	end,
	SetSliderValues = function(self, min, max, step)
		self.min, self.max, self.step = min, max, step
		BlizzardInit(self)
	end,
	SetIsPercent = function(self, value)
		self.isPercent = value
		if self.min then BlizzardInit(self) end
	end,
	SetValue = function(self, value)
		self.value = value
		self.setup = true
		self.blizzard:SetValue(value)
		self.setup = false
	end,
	GetValue = function(self)
		return self.value
	end,
	SetDisabled = function(self, disabled)
		self.disabled = disabled
		self.blizzard:SetEnabled(not disabled)
		if disabled then
			self.label:SetTextColor(0.5, 0.5, 0.5)
		else
			self.label:SetTextColor(1, 0.82, 0)
		end
	end,
	SetCustomData = function(self, data)
		self.snaps = type(data) == "table" and type(data.snap) == "table" and data.snap or nil
		-- arg = { time = true }: Sekundenwert als m:ss anzeigen.
		local isTime = type(data) == "table" and data.time and true or nil
		if isTime ~= self.isTime then
			self.isTime = isTime
			if self.min then BlizzardInit(self) end
		end
		BlizzardTicks(self)
	end,
	OnWidthSet = function(self)
		BlizzardTicks(self)
	end,
}

local function BlizzardConstructor()
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:Hide()
	local ok, blizzard = pcall(CreateFrame, "Frame", nil, frame, "MinimalSliderWithSteppersTemplate")
	if not ok or not blizzard or not blizzard.Slider then
		frame:SetParent(nil)
		return AceConstructor()
	end
	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	label:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	label:SetJustifyH("LEFT")
	label:SetHeight(15)
	-- Platz für die Pfeile links und den Wert rechts lassen.
	blizzard:ClearAllPoints()
	blizzard:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -16)
	blizzard:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -56, -16)
	blizzard:SetHeight(26)

	local widget = { frame = frame, label = label, blizzard = blizzard, ticks = {}, type = Type }
	for name, fn in pairs(blizzardMethods) do widget[name] = fn end

	-- Wert geändert: einrasten, runden, an AceConfigDialog melden.
	blizzard:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		if widget.setup then return end
		local point = Snap(widget, value)
		if point and point ~= value then
			blizzard:SetValue(point) -- löst den Rückruf erneut mit dem Rasterpunkt aus
			return
		end
		value = Round(value, widget.step)
		if value == widget.value then return end
		widget.value = value
		widget:Fire("OnValueChanged", value)
	end, widget)
	blizzard:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnInteractEnd, function()
		if not widget.setup then widget:Fire("OnMouseUp", widget.value) end
	end, widget)
	-- Tooltip der Option wie bei AceGUI.
	blizzard.Slider:HookScript("OnEnter", function() widget:Fire("OnEnter") end)
	blizzard.Slider:HookScript("OnLeave", function() widget:Fire("OnLeave") end)
	blizzard.Slider:HookScript("OnSizeChanged", function() BlizzardTicks(widget) end)

	return AceGUI:RegisterAsWidget(widget)
end

local hasBlizzard = MinimalSliderWithSteppersMixin and CreateMinimalSliderFormatter and MinimalSliderWithSteppersMixin.Event
local Constructor = hasBlizzard and BlizzardConstructor or AceConstructor
AceGUI:RegisterWidgetType(Type, Constructor, Version)
-- Allgemeiner Name für alle übrigen Regler (ohne Rasterpunkte).
AceGUI:RegisterWidgetType("ImbueSlider", Constructor, Version)
