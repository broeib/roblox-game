import sys, json, statistics as st
from multiprocessing import Pool
import os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import sim2
TABLE=[1e3,85e3,2e6,220e6,1.375e9,4.5e9,16.25e9,25e9,37.5e9,50e9,200e9,225e9,300e9,525e9,975e9,1.75e12,2.5e12,4.75e12,9.25e12,15e12,17.5e12,27.5e12,40e12,62.5e12,90e12,125e12,200e12,300e12,375e12,425e12,450e12]
def one(a):
    s,P=a; return sim2.run(s,P["hours"],P)
def rep(label,ch,n=16):
    P=sim2.apply(sim2.BASE,ch); P["rb_table"]=TABLE; P["tail"]=1.2; P["hours"]=ch.get("hours",80)
    with Pool(8) as p: res=p.map(one,[(s,P) for s in range(n)])
    out=[]
    for k in ["egg_Golden","area_Marsh","egg_Cosmic","area_Lagoon","egg_Rainbow","area_Petal","area_Coral","area_Aurora","area_Honey","area_Mist","area_Star","R10","R15","R20","R25","R30"]:
        v=[x[k] for x in res if k in x]
        out.append(f"{k}={st.median(v)/60:.2f}h" if len(v)>n//2 else f"{k}=—")
    runs=[]
    for r in range(1,32):
        v=[x["runs"][r-1][1] for x in res if len(x["runs"])>=r]
        if len(v)>n//2: runs.append(round(st.median(v)))
    print(label); print("  "+"  ".join(out)); print("  run minutes:",runs); print("  upgrades maxed at end:",res[0]["up"],"index",st.median(x["idx"] for x in res))
if __name__=="__main__":
  rep("TUNED",{})
  rep("TUNED + 2x Cash pass",{"cash":2})
