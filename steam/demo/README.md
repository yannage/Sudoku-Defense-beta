# Sudoku Defense Demo

From the repository root, run `python steam/demo/build.py` with Godot 4.7.2 and its matching Linux and Windows export templates installed. Use `--godot <path>` to select the editor, or `--check-only` to run both renderer tests without exporting. The tests play the guided wave through its chest reward, replay on a fresh board, and check that demo play does not create campaign saves or achievements.

The builder stages a temporary Godot project with the **Sudoku Defense Demo** user-data directory. Only preferences persist. Both play modes end after one wave. Steam opens the base-game store page from the results screen. The demo ships without the Steam native extension or an app ID file.

Upload `release/demo/Sudoku-Defense-Demo-Depot-5670271.zip` to depot **5670271** under demo App ID **5670270**. The root launch paths are `SudokuDefenseDemo.exe` (Windows) and `sudoku-defense-demo.x86_64` (Linux). Platform-specific ZIPs are alongside the combined depot.

## Private Lucky Slots playtest · 0.5.4

In Prepare or a paused battle, press **A** on a tower. Use **D-pad left/right** to choose a module, **A** to fit it and **LB/RB** to switch towers. **Up** selects fitted gear and **Down** returns to the cards. From the cards, **Down** opens Details.

Read the [Lucky Slots controls and test sequence](../../docs/LUCKY_SLOTS_PRIVATE_053.md) for the victory screen, module grid, Quick Tray pins and Lucky Slots.

See the [Quick Tray controls and test sequence](../../docs/QUICK_TRAY_PRIVATE_051.md). From Prepare on Play 15, use **A → A → RB → A** to fit Frost on two towers. **X** undoes a tray edit. **B** closes the tray before launch.

See the [Wild Growth trial guide](../../docs/WILD_GROWTH_PRIVATE_050.md) for boss counters and the new controls.

Run `python3 steam/demo/build.py --private-test` for the trial package or add `--check-only` to exercise it without exporting. The private depot archive is `release/demo-private/Sudoku-Defense-Demo-Depot-5670271.zip`. It belongs on a restricted test branch of demo App **5670270** only. This command builds locally and does not change Steam.

The private title displays the game version and uses a **Sudoku Defense Bloom Preview** profile. The standard builder excludes the private launch script entirely. Trial runs and their retry snapshots live in memory. Preferences belong to the isolated preview profile.

- **Play 15** opens Prepare on the 18-tower board pictured in the design review. Press **B** to move Bloom. Use **LT + B** to change shape or **LT + Y** to toggle Overgrowth. Release LT and press **Y** to launch. Pointer controls are beside Launch wave.
- Use the D-pad and **A** to select Hard Siege rounds 1, 5, 10, 15, 20, 25, 35, 45 or 50. Select **Solve** to play Medium Sudoku untimed from the beginning, or choose 7, 18 or a complete 45-tower board. Press **Y** to play directly from the selector. Every trial ends after one wave.
- Trials use seed 2046 and a reproducible set of supplies. Prepared boss encounters include upgraded towers and a fitted module set. Later test rounds start with example campaign progression. The same target cells and equipment apply at each tower count within a round. When a cell is blank the nearest planted tower takes its place. On a manual Solve board, the modules start unequipped.
- **Retry defense** restores the board, modules, credits and Bloom choice at launch. **Fresh board** and **Guided wave** play the ordinary single-wave demo.
- A trial victory goes straight to Rewards. Press **X** to open the selected chests, **Y** to see Modules, or **A** to rematch immediately. The D-pad selects a chest or reward. Press Down to return to the main action. **LB / RB** change tabs. **Start** opens Camp and retry options.
- **Rematch** restores the same board in Prepare with updated gear and earnings. **Retry with original kit** restores the previous launch unchanged. Neither option advances the campaign or writes a save.
