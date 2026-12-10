# Sudoku Defense 0.3.39 — Hard Siege campaign balance

Release candidate for the full game and existing one-wave demo. This supersedes
the private 0.3.38 review builds; those are not retail packages.

## Full game

- Hard Siege has a deterministic encounter layout on every round. Rounds 5,
  10, 15 and 20 keep their reviewed layouts. The remaining rounds introduce
  tighter runner packs, then shield escorts and blinking threats. The later
  boss waves bring the boss forward and layer multiple packs.
- Late blink destinations reach progressively farther into the route, with a
  visible wind-up and room between the landing point and core. Frost delays a
  jump; downstream fire gives the defense a second chance.
- A first Gravity shove is unchanged. After Round 20, repeated shoves during an
  off-balance window no longer pin the same enemy near the entrance. No
  across-the-board enemy HP, loot, or easier-difficulty changes.
- Old in-progress waves retain their original lineup, timing, and effects.
  New waves use the released plan. The ordinary Steam-enabled profile,
  achievements, and save identity are preserved.
- The solve route stays hidden during Solve; the route is visible during Prepare
  and combat. Wave Intel colors shield and blink entries. The ordinary demo
  stays one guided or free-play board with no trial routes or special gear.
  Chain Relay remains an experiment and is not enabled in this release.

## Automated evidence

Ten earned-gear Hard campaigns across three deterministic seeds and two
placement budgets were run via the normal progression API, not the demo or
seeded trial arena. Eight cleared all 50; the two weaker concentrated builds
lost at Rounds 48 and 49. Every wave reached a result. Both full-board strategies
and all three 18-placement distributed family cases cleared 50 without leaks.
By contrast, both more concentrated policy variants leaked in 18-placement
campaigns; losses aren't guaranteed in a human replay. The matched 0.3.38 test
matrix had no leaks and one exceptionally long Round 44 went past the
180-second test guard; that seed/policy completed the new 50-round run.
These strategies solve instantly and do not model a human win rate.

The regression suite checks all 50 Hard previews and actual spawns, all Easy
and Medium rounds, the four private milestones, old and new mid-wave save
loading, deep blink wind-up/landing, and Gravity recovery. This is not physical
Deck certification or a live two-device Steam Cloud check.
