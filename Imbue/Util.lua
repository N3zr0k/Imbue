local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua
local Imbue = ns.Imbue

-- Kleine Hilfen, die mehrere Module brauchen. Vorher hatte jedes Modul eine eigene Kopie.

-- Werte, die der Client als „secret“ markiert, zählen als nicht vorhanden.
function Imbue.Safe(value)
	if value == nil then return nil end
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

function Imbue.IsRogue()
	local _, class = UnitClass("player")
	return class == "ROGUE"
end

-- Zaubername über die jeweils vorhandene API (C_Spell im neuen, GetSpellInfo im alten Client).
function Imbue.SpellName(id)
	local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
	if not (get and id) then return nil end
	local ok, name = pcall(get, id)
	return ok and Imbue.Safe(name) or nil
end

-- "rrggbb" → r, g, b (0–1).
function Imbue.Hex(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end
