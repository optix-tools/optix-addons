# Third-party notices

`Data/Dungeons.lua` comes from MoP Classic's game tables (UiMap, UiMapAssignment and UiMapArtTile, as
published in https://github.com/Vladinator/wow-dbc-archive); its boss places come from OpenMap's
`Data/Forever/DungeonBosses.lua`.

`Data/Drawn.lua` lists the floor maps of WoW Forever's new instances that players drew for OpenMap. Optix
Map ships none of those pictures: it shows them from OpenMap's own folder when OpenMap is installed, with each
artist credited on the map. Its boss lists come from OpenMap's `Data/Forever/Places.lua`.

`Data/Entrances.lua` (dungeon and raid entrances) comes from OpenMap's `Data/Forever/Places.lua`.

`Data/Tiles.lua` lists the file IDs of WoW Forever's own minimap tiles. The list comes from
OpenMap (https://github.com/openmap-world/openmap), both OpenMap files used under the MIT License:

MIT License

Copyright (c) 2026 OpenMap contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

`Data/Water.lua` and `Media/Water/*.blp` are generated from WoW Forever's own map files (each terrain
tile's liquid layer); the terrain art itself is Blizzard's and ships with the game; Optix Map ships none of it.


`Data/Transports.lua`: dock positions of the boats and zeppelins come from Lodestar and Nauticus,
both under the MIT License:

MIT License

Copyright (c) 2026 Daniel Costa (danielcosta42)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

Source: https://github.com/danielcosta42/lodestar/tree/b1584914b20806ba577c65c2bfbfb7d4c73487a4
Adaptations: RouteData.lua (travel subset, lazy tables); RouteTerrain*.lua
(lazy terrain, cooperative budgeting, marked endpoint access estimates, bounded swimming).
Client snapshots: travel 1.60.1.70245; terrain 1.60.1.70338.

MIT License

Copyright (c) 2020 psynct

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
