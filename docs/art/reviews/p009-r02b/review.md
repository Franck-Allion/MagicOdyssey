# P009-R02B Equipment integration

Equipment V01 is integrated through the shared CardView pipeline. Owner artistic acceptance is pending. The technical findings below describe the supplied candidate on Godot 4.7.2, Windows Compatibility renderer and NVIDIA GTX 1660 Ti.

## Assets and alpha

The original 1086×1448 RGBA source is preserved at `assets/_source/lot1/cards/frames/mo_card_frame_equipment_v01.png`. Its SHA-256 is `2dfa8f4f8cdfcc760d3a72a18d0bfd5051059ed6a592e994774699ebe778d424`. The normalized runtime at `assets/textures/cards/mo_card_frame_equipment_v01.png` has SHA-256 `5183a2ff79277641b0067537ffe3fe8d4dbbfe9d7dd4f14d61e5af328ae3a14c`.

[normalize.py](normalize.py) is deterministic and preserves every RGB value. It removes alpha-1 contamination and promotes only pixels whose entire 5×5 neighborhood has alpha at least 250 to opaque. Other transition alpha values are retained. Full histograms, including each of the 256 values, are in [alpha.json](alpha.json). There were 13,647 alpha-1 pixels and 848,919 pixels in the detected solid core. All tested title/category/description/mana regions are opaque after normalization.

The connected transparent illustration opening spans (132,205)–(953,839), exclusive right and bottom. The Equipment illustration reservation is (124,203,838,646), containing this opening with a safety margin. The painted frame occludes the illustration outside the opening. Category and description surfaces contain no static text or values.

[Dark before](alpha_dark_before.png) · [Dark after](alpha_dark_after.png) · [Light before](alpha_light_before.png) · [Light after](alpha_light_after.png) · [Illustrated before](alpha_illustrated_before.png) · [Illustrated after](alpha_illustrated_after.png)

The original generated edge transition colors are retained. Owner evaluation should include the light composite at full size. The illustrated previews reuse the existing Arcane Knight test illustration as a clearly temporary presentation fixture.

## Shared architecture

CardPresentationModel adds an optional typed EquipmentKind with UNSPECIFIED, WEAPON and PROTECTION. Existing callers retain the Equipment label through UNSPECIFIED. The Equipment factory accepts the optional kind as its final argument. CardContentOverlay.Content accepts a category label for Equipment, while keeping native title/rules shaping, keyword spans and rejected-update behavior.

CardVisualVariant selects the runtime frame, mask and Equipment text reservations. CardView forwards the label to the existing content renderer and uses CardManaOverlay for both noncreature categories. Equipment has no CardStatOverlay or legacy CardCategoryOverlay, so there are no phantom combat statistics, sockets or rosettes. One shared shader and pigment calculation render every category.

CombatPreviewCards supplies Equipment, Weapon and Protection preview scenarios. Mixed preview Equipment slots use Runic Blade (cost 2, +2 Attack) and Bastion Armor (cost 3, +2 Armor), from the normative Lot 1 catalogue. Fixture rarities vary for material evaluation. These fixtures describe presentation and have no equipment attachment behavior.

## Geometry and typography

The measured enamel strip is bounded by the upper rail near y898 and lower rail near y951. Rivets lie around x140 and x947. The bridge bezel projects to approximately y905. Equipment reserves `Rect2(200,910,686,38)`, using the existing serif at 36 source px with zero added tracking.

| Label | Source glyph ink xyxy | Center | Left/right clearance | Top/bottom clearance to rails |
|---|---|---|---|---|
| Weapon | (477,912)–(609,946) | (543,929) | 277 / 277 px | 14 / 5 px |
| Protection | (460,911)–(626,938) | (543,924.5) | 260 / 260 px | 13 / 13 px |

Weapon's descender accounts for its lower ink center. Both strings clear the bridge tip, rails and end rivets. Font identity matches the current CardTitle theme. The native 720p inspection is the detailed reading view. Resting cards use the existing 180 px height and overlap.

The description panel begins below the y970 bronze edge and ends above the lower forged structure around y1315. The comfortable text reservation is `Rect2(140,990,806,290)`, leaving approximately 20 source px above and 35 below. Descriptions use native wrapping and the shared preferred 48 px rules font.

[Weapon glyph diagnostic](glyph_weapon.png) · [Protection glyph diagnostic](glyph_protection.png) · [Measured regions and leakage](measurements.json) ? [Comparison with Creature and Spell masks](mask-comparison.json)

## Three gemstones

The independently traced crystal bounds and mask-wide metrics are recorded in [measurements.json](measurements.json).

