"""Seat a standing person, slump them, and paint claw wounds into their texture. CC0 bodies from mint.gg."""
import sys,json,numpy as np
src,out=sys.argv[1],sys.argv[2]; T=1024
ss=lambda a,b,t:(lambda t:t*t*(3-2*t))(np.clip((t-a)/(b-a),0,1))
def vnoise(p,f,seed):
    r=np.random.default_rng(seed); s=0
    for o in range(3):
        for _ in range(5): k=r.normal(size=p.shape[-1])*f*2**o; s=s+np.sin(p@k+r.uniform(0,6.28))/2**o
    return s/3.4
def rot(p,c,ax,a):
    """turn points p about c by per-point angle a round axis ax"""
    ax=np.array(ax,float); ax/=np.linalg.norm(ax); q=p-c; ca,sa=np.cos(a)[:,None],np.sin(a)[:,None]
    return c+q*ca+np.cross(ax,q)*sa+ax*(q@ax)[:,None]*(1-ca)
X,Y,Z=(1,0,0),(0,1,0),(0,0,1)
def load(f):
    g=lambda e,t:np.fromfile(f'{src}/{f}.{e}',t)
    v=g('v','f4').reshape(-1,3).astype(float); n=g('n','f4').reshape(-1,3).astype(float); uv=g('uv','f4').reshape(-1,2).astype(float); i=g('i','i4').reshape(-1,3); s=1.75/np.ptp(v[:,1]); v[:,1]-=v[:,1].min(); v*=s; v[:,0]-=np.median(v[v[:,1]>1.5][:,0])
    if 'elderly' in f: i=i[~((v[i][:,:,0]<-.235)&(v[i][:,:,1]<.80)).all(1)]
    return v,n,uv,i,g('rgb','u1').reshape(T,T,3).astype(float)/255
