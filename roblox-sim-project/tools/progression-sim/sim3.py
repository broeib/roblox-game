"""Full-income progression model (sim2's player + every income source GameService applies).

Adds what sim2 leaves out:
  - Frog Index: +3% per base entry, +2% per mutated entry, plus the Index milestones
  - Sanctuary trophies (earn + luck), pinned greedily whenever it raises income
  - Luck (Sanctuary + Index milestone + Rebirth 5) applied to tier odds and mutation rolls
  - Landmarks: Lily Fountain (x1.1 value, R5), Lantern Pond (drops 10% faster, R10)
  - Runaway Pearls and the Giant Mochi Frog burst, scaled by a catch rate (0 = idle floor)
  - World Events as an average uplift (90s of every 360s)
Not modelled: Merge Chain, offline earnings, daily rewards, Luck potions, trades.

  python3 sim3.py                    # report at catch 0 / 0.35 / 0.7
  python3 sim3.py '{"catch":0.5}'    # one report with overrides
"""
import random, sys, json, statistics as st
from multiprocessing import Pool
import os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import sim

PV = sim.PV
MUT = sim.MUT  # (mult, hatch chance, merge chance)
TABLE = [1000, 8.5e04, 2e06, 2.2e08, 1.375e09, 4.5e09, 1.625e10, 2.5e10, 3.75e10, 5e10, 2e11, 2.25e11, 3.25e11, 5.5e11, 1e12, 1.75e12, 2.75e12, 4.5e12, 1.5e13, 2e13, 3.5e13, 6.75e13, 1e14, 1.25e14, 2.75e14, 4e14, 7.75e14, 1e15, 1.5e15, 2e15, 3.5e15]
SANCT_GATES = [1, 4, 8, 10, 14, 18, 22, 26, 30]
SANCT_EARN = [0.04, 0.07, 0.12, 0.18, 0.28, 0.45]
SANCT_LUCK = [0.02, 0.04, 0.07, 0.12, 0.20, 0.35]
SANCT_MUT_EARN = [1.0, 1.4, 2.0, 3.0]
SANCT_MUT_LUCK = [1.0, 1.3, 1.8, 2.5]
IDX_MS = [(10, .10, .10), (20, .20, .20), (35, .35, .35), (50, .55, .50), (75, .85, .75)]
UP = [(150, 1.85, 50), (400, 3.5, 20)]  # Pearl Value, Frog Speed
LUCK_UP = (25e9, 2.4, 10, 10, 0.05)  # Lucky Charm: BaseCost, Growth, Max, RequiredRebirths, luck per level

BASE = dict(eggs=list(sim.EGGS), areas=dict(sim.AREAS), rb_table=TABLE, tail=1.2, rb_step=0.6,
            eff=0.65, quest=0.2, up_secs=60, catch=0.35, events=1.1, cash=1, hatch_secs=3, hours=60)


RW = dict(secs=45, statue_secs=15, r16=1.25, honeycomb=1.25, golden=5, shower=1.5)


def runaway_per_pps(R, rw=None):
    """Seconds of Plot pearl output that Runaway Pearls add per second, if every one is caught."""
    rw = RW | (rw or {})
    if R < 1:
        return 0.0
    freq = (1.33 if R >= 9 else 1) * (1.25 if R >= 20 else 1)
    rate = freq / 52.5
    vm = (rw["r16"] if R >= 16 else 1) * (rw["honeycomb"] if R >= 25 else 1)
    golden = (1 / 8) * (2 if R >= 17 else 1) if R >= 13 else 0
    each = vm * (1 + golden * (rw["golden"] - 1)) * (rw["shower"] if R >= 11 else 1)
    statue = 0
    if R >= 15:
        statue = (5 if R >= 23 else 3) / (120 if R >= 28 else 180)
    return (rate * rw["secs"] + statue * rw["statue_secs"]) * each


def odds(e, luck, EGGS):
    o = EGGS[e][4]
    minT = next(i for i, x in enumerate(o) if x > 0)
    out = [0.0] * 6
    rare = 0
    for i in range(minT + 1, 6):
        out[i] = o[i] * luck; rare += out[i]
    if rare > 100:
        out = [x * 100 / rare for x in out]; rare = 100
    out[minT] = 100 - rare
    return out


