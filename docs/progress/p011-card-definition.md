# P011 CardDefinition

CardDefinition exports printed identity, category, rarity, mana cost, Creature stats and slots, and presentation metadata. The Inspector can edit these fields and Godot saves them as `.tres`. [Resource](../../scripts/catalog/card_definition.gd), [catalog §2.1](../../specs/01-lot1-vertical-slice/02-catalog.md)

`validate()` returns field errors without changing the resource. Creatures require a tribe, nonnegative Attack and Armor, and positive maximum HP. A Creature can declare zero, one, or two distinct slots under Q253. Dragons must declare zero. Spells and Equipment keep Creature-only fields at the schema defaults. The default `base_max_hp = 1` is used only for Creatures.

The four [fixtures](../../resources/fixtures/p011/) cover Creature, Spell, Equipment, and an invalid Dragon with a Weapon slot. They are test data outside the official catalog.

## Deferred integration

- P012 introduces typed `TargetSpec` and `AbilityDefinition` references. P013 adds catalog-wide checks such as duplicate IDs.
- P017 supplies each Equipment item's matching Weapon or Protection slot and its declarative effects. `allowed_slots` describes Creature capacity.
- P018 owns copy and instance identity and mutable combat state. A later presentation adapter can map printed fields to the existing CardPresentationModel and supply display rules and resolved live state through the existing presentation contracts.

## Verification

Godot 4.7.2 import, 43 focused assertions, and 4,076 full native assertions all passed with exit code 0. The suite checks saved-resource reload, Inspector property metadata, field and category validation, equipment slot restrictions, and independent uncached resources. The full suite retained the existing HUD anchor/size warning. Full logs are in `build/p011/`. The existing G1 visual and Windows evidence was reused.
