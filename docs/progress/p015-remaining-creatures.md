# P015 remaining Creature definitions

The [production Creature directory](../../resources/catalog/creatures/) now contains all ten official definitions. P015 adds Mist Sentinel, Iron Guardian, Rune Crafter, Ember Whelp and Ancestral Drake with the printed values and equipment capacities from [Lot 1 catalog §1.1](../../specs/01-lot1-vertical-slice/02-catalog.md). Both Dragons have zero slots under Q253.

Iron Guardian's base Armor 1 retains `CONFIG` status. Mist Sentinel's +1 Armor while in the Defense row and Rune Crafter's `ON_SUMMON` grant of +2 Shield to itself retain `PROPOSAL` status. The Rune Crafter entry specifies no expiry, so its Shield uses `PERMANENT`. It remains consumable under Q279–Q280. [Shield rules](../../specs/02-combat-rules/04-damage-and-protection.md#22-layer-2-shield-q279-q280)

The definitions inherit P014's temporary `COMMON` rarity and `standard` frame style. Illustration remains unset.

Godot 4.7.2 import, 182 focused Creature assertions (+91), and 4,452 full native assertions passed with exit code 0. `CardCatalog` loaded all ten definitions with zero diagnostics. The focused suite verified printed values, both abilities, Shield lifetime, and rejection of either equipment slot on either Dragon. Logs are in `build/p015/`.