def run(seed, P):
    EGGS, AREAS = P["eggs"], P["areas"]
    sim.EGGS[:] = EGGS
    rng = random.Random(seed)
    s = dict(t=0.0, coins=25, units=[(0, 0, 0)], R=0, bought=[0] * len(EGGS), up=[0, 0, 0],
             base={(0, 0)}, muts=set(), areas=set(), sanct=[])
    ms = {"runs": []}; runstart = 0

    def val(u): return PV[u[1]] * EGGS[u[0]][3] * (MUT[u[2] - 1][0] if u[2] else 1)
    def sbuff(u): return SANCT_EARN[u[1]] * SANCT_MUT_EARN[u[2]]
    def sluck(u): return SANCT_LUCK[u[1]] * SANCT_MUT_LUCK[u[2]]
    def idx():
        total = len(s["base"]) + len(s["muts"])
        me = ml = 0
        for c, e, l in IDX_MS:
            if total >= c: me, ml = e, l
        return 1 + 0.03 * len(s["base"]) + 0.02 * len(s["muts"]) + me, ml
    def luck():
        charm = 1 + LU[4] * s["up"][2] if LU else 1
        return (1 + sum(sluck(u) for u in s["sanct"]) + idx()[1] + (0.15 if s["R"] >= 5 else 0)) * charm
    def sell_bonus(): return max([1.0] + [AREAS[a][2] for a in s["areas"]])
    def interval(): return 2 * 0.93 ** s["up"][1] / (1.1 if s["R"] >= 10 else 1)
    def mult(sanct=None):
        sanct = s["sanct"] if sanct is None else sanct
        return ((1 + s["R"] * P["rb_step"]) * idx()[0] * (1 + sum(sbuff(u) for u in sanct))
                * (1 + 0.1 * s["up"][0]) * (1.1 if s["R"] >= 5 else 1) * sell_bonus() * P["cash"] * P["events"])
    def inc(units=None, sanct=None):
        units = s["units"] if units is None else units
        pps = sum(val(x) for x in units) / interval()
        return pps * mult(sanct) * (P["eff"] + P["catch"] * runaway_per_pps(s["R"], P.get("rw"))) * (1 + P["quest"])
    def cap(): return 13 if s["R"] >= 10 else 12
    def rbcost():
        T = P["rb_table"]
        return T[s["R"]] if s["R"] < len(T) else T[-1] * P["tail"] ** (s["R"] - len(T) + 1)
    def price(e): return EGGS[e][1] * 1.2 ** s["bought"][e]
    LU = P.get("luck_up", LUCK_UP)
    def upcost(i):
        if i == 2:
            if not LU or s["R"] < LU[3] or s["up"][2] >= LU[2]: return None
            return LU[0] * LU[1] ** s["up"][2]
        b, g, mx = UP[i]; return None if s["up"][i] >= mx else b * g ** s["up"][i]
    def record(u):
        s["base"].add((u[0], u[1]))
        if u[2]: s["muts"].add(u)
    def rollmut(kind, cur, L):
        for i in range(3, cur, -1):
            if rng.random() < MUT[i - 1][1 if kind == "h" else 2] * L: return i
        return cur
    def merge(L):
        ch = True
        while ch:
            ch = False
            for u in set(s["units"]):
                if u[1] < 4 and s["units"].count(u) >= 3:
                    for _ in range(3): s["units"].remove(u)
                    nu = (u[0], u[1] + 1, rollmut("m", u[2], L)); s["units"].append(nu); record(nu); ch = True; break
        while len(s["units"]) > cap():
            s["units"].remove(min(s["units"], key=val))
    def try_pin():
        slots = sum(1 for g in SANCT_GATES if s["R"] >= g)
        while len(s["units"]) > 1:
            best = max(s["units"], key=sbuff)
            cur = inc()
            rest = list(s["units"]); rest.remove(best)
            if len(s["sanct"]) < slots:
                cand = s["sanct"] + [best]
            elif s["sanct"]:
                worst = min(s["sanct"], key=sbuff)
                if sbuff(best) <= sbuff(worst): return
                cand = list(s["sanct"]); cand.remove(worst); cand.append(best)
            else:
                return
            if inc(rest, cand) <= cur: return
            s["units"], s["sanct"] = rest, cand

    hours = P["hours"]
    while s["t"] < hours * 3600:
        I = inc(); R = rbcost()
        if s["coins"] >= R:
            slots = sum(1 for g in SANCT_GATES if s["R"] >= g)
            for u in sorted(s["units"], key=sbuff, reverse=True):
                if len(s["sanct"]) < slots: s["sanct"].append(u)
                elif s["sanct"] and sbuff(u) > min(map(sbuff, s["sanct"])):
                    s["sanct"].remove(min(s["sanct"], key=sbuff)); s["sanct"].append(u)
            ms["runs"].append((s["R"] + 1, (s["t"] - runstart) / 60))
            s["R"] += 1; s["coins"] = 0; s["units"] = [(0, 0, 0)]; s["bought"] = [0] * len(EGGS); runstart = s["t"]
            ms[f"R{s['R']}"] = s["t"] / 60
            continue
        opts = []
        for i in range(3):
            c = upcost(i)
            if c is not None and c <= I * P["up_secs"]: opts.append((c, "up", i))
        for a, info in AREAS.items():
            if s["R"] >= info[0] and a not in s["areas"]: opts.append((info[1], "area", a))
        best = None; L = luck()
        for e, (name, base, req, m, o, area) in enumerate(EGGS):
            if s["R"] < req or (area and area not in s["areas"]): continue
            od = odds(e, L, EGGS)
            ev = sum(od[i] / 100 * PV[i] for i in range(6)) * m * 1.043
            g = ev - (min(val(x) for x in s["units"]) if len(s["units"]) >= cap() else 0)
            if g <= 0: continue
            c = price(e); score = g / c
            if best is None or score > best[0]: best = (score, c, e)
        if best: opts.append((best[1], "egg", best[2]))
        if not opts:
            s["t"] += max(1, (R - s["coins"]) / I); s["coins"] = R; continue
        c, kind, x = min(opts, key=lambda o: o[0])
        if R - s["coins"] <= c - s["coins"]:
            s["t"] += max(1, (R - s["coins"]) / I); s["coins"] = R; continue
        if s["coins"] < c: s["t"] += (c - s["coins"]) / I; s["coins"] = c
        s["coins"] -= c
        if kind == "up":
            s["up"][x] += 1
            if x == 2: ms.setdefault("charm", []).append(s["R"])
        elif kind == "area": s["areas"].add(x); ms.setdefault("area_" + x, s["t"] / 60)
        else:
            s["bought"][x] += 1
            od = odds(x, L, EGGS); r = rng.uniform(0, 100); a = 0; tier = 5
            for i, p in enumerate(od):
                a += p
                if r < a and p > 0: tier = i; break
            u = (x, tier, rollmut("h", 0, L)); s["units"].append(u); record(u)
            merge(L); try_pin()
            ms.setdefault("egg_" + EGGS[x][0], s["t"] / 60); s["t"] += P["hatch_secs"]
    ms["final_R"] = s["R"]; ms["up"] = tuple(s["up"]); ms["idx"] = len(s["base"]) + len(s["muts"])
    ms["luck"] = luck(); ms["charm_lv"] = s["up"][2]; ms["sanct"] = sorted(s["sanct"]); ms["inc"] = inc()
    return ms


