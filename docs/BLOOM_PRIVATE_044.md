# Sudoku Defense 0.4.4 · Private Bloom preview

This branch builds on the 0.3.39 Hard Siege source at `999c5ed8401c7c540e8fbf7fb3bfb7d085733624`. Only the isolated demo package belongs on the private `hard-siege-qa` branch of Steam demo 5670270, depot 5670271. No public release or full-game Steam update is part of this test.

## Play a wave

1. Press **A** on **Play 15**. The trial starts in Prepare on seed 2046 with 18 towers and a reproducible kit. The gold path appears after Solve. The green box marks Bloom.
2. Keep the suggestion or press **B** on the board to cycle planted 3×3 boxes along the path. Mouse players can click the Bloom control. **X** opens the workshop. Back closes it without moving Bloom.
3. Launch with **Y**, Enter or the launch button. Bloom fires once when a runner, tank or boss enters the selected box. It damages and slows the group. You can reposition it until it fires.
4. Compare damage, wave time and enemies caught. **Retry defense** returns to the same pre-launch board, loadout and Bloom selection. Change one choice and replay.
5. Try Hard Siege rounds 1, 5, 10, 15 and 20 with seven, eighteen or all 45 towers. Choose **Solve** to start with the untimed puzzle. The selector uses the D-pad and **A**. **Y** starts the chosen setup.

Each trial ends after one wave. Prepared trials use supplied gear to repeat the same encounter. They do not simulate the gear a specific campaign earns. The private profile is **Sudoku Defense Bloom Preview**. It writes preferences separately and has no achievement integration. See [the build instructions](../steam/demo/README.md).

## Changes in the campaign source

New runs use a shorter opening, inline guidance, the option to skip reward management, quick equip, gear presets and a preview of compatible equipment from the last board. Opening the next puzzle takes one action. Replacing a saved campaign requires confirmation. Existing 0.3.39 campaigns retain their combat rules.

New encounters bring enemies in two or three packs and skip empty gaps. Bloom, target selection, reduced returns from overlapping fire and revised placement rewards give the player a reason to care about positioning even on a completed board. The campaign still spans 50 rounds. Its title, progression and save flows are tested in the source project and are outside the one-wave demo.

## Automated observations

- At 1280 × 800 the private selector and results fit without scrolling. Simulated controller input opened Round 15 on one press, moved Bloom, launched a wave and restored the same inventory and board on retry. Pointer and controller tests cover moving Bloom, entering the workshop, closing it and launching after a complete solve.
- A 0.05-second-step run of the staged Round 15 trial with 18 towers and the suggested central Bloom took 18.7 simulated seconds and eight core damage. On the 45-tower version, choosing the upper right box prevented the six damage taken with the default upper left selection. Only the selected box changed between the two runs.
- On three fully solved Hard Siege openings with no upgrades or gear, time with an empty route was about 10% of battle time, down from 55% on 0.3.39. First damage occurred on rounds 15, 15 and 10 for seeds 1023, 2046 and 4092. With earned gear, the full-board family-spread strategy on seed 1023 still cleared all 50 without leaks. This leaves a balance question for expert play.
- Automated checks cover legacy save handling, both board implementations, encounter scheduling, tactics, equipment and campaign menus. These are headless checks. Physical Steam Deck play, Windows runtime, suspend/resume, GPU presentation and human readability remain to be assessed before a public release.
