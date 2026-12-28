# Third-party data

- **WoW Forever game tables** (ItemSparse, Item, SkillLine, SkillLineAbility, SpellEffect, build 1.60.1.71619), read from the CSV exports in [wow-dbc-archive](https://github.com/Vladinator/wow-dbc-archive) by `tools/build_db.py` to make `Data/Items.lua` and `Data/Crafted.lua`. Only item names, slots, types, levels, quality, binding and crafting skill are kept.
- **GearQuest Forever** and **Forever Leveling BiS** are read while the game runs when they're installed. None of their data is copied into Optix.
