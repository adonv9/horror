import numpy as np,zlib,struct,sys
n=512; r=np.random.default_rng(217)
def f(base,oct_):
    a=np.zeros((n,n)); w=1
    for o in range(oct_):
        c=base*2**o; g=r.random((c,c)); g=np.pad(g,(0,1),'wrap'); t=np.arange(n)*c/n; i=t.astype(int); u=t-i; u=u*u*u*(u*(u*6-15)+10)
        a+=w*((g[i][:,i]*(1-u)[:,None]+g[i+1][:,i]*u[:,None])*(1-u)+(g[i][:,i+1]*(1-u)[:,None]+g[i+1][:,i+1]*u[:,None])*u); w*=.62
    a=(a-a.mean())/a.std(); return np.clip(.5+a*.105,0,1)
im=(np.stack([f(8,6),f(8,6),f(8,7),f(8,5)],-1)*255).round().astype('u1')
raw=b''.join(b'\0'+im[y].tobytes() for y in range(n)); ch=lambda t,d:struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
open(sys.argv[1],'wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',n,n,8,6,0,0,0))+ch(b'IDAT',zlib.compress(raw,9))+ch(b'IEND',b''))
