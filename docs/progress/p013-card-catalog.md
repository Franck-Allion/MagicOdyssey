# P013 CardCatalog

`CardCatalog.load_and_validate(directory)` discovers `.tres` files below the supplied directory in sorted resource-path order. The first pass loads typed definitions and calls the existing P011 and P012 validators. The second resolves SUMMON references against the candidate catalog and checks for a Creature definition. Forward references work without a fixed card count. [Loader](../../scripts/catalog/card_catalog.gd)

A successful load publishes the entire index. An initial rejection leaves an empty index, and a failed reload retains the last valid index. Callers must check the return value before starting a match. Lookups return independent printed resource graphs. Each diagnostic carries a file path, definition ID when available, field path and reason. Godot load errors include parse, dependency and type-assignment failures, even when the engine returns a resource. Godot can silently coerce some scalar assignments before returning the typed resource. The catalog validates the resulting values.

The loader uses Godot's logical resource directory listing so an exported PCK can present the original `.tres` names. The two slot enums retain their serialized Weapon and Protection values of 0 and 1. The operation enum alone has an unset value. [Godot ResourceLoader](https://docs.godotengine.org/en/stable/classes/class_resourceloader.html#class-resourceloader-method-list-directory)

## Verification

| Check | Result | Exit |
|---|---|---:|
| Godot 4.7.2 import | Passed | 0 |
| Focused P013 suite | 89/89 passed, including L1-B32 rejection and dependency reload | 0 |
| Mandatory native suite | 4,270/4,270 passed, including P011 and P012 | 0 |
| Isolated Windows release export and execution | Mixed catalog discovered through binary remaps. Loaded nested data and rejected a bad reload while retaining the prior index. | 0 / 0 |

The rejected fixtures intentionally exercise Godot parser and assignment errors. The full suite also emitted the existing HUD anchor warning. Logs and the isolated export probe are in `build/p013/`. The native gate uses `--headless --path . --script res://scripts/tests/test_runner.gd`.
