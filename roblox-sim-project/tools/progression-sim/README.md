# Progression simulator

Models a typical active Mochi Frogs player (collect, sell, buy upgrades, open areas, hatch the
best egg, rebirth when affordable) against the numbers in `GameConfig.luau`.

- `sim.py` – shared game rules (eggs, odds, merges, mutations); first-pass greedy model
- `sim2.py` – typical-player model used for tuning (`python3 sim2.py '{"rb_growth":3}'`)
- `calib.py` – fits a rebirth cost table to target minutes per run
- `final.py` – reports milestone timings for the shipped table, with and without 2x Cash (sim2 floor)
- `sim3.py` – full-income model used for Act 2/3 tuning: sim2's player plus Frog Index (entries,
  mutated entries, milestones), Sanctuary trophies and luck, Landmarks, Runaway Pearls / Giant Mochi
  Frog (scaled by a `catch` rate), World Events and the Lucky Charm upgrade (`LUCK_UP`). `python3 sim3.py` reports catch 0 / 0.35 / 0.7;
  `sim3.fit(...)` refits a slice of the rebirth table to target run minutes

Mirror any GameConfig balance change here before re-running.

This model covers all 12 Egg Families and all 8 Areas (Lily Marsh through Starfruit Grove),
including Area sell bonuses and the R10 extra plot pad. It does not model Landmarks, Runaway
Pearls, the Merge Chain, or the offline cap, so its numbers still run slightly slower than real
active play. Treat them as a conservative floor, not a forecast.

`sim3.py` closes that gap. Calibration: on the pre-2026-12-19 table it puts a near-perfect player
(catch 0.7-0.9) at R15 in 3.5-3.8h, matching the ~4h playtest. A single run's median is noisy
(about +/-20%, luck and mutations snowball), so read curves as trends.
