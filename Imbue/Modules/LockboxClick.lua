local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue, L = ns.Imbue, ns.L

-- Kassetten per Rechtsklick in den Taschen knacken (Sven 2026-12-29).
-- Zauber dürfen nur aus geschütztem Code gewirkt werden. Darum legt sich ein unsichtbarer
-- SecureActionButton über den Taschenplatz, sobald der Tooltip eine verschlossene Kassette zeigt
-- (außerhalb des Kampfes). Rechtsklick wirkt „Schloss knacken“; Blizzards Aktionsknopf setzt den
-- Zauber über target-bag/target-slot direkt auf diesen Platz. Linksklick und Ziehen reicht der Knopf
-- an den Taschenplatz weiter, damit sich die Kassette normal bewegen lässt.
-- Library-Prüfung: keine nötig, SecureActionButtonTemplate bringt alles mit. Idee wie Molinari
-- (Knopf über dem Platz, Lage aus dem Tooltip-Besitzer), Umsetzung eigen.
-- Erkannt wird an der Zeile „Verschlossen“ im Tooltip, nicht an Item-IDs: Die Zeile setzt das
-- Spiel selbst, und nach dem Knacken fällt sie weg; dann öffnet Rechtsklick die Kassette wie gewohnt.
local PickPocket = Imbue:GetModule("PickPocket")
local db = PickPocket.db

local PICK_LOCK = 1804

Imbue.defaults.profile.pickPocket.boxClick = true

local function Known()
	if IsPlayerSpell then return IsPlayerSpell(PICK_LOCK) end
	return IsSpellKnown and IsSpellKnown(PICK_LOCK)
end

local function Active()
	return Imbue.db and db().boxClick and PickPocket:IsEnabled() and Known()
end

local GetItemLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
local Pickup = C_Container and C_Container.PickupContainerItem or PickupContainerItem

local function LinkAt(bag, slot)
	local ok, link = pcall(GetItemLink, bag, slot)
	return ok and Imbue.Safe(link) or nil
end

local button = CreateFrame("Button", "ImbueLockboxButton", UIParent, "SecureActionButtonTemplate")
button:Hide()
button:SetFrameStrata("DIALOG")
-- Wie Waffenknöpfe und Porträt: Forever löst sichere Knöpfe je nach ActionButtonUseKeyDown beim
-- Drücken oder Loslassen aus und filtert selbst. Nur „AnyUp“ kam bei eingeschaltetem KeyDown nie an.
if SecureActionButtonMixin then button:RegisterForClicks("AnyUp", "AnyDown") else button:RegisterForClicks("AnyUp") end
button:RegisterForDrag("LeftButton")
button:SetAttribute("type2", "spell")
button:SetAttribute("spell", PICK_LOCK)
-- Der Platz darunter verliert die Maus; eigenes Aufleuchten wie bei Blizzards Taschenplätzen.
button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
PickPocket.LockboxButton = button

local function Release()
	if InCombatLockdown() then return end
	button.owner, button.bag, button.slot, button.link = nil, nil, nil, nil
	button:SetAttribute("target-bag", nil)
	button:SetAttribute("target-slot", nil)
	button:Hide()
end

-- Taschenplatz des Tooltip-Besitzers: Blizzard (GetBagID), Bagnon & Co. (GetBag) oder klassisch die
-- ID des Elternrahmens. Ob es wirklich dieser Platz ist, prüft danach der Item-Link.
local function SlotOf(owner)
	if not owner or not owner.GetID then return end
	local slot = owner:GetID()
	local bag
	if owner.GetBagID then
		bag = owner:GetBagID()
	elseif owner.GetBag then
		bag = owner:GetBag()
	elseif owner.bagID then
		bag = owner.bagID
	elseif owner.GetParent and owner:GetParent() and owner:GetParent().GetID then
		bag = owner:GetParent():GetID()
	end
	if type(bag) == "number" and type(slot) == "number" and slot > 0 then return bag, slot end
end

local function IsLocked(tip)
	local locked = _G.LOCKED or "Locked"
	local base = tip:GetName()
	for i = 2, math.min(tip:NumLines(), 8) do
		local line = _G[base .. "TextLeft" .. i]
		if line and Imbue.Safe(line:GetText()) == locked then return true end
	end
	return false
