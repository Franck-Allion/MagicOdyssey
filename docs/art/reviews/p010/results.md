# P010-R01 verification

Baseline `e92460f`. Hand hover keeps the existing enlargement and clears the tactical tooltip, including its subject and duration. Hand picking also suppresses a stale battlefield hover beneath a raised card. Right-click still inspects the hand card. Uncovered Creatures retain their tooltip and left-click inspection. The owner approved P010 on 2026-12-04. [Owner sign-off and G1 closure](owner-sign-off-2026-12-04.md)

## Verification

| Gate | Result | Exit |
|---|---|---:|
| Godot 4.7.2 import and native headless suite | 4,033 assertions passed. The suite emitted the existing Control anchor/size warning. | 0 / 0 |
| P010 GPU fixture, native 1920×1080 and 1280×720 | 120/120 checks passed, including hand ownership, tooltip state clearing, Creature isolation and recovery, and right-click on the raised card. Also covers attachments, scrolling, removal and tooltip containment. [GPU report](gpu-r01.json) | 0 |
| P009 GPU recaptures in scratch directories | R01C 160/160 and R02B 89/89 passed. | 0 / 0 |
| P009 and P010 image parity | 84 comparisons at zero differing pixels against matching fixtures, including printed faces before and after refresh at both sizes. [Pixel counts](parity-r01.json) | 0 |
| AUDIT-002 | Three approved Creature rendering goldens matched bit for bit. | 0 |
| Windows release export | Embedded standalone executable at `build/windows/MagicOdyssey.exe`. | 0 |

The Windows harness launched an isolated copy of the executable for each mode and sent Win32 pointer, button, wheel and keyboard input to the foreground window. All three runs verified Creature hover and left-click, switching Creature subjects, scroll retention after **Update preview**, both attachments and **Back**, panel and raised-hand input isolation, hand right-click for Spell/Weapon/Protection, End Turn by mouse and Space, and ESC dismissal followed by application exit.

| Mode | Actual client | Harness / application exit | Desktop capture |
|---|---|---|---|
| Default | 1888×956 | 0 / 0 | [Attached Bastion Armor](windows/default-attachment.png) |
| 1080p | 1920×1080 | 0 / 0 | [Audit still scrolled after refresh](windows/1080p-refreshed-scroll.png) |
| 720p | 1280×720 | 0 / 0 | [Raised hand card over a Creature slot](windows/720p-raised-hand.png) |

The [Windows event excerpt](windows/events.txt) records the observed inspector and input events. Full Windows, native, export, and GPU logs are in `build/p010-r01/`. Final verification had no blocking failures. The tests used the local Windows desktop and the OpenGL Compatibility renderer. The inspection data came from the existing preview fixtures.

## P009 capture history

P010 overwrote 20 P009 PNGs. The P009 capture scripts render the current CombatScreen and write to their original review folders. The 18 raised-card changes were confined to tooltip-sized rectangles. The new hand tooltip appeared even in the programmatically raised Equipment captures, where it rendered near the viewport origin. Fresh raised-card captures match the approved P009 pixels after its removal.

The other two overwrites were the R01C large mixed-hand views. R02B had already replaced three Equipment entries in that fixture. A fresh same-fixture R01C render matches the P010 overwrite exactly at each size. The older R01C images have been restored byte for byte as historical evidence. The two current fixture renders are verified separately. P010's own inspector captures depict the new feature and remain in its review folder. The original [88/88 P010 GPU report](gpu.json) is retained.

The [parity checker](verify_parity.py) compares scratch renders with the matching Git revision. The P010 closed default and closed mixed-hand views use their own P010 baselines, which match the viewport configuration. All 20 P009-overwritten PNGs match their original Git blobs in the restored review folders.

## Owner preview

From `D:\Dev\MagicOdyssey` in PowerShell, build once and launch each mode separately.

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_windows.ps1
.\build\windows\MagicOdyssey.exe -- --preview-inspector=full
.\build\windows\MagicOdyssey.exe -- --preview-inspector=full --preview-size=1920x1080
.\build\windows\MagicOdyssey.exe -- --preview-inspector=full --preview-size=1280x720
```

Hover and left-click a Creature, then select the leftmost opponent Attack-row Creature for the buffed audit. Scroll to its Equipment, open either item, and press **Back**. Scroll again and press **Update preview**. Use ESC to close the panel. Hover a hand card, move into its raised body, and right-click it. ESC closes inspection, and ESC on the board exits the preview.
