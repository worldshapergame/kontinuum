# Throwaway measurement for the plan: strokes kept as smooth curves with few points, within a tolerance.
import random,math,lzma,sys
tol=float(sys.argv[1]); random.seed(7); N=1500   # tolerance in 1/16 of the brush size
def var(b,v):
    v=(-v<<1)-1 if v<0 else v<<1
    while v>127: b.append(v&127|128); v>>=7
    b.append(v)
def curve(p,a,b,ta,tb,t):
    h=t*t*(3-2*t); return [p[a][k]*(1-h)+p[b][k]*h+ta[k]*(t*(1-t)**2)-tb[k]*(t*t*(1-t)) for k in range(3)]
def fit(p):                                    # few knots; every sample stays within tol of the curve
    keep=[0]; i=0; n=len(p)
    tan=lambda j,s:[(p[min(j+1,n-1)][k]-p[max(j-1,0)][k])/max(1,min(j+1,n-1)-max(j-1,0))*s for k in range(3)]
    while i<n-1:
        best=i+1
        for j in range(i+2,min(n,i+24)):
            ta,tb=tan(i,j-i),tan(j,j-i)
            if all(math.dist(curve(p,i,j,ta,tb,(m-i)/(j-i)),p[m])<=tol for m in range(i+1,j)): best=j
        keep.append(best); i=best
    return keep
s={k:bytearray() for k in('head','tool','start','path','size')}; kn=sm=0
for _ in range(N):
    ch=random.random()<.12; 
    if ch: s['tool']+=bytes((random.randrange(12),random.randrange(40)))
    var(s['size'],random.choice((-2,-1,1,2)) if random.random()<.15 else 0)
    for a in range(3): var(s['start'],round(random.gauss(0,1)*16*random.choice((1,1,2,6))/max(1,tol)))
    n=max(1,int(random.expovariate(1/16))); v=[random.gauss(0,1) for _ in range(3)]; p=[[0.,0.,0.]]
    for i in range(n):
        v=[x*.93+random.gauss(0,.3) for x in v]; p.append([p[-1][k]+v[k]*9.6 for k in range(3)])
    k=fit(p); s['head'].append(ch|len(k)<<1&255); sm+=len(p); kn+=len(k); prev=[0,0,0]; at=0
    for a,b in zip(k,k[1:]):
        d=[round((p[b][q]-p[a][q])/max(1,tol)) for q in range(3)]; g=(b-a)/max(1,at) if at else 0
        for q in range(3): var(s['path'],d[q]-round(prev[q]*g))
        s['head'].append(b-a); prev=d; at=b-a
f=[{'id':lzma.FILTER_LZMA2,'preset':9|lzma.PRESET_EXTREME,'lc':0,'lp':0,'pb':0}]
z=sum(len(lzma.compress(bytes(b),lzma.FORMAT_RAW,filters=f)) for b in s.values())/N
print(f'tolerance 1/{16/tol:.0f} of the brush: {sm/N:.1f} samples -> {kn/N:.1f} points, {z:5.1f} B a stroke | 4 h day (4,800): {z*4800/1024:5.0f} KB | 10 h day (18,000): {z*18000/1024:5.0f} KB, {10*2**20/z/18000:4.0f} such days in 10 MB, {10*2**20/z/4800:4.0f} busy days')
