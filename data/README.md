# Game data

`game_data.json` holds item, spell and shop definitions mirrored from the web client
(`js/systems/ItemTypes.js`, `js/systems/SpellTypes.js`, `js/entities/NPCTypes.js`).
Regenerate it from the web repo by importing those modules with Node and dumping
`{items: ITEM_TYPES, spells: SPELLS, shops: {npcType: NPC_DEFINITIONS[npcType].inventory}}`.
