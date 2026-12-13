# Sudoku Defense 0.5.0 · Wild Growth

Private Steam demo test for app 5670270, depot 5670271, branch `hard-siege-qa`. Rollback build 27359647 is Workshop 0.4.5. The retail campaign has 50 rounds. Each demo trial ends after one wave. The standard demo excludes the private selector, stocked kits and rematches.

## Try it on Deck

Select **Play 15** for a quick fight against the Iron Snail. Use the initial 18 towers or select **Full** to compare two defenses with identical equipment. On the full board, try the recommended Box first. Retry with the original kit, switch to Row and move it to Row 1. At a fixed simulation step of 0.05 seconds, the default defense took six damage and Row 1 kept the core untouched. Live timing and changes to the kit can change the result.

| Action in Prepare | Controller default | Keyboard | Pointer |
| --- | --- | --- | --- |
| Select tower | LB / RB or left stick | Arrows | Point toward a tower |
| Open workshop | A | | Click tower |
| Move armed Bloom | B | B | Bloom tile |
| Change shape near selection | LT + B | V | Change shape |
| Toggle Overgrowth | LT + Y | O | Overgrowth switch |
| Launch | Y | Enter | Launch button |

The chords use the remappable precision, cancel and advance actions. Release LT before launching. Movement stays available in combat until the first runner, tank or boss enters the zone. Each wave has one automatic charge. Boxes hold a pack for two seconds, rows hit harder and columns slow enemies more strongly. A planted tower and a nearby route segment make a target available.

Overgrowth sends the starting roster together. Non-boss enemies in the initial rush move 20% faster. Each leak costs one additional core point. Spore summons still occur during the fight. The last three enemies unlock the optional cleanup speed. A win earns a flower for the run. Zero damage earns gold, one to three earns silver and higher damage earns bronze. The best flower and count persist through campaign saves. They have no effect on power, currency or drop rates. Each new round defaults to regular packs.

## Encounters

| First appearance | Rematch | Boss | Counter |
| --- | --- | --- | --- |
| 5 | 30 | Burrower | Cover the amber square where it surfaces. |
| 10 | 35 | Spore Mother | Aim splash at the swarm that splits off. |
| 15 | 40 | Iron Snail | Attack from behind while the front plates are closed. |
| 20 | 45 | Strangler | Space out key towers so vines cannot bind all of them. |
| 25 | 50 | Garden King | Protect the exit and cover the dig landing with splash. |

The trial selector includes 1, 5, 10, 15, 20, 25, 35, 45 and 50. The later trials include example progression. The five backgrounds change every ten rounds, from meadow to mushroom forest, autumn woodland, crystal garden and ancient sanctuary. The soundtrack changes instruments with each region and adds rhythm as pressure rises.

## Verification and scope

Use the [demo builder](../steam/demo/README.md). The standard and private checks run with isolated profiles on both board implementations. The retail tests in `godot/scripts/build_exports.py` include formation targeting, boss mechanics, suspended battles, audio, gardens, attacks, mouse and controller input and the solve-to-reward flow. The latter can record frames with the environment variable `WILD_FRAME_DIR` set to an existing absolute directory and a real display. Use `--no-steam` for isolated tests.

Mid-wave saves from earlier versions keep their original boss behavior. Earlier Bloom saves default to Box with Overgrowth off. The Sudoku solution, route rules, economy and gear management stay in place. The bright lane is excluded from the floor color sample in the board readability test. The contrast thresholds are unchanged.

Desktop testing at 1280 × 800 with software OpenGL and injected input does not establish physical Deck frame rate, battery use, suspend/resume behavior, input feel or Windows startup.
