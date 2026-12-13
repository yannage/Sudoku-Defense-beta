# Rewards · 0.5.2

The Steam playtest target is **Sudoku Defense Demo**, app 5670270, depot 5670271, on the restricted `hard-siege-qa` branch. The trial starts at **Rewards / Private Demo / 0.5.2**. Use [the private builder](../steam/demo/README.md). The standard demo still ends after one wave. No campaign files or Steam achievements are written by the trial.

## Try it on Deck

1. Select **Play 15** with the default 18 towers. Press **Y** to launch the defense. Let it play through without changing the kit.
2. On a clear, press **X** to open the affordable batch. The reference run opens four chests for 22 of 24 fragments. The Epic chest stays sealed. **A** can also skip the batch and start a rematch with all unopened chests.
3. Press **Right → A** on the first reward to inspect Nova, then **A** to pin it. **LT** shows each roll. On the 3×3 grid, **X** switches to one-use boosts.
4. **RB** from Modules opens Lucky Swap. Compare both offers for free. **B** keeps the spare, **A** takes the selected trade for 10 credits. **Y** from the receipt highlights what you received.
5. **Y** on Modules, or **A** from Rewards or a completed trade, rematches with the new inventory. Press **A** on a tower, then **A** once more to fit the pinned effect. **X** in Quick Tray undoes it.

**Start** on Rewards opens the round options. Camp upgrades, retrying the original kit and choosing another board live there. Retry restores the snapshot taken at launch, including its original inventory. Rematch keeps fitted copies, medals, pins and earned rewards, returns temporary reserve gear and refills the core. Neither advances to another campaign round.

## What changed

- Selecting a chest changes the proposed batch. The fragment total and remaining balance update before spending. Opening validates the whole selection first. Automatic opening uses the same model and shows the rewards in place.
- The nine module families match Quick Tray in name, icon and order. Copies keep their own IDs and strength. The grid includes fitted copies. Gear returns before a new campaign board, while rematches keep existing fits. The strongest free copy goes first when fitting a stack.
- During play, **X** opens the fitting drawer. Its **3×3** button or **View** opens the same grid with access to boosts. **B** returns to fitting and **Y** returns to the board. The original drag, batch selection and saved loadouts are still available.
- The old chest purchase and repeatable spin have been removed. Lucky Swap selects a weak spare from a plentiful family and excludes equipped and saved copies. The new effect keeps the roll's rarity and power. Reloading preserves the trade limit and cannot reroll the offers. No combat or Sudoku random draws are consumed by viewing or taking a trade.
- Keyboard shortcuts on Rewards include arrows, Enter, Escape, Q/E, X, Y, D for details and P for options. Keys 1–9 select effects in grid order. Pointer users can select a card and release away from a payment button to cancel.

## Verification

The private staging test plays real waves, checks the handoff through rewards, validates the original-kit retry, tests the rematch and confirms the ordinary Fresh Board remains Easy. The native and canvas test paths exercise controller buttons, input remapping, pointer and touch, saves, protected copies, failed purchases, duplicate inputs and the one-wave cap. The builder checks native Linux startup. Desktop validation at 1280×800 does not establish physical Steam Deck input feel or Windows startup.
