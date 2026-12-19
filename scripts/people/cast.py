"""The dead, one body each: seated, slumped, clawed and bled. Posing code is dead_base.py. CC0 bodies from mint.gg."""
import sys,os; from multiprocessing import Pool
HERE=os.path.dirname(os.path.abspath(__file__)); sys.argv=[sys.argv[0],HERE+'/raw',HERE+'/out']+sys.argv[1:]
base=open(HERE+'/dead_base.py',encoding='utf-8').read().split("WHO={")[0]
# skin is found by comparing with the person's own face, so an orange jumper is not mistaken for it
old=base[base.index("    skin=(("):base.index("    base=np.where(skin")]
new='''    tone=np.median(col[(abs(p[:,0])<.05)&(p[:,1]>1.585)&(p[:,1]<1.64)&(nn[:,2]>.5)],0); ch=lambda q:q/(q.sum(-1,keepdims=True)+1e-4); dark=tone.mean()<.38
    skin=((np.linalg.norm(ch(col)-ch(tone),axis=1)<.055)&(abs(col.mean(1)-tone.mean())<.26)&((p[:,1]>1.45)|((abs(p[:,0])>.19)&(p[:,1]>.62)&(p[:,1]<1.2))|((p[:,2]>.10)&(p[:,1]>.9)&(p[:,1]<1.12)&(abs(p[:,0])<.14))))[:,None]
'''
base=base.replace(old,new).replace("g*.62+col*.14+np.array([.01,.03,.035])","(g*.45+col*.40+np.array([.0,.012,.016])) if dark else (g*.62+col*.14+np.array([.01,.03,.035]))")
base=base.replace('+wet*.62','+wet*1.15').replace('arm=[(20*h,6*h,0),(44*h,14*h,3*h)]','arm=[(16*h,4*h,-2*h),(14*h,3*h,3*h)]')
assert 'tone=np.median' in base and 'wet*1.15' in base and '(16*h,4*h' in base; i0=base.index('    edge=np.interp(y,np.linspace'); i1=base.index(' q=v.copy()',i0); base=base[:i0]+'    arm=split(v);'+base[i1:]; exec(base)
def split(v):
    """which points belong to a hanging arm: below the ribs, look for the real gap between hand and thigh"""
    x,y=v[:,0],v[:,1]; ks=np.linspace(.6,1.45,18); edge=np.interp(y,ks,[np.percentile(abs(x[abs(y-k)<.04]),98) if (abs(y-k)<.04).any() else .3 for k in ks])
    a=ss(-.130,-.095,abs(x)-edge)*ss(.62,.70,y)*(1-ss(1.30,1.42,y))
    for side in (-1,1):
        cut=[];ys=np.arange(.60,1.13,.01)
        for k in ys:
            q=np.sort(abs(x[(abs(y-k)<.008)&(side*x>.08)])); q=q[q<.5]; g=np.diff(q) if len(q)>6 else np.zeros(1); j=g.argmax(); cut.append((q[j]+q[j+1])/2 if len(q)>6 and g[j]>.010 and q[j]>.165 else np.nan)
        cut=np.array(cut); good=~np.isnan(cut)
        if good.sum()<6: continue
        c=np.interp(y,ys[good],cut[good]); low=(side*x>.02)&(y<ys[good].max())&(y>.60); hard=(abs(x)>c)*1.0
        a=np.where(low,hard,a)
    return a
def still(v,p):
    """hands in pockets or folded: the arms follow the body"""
    x,y=v[:,0],v[:,1]; q=v.copy()
    for k in (-1,1):
        m=ss(-.015,.015,k*x)
        q=rot(q,np.array([k*.09,.49,-.03]),X,m*(1-ss(.43,.57,y))*p['knee'])
        q=rot(q,np.array([k*.09,.90,-.02]),X,-m*(1-ss(.72,.98,y))*p['hip']); q=rot(q,np.array([k*.09,.90,-.02]),Y,m*(1-ss(.72,.98,y))*k*p['splay'])
    hd=ss(1.43,1.53,y); q=rot(q,np.array([0,1.47,-.03]),X,hd*p['nod']); q=rot(q,np.array([0,1.47,-.03]),Z,hd*p['tilt'])
    up=ss(.96,1.30,y); q=rot(q,np.array([0,1.08,-.04]),X,up*p['slump']); q=rot(q,np.array([0,1.08,-.04]),Z,up*p['lean'])
    return rot(q,np.array([0,.90,-.02]),X,np.full(len(q),p['back']))
