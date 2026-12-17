# Progression simulator

Models a typical active Mochi Frogs player (collect, sell, buy upgrades, open areas, hatch the
best egg, rebirth when affordable) against the numbers in `GameConfig.luau`.

- `sim.py` – shared game rules (eggs, odds, merges, mutations); first-pass greedy model
- `sim2.py` – typical-player model used for tuning (`python3 sim2.py '{"rb_growth":3}'`)
- `calib.py` – fits a rebirth cost table to target minutes per run
- `final.py` – reports milestone timings for the shipped table, with and without 2x Cash

Mirror any GameConfig balance change here before re-running.
