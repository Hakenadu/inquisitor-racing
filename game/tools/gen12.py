import sys,io,base64,json,time
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
sys.path.insert(0,'/root/assets')
from retex import run
def one(a):
    n,p=a; im=Image.open(f"{n}.png").convert("RGBA"); im=im.crop(im.getbbox()); s=int(max(im.size)*1.08)
    bg=Image.new("RGBA",(s,s),(200,200,200,255)); bg.alpha_composite(im,((s-im.width)//2,(s-im.height)//2)); f=io.BytesIO(); bg.convert("RGB").save(f,"PNG")
    try: run("image-to-3d",{"image_url":"data:image/png;base64,"+base64.b64encode(f.getvalue()).decode(),"ai_model":"meshy-7.5","enable_pbr":True,"should_remesh":True,"target_polycount":p,"target_formats":["glb"]},f"m2/{n}")
    except BaseException as e: print(n,"FEHLER",repr(e),flush=True)
J=[(f"{c}_{k}",p) for c in("navigator","thron","hammer","maschine") for k,p in(("driver",45000),("kart",50000),("wheel",14000))]
with ThreadPoolExecutor(6) as ex: list(ex.map(one,J))