A=lambda *a:[(x,y,d*D,l,n,g) for x,y,d,l,n,g in a]
# who, pose, hands follow the body, wounds (x, y, angle, length, claws, gap)
CAST={
 'a':('chinese-man-in-casual-clothes','slumped',0,A((.02,1.20,-52,.40,4,.034),(-.04,1.62,-64,.17,3,.022),(.10,.72,-40,.22,3,.03))),
 'b':('korean-man-in-casual-clothes','thrown',0,A((-.03,1.22,52,.42,4,.036),(.03,1.47,18,.18,3,.020),(-.10,.68,60,.24,3,.03))),
 'c':('female-office-worker','sideways',0,A((0,1.17,-58,.36,4,.032),(.03,1.55,-40,.16,3,.020))),
 'd':('elderly-man-character','folded',0,A((.04,1.22,48,.38,4,.034),(-.02,1.60,60,.15,3,.022))),
 'e':('train-conductor-character','slumped',1,A((-.05,1.26,-48,.44,4,.038),(.03,1.60,-70,.18,4,.019))),
 'f':('man-in-winter-jacket','sideways',0,A((.06,1.24,56,.50,4,.044),(-.05,1.05,40,.30,4,.036),(0,1.50,10,.15,3,.018))),
 'g':('elderly-black-man','slumped',0,A((0,1.25,-60,.42,4,.036),(.04,1.60,-50,.15,3,.020),(-.09,.70,50,.22,3,.03))),
 'h':('middle-aged-man','thrown',0,A((.03,1.45,12,.20,4,.018),(-.04,1.18,-50,.40,4,.036))),
 'j':('realistic-young-black-man','thrown',1,A((.02,1.22,-46,.44,4,.038),(-.03,1.61,62,.16,3,.020))),
 'k':('man-in-flannel-shirt','slumped',1,A((.0,1.18,62,.46,4,.036),(.02,1.48,-14,.18,3,.018))),
 'l':('woman-with-curly-hair','sideways',1,A((.01,1.24,-54,.38,4,.032),(-.02,1.58,-66,.17,4,.018))),
 'm':('man-in-gray-suit','folded',1,A((-.01,1.22,56,.44,4,.038),(.02,1.60,44,.17,4,.019))),
 'n':('realistic-young-woman-in-hoodie','folded',1,A((.02,1.20,50,.42,4,.034),(.03,1.56,40,.14,3,.018))),
 'p':('blonde-man','thrown',1,A((-.02,1.24,-56,.44,4,.038),(.0,1.46,-8,.19,4,.017),(.09,.66,48,.26,3,.03))),
 'q':('gray-haired-woman','slumped',1,A((.02,1.22,58,.36,4,.032),(-.03,1.57,54,.16,3,.019))),
}
def make(k):
    f,pose,st,sets=CAST[k]; s=list(CAST).index(k); v,n,uv,i,tex=load(f)
    front=maps(sets,140+s*20); back=maps([(0,1.25,-70*D*(1 if s%2 else -1),.40,4,.036)],147+s*20); o,r=paint(v,n,uv,i,tex,front,back,190+s*11)
    (o.clip(0,1)*255).astype('u1').tofile(f'{out}/{k}.rgb'); (r.clip(0,1)*255).astype('u1').tofile(f'{out}/{k}.r8'); uv.astype('f4').tofile(f'{out}/{k}.uv'); msg=[]
    for p in [pose,'chair']+(['desk'] if k=='a' else []):
        P=dict(POSE['slumped' if p in ('chair','desk') else p])
        if st: P['slump']*=.8; P['lean']*=.7
        q=collapse(v) if p=='desk' else settle((still if st else seat)(v,P)-np.array([0,.80,-.06]),p=='chair'); N=normals(q,i)
        if (normals(v,i)*n).sum(1).mean()<0: N=-N
        L=lambda a:np.max([np.linalg.norm(a[i[:,x]]-a[i[:,y]],axis=1) for x,y in ((0,1),(1,2),(2,0))],0); ok=(L(q)<.05)|(L(q)<L(v)*(5 if k in 'pf' else 2.6))
        if p=='desk': ok&=~(((q[i][:,:,1]<1.054)&(q[i][:,:,2]<.795))|(q[i][:,:,2]<-.065)).any(1)
        nm=f'{k}_{p}'; q.astype('f4').tofile(f'{out}/{nm}.v'); N.astype('f4').tofile(f'{out}/{nm}.n'); i[ok].astype('i4').tofile(f'{out}/{nm}.i'); msg.append(f"{nm} dropped {(~ok).sum()} y {q[:,1].min():.2f}..{q[:,1].max():.2f} z {q[:,2].min():.2f}..{q[:,2].max():.2f}")
    return '\n'.join(msg)
if __name__=='__main__':
    with Pool(5) as pool: [print(m,flush=True) for m in pool.imap(make,sys.argv[3:] or list(CAST))]
