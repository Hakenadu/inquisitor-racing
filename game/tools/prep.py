# meshy roh -> Spielmodell: Ausrichtung, Leuchttextur, kleinere Texturen.  prep.py name [yaw]
import sys,io,numpy as np,trimesh,colorsys
from PIL import Image
from scipy.ndimage import gaussian_filter
n=sys.argv[1]; yaw=float(sys.argv[2]) if len(sys.argv)>2 else 0; c,k=n.split('_')
m=trimesh.load(f'/root/assets/m2/{n}.glb',force='mesh',process=False); mt=m.visual.material
m.apply_transform(trimesh.transformations.rotation_matrix(np.radians(yaw),[0,1,0]))
def J(im,q): b=io.BytesIO(); im.convert('RGB').save(b,'JPEG',quality=q,subsampling=0); b.seek(0); return Image.open(b)
a=np.asarray(mt.baseColorTexture.convert('RGB')).astype(float)/255; hsv=np.asarray(mt.baseColorTexture.convert('HSV')).astype(float); H,S,V=hsv[...,0]/255*360,hsv[...,1]/255,hsv[...,2]/255
r=lambda x,lo,hi:np.clip((x-lo)/(hi-lo),0,1)
if c=='maschine': g=r(S,.5,.7)*r(V,.45,.7)*((H>80)&(H<150))
elif c=='thron': g=r(S,.75,.88)*r(V,.68,.85)*((H<12)|(H>345))
else: g=r(S,.72,.85)*r(V,.85,.95)*((H>12)&(H<45))
if k=='driver' and c in('thron','hammer','navigator'): g=g*0
g=gaussian_filter(g,1)
mt.emissiveTexture=J(Image.fromarray((a*g[...,None]*255).astype('uint8')).resize((1024,1024)),88); mt.emissiveFactor=[1,1,1]
mt.baseColorTexture=J(mt.baseColorTexture,92); mt.normalTexture=J(mt.normalTexture,95); mt.metallicRoughnessTexture=J(mt.metallicRoughnessTexture.resize((1024,1024)),90); mt.name=n
m.export(f'/home/user/inquisitor-racing/game/models/{n}.glb',include_normals=True); print(n,m.bounds.round(2).tolist(),len(m.faces),'glow %.3f'%g.mean(),mt.baseColorTexture.size)