| Jewel | Painted region xyxy | Center | Weighted mask overlap |
|---|---|---|---|
| Crown | (522,23)–(566,84) | (544,53.5) | 83.08% |
| Bridge | (517,823)–(569,890) | (543,856.5) | 80.16% |
| Footer | (517,1323)–(569,1395) | (543,1359) | 80.81% |

The crystal mask is deliberately inset within these reference contours to protect the bronze boundary and dark peripheral facets. Creature and Spell masks have different bridge/footer registrations. The new full-frame mask is `assets/textures/cards/frame_equipment_v01_gem_mask.svg`, imported as a 1086×1448 Texture2D and supplied by CardVisualVariant. The source SVG is also the editable mask source.

All five GPU materials change all three gem regions, with zero RGB changes outside those regions and zero alpha changes. The full mask has zero nonzero samples outside the traced crystals. Description, category, mana and bronze remain outside coverage.

Epic continues to render emerald through the existing shared pipeline. Q181 specifies purple. A separate centralized palette correction with explicit Creature/Spell regression approval is recommended.

## Native GPU evidence

| Case | 1080p | 720p |
|---|---|---|
| Equipment hand | [Capture](equipment_hand_1080p.png) | [Capture](equipment_hand_720p.png) |
| Mixed hand | [Capture](mixed_hand_1080p.png) | [Capture](mixed_hand_720p.png) |
| Weapon inspection | [Capture](equipment_inspect_0_1080p.png) | [Capture](equipment_inspect_0_720p.png) |
| Protection inspection | [Capture](equipment_inspect_1_1080p.png) | [Capture](equipment_inspect_1_720p.png) |
| Common | [Capture](protection_common_1080p.png) | [Capture](protection_common_720p.png) |
| Uncommon | [Capture](protection_uncommon_1080p.png) | [Capture](protection_uncommon_720p.png) |
| Rare | [Capture](protection_rare_1080p.png) | [Capture](protection_rare_720p.png) |
| Epic | [Capture](protection_epic_1080p.png) | [Capture](protection_epic_720p.png) |
| Legendary | [Capture](protection_legendary_1080p.png) | [Capture](protection_legendary_720p.png) |

The capture suite exercises actual CardView, CombatScreen and CombatPreviewCards nodes. It validates shared picking, raised z-order, inspection state, independent variants, full-frame shader masks and mana 0/1/2/3/10. GPU captures use deterministic programmatic inspection. Windows OS interaction is recorded separately in the results below.

## Preview

Build using `powershell -ExecutionPolicy Bypass -File scripts/build_windows.ps1`. Launch the generated `D:\Dev\MagicOdyssey\build\windows\MagicOdyssey.exe`.

```powershell
.\build\windows\MagicOdyssey.exe -- --preview-cards=equipment --preview-size=1280x720
.\build\windows\MagicOdyssey.exe -- --preview-cards=weapon --preview-size=1920x1080
.\build\windows\MagicOdyssey.exe -- --preview-cards=protection --preview-size=1280x720
.\build\windows\MagicOdyssey.exe -- --preview-cards=mixed --preview-size=1280x720
```

## Reproduce the validation

```powershell
python docs/art/reviews/p009-r02b/normalize.py
& D:/Temp/Godot_v4.7.2-stable_win64_console.exe --headless --path . --editor --import
& D:/Temp/Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tests/test_runner.gd
& D:/Temp/Godot_v4.7.2-stable_win64_console.exe --path . --script res://docs/art/reviews/p009-r02b/capture.gd
python docs/art/reviews/p009-r02b/measure.py
powershell -ExecutionPolicy Bypass -File scripts/tests/run_visual_regression.ps1
powershell -ExecutionPolicy Bypass -File scripts/tests/playtest_windows.ps1 -CardScenario equipment -HandCount 10 -BattlefieldSlots -UtilityHud -ReviewDir build/windows/eq-equipment
```

## Verification results

Final process results and review recommendation are recorded in [results.md](results.md).

## Changed files

Production changes are limited to card_presentation_model.gd, card_visual_variant.gd, card_view_layout.gd, card_view.gd, card_content_overlay.gd and combat_preview_cards.gd. The asset additions are the protected source Equipment PNG, normalized runtime PNG, full-frame mask and their Godot import metadata. Tests extend test_card_presentation.gd and the existing playtest_windows.ps1 harness. This directory holds normalization, measurement, GPU captures, results and desktop evidence. The progress tracker records R02A candidate availability and R02B technical results.

Creature and Spell configurations, protected masks and frame PNGs retain their previous values. The shared shader and rarity pigment code retain their previous implementation. P005 and P008 retain their recorded owner sign-offs. P009 remains in progress, P010 remains TODO and G1 remains NOT_VALIDATED.
