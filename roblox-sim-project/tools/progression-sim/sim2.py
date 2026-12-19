import random, sys, statistics as st, json
import os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from sim import PV, MUT, val, roll, rollmut, merges, ev_hatch
import sim
def run(seed, hours, P, log=False):
    EGGS, AREAS = P["eggs"], P["areas"]
    sim.EGGS[:] = EGGS
    rng=random.Random(seed)
    s=dict(t=0.0,coins=25,units=[(0,0,0)],R=0,bought=[0]*len(EGGS),up=[0,0],index={(0,0)},areas=set())
    ms={"runs":[]}; runstart=0
    def sell_bonus():
        return max([1.0] + [AREAS[a][2] for a in s["areas"] if len(AREAS[a]) > 2])
    def mult(): return (P["rb_mg"]**s["R"] if P.get("rb_mg") else 1+s["R"]*P["rb_step"])*(1+0.03*len(s["index"]))*(1+0.1*s["up"][0])*sell_bonus()*P.get("cash",1)
    def interval(): return 2*0.93**s["up"][1]
    def plot_cap(): return 13 if s["R"] >= 10 else 12
    def inc(): return sum(val(x) for x in s["units"])/interval()*mult()*P["eff"]*(1+P["quest"])
    def rbcost():
        T=P.get("rb_table")
        if T: return T[s["R"]] if s["R"]<len(T) else T[-1]*P.get("tail",1.35)**(s["R"]-len(T)+1)
        return P["rb_base"]*P["rb_growth"]**s["R"]
    def price(e): return EGGS[e][1]*1.2**s["bought"][e]
    UP=[(150,1.85,50),(400,3.5,20)]
    def upcost(i):
        b,g,mx=UP[i]; return None if s["up"][i]>=mx else b*g**s["up"][i]
    while s["t"]<hours*3600:
        I=inc(); R=rbcost()
        if s["coins"]>=R:
            ms["runs"].append((s["R"]+1,(s["t"]-runstart)/60, len(s["areas"])))
            s["R"]+=1; s["coins"]=0; s["units"]=[(0,0,0)]; s["bought"]=[0]*len(EGGS); runstart=s["t"]
            ms.setdefault(f"R{s['R']}",s["t"]/60); continue
        opts=[]
        for i in range(2):
            c=upcost(i)
            if c is not None and c<=I*P["up_secs"]: opts.append((c,"up",i))
        for a,info in AREAS.items():
            req,cost=info[0],info[1]
            if s["R"]>=req and a not in s["areas"]: opts.append((cost,"area",a))
        # best egg: highest EV among available, only if it improves the plot
        best=None
        cap=plot_cap()
        sim.CFG["cap"]=cap
        for e,(name,base,req,m,o,area) in enumerate(EGGS):
            if s["R"]<req or (area and area not in s["areas"]): continue
            g=ev_hatch(e)-(min(val(x) for x in s["units"]) if len(s["units"])>=cap else 0)
            if g<=0: continue
            c=price(e)
            # player picks the egg with best gain per coin among those within reach (<= 3 min of income or affordable)
            score=g/c
            if best is None or score>best[0]: best=(score,c,e)
        if best: opts.append((best[1],"egg",best[2]))
        if not opts:
            s["t"]+=max(1,(R-s["coins"])/I); s["coins"]=R; continue
        # cheapest-first among wishes, but rebirth wins if it's closer
        c,kind,x=min(opts,key=lambda o:o[0])
        if (R-s["coins"])<=(c-s["coins"]):
            s["t"]+=max(1,(R-s["coins"])/I); s["coins"]=R; continue
        if s["coins"]<c: s["t"]+=(c-s["coins"])/I; s["coins"]=c
        s["coins"]-=c
        if kind=="up": s["up"][x]+=1
        elif kind=="area": s["areas"].add(x); ms.setdefault("area_"+x,s["t"]/60)
        else:
            s["bought"][x]+=1
            u=(x,roll(rng,x),rollmut(rng,"h")); s["units"].append(u)
            merges(s["units"],rng)
            for y in s["units"]: s["index"].add((y[0],y[1]))
            ms.setdefault("egg_"+EGGS[x][0],s["t"]/60); s["t"]+=P.get("hatch_secs",3)
    ms["final_R"]=s["R"]; ms["up"]=tuple(s["up"]); ms["idx"]=len(s["index"])
    return ms
BASE=dict(eggs=list(sim.EGGS),areas=dict(sim.AREAS),rb_base=2500,rb_growth=2.5,rb_step=0.6,eff=0.65,quest=0.2,up_secs=60)
def report(P,hours=60,n=16):
    res=[run(s,hours,P) for s in range(n)]
    for k in ["egg_Golden","area_Marsh","egg_Cosmic","area_Lagoon","egg_Rainbow"]:
        v=[x[k] for x in res if k in x]
        print(f"  {k:12s} {st.median(v)/60:6.2f}h" if len(v)>n//2 else f"  {k:12s} never/rare ({len(v)}/{n})")
    prev=0; line=[]
    for r in range(1,40):
        v=[x[f"R{r}"] for x in res if f"R{r}" in x]
        if len(v)<n//2: break
        m=st.median(v); line.append(f"R{r}:{m/60:.2f}h(+{m-prev:.0f}m)"); prev=m
    print("  "+"  ".join(line)); print("  final R",st.median(x["final_R"] for x in res),"idx",st.median(x["idx"] for x in res),"up",res[0]["up"])
def apply(P,ch):
    P=json.loads(json.dumps({k:v for k,v in P.items() if k not in("eggs","areas")})) | {"eggs":list(P["eggs"]),"areas":dict(P["areas"])}
    for name,vals in ch.get("eggs",{}).items():
        i=[e[0] for e in P["eggs"]].index(name); e=list(P["eggs"][i]); e[1],e[2]=vals[0],vals[1]
        if len(vals)>2: e[3]=vals[2]
        P["eggs"][i]=tuple(e)
    for k,v in ch.get("areas",{}).items(): P["areas"][k]=tuple(v)
    for k,v in ch.items():
        if k not in("eggs","areas"): P[k]=v
    return P
if __name__=="__main__":
    ch=json.loads(sys.argv[1]) if len(sys.argv)>1 else {}
    report(apply(BASE,ch), hours=float(ch.get("hours",60)))
