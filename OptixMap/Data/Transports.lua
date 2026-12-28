-- Boats and zeppelins of WoW Forever: kind, who may ride, and the stops in order as
-- { name, instance, north, west } in world yards. Dock positions from Lodestar and Nauticus
-- (MIT License), as gathered in MapWise's RouteData.lua; see THIRD-PARTY.md.
local _, ns = ...
ns.Transports = {
	{ kind = "boat", faction = "AH", stops = { { "Ratchet", 1, -1005.6, -3841.6 }, { "Booty Bay", 0, -14277.7, 582.9 } } },
	{ kind = "zeppelin", faction = "H", stops = { { "Grom'gol", 0, -12464.0, 231.6 }, { "Orgrimmar", 1, 1360.9, -4631.3 } } },
	{ kind = "boat", faction = "A", stops = { { "Menethil Harbor", 0, -3905.2, -585.8 }, { "Theramore", 1, -4016.4, -4740.6 } } },
	{ kind = "boat", faction = "A", stops = { { "Rut'theran Village", 1, 8532.0, 1023.7 }, { "Auberdine", 1, 6594.4, 759.8 } } },
	{ kind = "zeppelin", faction = "H", stops = { { "Grom'gol", 0, -12406.9, 211.8 }, { "Undercity", 0, 2062.6, 235.3 } } },
	{ kind = "zeppelin", faction = "H", stops = { { "Orgrimmar", 1, 1318.1, -4658.0 }, { "Undercity", 0, 2062.4, 293.0 } } },
	{ kind = "boat", faction = "AH", stops = { { "Feathermoon Stronghold", 1, -4197.3, 3286.6 }, { "the Feralas coast", 1, -4347.8, 2444.4 } } },
	{ kind = "boat", faction = "A", stops = { { "Menethil Harbor", 0, -3709.5, -575.1 }, { "Southshore", 0, -1102.6, -554.7 }, { "Auberdine", 1, 6406.2, 823.1 } } },
	{ kind = "boat", faction = "AH", stops = { { "Steamwheedle Port", 1, -6932.6, -4950.8 }, { "Powderfuse Port", 0, -8232.3, -5800.8 } } },
	{ kind = "boat", faction = "A", stops = { { "Auberdine", 1, 6548.3, 942.2 }, { "Stormwind", 0, -8654.5, 1344.4 } } },
	{ kind = "zeppelin", faction = "H", stops = { { "Windshapers Dock, Zephras Isle", 2991, 1953.5, 1011.3 }, { "Skywatch Plateau, Mulgore", 1, -795.1, 362.9 } } },
	{ kind = "zeppelin", faction = "A", stops = { { "High Order Dock, Zephras Isle", 2991, 1850.5, 565.7 }, { "Dalaran, Alterac Mountains", 0, 546.4, 420.5 } } },
}
