"""Energy gap at equal service and service gain at equal energy, with paired bootstrap (1000 resamples).
Usage: python analyse.py v2_all_results.mat"""
import sys, json, re, numpy as np, scipy.io as sio
M=sio.loadmat(sys.argv[1],simplify_cells=True); K=sorted((k for k in M if k[0]!='_' and 'train' not in k),key=lambda k: re.sub(r'(\d)_(\d)',r'\1.\2',k)+'.mat')
rng=np.random.default_rng(1); out={}
def front(D,E): o=np.argsort(E); return np.maximum.accumulate(D[o]),E[o]
def gap(d,e,D,E):                       # nan if D lies above the curve
    if D>d[-1]+1e-12: return np.nan
    j=int(np.argmax(d>=D-1e-12)); ed=e[0] if j==0 else e[j-1]+(D-d[j-1])/(d[j]-d[j-1])*(e[j]-e[j-1]); return 100*(E/ed-1)
for k in K:
    R=M[k]; X=np.asarray(R['X'],float); N=[str(x) for x in R['names']]; nf=int(R['nf']); n=len(X)
    W=np.vstack([np.full(n,1/n)]+[np.bincount(rng.integers(0,n,n),minlength=n)/n for _ in range(1000)]); mean=X.mean(0)
    D=W@X[:,:,0]; C=W@X[:,:,1]; E=W@X[:,:,3]; r=dict(names=N,nf=nf,n=n,mean=mean.tolist(),gap={},gain={},nan=int(np.isnan(X).sum()),seeds=[int(np.min(R['seeds'])),int(np.max(R['seeds'])),len(set(np.ravel(R['seeds']).tolist()))])
    fr=[front(D[b,f],E[b,f]) for b in range(1001) for f in [np.where(C[b,:nf]>=.99)[0]]] if 'stress' not in k else None
    for m in range(nf,len(N)):
        if fr is None: continue
        g=np.array([gap(*fr[b],D[b,m],E[b,m]) for b in range(1001)]); s=np.array([100*(D[b,m]-np.interp(E[b,m],fr[b][1],fr[b][0])) for b in range(1001)])
        r['gap'][N[m]]=[float(g[0]),*(float(x) for x in (np.nanquantile(g[1:],[.025,.975]) if np.isfinite(g[1:]).any() else [np.nan]*2)),float(np.isnan(g[1:]).mean())]; r['gain'][N[m]]=[float(s[0]),*map(float,np.quantile(s[1:],[.025,.975]))]
    out[k]=r
json.dump(out,open('summary.json','w'))
if __name__=='__main__':
    for k in K:
        r=out[k]; print('##',k,'n',r['n'],'nan',r['nan'],r['seeds'])
        for i,n in enumerate(r['names']):
            m=r['mean'][i]; g=r['gap'].get(n); s=r['gain'].get(n); print('  %-24s %5.1f c%5.1f E%6.2f T%4.0f'%(n,100*m[0],100*m[1],m[3],m[4]),'' if not g else ('gap above' if g[0]!=g[0] else 'gap %+.1f [%.1f,%.1f]'%tuple(g[:3]))+'  gain %+.1f [%.1f,%.1f]'%tuple(s))
