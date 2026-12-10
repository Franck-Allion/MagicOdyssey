# P014 first five Creature definitions

The [production catalog](../../resources/catalog/) stores the first five Creature definitions under `creatures/`. Names, tribes, printed mana, base stats and the one Weapon and one Protection slot per Creature follow [Lot 1 catalog §1.1](../../specs/01-lot1-vertical-slice/02-catalog.md).

Rampart Guard's base Armor 1 is marked `CONFIG` in Resource metadata. Woodland Healer's active ability is also `CONFIG` and pays 1 mana to heal one chosen allied Creature for 2 HP. Oathbound Knight's `PROPOSAL` is a passive +1 Attack modifier on itself while it is in the Attack row. Those tags retain their source status in the production data.

The resources inherit the schema's temporary `COMMON` rarity and `standard` frame style. Illustration remains unset. Final presentation assignments are pending.

Godot 4.7.2 import, 91 focused assertions and all 4,361 mandatory native assertions exited 0. `CardCatalog` loaded all five production resources with zero diagnostics. The focused suite checks the printed fields, equipment slots, ability status and payload. Logs are in `build/p014/`.
