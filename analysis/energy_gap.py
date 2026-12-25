# Energy gap to the frontier of completed constant speeds at equal DSR, paired bootstrap (1000 resamples).
# Usage: python energy_gap.py ../results/q1_all_results.mat
import sys, json, re
import numpy as np, scipy.io as sio
M=sio.loadmat(sys.argv[1],simplify_cells=True); K=sorted((k for k in M if k[0]!='_'),key=lambda k: re.sub(r'(\d)_(\d)',r'\1.\2',k)+'.mat')  # fixed order, so the resampling is repeatable
K=list(K); print('cases',len(K))
rng=np.random.default_rng(1); bad=0; out={}
def gapB(X,ms,nf,idx):
    # idx: B x n ; frontier of completed constant speeds; returns B x len(ms)
    B,n=idx.shape; W=np.zeros((B,n)); 
    for b in range(B): W[b]=np.bincount(idx[b],minlength=n)/n
    D=W@X[:,:,0]; C=W@X[:,:,1]; E=W@X[:,:,3]; r=np.full((B,len(ms)),np.nan)
    for b in range(B):
        f=np.where(C[b,:nf]>=.99)[0]
        if len(f)==0: continue
        o=f[np.argsort(E[b,f])]; d=np.maximum.accumulate(D[b,o]); k=np.r_[True,np.diff(d)>1e-9]; d=d[k]; e=E[b,o][k]
        for j,m in enumerate(ms):
            if D[b,m]<=d[-1]+1e-12 and len(d)>1: q=np.interp(max(D[b,m],d[0]),d,e); r[b,j]=100*(E[b,m]-q)/q
    return r
for k in K:
    R=M[k]; X=np.asarray(R['X'],float); N=list(R['names']); nf=int(R['nf']); n=len(X); s=np.asarray(R['seeds']); u=~np.isnan(X[0,:,0])
    if np.isnan(X[:,u]).any() or len(set(s))!=n: bad+=1; print('BAD',k)
    ms=[i for i in range(nf,len(N)) if u[i]]; idx=np.vstack([np.arange(n),rng.integers(0,n,(1000,n))]); g=gapB(X,ms,nf,idx)
    out[k]=dict(n=n,seeds=[int(s.min()),int(s.max())],names=[N[i] for i in ms],mean=[X[:,i].mean(0).tolist() for i in ms],gap=[[float(g[0,j]),*map(float,np.nanquantile(g[:,j],[.025,.975]) if np.isfinite(g[0,j]) else (np.nan,np.nan))] for j in range(len(ms))])
    fs=[(N[i],X[:,i].mean(0).tolist()) for i in range(nf)]; out[k]['fs']=fs
json.dump(out,open('summary.json','w')); print('bad',bad)
for k in K:
    o=out[k]; print(f"\n## {k} n={o['n']} seeds {o['seeds']}")
    for nm,m,g in zip(o['names'],o['mean'],o['gap']):
        if 'sens' in k and nm not in('Rule-M1','Rule-M6','Plan-M1','Plan-M6'): continue
        print(f"{nm:18s} DSR {100*m[0]:5.1f} compl {100*m[1]:5.1f} E {m[3]:5.2f} wq {100*m[5]:5.1f} obj {m[6]:6.1f} gap "+('above all' if np.isnan(g[0]) else '%+.1f [%+.1f,%+.1f]'%tuple(g)))
