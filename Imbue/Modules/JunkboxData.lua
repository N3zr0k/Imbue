local _, ns = ...
if ns.inactive then return end -- Nicht-Schurke, siehe Core.lua

-- Mitgelieferte Truhen-Fundorte (Sven 2026-12-20, aus /imbue coords): stehen für jeden auf der
-- Karte, auch ohne eigenen Fund. Neue Orte einfach anhängen: { Objekt-ID, Karte, x, y } (x/y in %).
-- Namen je Objekt-ID nur einmal (deutsch wie Svens Client); eigene Erfassung geht vor.
ns.KnownChestNames = {
	[178244] = "Übungsschließkassette", [178245] = "Übungsschließkassette", [178246] = "Übungsschließkassette",
	[179487] = "Durchnässte Schließkiste",
}

ns.KnownChests = {
	-- Rotkammgebirge (1433): Übungsschließkassetten an Althers Mühle
	{ 178245, 1433, 46.67, 44.85 },
	{ 178244, 1433, 47.07, 45.38 },
	{ 178246, 1433, 47.07, 45.38 },
	-- Rotkammgebirge (1433): Durchnässte Schließkisten im Immerruhsee
	{ 179487, 1433, 42.75, 54.17 },
	{ 179487, 1433, 39.64, 55.82 },
	{ 179487, 1433, 39.73, 59.04 },
	{ 179487, 1433, 36.62, 62.71 },
	{ 179487, 1433, 38.14, 64.41 },
	{ 179487, 1433, 36.27, 66.29 },
	{ 179487, 1433, 34.26, 64.48 },
	{ 179487, 1433, 32.88, 58.87 },
	{ 179487, 1433, 44.76, 61.05 },
	{ 179487, 1433, 48.53, 59.50 },
	{ 179487, 1433, 45.01, 64.60 },
	{ 179487, 1433, 42.43, 61.32 },
	{ 179487, 1433, 39.60, 62.34 },
	{ 179487, 1433, 35.05, 59.39 },
	{ 179487, 1433, 38.64, 56.72 },
	{ 179487, 1433, 41.10, 54.75 },
	{ 179487, 1433, 43.15, 62.86 },
	{ 179487, 1433, 41.14, 57.20 },
	{ 179487, 1433, 43.52, 55.96 },
}
