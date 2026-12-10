# Hard Siege review build 0.3.38

Review candidate only. Neither the public demo nor the retail default is intended
to change. The packages were built from
[3e44727b070231613827325918f18bf96ab71726](https://github.com/yannage/Sudoku-Defense-beta/commit/3e44727b070231613827325918f18bf96ab71726).
The test/evidence follow-up does not change shipped gameplay or packaging code.

- Round 5: two tighter groups of fast runners behind cyan shield escorts. Spawn
  count, health and the preceding enemy lineup stay the same; pressure comes
  from speed and overlap instead of a health increase.
- Rounds 10 and 15: keep the existing boss ambush and breakthrough behavior.
- Round 20: two blinking runners come at different points, with an early boss
  between them and two shield escorts. The spawn and coin budgets stay the
  same as before. Wave Intel now uses matching shield and blink colors.
- The private demo lets the tester jump to 5/10/15/20. The 12 supplied modules
  and Chain Relay remain trial-only. The normal demo still has Guided/Free
  Play. The full beta plays a complete campaign with earned gear and keeps beta
  saves, settings and achievements out of the retail profile; Steam Cloud
  writes and achievement unlocks are disabled in that export. This is not a
  migration path for an existing retail save.
- Active waves saved on the earlier supported encounter versions keep their
  original spawn plans when resumed. Only newly launched rounds adopt V5.

## Evidence

252 in-memory matchups compare new waves to the previously played 0.3.37 plans:
four rounds x three fixed seeds x three placement budgets x seven equipment
policies. Round 5's 18 lower-gear partial boards were 17 clear with no damage and
one with two damage; their deepest runner advanced a median four percentage
points farther. Rounds 10 and 15 retained the old outcomes. In Round 20,
median boss depth increased 16 points and runner depth increased seven points;
37 of 63 runs leaked at least once, versus 33 previously. These are diagnostic
probes, not player outcomes. Well-equipped towers can still stack effectively
on some sparse boards; this candidate changes encounter pressure, not the
viability of every build.

Four Hard campaign probes using earned gear and 18 or full-board placements
reached and cleared Round 20 without leaks, both spread and stack policies
represented. The comparison does not cover actual player solve time or
execution errors. Keep physical Steam Deck feedback and any retail release
decision separate. We did not change normal loot.

On the exact ZIPs, native Windows and Linux (WSL) launches passed. Headless
native and canvas-source demo suites both reached the end of each trial.
Physical Deck, interactive Steam install, and two-device Cloud are not implied.

**Steam combined archive SHA256**

- Demo depot 5670271: 4b9f6ed479f54aa7326daa907dd3fe7132c5c27ec99b3e9a1a6bbdc1f8b5b253
- Full depot 3721151: 8abbbf9755f77bf8fa984db0e16f44772450d69b5560100c0f4b2bc283883c24

