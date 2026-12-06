# P012 declarative ability resources

The six Inspector-editable resources describe active, passive, and triggered abilities. `CardDefinition` now exports typed `target_spec` and `abilities` fields and validates nested data with indexed errors. All eight catalog opcodes have typed payloads. Operation arrays preserve authored order. [Catalog schemas](../../specs/01-lot1-vertical-slice/02-catalog.md), [resource scripts](../../scripts/catalog/)

- **Costs.** `CostSpec` owns activation mana, tap, and charges. The card's printed mana cost pays for card play.
- **Targets and conditions.** Card targets describe Spell casting and Equipment attachment. Ability targets describe activation or automatic source/bearer selection. Operations can override the ability target, and Spell effects can inherit the cast target. `ConditionSpec` describes the source or bearer's row predicate.
- **Lifetimes.** Shield grants and stat modifiers require one `DurationSpec`. Permanent effects have no scheduled expiry. Turn-end and next-personal-turn-start are distinct checkpoints. Equipment and condition lifetimes refer to the attachment and the enclosing ability predicate respectively. Instantaneous operations leave the duration unset.

The [P012 fixtures](../../resources/fixtures/p012/) describe allied healing, permanent Shield, a turn-end Attack modifier, and Creature abilities with a mana cost, a row condition and an `ON_SUMMON` trigger. The upgraded [P011 Spell](../../resources/fixtures/p011/spell.tres) supplies enemy Creature DAMAGE(4), and the [Equipment fixture](../../resources/fixtures/p011/equipment.tres) supplies a while-equipped modifier.

P013 owns catalog-wide checks, including references to other definitions. P017 authors Equipment slot assignments. Later milestones own target selection and revalidation, summon copy provenance, dispatch, effect application and expiry scheduling.

Godot 4.7.2 import, 105 focused assertions, and 4,181 full native assertions passed with exit code 0. P011 coverage ran in the full suite. The suite retained the existing HUD anchor/size warning. Full logs are in `build/p012/`.
