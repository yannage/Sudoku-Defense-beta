# Lucky Slots · 0.5.3

Playtest on **Sudoku Defense Demo** (5670270), depot 5670271, private branch `hard-siege-qa`. The private menu reads **Lucky Slots / Private Demo / 0.5.3**. The [private builder](../steam/demo/README.md) packages the same one-wave trials for Linux and Windows. The public demo, difficulty curves and 50-round campaign boundaries are unchanged.

## Try the cabinet

1. Choose **Play 15** with **18 towers**. Keep the starting kit and press **Y** to launch.
2. After the win, press **LB** once from Rewards. Entering Lucky Slots is free. The same cabinet is available from Camp.
3. Press **A** or click the lever to spend 10 run credits. During the roll, press **A** again to reveal immediately for free. On the unmodified reference route the three pulls award two fragments, Rare Blast, then 25 credits.
4. Use **Left / Right** or tap a previous spin to review it. The footer shows that spin's opening and closing balances. The top bar always returns to the current balance. **X** goes to the matching module family, boosts or chests when the prize has a destination. Nothing needs claiming.
5. **B** returns to Rewards. **Y** rematches in trials or advances the campaign. Existing Quick Tray pins and chest batches still work.

To check the **jackpot**, select **10** and **Full** in the private setup, then launch the wave with the starting kit. The first spin on that reference route is three chests. It deposits a Legendary Blast module and 25 credits, a net gain of 15 credits. These examples use the trial's regular seed and the same payout code as the campaign. Board changes or a new wave can change the result.

## Payouts

Spins are optional and use earned run credits. Up to three spins are available after each successful wave. The price is fixed, no equipment is consumed and the machine never spins automatically.

| Center row | Chance | Prize | Net credits |
|---|---:|---|---:|
| Three chests | 3% | Legendary module and 25 credits | +15 |
| Three blooms | 11% | Rare module | −10 |
| Three credit cubes | 16% | 25 credits | +15 |
| Any pair | 30% | One single-use boost | −10 |
| All different | 40% | Two fragments | −10 |

The game draws one result from the displayed table, then builds a matching reel line. The symbols show the result of that draw. Spins use a separate generator and leave the puzzle, combat and chest streams alone. Each successful spend records a receipt before animation. Campaign reloads restore the result and remaining spin count without granting prizes again. Previous Lucky Swap purchases remain settled. Rematching carries the earned inventory and balances onto the same board. Retrying with the original kit restores the launch snapshot.

Reduced motion skips drum travel, particles and controller vibration. Sound follows the existing effects and mute settings. The animated version stops the three reels at 0.52, 0.83 and 1.16 seconds, then shows the prize at 1.24 seconds.

## Verification paths

- `test_reward_economy.gd` covers the five outcomes, balance changes, generator isolation, backward-compatible saves and malformed receipts.
- `test_reward_pointer.gd` and `test_controller_flow.gd` cover controller actions, touch cancellation, double presses, the lever, immediate reveal, inspecting winnings and history, reduced motion, held keys and depleted credits.
- `steam/demo/test_private_demo.gd` covers the actual trial, Camp entry, a timed spin, a rematch with winnings and the original kit retry.
- Check audio, D-pad feel, vibration and small text on a physical Deck separately from the 1280 × 800 desktop rendering checks.
