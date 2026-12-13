# Sudoku Defense 0.4.5 · Tower workshop

This update follows the tested 0.4.4 Bloom preview. The private build is for **Sudoku Defense Demo** (5670270), depot 5670271, branch `hard-siege-qa`. The normal one-board demo excludes the rematch and trial scripts. The 50-round campaign, saves, Bloom timing, damage rules, costs, currency rewards and spin probabilities are unchanged.

## First pass on Deck

1. Choose **Play 15**. In Prepare, press **A** to open a tower. **LB / RB** step between towers. **Y** buys one level for the current board at the displayed price. Use the separate number upgrade to raise every tower with the same digit for this run.
2. Choose **+** to inspect spare modules. Preview the effect before fitting one for free, or select Quick Fit. On a filled socket, **A** opens a comparison. Choose a replacement, Remove, or Keep fitted. **B** returns one step. Aiming, cursor drag, touch and the mini-grid still work.
3. Press **X** to open Modules. With a tower selected, mark modules with **A**, then press **Y** to install the batch. Boosts are single-use items. A module can be moved or swapped. After a campaign wave its ownership carries forward.
4. Close the workshop with **B**, then press **Y** on the board to launch. After a win, press **Up** from Retry to reach Chests and Camp. Open an affordable chest with fragments. Inspect the newly awarded item from the receipt.
5. Camp sells upgrades for credits. Its optional Lucky Spin page opens on View odds. A separate action spends 10 credits. The receipt shows the net credit change. Won chests still require fragments to open.
6. On the private results screen, **Rematch with rewards** replays the board with the earned kit. **Retry with original kit** restores the last launch snapshot. No path advances the demo to a second campaign round.

## Verification scope

The tests use Godot 4.7.2 with isolated preferences. Controller tests inject press, release and hold events through the game input path. Coverage includes the one-press upgrade, unaffordable purchases, replacing and removing modules, changed ownership, keyboard and mouse controls, drag, auto-opening, reduced motion, remapped input, chest focus and spending, Camp odds and receipts, ordinary retry and the one-wave rematch. The launch and reward flows run at 1280 × 800. Compact layouts and portrait controls have separate checks.

The two board implementations are exercised headlessly. GPU presentation, physical Steam Deck controls, Windows launch, suspend and resume still need hardware review. See [demo packaging](../steam/demo/README.md) for the isolated build commands.
