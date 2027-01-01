import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, sobel
D='/home/user/inquisitor-racing/game/'
A='/root/assets/tex/'
def norm(im,st,out):
    h=gf(np.asarray(im.convert('L')).astype(float)/255,1,mode='wrap')
    dx=sobel(h,1,mode='wrap')*st; dy=sobel(h,0,mode='wrap')*st
    n=np.dstack([-dx,dy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
    Image.fromarray(((n*.5+.5)*255).astype('uint8')).save(out)
for n,s,st in[('road',(1024,1024),1.2),('facade',(1024,1536),1.6),('facade2',(1024,1536),1.6),('hull',(1024,1024),1.6)]:
    im=Image.open(A+n+'.png').convert('RGB').resize(s,Image.LANCZOS)
    im.save(D+f'textures/{n}.png'); norm(im,st,D+f'textures/{n}_n.png')
    if n.startswith('fac'):
        a=np.asarray(im).astype(float)/255; r,g,b=a[...,0],a[...,1],a[...,2]
        m=np.clip((r-b-.32)/.25,0,1) if n=='facade' else np.clip((r-np.maximum(g,b)-.3)/.2,0,1)
        Image.fromarray((np.clip(a*gf(m,.8)[...,None],0,1)*255).astype('uint8')).save(D+f'textures/{n}_e.png')
def key(n,out,s):
    im=Image.open(A+n+'.png').convert('RGB'); a=np.asarray(im).astype(float); al=np.clip((a.max(2)-6)/40,0,1)
    if n=='rose':
        h,w=al.shape; y,x=np.mgrid[:h,:w]; al=(np.hypot(x-w/2,y-h/2)<w*.487).astype(float)
    Image.fromarray(np.dstack([a,al*255]).astype('uint8')).resize(s,Image.LANCZOS).save(D+out)
key('rose','textures/rose.png',(1024,1024)); key('title','ui/title.png',(1152,768))
# portraits
import os
P={'novacorp':'driver','navigator':'navigator_driver','thron':'thron_driver','hammer':'hammer_driver','maschine':'maschine_driver'}
for k,f in P.items():
    im=Image.open(f'/root/assets/{f}.png').convert('RGB')
    a=np.asarray(im).astype(int)
    im=im.convert('RGBA') if 0 else Image.open(f'/root/assets/{f}.png').convert('RGBA')
    if k=='novacorp':
        from scipy.ndimage import label
        bgc=a[2,2]; m=np.abs(a-bgc).max(2)<14; l,_=label(m); m=l==l[2,2]
        im.putalpha(Image.fromarray(((1-gf(m.astype(float),.7))*255).astype('uint8')))
    im=im.crop(im.getbbox()); w=im.width; hd=min(im.height,int(im.height*.56))
    c=im.crop((0,0,w,hd)); s=max(c.size); o=Image.new('RGBA',(s,s)); o.alpha_composite(c,((s-c.width)//2,s-c.height)); o.resize((256,256),Image.LANCZOS).save(D+f'ui/p_{k}.png')
    f2=Image.new('RGBA',(1024,1024)); im.thumbnail((980,980)); f2.alpha_composite(im,((1024-im.width)//2,1024-im.height)); f2.resize((512,512),Image.LANCZOS).save(D+f'ui/f_{k}.png')
