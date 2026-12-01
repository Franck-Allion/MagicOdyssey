# P010 contextual tooltips and unified inspection

The shared inspector displays an original printed CardView on the left and a separate audit of supplied presentation state on the right. Creature, Spell and Equipment subjects share the same controller, panel and provider boundary. P010 owner artistic acceptance is pending. Final verification and the acceptance recommendation are recorded in [results.md](results.md).

## Baseline and scope

The reviewed baseline is `f75b7988f761f0160a89811b1e00113ce479af76`. P005, P008 and P009 owner sign-offs remain accepted. G1 remains NOT_VALIDATED.

The implementation uses the existing frame assets, typography, rarity treatment, hand controller and V05 tokens. Preview creature data is explicitly synthetic presentation data. Spell targets and effects and Equipment bearer/effect details follow the Lot 1 catalogue. Arcane Barrier is permanent under the Lot 1 catalogue, superseding the illustrative one-turn shield in the older inspector sketch.

## Components

| Component | Responsibility |
|---|---|
| inspection_snapshot.gd | Typed printed card, optional live Creature, resolved attribute checkpoints, modifier sources, durations, statuses, attachments and contextual detail rows |
| inspection_data_provider.gd | Copy-in/copy-out storage, instance identity, monotonic revisions, card detail templates and removal signals |
| inspection_controller.gd | Slot/hand requests, panel/tooltip priority, selected identity, refresh, removal and one-level attachment return |
| inspector_panel.gd | Shared CardView, scrollable contextual sections, transactional rendering and duration feedback |
| tactical_tooltip.gd | Reused noninteractive tooltip, immediate hover response, screen-safe positioning and restrained entrance |
| inspection_demo.gd | Explicit review-only snapshots, catalogue-based card descriptions and synthetic refresh states |

Production integration is limited to CombatScreen setup, right-click inspection in CombatPreviewCards, and the preview entry point's CLI/ESC policy. CardPresentationModel adds a deep presentation snapshot method. Approved rendering assets and layout constants retain their previous values.

## Data contract and separation

`InspectionSnapshot.printed` is supplied explicitly. The live Creature object carries current Health, Wounds and resolved Attack, maximum Health, Armor and Shield audits independently. The renderer never reconstructs printed values by subtracting modifiers from token data.

Each modifier has its identity, affected attribute, resolved numerical change, before/after checkpoints, source ID/name and duration. Validation checks that the supplied ordered checkpoint chain reconciles from printed to effective values. It validates the arithmetic of the supplied changes. It supplies no stacking order, combat operation dispatch or expiration scheduler. A future adapter must resolve effects upstream and publish the authoritative chain.

Snapshots and printed models are copied on publication and lookup. Text keyword spans, live audit entries, statuses, durations and attached-card models receive independent copies. Assets remain shared Texture2D references. Returned data can be changed by its consumer without mutating stored or printed state.

A provider rejects invalid snapshots and revisions at or below the current revision. A panel rejects invalid or unrenderable printed content before replacing its current CardView. Instance IDs distinguish copies of the same printed definition.

Noncreature snapshots have no live Creature object. Spell details show target/effect information. Equipment details show Weapon/Protection, bearer restrictions, resolved modifiers and persistence. Unknown card definitions retain their supplied printed face without fabricated structured effects.

## Input and lifecycle

- Hover on populated registered tokens shows immediate tactical values and a concise status summary. Hand hover enlarges the card and clears any active tactical tooltip. Tooltips ignore pointer input.
- Left-click on a populated registered token opens inspection while retaining the existing slot-selection signal.
- Right-click on a resting or raised hand card opens the same inspector. The raised visible card owns the new inspection request. Left-click hand semantics remain available for future gameplay selection.
- While inspection is open, the hand's pointer listener pauses. Inspector controls consume their GUI clicks. The first battlefield column and End Turn remain accessible outside the floating panel.
- Attached Weapon and Protection buttons open the same panel with a single Back action to the original creature.
- Close or ESC dismisses the inspector. In the Windows preview, ESC with no open inspector retains clean application exit.
- Provider refresh updates the selected subject and preserves its scroll position. Provider removal, actual token removal/replacement and hand rebuild invalidate stale inspection.
- Duration label changes pulse the audit or visible tooltip briefly. The effect communicates updated information and never expires or applies game state.

```mermaid
stateDiagram-v2
    Closed --> Tooltip: Hover subject
    Tooltip --> Closed: Leave or remove subject
    Closed --> Inspector: Token click or hand right-click
    Tooltip --> Inspector: Inspect
    Inspector --> Inspector: Switch or publish newer snapshot
    Inspector --> Attached: Inspect Weapon or Protection
    Attached --> Inspector: Back
    Inspector --> Closed: Close, ESC or remove subject
    Attached --> Closed: Close or ESC
```

## Layout and readable detail

The floating panel occupies reference coordinates (580,90)–(1620,990) in the centered 1920×1080 content region. This reversible placement leaves the first slot column and right utility HUD usable. The closed inspector causes no permanent layout shift. The panel follows the existing centered reference-area transform in expanded default Windows clients.

The printed card is 600 reference px tall, giving 400 physical px at native 720p. It retains its full source geometry. Body text uses 24 reference px, section headings 26, title 28 and tooltips 22, giving approximately 16 / 17.3 / 18.7 / 14.7 physical px at 720p. Detail sections scroll internally. Long effects retain their complete text.

The first section exposes all four current tactical values. Individual Attack, Health/Wounds, maximum Health, Armor and Shield sections retain separate source audits. Equipment slots distinguish empty and occupied state. Detailed effects are unrestricted by the token's three-icon display.

