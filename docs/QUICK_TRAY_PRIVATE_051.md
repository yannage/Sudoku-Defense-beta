# Quick Tray · 0.5.1

The private test uses **Sudoku Defense Demo**, app 5670270, depot 5670271, branch `hard-siege-qa`. The start screen says **Quick Tray**. The campaign retains its existing save format, 50 rounds and difficulty curves. The standard demo still ends after a single wave.

## Try it in 30 seconds

Choose **Play 15** with the default 18 towers. On the board, press **A → A → RB → A**. The first press opens the selected tower. The next three fit Frost, switch towers and fit the second copy. Try **X** twice to undo both fits. Select Range on a tower with space to compare the mint current radius and amber proposed radius.

| Action | Controller | Mouse, touch or keyboard |
| --- | --- | --- |
| Open Quick Tray in Prepare or Battle | A | Click or tap a tower, or press Space on the selection |
| Switch towers | LB / RB or aim with the left stick and release | Select another tower or use Q / E |
| Choose a module | Left / right on the D-pad | Hover or use the arrow keys |
| Fit the strongest available copy | A | Click or tap its card, press Enter, or drag the card to a tower |
| Upgrade this tower | Y | Upgrade button or Y |
| Return a module | Up, left / right, then A | Click or tap a filled socket |
| Undo the last edit in this tray | X | Undo button or X |
| Open targeting, swaps and number upgrades | Down from the module row | Details or down arrow |
| Leave the tray | B from the module row | Back or Escape |
| Plant a reserve during battle | LT + A, choose a square and a number | Reserve seeds, then select a square and a number |

Opening the tray pauses combat. The next free socket glows, and the tray keeps the same module highlighted across towers. Empty stacks remain in place until the tray closes, so a double press cannot fit a different kind. A full tower requires an explicit return or swap. Use Details for individual copies. Closing the tray or opening Details ends the undo history.

An emergency placement that visibly conflicts with the board asks for a second selection of the same number before spending a seed and adding corruption. Other answers still use the ordinary game rules. A successful placement opens the new tower immediately. On the board, Y still launches the wave in Prepare and X still opens Modules.

## Verification

- The private demo flow exercises the two-tower example, refunds, launch, retry, reward spending and rematch on the same board.
- The controls test covers controller events, keyboard input, clicks, taps, dragging, depleted stacks, full towers, aiming during purchases and paused battle. The history test covers identity, credits and achievement counters.
- Both rendering paths run the standard and private demo flows. The private package contains Windows and Linux builds. The Linux export runs a startup check during packaging.
- Desktop rendering checks include 1280 × 800 and a portrait layout. Simulated controller and touch input still need a physical Steam Deck playthrough. Windows launch also needs a Windows test.

See the [demo build instructions](../steam/demo/README.md) and [Wild Growth trial guide](WILD_GROWTH_PRIVATE_050.md).
