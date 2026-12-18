import sys, json, statistics as st
from multiprocessing import Pool
import os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import sim2
TABLE=[1e3,85e3,2e6,220e6,1.375e9,4.5e9,16.25e9,25e9,37.5e9,50e9,150e9,200e9,275e9,375e9,1e12,1.35e12,1.825e12,2.45e12,6.5e12,8.75e12,11.75e12,15.75e12,4.675e13,6.05e13,8.25e13,11e13,3.275e14,4.35e14,5.925e14,7.975e14,2.375e15]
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
