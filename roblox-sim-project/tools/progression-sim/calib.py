import sys, json, statistics as st
from multiprocessing import Pool
import os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
import sim2
N=30
TGT=[5,9,15,22,30,40,50,60,70,85]
while len(TGT)<N: TGT.append(TGT[-1]*1.2)
def one(args):
    seed,P=args; return sim2.run(seed,P["hours"],P)
def measure(P,n=12):
    with Pool(8) as p: res=p.map(one,[(s,P) for s in range(n)])
    D=[]
    for r in range(1,N+1):
        v=[x["runs"][r-1][1] for x in res if len(x["runs"])>=r]
        D.append(st.median(v) if len(v)>n//2 else None)
    return D,res
if __name__=="__main__":
    ch=json.loads(sys.argv[1]) if len(sys.argv)>1 else {}
    P=sim2.apply(sim2.BASE,ch)
    T=json.load(open(os.path.join(HERE,"table.json"))) if len(sys.argv)>2 else [2500*2.5**r for r in range(N)]
    P["hours"]=sum(TGT)/60*1.15
    for it in range(8):
        P["rb_table"]=T
        D,res=measure(P)
        err=[(d/t if d else None) for d,t in zip(D,TGT)]
        print("iter",it,"ratios",[round(e,2) if e else None for e in err][:22])
        for i in range(N):
            if D[i]: T[i]*=min(4,max(0.25,(TGT[i]/D[i])**1.4))
            else: T[i]*=0.5
        for i in range(1,N): T[i]=max(T[i],T[i-1]*1.15)
    print(json.dumps([int(t) for t in T]))
    json.dump([int(t) for t in T],open(os.path.join(HERE,"table.json"),"w"))
