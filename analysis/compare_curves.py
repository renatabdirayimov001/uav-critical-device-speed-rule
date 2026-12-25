"""Service of two method families at equal energy: mean DSR difference over the common energy range, paired bootstrap."""
import sys,numpy as np,scipy.io as sio,json
M=sio.loadmat(sys.argv[1],simplify_cells=True); rng=np.random.default_rng(2); out={}
F={'Plan':['Plan-r%d'%r for r in(30,60,120,240,480)],'Stat':['Stat-r%d'%r for r in(30,60,120,240,480)],'MaxMin':['MaxMin-T%d'%r for r in(8,9,10,12,14,16)],'DRL':None}
rv=['Rule-vc%s'%v for v in('3','4','5','6.5','8','9.5','11')]
for k in M:
    if 'main' not in k: continue
    R=M[k]; X=R['X']; N=list(R['names']); n=len(X); W=np.vstack([np.full(n,1/n)]+[np.bincount(rng.integers(0,n,n),minlength=n)/n for _ in range(1000)]); D=100*W@X[:,:,0]; E=W@X[:,:,3]
    r={}
    for f,ms in F.items():
        v=[]; rg=(np.nan,np.nan)
        for b in range(1001):
            ir=[N.index(m) for m in rv]; o=np.argsort(E[b,ir]); er,dr=E[b,ir][o],np.maximum.accumulate(D[b,ir][o])
            if f=='DRL':  # mean of three runs per weight
                e=np.array([E[b,[N.index('DRL-%d'%(3*w+i)) for i in(1,2,3)]].mean() for w in range(3)]); d=np.array([D[b,[N.index('DRL-%d'%(3*w+i)) for i in(1,2,3)]].mean() for w in range(3)])
            else: j=[N.index(m) for m in ms]; e,d=E[b,j],D[b,j]
            o=np.argsort(e); e,d=e[o],np.maximum.accumulate(d[o]); lo,hi=max(er[0],e[0]),min(er[-1],e[-1])
            if hi<=lo: v.append(np.nan); continue
            g=np.linspace(lo,hi,50); v.append((np.interp(g,er,dr)-np.interp(g,e,d)).mean())
            if b==0: rg=(lo,hi)
        r[f]=[v[0],*np.nanquantile(v[1:],[.025,.975]),*rg]
    out[k[8:]]=r; print(k[8:],{f:'%+.2f [%.2f,%.2f] E%.1f-%.1f'%tuple(x) for f,x in r.items()})
json.dump(out,open('cmp.json','w'))
