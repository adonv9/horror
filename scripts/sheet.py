# contact sheet: blender -b -P sheet.py -- out.png a.png b.png ...
import bpy,sys,numpy as np
a=sys.argv[sys.argv.index('--')+1:]; W,H=800,450; n=len(a)-1; c=2; R=(n+1)//2; o=np.zeros((R*H,c*W,4),'f4'); o[...,3]=1
for k,f in enumerate(a[1:]):
    i=bpy.data.images.load(f); i.scale(W,H); p=np.empty(W*H*4,'f4'); i.pixels.foreach_get(p); y=(R-1-k//c)*H; o[y:y+H,(k%c)*W:(k%c)*W+W]=p.reshape(H,W,4)
s=bpy.data.images.new('s',c*W,R*H); s.pixels.foreach_set(o.ravel()); s.filepath_raw=a[0]; s.file_format='PNG'; s.save()