The hover response has no delay. Tooltip entrance uses one centralized 80 ms transition. Tooltips choose a side of the pointer and clamp to the viewport. Duration changes use a 300 ms tint pulse.

## Review fixtures and owner commands

`--preview-inspector=full` installs 24 independently identified token snapshots and a mixed ten-card hand. Alternating copies of Arcane Knight share the printed face but have separate live state. The second-row first-column creature is also buffed so it can be selected while the panel is open.

Buffed fixtures expose a Runic Blade, Bastion Armor, Martial Blessing contribution, Arcane Barrier reserve, five statuses and a long synthetic description. Synthetic effects are named as such. The Update preview button alternates supplied Health, Attack, Armor, Shield and duration data while the panel stays open. It updates the matching token snapshot without changing the printed card.

```powershell
.\build\windows\MagicOdyssey.exe -- --preview-inspector=full --preview-size=1280x720
.\build\windows\MagicOdyssey.exe -- --preview-inspector=full --preview-size=1920x1080
.\build\windows\MagicOdyssey.exe -- --preview-inspector=creature --preview-size=1280x720
.\build\windows\MagicOdyssey.exe -- --preview-inspector=buffed --preview-size=1920x1080
```

Hover a token, left-click it, then scroll the audit to equipment and effects. Click the attached item and use Back. Close inspection and right-click Fireball, Runic Blade or Bastion Armor in the hand. ESC closes inspection, and a second ESC exits the ordinary preview.

## Native GPU evidence

| Subject | 1920×1080 | 1280×720 |
|---|---|---|
| Closed default | [Capture](closed_default_1080p.png) | [Capture](closed_default_720p.png) |
| Full 24-token battlefield | [Capture](closed_full_board_1080p.png) | [Capture](closed_full_board_720p.png) |
| Buffed creature | [Capture](buffed_creature_1080p.png) | [Capture](buffed_creature_720p.png) |
| Refresh feedback | [Capture](duration_feedback_1080p.png) | [Capture](duration_feedback_720p.png) |
| Defense and Equipment audit | [Capture](defense_and_equipment_1080p.png) | [Capture](defense_and_equipment_720p.png) |
| Status audit | [Capture](statuses_1080p.png) | [Capture](statuses_720p.png) |
| Long content scrolled | [Capture](long_content_scrolled_1080p.png) | [Capture](long_content_scrolled_720p.png) |
| Spell | [Capture](spell_inspector_1080p.png) | [Capture](spell_inspector_720p.png) |
| Weapon | [Capture](weapon_inspector_1080p.png) | [Capture](weapon_inspector_720p.png) |
| Protection | [Capture](protection_inspector_1080p.png) | [Capture](protection_inspector_720p.png) |
| Attached Weapon | [Capture](attached_weapon_1080p.png) | [Capture](attached_weapon_720p.png) |
| Attached Protection | [Capture](attached_protection_1080p.png) | [Capture](attached_protection_720p.png) |

The [capture runner](capture.gd) saves the Equipment slots and both native 1086×1448 printed faces before and after refresh under `build/p010-r01/gpu/`. It asserts identical printed-face pixel buffers.

Tooltip corner captures and GPU assertions are generated by [capture.gd](capture.gd). It compares native-source CardView pixel buffers before and after live refresh, checks click isolation, hand right-click inspection, nested return, scrolling, viewport containment and removal. These use SubViewport input and are distinct from the Windows OS tests.

## Future presenter integration

A future CombatEngine adapter can construct an InspectionSnapshot with the original CardPresentationModel and authoritative live audit. Publish it through InspectionDataProvider with a newer revision, then bind its instance ID to the appropriate slot with InspectionController.bind_slot. Card metadata templates use register_card. Erase removed subjects through the provider.

This boundary supplies data to the existing panel and tooltip without a second renderer or category-specific inspection framework. It owns neither game rules nor the future CardDefinition schema.

## Reproduction

```powershell
$Godot = 'D:/Temp/Godot_v4.7.2-stable_win64_console.exe'
& $Godot --headless --path . --editor --import
& $Godot --headless --path . --script res://scripts/tests/test_runner.gd
& $Godot --path . --script res://docs/art/reviews/p010/capture.gd
powershell -ExecutionPolicy Bypass -File scripts/tests/run_visual_regression.ps1
powershell -ExecutionPolicy Bypass -File scripts/build_windows.ps1
powershell -ExecutionPolicy Bypass -File scripts/tests/playtest_inspection_windows.ps1 -Mode 1280x720
powershell -ExecutionPolicy Bypass -File scripts/tests/playtest_inspection_windows.ps1 -Mode 1920x1080
powershell -ExecutionPolicy Bypass -File scripts/tests/playtest_inspection_windows.ps1 -Mode default
git diff --check
```

For the [parity check](verify_parity.py), copy the R01C `capture_review_evidence.gd` and R02B `capture.gd` into `build/p010-r01/p009-r01c/` and `build/p010-r01/p009-r02b/` respectively. Change each copy's `OUT` to its scratch directory, run the copies with Godot, then run `python docs/art/reviews/p010/verify_parity.py`.

## Limitations and owner review

The preview is driven by presentation fixtures. Combat execution, inventory mutation, casting, equipment attachment and expiration scheduling belong to later work. Update preview is an explicit synthetic snapshot replacement.

The present tooltip summarizes token state and the first two statuses, with the remainder in detailed inspection. Status descriptions and source identities are available in the audit. There is no separate per-icon hover hit map in the approved CreatureToken.

Epic retains the accepted emerald rendering. The Q181 purple discrepancy remains tracked separately. P010 has no owner artistic sign-off, and G1 awaits formal acceptance.

