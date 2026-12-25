# Paired differences between methods with 95% confidence intervals.
# Usage: python paired_differences.py ../results/q1_all_results.mat
import sys
import numpy as np, scipy.io as sio
M=sio.loadmat(sys.argv[1],simplify_cells=True)
def cmp(k,a,b):
    R=M[k]; N=list(R['names']); X=np.asarray(R['X'],float)
    if a not in N or b not in N: return
    d=X[:,N.index(a)]-X[:,N.index(b)]; n=len(d); c=1.96*d.std(0,ddof=1)/n**.5; e=X[:,N.index(b),3].mean()
    print(f"{k:28s} {a} - {b:12s} dDSR {100*d[:,0].mean():+5.2f}±{100*c[0]:.2f}  dE {d[:,3].mean():+5.2f}±{c[3]:.2f} ({100*d[:,3].mean()/e:+.1f}%)  wq {100*d[:,5].mean():+5.1f}±{100*c[5]:.1f}")
P='rule_' if any(k.startswith('rule_') for k in M) else 'q1_'
for k in M:
    if 'main' in k or 'spread' in k:
        for b in ('Plan-M6','DRL1-M6','DRL2-M6','DRL3-M6','Hybrid-stat','Rule-M1','Rule-genie'): cmp(k,'Rule-M6',b)
        cmp(k,'Rule-M1','Plan-M1')
F={k:M[k] for k in M if 'flights' in k}
for k in F:
    if 'control' in k:
        t=k.replace('control_',''); A=np.asarray(F[t]['X'],float); B=np.asarray(F[k]['X'],float); N=list(F[k]['names'])
        for r in ('Rule-M2','Rule-M3'):
            d=A[:,N.index(r)]-B[:,N.index(r)]; print(t,r,'true-shifted dDSR %+.2f±%.2f dE %+.2f±%.2f'%(100*d[:,0].mean(),196*d[:,0].std()/len(d)**.5,d[:,3].mean(),1.96*d[:,3].std()/len(d)**.5))
