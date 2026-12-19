# Progression simulator

Models a typical active Mochi Frogs player (collect, sell, buy upgrades, open areas, hatch the
best egg, rebirth when affordable) against the numbers in `GameConfig.luau`.

- `sim.py` – shared game rules (eggs, odds, merges, mutations); first-pass greedy model
- `sim2.py` – typical-player model used for tuning (`python3 sim2.py '{"rb_growth":3}'`)
- `calib.py` – fits a rebirth cost table to target minutes per run
- `final.py` – reports milestone timings for the shipped table, with and without 2x Cash

Mirror any GameConfig balance change here before re-running.

This model covers all 12 Egg Families and all 8 Areas (Lily Marsh through Starfruit Grove),
including Area sell bonuses and the R10 extra plot pad. It does not model Landmarks, Runaway
Pearls, the Merge Chain, or the offline cap, so its numbers still run slightly slower than real
active play. Treat them as a conservative floor, not a forecast.