end

-- Wartet „Schloss knacken“ schon auf ein Ziel (Zauber über das Symbol gewirkt), muss der Klick den
-- echten Taschenplatz treffen; sonst fängt der Knopf ihn ab und der Zauber findet sein Ziel nicht.
local function Targeting()
	return SpellIsTargeting and SpellIsTargeting()
end

local function OnTooltip(tip)
	if InCombatLockdown() or not Active() or Targeting() then return end
	local owner = tip:GetOwner()
	if owner == button or not tip.GetItem then return end
	local _, link = tip:GetItem()
	link = Imbue.Safe(link)
	if not link or not IsLocked(tip) then return end
	local bag, slot = SlotOf(owner)
	if not bag or LinkAt(bag, slot) ~= link then return end

	button.owner, button.bag, button.slot, button.link = owner, bag, slot, link
	button:SetAttribute("target-bag", bag)
	button:SetAttribute("target-slot", slot)
	-- Lage selbst rechnen statt anzukern: Ein geschützter Knopf am Taschenplatz würde Blizzards
	-- Taschen im Kampf mitsperren, und manche Taschen-Addons liegen in Scrollrahmen.
	local left, bottom, width, height = owner:GetScaledRect()
	if not left then return end
	local k = 1 / UIParent:GetEffectiveScale()
	button:ClearAllPoints()
	button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * k, bottom * k)
	button:SetSize(width * k, height * k)
	button:SetFrameLevel((owner:GetFrameLevel() or 1) + 10)
	button:Show()
end

if GameTooltip and GameTooltip.HookScript then
	GameTooltip:HookScript("OnShow", function(tip) pcall(OnTooltip, tip) end)
end

-- Eigener Tooltip, weil der Platz darunter die Maus abgibt: gleicher Inhalt plus Hinweis.
button:SetScript("OnEnter", function(self)
	if not self.bag then return end
	local anchor = (self:GetRight() or 0) >= GetScreenWidth() / 2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
	GameTooltip:SetOwner(self, anchor)
	GameTooltip:SetBagItem(self.bag, self.slot)
	GameTooltip:AddLine(L["LOCKBOX_CLICK_HINT"], 0, 1, 0)
	GameTooltip:Show()
end)

button:SetScript("OnLeave", function()
	GameTooltip:Hide()
	Release()
end)

-- Linksklick, Ziehen und Ablegen wie am Taschenplatz selbst (beides ist nicht geschützt).
button:SetScript("PostClick", function(self, mouse, down)
	-- Mit AnyDown kommt jeder Klick zweimal; aufheben nur beim Loslassen, sonst legt der zweite ihn zurück.
	if down or mouse ~= "LeftButton" or not self.bag then return end
	if IsModifiedClick() and self.link then
		HandleModifiedItemClick(self.link)
	else
		Pickup(self.bag, self.slot)
	end
end)
button:SetScript("OnDragStart", function(self)
	if self.bag then Pickup(self.bag, self.slot) end
end)
button:SetScript("OnReceiveDrag", function(self)
	if self.bag then Pickup(self.bag, self.slot) end
end)

-- Taschen zu, Platz leer, Kassette verschoben oder ein Zauber wartet auf ein Ziel: Knopf weg. Kampfbeginn ebenso, denn danach
-- lässt sich der geschützte Knopf nicht mehr ausblenden (PLAYER_REGEN_DISABLED kommt vorher).
button:SetScript("OnUpdate", function(self)
	local owner = self.owner
	if not owner or not owner:IsVisible() or Targeting()
		or (not self:IsMouseOver() and not owner:IsMouseOver()) then
		Release()
	end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("BAG_UPDATE_DELAYED")
-- Nach dem Knacken öffnet der nächste Rechtsklick die Kassette; dafür muss der Knopf weg.
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
events:SetScript("OnEvent", function(_, event, _, _, spellID)
	if not button:IsShown() then return end
	if event == "UNIT_SPELLCAST_SUCCEEDED" and spellID ~= PICK_LOCK then return end
	if event ~= "BAG_UPDATE_DELAYED" or LinkAt(button.bag, button.slot) ~= button.link then
		GameTooltip:Hide()
		Release()
	end
end)
