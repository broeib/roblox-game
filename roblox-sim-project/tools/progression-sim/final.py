import sys, json, statistics as st
from multiprocessing import Pool
import os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import sim2
TABLE=[1e3,75e3,1.6e6,180e6,400e6,1.2e9,4.5e9,6.5e9,9e9,11e9,16e9,20e9,25e9,35e9,40e9,60e9,75e9,100e9,125e9,160e9,200e9,280e9,350e9,480e9,600e9,700e9,800e9,925e9,1.15e12,1.45e12]
def one(a):
    s,P=a; return sim2.run(s,P["hours"],P)
def rep(label,ch,n=16):
    P=sim2.apply(sim2.BASE,ch); P["rb_table"]=TABLE; P["tail"]=1.25; P["hours"]=ch.get("hours",80)
    with Pool(8) as p: res=p.map(one,[(s,P) for s in range(n)])
    out=[]
    for k in ["egg_Golden","area_Marsh","egg_Cosmic","area_Lagoon","egg_Rainbow","R10","R15","R20","R25"]:
        v=[x[k] for x in res if k in x]
        out.append(f"{k}={st.median(v)/60:.2f}h" if len(v)>n//2 else f"{k}=—")
    runs=[]
    for r in range(1,26):
        v=[x["runs"][r-1][1] for x in res if len(x["runs"])>=r]
        if len(v)>n//2: runs.append(round(st.median(v)))
    print(label); print("  "+"  ".join(out)); print("  run minutes:",runs); print("  upgrades maxed at end:",res[0]["up"],"index",st.median(x["idx"] for x in res))
if __name__=="__main__":
  rep("TUNED",{"areas":{"Marsh":[2,750000],"Lagoon":[4,150000000]}})
  rep("TUNED + 2x Cash pass",{"areas":{"Marsh":[2,750000],"Lagoon":[4,150000000]},"cash":2})