def seat(v,p):
    x,y=v[:,0],v[:,1]; s=np.sign(x)
    edge=np.interp(y,np.linspace(.6,1.45,18),[np.percentile(abs(x[abs(y-k)<.04]),98) if (abs(y-k)<.04).any() else .3 for k in np.linspace(.6,1.45,18)])
    arm=ss(-.130,-.095,abs(x)-edge)*ss(.62,.70,y)*(1-ss(1.30,1.42,y)); q=v.copy()
    leg=1-arm
    # knees, then hips: the bend is spread round the joint so nothing pinches
    for k in (-1,1):
        m=leg*ss(-.015,.015,k*x)
        q=rot(q,np.array([k*.09,.49,-.03]),X,m*(1-ss(.43,.57,y))*p['knee'])
        q=rot(q,np.array([k*.09,.90,-.02]),X,-m*(1-ss(.74,1.00,y))*p['hip'])
        q=rot(q,np.array([k*.09,.90,-.02]),Y,m*(1-ss(.74,1.00,y))*k*p['splay'])
        a=arm*ss(0,.02,k*x); e=p['arm'][(k+1)//2]
        q=rot(q,np.array([k*.24,1.13,-.03]),X,-a*(1-ss(1.07,1.19,y))*e[0])
        q=rot(q,np.array([k*.18,1.38,-.03]),X,-a*e[1]); q=rot(q,np.array([k*.18,1.38,-.03]),Z,a*k*e[2])
    hd=ss(1.43,1.53,y); q=rot(q,np.array([0,1.47,-.03]),X,hd*p['nod']); q=rot(q,np.array([0,1.47,-.03]),Z,hd*p['tilt'])
    up=np.maximum(ss(.98,1.16,y),arm); q=rot(q,np.array([0,1.05,-.04]),X,up*p['slump']); q=rot(q,np.array([0,1.05,-.04]),Z,up*p['lean'])
    return rot(q,np.array([0,.90,-.02]),X,np.full(len(q),p['back']))
def collapse(v):
    """standing behind a counter, folded over it: cheek down, arms over the front edge"""
    x,y=v[:,0],v[:,1]; ks=np.linspace(.6,1.45,18); edge=np.interp(y,ks,[np.percentile(abs(x[abs(y-k)<.04]),98) if (abs(y-k)<.04).any() else .3 for k in ks])
    arm=ss(-.130,-.095,abs(x)-edge)*ss(.62,.70,y)*(1-ss(1.32,1.46,y)); q=v.copy()
    for k in (-1,1):
        a=arm*ss(0,.02,k*x); q=rot(q,np.array([k*.25,1.01,-.03]),X,a*(1-ss(.95,1.07,y))*(74*h if k>0 else 82*h)); q=rot(q,np.array([k*.17,1.37,-.03]),X,-a*146*h); q=rot(q,np.array([k*.17,1.37,-.03]),Y,a*k*4*h)
    hd=ss(1.43,1.54,y); q=rot(q,np.array([0,1.47,-.03]),Y,hd*62*h); q=rot(q,np.array([0,1.47,-.03]),X,hd*26*h)
    up=np.maximum(ss(1.02,1.24,y),arm); q=rot(q,np.array([0,1.12,-.04]),X,up*22*h)
    up=np.maximum(ss(.86,1.04,y),arm); q=rot(q,np.array([0,.95,-.03]),X,up*42*h)
    # flesh rests on the counter (top 1.05, front edge .79) instead of sinking into it
    for k in (-1,1):
        m=(arm>.5)&(k*x>0)&(y<.93); q[:,2]+=(arm>.2)*(k*x>0)*max(0,.812-q[m,2].min())*(1-ss(1.03,1.20,y))
    z,yy=q[:,2],q[:,1]; low=(yy>.93)&(yy<1.056)&(z<.80); q[low,1]=1.056; hang=(yy<=.93)&(z>.60); q[hang,2]=np.maximum(q[hang,2],.80); return q
def settle(q,chair):
    """rest on the seat (local y 0, front edge z .14) with both soles on the floor"""
    floor=-.438 if chair else -.380; shin=(q[:,1]<-.10)&(q[:,2]>.26); low=q[shin,1].min(); q[shin,1]=-.10+(q[shin,1]+.10)*((floor+.10)/(low+.10))
    on=(q[:,1]<0)&(q[:,2]<.185)
    if chair: on&=abs(q[:,0])<.23
    q[on,1]=0; return q
def normals(v,i):
    k=np.round(v,4); _,inv=np.unique(k,axis=0,return_inverse=True); inv=inv.ravel(); f=np.cross(v[i[:,1]]-v[i[:,0]],v[i[:,2]]-v[i[:,0]]); a=np.zeros((inv.max()+1,3)); [np.add.at(a,inv[i[:,j]],f) for j in range(3)]; a=a[inv]; return a/(np.linalg.norm(a,axis=1,keepdims=True)+1e-12)
# ---- wounds are drawn on flat front/back maps in standing space: 2 mm a cell
R=.002; W,HH=400,900
gy,gx=np.mgrid[0:HH,0:W]; gx=gx*R-.4; gy=gy*R
def blur(a,n):
    for ax in (0,1):
        for _ in range(2):
            c=np.cumsum(np.pad(a,[(n+1,n) if k==ax else (0,0) for k in (0,1)],'edge'),ax); a=(np.take(c,range(2*n+1,c.shape[ax]),ax)-np.take(c,range(0,c.shape[ax]-2*n-1),ax))/(2*n+1)
    return a
def maps(sets,seed):
    cut=np.zeros((HH,W)); pts=np.stack([gx,gy],-1); wob=vnoise(pts,26,seed)*.006; fine=vnoise(pts,190,seed+1)
    for cx,cy,ang,ln,n,gap in sets:
        d=np.array([np.cos(ang),np.sin(ang)]); u=(gx-cx)*d[0]+(gy-cy)*d[1]; w=-(gx-cx)*d[1]+(gy-cy)*d[0]+u*u*.5
        for j in range(n):
            o=(j-(n-1)/2)*gap; l=ln*(1-.16*abs(j-(n-1)/2)); t=np.clip(1-abs(u-(j%2)*.02)/(l/2),0,1); wide=.0078*t**.45*(1+.35*fine); cut=np.maximum(cut,np.where(t>0,1-ss(.65,1.0,abs(w-o+wob*.6)/np.maximum(wide,1e-5)),0))
    soak=np.clip(blur(cut,22)*4.2,0,1); run=np.maximum(cut,soak*.8)*np.clip(.55+.8*vnoise(np.stack([gx*1.0,gy*.04],-1),55,seed+2),0,1); dec=np.exp(-R/.20)
    for r in range(HH-2,-1,-1): run[r]=np.maximum(run[r],np.roll(run[r+1],0)*dec)
    soak=np.clip(np.maximum(soak,run*1.15)+.35*blur(cut,60)*4+.22*vnoise(pts,18,seed+3)*soak,0,1)
    spat=(vnoise(pts,120,seed+4)>1.05)*np.clip(blur(cut,90)*14,0,1); return cut,np.maximum(soak,spat*.9),fine
def paint(v,n,uv,i,tex,front,back,seed):
    """rest-space position of every texel, then blood by looking it up on the maps"""
    P=np.zeros((T,T,3)); Nn=np.zeros((T,T,3)); M=np.zeros((T,T),bool); U=(uv%1.0)*T-.5
    for a,b,c in i:
        A,B,C=U[a],U[b],U[c]; lo=np.floor(np.minimum(np.minimum(A,B),C)).astype(int)-1; hi=np.ceil(np.maximum(np.maximum(A,B),C)).astype(int)+2; lo=np.maximum(lo,0); hi=np.minimum(hi,T)
        if (hi-lo>400).any() or (hi<=lo).any(): continue
        yy,xx=np.mgrid[lo[1]:hi[1],lo[0]:hi[0]]; den=(B[1]-C[1])*(A[0]-C[0])+(C[0]-B[0])*(A[1]-C[1])
        if abs(den)<1e-9: continue
        l0=((B[1]-C[1])*(xx-C[0])+(C[0]-B[0])*(yy-C[1]))/den; l1=((C[1]-A[1])*(xx-C[0])+(A[0]-C[0])*(yy-C[1]))/den; l2=1-l0-l1; e=-.9/max(1,(hi-lo).min()); ok=(l0>=e)&(l1>=e)&(l2>=e); yy,xx=yy[ok],xx[ok]; l=np.stack([l0[ok],l1[ok],l2[ok]],1); P[yy,xx]=l@v[[a,b,c]]; Nn[yy,xx]=l@n[[a,b,c]]; M[yy,xx]=True
    p=P[M]; nn=Nn[M]; col=tex[M]; g=col.mean(1,keepdims=True)
    ix=np.clip(((p[:,0]+.4)/R).astype(int),0,W-1); iy=np.clip((p[:,1]/R).astype(int),0,HH-1); f=ss(-.15,.25,nn[:,2]); cut=front[0][iy,ix]*f; soak=front[1][iy,ix]*f+back[1][iy,ix]*(1-f); cut=np.maximum(cut,back[0][iy,ix]*(1-f))
    # blood gathers in the lap, on the hands and at the mouth
    n1=vnoise(p,14,seed+9); n2=vnoise(p,60,seed+10); lap=np.exp(-((p[:,1]-.84)/.13)**2)*ss(-.2,.5,nn[:,2])*np.clip(.75+.6*n1,0,1); hands=ss(.22,.27,abs(p[:,0]))*(1-ss(.80,.95,p[:,1]))*ss(.6,.7,p[:,1])*np.clip(.75+.5*n2,0,1); shin=np.clip(n1*.9-.25,0,1)*(p[:,1]<.75)*.8
    soak=np.clip(np.maximum.reduce([soak,lap,hands*.9,shin]),0,1); soak=ss(.22,.62,soak+.14*n2)
    skin=((col[:,0]>col[:,2]*1.22)&(col[:,0]>.42)&(col[:,0]>col[:,1]*1.12)&((p[:,1]>1.40)|((abs(p[:,0])>.19)&(p[:,1]>.62)&(p[:,1]<1.2))))[:,None] 
    base=np.where(skin,g*.62+col*.14+np.array([.01,.03,.035]),(g*.35+col*.65)*np.array([.50,.49,.46])); base=np.minimum(base,.46)*(.80+.16*np.clip(n1,-1,1))[:,None]*(1-.22*np.clip(n2,0,1))[:,None]
    wet=np.array([.105,.009,.008])*(.65+.35*np.clip(n2+.5,0,1.3))[:,None]; stain=base*np.array([.34,.07,.06])+wet*.62; c=base*(1-soak[:,None])+stain*soak[:,None]
    rim=ss(.02,.35,cut)*(1-ss(.35,.7,cut)); deep=ss(.45,.85,cut); c=c*(1-rim[:,None]*.75)+np.array([.25,.028,.022])*rim[:,None]*.75; c=c*(1-deep[:,None])+np.array([.035,.002,.003])*deep[:,None]
    o=np.zeros((T,T,3)); o[M]=c; r=np.full((T,T),.9); r[M]=.94-.38*np.maximum(soak,rim)*np.clip(.7+.4*n2,0,1)
    # bleed the edges outward so seams stay closed when the texture is shrunk
    for _ in range(6):
        for d,ax in ((1,0),(-1,0),(1,1),(-1,1)): s=np.roll(M,d,ax)&~M; o[s]=np.roll(o,d,ax)[s]; r[s]=np.roll(r,d,ax)[s]; M=M|s
    return o,r
h=np.pi/180
POSE={ 'slumped':dict(knee=86*h,hip=84*h,splay=9*h,arm=[(38*h,10*h,-2*h),(12*h,-4*h,5*h)],nod=48*h,tilt=13*h,slump=24*h,lean=6*h,back=-11*h),
 'thrown':dict(knee=70*h,hip=76*h,splay=15*h,arm=[(8*h,2*h,-7*h),(30*h,6*h,4*h)],nod=-34*h,tilt=-19*h,slump=2*h,lean=-9*h,back=-17*h),
 'folded':dict(knee=92*h,hip=86*h,splay=12*h,arm=[(22*h,34*h,0),(18*h,38*h,0)],nod=34*h,tilt=-10*h,slump=50*h,lean=-7*h,back=3*h),
 'sideways':dict(knee=80*h,hip=82*h,splay=8*h,arm=[(20*h,6*h,0),(44*h,14*h,3*h)],nod=22*h,tilt=30*h,slump=15*h,lean=24*h,back=-8*h)}
D=np.pi/180
WHO={'a':('chinese-man-in-casual-clothes',['slumped','thrown'],[(.02,1.20,-52*D,.40,4,.034),(-.04,1.62,-64*D,.17,3,.022),(.10,.72,-40*D,.22,3,.03)]),
 'b':('korean-man-in-casual-clothes',['thrown','sideways'],[(-.03,1.22,52*D,.42,4,.036),(.03,1.47,18*D,.18,3,.020),(-.10,.68,60*D,.24,3,.03)]),
 'c':('female-office-worker',['slumped','sideways'],[(0,1.17,-58*D,.36,4,.032),(.03,1.55,-40*D,.16,3,.020),(-.08,.66,35*D,.22,3,.028)]),
 'd':('elderly-man-character',['folded','slumped'],[(.04,1.22,48*D,.38,4,.034),(-.02,1.60,60*D,.15,3,.022),(.09,.70,-50*D,.2,3,.03)])}
idx={}
for s,(k,(f,poses,sets)) in enumerate(WHO.items()):
    v,n,uv,i,tex=load(f); front=maps(sets,40+s*20); back=maps([(0,1.25,-70*D*(1 if s%2 else -1),.40,4,.036)],47+s*20)
    o,r=paint(v,n,uv,i,tex,front,back,90+s*11); (o.clip(0,1)**1*255).astype('u1').tofile(f'{out}/{k}.rgb'); (r.clip(0,1)*255).astype('u1').tofile(f'{out}/{k}.r8')
    for p in poses+(['desk'] if k=='a' else [])+(['chair'] if k in 'acd' else []):
        q=collapse(v) if p=='desk' else settle(seat(v,POSE['slumped' if p=='chair' else p])-np.array([0,.80,-.06]),p=='chair'); N=normals(q,i)
        # keep the facing the source had
        if (normals(v,i)*n).sum(1).mean()<0: N=-N
        L=lambda a:max(np.linalg.norm(a[i[:,x]]-a[i[:,y]],axis=1) for x,y in ((0,1),)) if False else np.max([np.linalg.norm(a[i[:,x]]-a[i[:,y]],axis=1) for x,y in ((0,1),(1,2),(2,0))],0)
        ok=(L(q)<.05)|(L(q)<L(v)*2.6); ok&=(p!='desk')|~(((q[i][:,:,1]<1.054)&(q[i][:,:,2]<.795))|(q[i][:,:,2]<-.065)).any(1); i[ok].astype('i4').tofile(f'{out}/{k}_{p}.i'); print('  torn cloth dropped',(~ok).sum())
        nm=f'{k}_{p}'; q.astype('f4').tofile(f'{out}/{nm}.v'); N.astype('f4').tofile(f'{out}/{nm}.n'); idx[nm]=k; print(nm,'seat y',np.round([q[:,1].min(),q[:,1].max()],2),'z',np.round([q[:,2].min(),q[:,2].max()],2))
    uv.astype('f4').tofile(f'{out}/{k}.uv'); i.astype('i4').tofile(f'{out}/{k}.i')
# a pool for the floor and a claw-scored smear for the walls
g=np.mgrid[0:512,0:512].transpose(1,2,0)/256-1; rad=np.linalg.norm(g*np.array([1.0,1.0]),axis=-1); e=rad+.20*vnoise(g,3.2,5)+.05*vnoise(g,14,6); a=1-ss(.60,.66,e); a=np.maximum(a,(vnoise(g,24,7)>1.25)*(1-ss(.75,.95,rad))); c=np.array([.10,.006,.005])*(.8+.5*ss(.3,.62,e))[...,None]
np.dstack([c,a*.97]).clip(0,1).__mul__(255).astype('u1').tofile(f'{out}/pool.rgba')
y,x=g[...,0],g[...,1]; a=np.zeros_like(x)
for j in range(5): w=x-(j-2)*.26-.10*np.sin(y*2.2+j)-.05*vnoise(g,6,30+j); t=np.clip((1-abs(y+.05*j)),0,1); a=np.maximum(a,(1-ss(.5,1,abs(w)/(.075*t**.5+1e-4)))*np.clip(.65+.6*vnoise(np.stack([y*.5,x*5],-1),9,50+j),0,1)*t**.3)
np.dstack([np.broadcast_to(np.array([.12,.008,.006]),(512,512,3)),a*.92]).clip(0,1).__mul__(255).astype('u1').tofile(f'{out}/smear.rgba'); json.dump(idx,open(f'{out}/index.json','w'))