def apply(ch):
    P = dict(BASE); P["eggs"] = list(BASE["eggs"]); P["areas"] = dict(BASE["areas"])
    for name, vals in ch.get("eggs", {}).items():
        i = [e[0] for e in P["eggs"]].index(name); e = list(P["eggs"][i])
        for k, v in enumerate(vals): e[1 + k] = v
        P["eggs"][i] = tuple(e)
    for k, v in ch.get("areas", {}).items(): P["areas"][k] = tuple(v)
    for k, v in ch.items():
        if k not in ("eggs", "areas"): P[k] = v
    return P


def _one(a): return run(*a)


def report(label, ch, n=16):
    P = apply(ch)
    with Pool(8) as p: res = p.map(_one, [(sd, P) for sd in range(n)])
    keys = ["area_Marsh", "area_Lagoon", "area_Petal", "area_Coral", "area_Aurora", "area_Honey", "area_Mist", "area_Star",
            "R5", "R10", "R15", "R20", "R25", "R30"]
    out = []
    for k in keys:
        v = [x[k] for x in res if k in x]
        out.append(f"{k}={st.median(v)/60:.1f}h" if len(v) > n // 2 else f"{k}=—")
    runs = []
    for r in range(1, 40):
        v = [x["runs"][r - 1][1] for x in res if len(x["runs"]) >= r]
        if len(v) > n // 2: runs.append(round(st.median(v)))
    print(label); print("  " + "  ".join(out)); print("  run minutes:", runs)
    x = res[0]
    print(f"  end (seed0): R{x['final_R']} up={x['up']} idx={x['idx']} luck={x['luck']:.2f} sanct={x['sanct']}")
    return res


def fit(ch, targets, first=10, iters=8, n=12, damp=1.2, T0=None):
    """Refit rb_table[first:first+len(targets)] so run (first+1).. lasts targets[k] minutes (median)."""
    P = apply(ch); T = list(T0 or P["rb_table"]); last = first + len(targets)
    P["hours"] = (sum(targets) / 60 + 8) * 1.3
    for it in range(iters):
        P["rb_table"] = T
        with Pool(8) as p: res = p.map(_one, [(sd, P) for sd in range(n)])
        D = []
        for r in range(first + 1, last + 1):
            v = [x["runs"][r - 1][1] for x in res if len(x["runs"]) >= r]
            D.append(st.median(v) if len(v) > n // 2 else None)
        print("fit", it, [round(d / t, 2) if d else None for d, t in zip(D, targets)], file=sys.stderr)
        for k, (d, t) in enumerate(zip(D, targets)):
            T[first + k] *= min(3, max(0.33, (t / d) ** damp)) if d else 0.5
        for i in range(first + 1, len(T)): T[i] = max(T[i], T[i - 1] * 1.05)
        # light smoothing in log space inside the fitted window (area gates make single runs jumpy)
        import math
        L = [math.log(t) for t in T]
        for i in range(first + 1, last - 1): T[i] = math.exp(0.25 * L[i - 1] + 0.5 * L[i] + 0.25 * L[i + 1])
    return [float(f"{t:.4g}") for t in T]


if __name__ == "__main__":
    if len(sys.argv) > 1:
        ch = json.loads(sys.argv[1]); report(json.dumps(ch), ch)
    else:
        for c in (0, 0.35, 0.7):
            report(f"catch={c}", {"catch": c})
