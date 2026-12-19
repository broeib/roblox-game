import random, math, sys
# ---- mirror of GameConfig (v38) ----
PV=[3,7,16,40,100,450]
EGGS=[ # name, base, req, mult, odds, area
 ("Frog",50,0,1,[60,25,10,4,0.9,0.1],None),
 ("Golden",1500,1,4,[0,55,30,11,3.6,0.4],None),
 ("Cosmic",40000,3,15,[0,0,55,32,12,1],None),
 ("Rainbow",800000,6,60,[0,0,0,60,36,4],None),
 ("Marsh",6000,2,8,[0,40,35,18,6.2,0.8],"Marsh"),
 ("Moon",150000,4,30,[0,0,45,38,15,2],"Lagoon"),
 ("Petal",50000000,10,120,[0,0,0,55,41,4],"Petal"),
 ("Coral",400000000,14,240,[0,0,0,50,46,4],"Coral"),
 ("Aurora",2500000000,18,480,[0,0,0,45,51,4],"Aurora"),
 ("Honey",25000000000,22,960,[0,0,0,40,56,4],"Honey"),
 ("Mist",170000000000,26,1920,[0,0,0,35,61,4],"Mist"),
 ("Star",1250000000000,30,3840,[0,0,0,30,66,4],"Star"),
]
AREAS={
 "Marsh":(2,750000,1.15),
 "Lagoon":(4,150000000,1.30),
 "Petal":(10,25000000000,1.45),
 "Coral":(14,80000000000,1.60),
 "Aurora":(18,1200000000000,1.75),
 "Honey":(22,8400000000000,1.90),
 "Mist":(26,59000000000000,2.05),
 "Star":(30,430000000000000,2.20),
}
CFG=dict(growth=1.2,rb_base=2500,rb_growth=2.5,rb_step=0.6,cap=12,
 up_value=(150,1.85,50),up_drops=(400,3.5,20),eff=0.75,quest=0.2)
MUT=[(2,1/40,1/12),(5,1/300,1/70),(12,1/2500,1/500)]
def val(u): e,t,m=u; return PV[t]*EGGS[e][3]*(MUT[m-1][0] if m else 1)
def roll(rng,e):
    o=EGGS[e][4]; r=rng.uniform(0,100); a=0
    for i,x in enumerate(o):
        a+=x
        if r<a and x>0: return i
    return next(i for i,x in enumerate(o) if x>0)
def rollmut(rng,kind,cur=0):
    for i in range(3,cur,-1):
        ch=MUT[i-1][1 if kind=="h" else 2]
        if rng.random()<ch: return i
    return cur
def merges(units,rng):
    ch=True
    while ch:
        ch=False
        for u in set(units):
            if u[1]<4 and units.count(u)>=3:
                for _ in range(3): units.remove(u)
                nu=(u[0],u[1]+1,rollmut(rng,"m",u[2])); units.append(nu); ch=True; break
    while len(units)>CFG["cap"]:
        units.remove(min(units,key=val))
def ev_hatch(e):
    o=EGGS[e][4]; return sum(o[i]/100*PV[i] for i in range(6))*EGGS[e][3]*1.043
def run(seed, hours=40, log=False, cfg=None):
    if cfg: CFG.update(cfg)
    rng=random.Random(seed)
    s=dict(t=0.0,coins=25,units=[(0,0,0)],R=0,bought=[0]*6,up=[0,0],index=set([(0,0)]),areas=set())
    ms={}
    def mult():
        return (1+s["R"]*CFG["rb_step"])*(1+0.03*len(s["index"]))*(1+0.1*s["up"][0])
    def inc(units=None):
        u=s["units"] if units is None else units
        interval=2*0.93**s["up"][1]
        return sum(val(x) for x in u)/interval*mult()*CFG["eff"]*(1+CFG["quest"])
    def rbcost(): return CFG["rb_base"]*CFG["rb_growth"]**s["R"]
    def price(e): return EGGS[e][1]*CFG["growth"]**s["bought"][e]
    def upcost(i):
        b,g,mx=(CFG["up_value"],CFG["up_drops"])[i]; return None if s["up"][i]>=mx else b*g**s["up"][i]
    while s["t"]<hours*3600:
        I=inc(); R=rbcost()
        T0=max(0,(R-s["coins"]))/I
        cands=[]
        for e in range(6):
            name,base,req,m,o,area=EGGS[e]
            if s["R"]<req: continue
            extra=0
            if area and area not in s["areas"]: extra=AREAS[area][1]
            c=price(e)+extra
            gain=ev_hatch(e)
            if len(s["units"])>=CFG["cap"]: gain-=min(val(x) for x in s["units"])
            d=gain/(2*0.93**s["up"][1])*mult()*CFG["eff"]*(1+CFG["quest"])
            if d<=0: continue
            T1=(R-s["coins"]+c)/(I+d) if R>s["coins"]-c else 0
            # persistent area unlock: amortize over this run + next
            score=T1 - (extra/(I+d) if extra else 0)*0.5
            cands.append((score,"egg",e,c))
        for i in range(2):
            c=upcost(i)
            if c is None: continue
            d=I*(0.1/(1+0.1*s["up"][0]) if i==0 else (1/0.93-1))
            T1=(R-s["coins"]+c)/(I+d)
            cands.append((T1- c/(I+d)*0.6,"up",i,c))  # persistent -> partly amortized
        best=min(cands,default=None)
        if s["coins"]>=R and (best is None or best[0]>=T0):
            s["R"]+=1; s["coins"]=0; s["units"]=[(0,0,0)]; s["bought"]=[0]*6
            ms.setdefault(f"R{s['R']}",s["t"]/60)
            if log: print(f"{s['t']/60:7.1f}m rebirth -> R{s['R']}")
            continue
        if best is None or best[0]>=T0:
            # wait until rebirth affordable
            s["t"]+=max(1,T0); s["coins"]=max(s["coins"],R); continue
        _,kind,i,c=best
        if s["coins"]<c:
            dt=(c-s["coins"])/I; s["t"]+=dt; s["coins"]=c
        s["coins"]-=c
        if kind=="up": s["up"][i]+=1; continue
        area=EGGS[i][5]
        if area and area not in s["areas"]:
            s["areas"].add(area); ms.setdefault("area_"+area,s["t"]/60)
        s["bought"][i]+=1
        u=(i,roll(rng,i),rollmut(rng,"h")); s["units"].append(u); s["index"].add((u[0],u[1]))
        before=set(s["units"]); merges(s["units"],rng)
        for x in s["units"]: s["index"].add((x[0],x[1]))
        ms.setdefault("egg_"+EGGS[i][0],s["t"]/60)
        s["t"]+=1.5  # hatch animation / walking
    ms["final_R"]=s["R"]; ms["final_inc"]=inc(); ms["index"]=len(s["index"]); ms["up"]=tuple(s["up"])
    return ms
if __name__=="__main__":
    import statistics as st
    res=[run(s,hours=float(sys.argv[1]) if len(sys.argv)>1 else 40) for s in range(40)]
    keys=["egg_Golden","R1","R2","area_Marsh","R3","egg_Cosmic","R4","area_Lagoon","R5","R6","egg_Rainbow","R7","R8","R9","R10"]
    for k in keys:
        v=[r[k] for r in res if k in r]
        if v: print(f"{k:12s} n={len(v):2d} median={st.median(v)/60:6.2f}h ({st.median(v):7.1f} min)")
    print("final R median", st.median(r["final_R"] for r in res), "index", st.median(r["index"] for r in res), "up", res[0]["up"])
