# Erzeugt alle Klänge und die Musik (Eigenproduktion, keine Samples)
import numpy as np, subprocess, sys
from scipy.signal import butter, sosfilt, fftconvolve
SR=44100; OUT=sys.argv[1]; rng=np.random.default_rng(4)
def T(d): return np.arange(int(d*SR))/SR
def lp(x,f,o=2): return sosfilt(butter(o,min(f,20000),'low',fs=SR,output='sos'),x)
def hp(x,f,o=2): return sosfilt(butter(o,f,'high',fs=SR,output='sos'),x)
def bp(x,a,b): return hp(lp(x,b),a)
def saw(f,d,det=0,n=1):
    t=T(d);o=0
    for k in range(n): ff=f*(1+det*(k-(n-1)/2)); o=o+2*((t*ff+rng.random())%1)-1
    return o/n
def env(d,a,r): t=T(d); return np.minimum(1,t/a)*np.exp(-t/r)
def noise(d): return rng.standard_normal(int(d*SR))
def sw(f0,f1,d,c=1): t=T(d)/d; f=f0*(f1/f0)**(t**c); return np.sin(2*np.pi*np.cumsum(f)/SR)
def save(n,x,g=.8,q=5):
    x=np.asarray(x); x=x/np.abs(x).max()*g
    y=(x*32767).astype('<i2'); ch=1 if y.ndim==1 else 2
    subprocess.run(['ffmpeg','-loglevel','error','-y','-f','s16le','-ar',str(SR),'-ac',str(ch),'-i','-','-c:a','libvorbis','-q:a',str(q),f'{OUT}/{n}.ogg'],input=y.tobytes(),check=True)
def loopx(x,f=.25):
    n=int(f*SR); a=np.linspace(0,1,n); b=x[:-n].copy(); b[:n]=b[:n]*np.sqrt(a)+x[-n:]*np.sqrt(1-a); return b
sq=lambda f,d:np.sign(np.sin(2*np.pi*f*T(d)))
save('move',lp(sq(620,.06),3000)*env(.06,.002,.02),.35); save('ok',np.concatenate([lp(sq(523,.07),4000)*env(.07,.002,.05),lp(sq(784,.25),4000)*env(.25,.002,.08)]),.5)
save('count',(np.sin(2*np.pi*440*T(.5))+.4*lp(sq(220,.5),2000))*env(.5,.003,.14),.8)
save('go',(np.sin(2*np.pi*880*T(1))+.5*lp(saw(440,1,.01,4),5000))*env(1,.003,.35),.85)
save('boost',(bp(noise(1.1),300,5000)*np.exp(-T(1.1)/.35)+.8*sw(90,420,1.1,.5)*np.exp(-T(1.1)/.4)+.4*lp(saw(70,1.1,.02,3),900)*np.exp(-T(1.1)/.5)),.8)
save('jump',(sw(140,900,.8)*.5+bp(noise(.8),600,6000)*.6)*env(.8,.02,.35),.7); save('trick',(sw(500,1700,.35)+.5*sw(750,2600,.35))*env(.35,.01,.15),.45); save('hop',sw(260,480,.12)*env(.12,.004,.05),.4)
save('land',lp(noise(.5),500)*env(.5,.002,.1)*2+sw(130,38,.5)*env(.5,.002,.14),.85); save('bump',bp(noise(.3),200,2600)*env(.3,.001,.05)+sum(np.sin(2*np.pi*f*T(.3)) for f in(311,527,893))*.2*env(.3,.001,.08),.7)
save('hit',lp(noise(.9),1800)*env(.9,.001,.18)+.7*sw(600,70,.9)*env(.9,.002,.35)+.4*np.sin(2*np.pi*(300+120*np.sin(2*np.pi*9*T(.9)))*T(.9))*env(.9,.01,.4),.85)
save('fall',sw(700,60,1.0)*env(1,.01,.6)+.5*lp(noise(1),900)*np.linspace(0,1,SR)**2,.7); save('item',np.concatenate([lp(sq(f,.055),5000)*env(.055,.002,.04) for f in(523,659,784,1047,784,1047,1319)]),.45)
save('shield',(np.sin(2*np.pi*330*T(1))+np.sin(2*np.pi*495*T(1))+.5*np.sin(2*np.pi*992*T(1)))*env(1,.15,.35),.5); save('rocket',bp(noise(1.3),400,4500)*env(1.3,.05,.5)+.4*sw(200,1100,1.3)*env(1.3,.05,.5),.6)
save('boom',lp(noise(1.6),700)*env(1.6,.002,.35)*2+sw(110,28,1.6)*env(1.6,.002,.4)+.3*bp(noise(1.6),1500,7000)*env(1.6,.001,.06),.9); save('bolt',(hp(noise(1.2),1500)*(rng.random(int(1.2*SR))>.4)*env(1.2,.001,.12)+lp(noise(1.2),300)*3*env(1.2,.03,.4)),.85)
g=sum(np.sin(2*np.pi*f*T(1.8)+rng.random()*6)*np.exp(-T(1.8)/rng.uniform(.1,.6)) for f in rng.uniform(2200,9500,40))*.12+hp(noise(1.8),3000)*env(1.8,.001,.08); save('glass',g,.8)
def fan(ns,l): return np.concatenate([lp(saw(f,d,.006,3)+.5*sq(f/2,d),3800)*env(d,.008,d*.7) for f,d in ns])*l
save('lap',fan([(523,.12),(659,.12),(784,.4)],1),.55); save('final',fan([(440,.12),(440,.12),(587,.12),(698,.12),(880,.5)],1),.65); save('finish',fan([(392,.15),(523,.15),(659,.15),(784,.35),(659,.15),(784,.15),(1047,.9)],1),.7)
d=2.0; t=T(d+.25); e=0
for h in range(1,14): e=e+np.sin(2*np.pi*55*h*t+rng.random()*6)/h**.8*(1.4 if h%2 else .8)
e=np.tanh(e*1.2)+.25*lp(noise(d+.25),1500)*(1+np.sin(2*np.pi*27.5*t)); save('engine',loopx(lp(e,2400)),.6)
sk=bp(noise(1.75),1400,3800)*.8+sum(np.sin(2*np.pi*(f*T(1.75)+3*np.sin(2*np.pi*r*T(1.75)))) for f,r in((1480,7),(1930,9)))*.3; save('skid',loopx(sk),.4); save('wind',loopx(bp(noise(3.25),200,1600)),.5)
# --- Musik ---
def mid(n): return 440*2**((n-69)/12)
def ir(l,dec): x=np.stack([noise(l),noise(l)],1)*np.exp(-T(l)/dec)[:,None]; return np.stack([lp(hp(x[:,c],250),5500) for c in(0,1)],1)/28
def music(name,bpm,prog,bars,style):
    b=60/bpm; bar=4*b; L=int(bars*bar*SR); tail=int(5*SR); dry=np.zeros((L+tail,2)); wet=np.zeros((L+tail,2)); duck=np.ones(L+tail)
    def add(buf,x,at,g,pan=0.):
        i=int(at*SR); n=min(len(x),len(buf)-i); buf[i:i+n,0]+=x[:n]*g*np.sqrt(.5-pan/2); buf[i:i+n,1]+=x[:n]*g*np.sqrt(.5+pan/2)
    kick=sw(170,42,.32,.35)*env(.32,.001,.12)*1.3+.2*hp(noise(.32),3000)*env(.32,.0005,.005)
    sn=bp(noise(.35),900,8000)*env(.35,.001,.09)+.7*sw(240,170,.35)*env(.35,.001,.06); hat=hp(noise(.09),8000)*env(.09,.001,.022); oh=hp(noise(.3),7000)*env(.3,.002,.09); tom=sw(150,70,.4)*env(.4,.002,.16); bell=sum(np.sin(2*np.pi*f*T(5)+i)*np.exp(-T(5)/dd) for i,(f,dd) in enumerate([(110,2.5),(220,1.8),(262,1.5),(331,1.2),(440,.9),(587,.6)]))
    race=style=='race'
    for br in range(bars):
        t0=br*bar; sec=br//8; root,ch=prog[br%len(prog)]; sing=(sec%4 in(1,2,3)); full=race and br%16>=4 or race and br>=8
        # Orgel und Chor
        for i,n in enumerate(ch):
            d=bar*1.03; o=sum(np.sin(2*np.pi*mid(n)*k*T(d)+rng.random()*6)*a for k,a in((.5,.5),(1,1),(2,.6),(3,.25),(4,.3),(6,.12),(8,.1))); ev=np.minimum(1,T(d)/.05)*np.minimum(1,(d-T(d))/.06)
            add(wet,o*ev,t0,.05 if race else .075,(i-1)*.4)
            v=saw(mid(n+12),d,.005,5); vib=lp(bp(v,500,1100)+.6*bp(v,2300,3000),4000)*np.minimum(1,T(d)/.35)*np.minimum(1,(d-T(d))/.1); add(wet,vib,t0,.22 if race and sing else .2,(1-i)*.6)
        if race:
            pat=[0,0,12,0,0,12,0,7,0,0,12,0,10,0,12,7]
            for s in range(16):
                x=lp(np.tanh(2.2*saw(mid(root-12+pat[s]),b/4*.95,.008,3)),350+1500*(.5+.5*np.sin(2*np.pi*(br*16+s)/64)))*env(b/4*.95,.003,.11); add(dry,x,t0+s*b/4,.42)
            if full:
                for q in range(4): add(dry,kick,t0+q*b,.85); i=int((t0+q*b)*SR); m=int(.2*SR); duck[i:i+m]=np.minimum(duck[i:i+m],np.linspace(.35,1,m))
                for q in(1,3): add(dry,sn,t0+q*b,.42); add(wet,sn,t0+q*b,.14)
                for s in range(16): add(dry,hat,t0+s*b/4,.13 if s%4 else .07,.25*(-1)**s)
                for q in range(4): add(dry,oh,t0+(q+.5)*b,.13,.1)
            if br%8==7:
                for s in range(8): add(dry,tom*(1-s*.03),t0+2*b+s*b/4,.5,(s-4)*.12)
            # verzerrte Gitarrenquinten
            if sec%2==1:
                for s,l in((0,3),(3,3),(6,2),(8,3),(11,3),(14,2)):
                    d=l*b/4*.9; x=sum(saw(mid(root+n),d,.006,3) for n in(0,7,12)); x=lp(np.tanh(6*x),3800)*env(d,.003,.4); add(dry,x,t0+s*b/4,.11,-.5); add(dry,np.roll(x,430),t0+s*b/4,.11,.5)
            # Melodie
            if sec%4 in(1,3) or sec%4==2:
                mel=[[(0,1.5,2),(1.5,.5,1),(2,1,0),(3,1,1)],[(0,1,2),(1,1,1),(2,2,0)],[(0,.75,0),(.75,.75,1),(1.5,.5,2),(2,2,2)],[(0,3,1),(3,1,2)]][br%4]
                for p,l,c in mel:
                    n=ch[c]+(24 if sec%4==3 else 12); d=l*b; f=mid(n)*(1+.006*np.sin(2*np.pi*5.5*T(d))*np.minimum(1,T(d)/.3)); ph=np.cumsum(f)/SR; x=lp(2*(ph%1)-1+2*((ph*1.006)%1)-1+.6*np.sign(np.sin(2*np.pi*ph*.5)),4200)*np.minimum(1,T(d)/.01)*np.minimum(1,(d-T(d))/.04); add(dry,x,t0+p*b,.085); add(wet,x,t0+p*b,.12)
            else:
                for s in range(16): n=ch[[0,1,2,1][s%4]]+12+12*(s//8%2); add(wet,lp(sq(mid(n),b/4),3200)*env(b/4,.002,.07),t0+s*b/4,.13,.6*np.sin(s))
        else:
            add(dry,lp(saw(mid(root-12),bar,.006,3),260)*np.minimum(1,T(bar)/.3)*np.minimum(1,(bar-T(bar))/.2),t0,.4)
            if br%4==0: add(wet,bell,t0,.16)
            for q in range(8): add(wet,np.sin(2*np.pi*mid(ch[[0,1,2,1,2,1,0,1][q]]+12)*T(1))*env(1,.004,.25),t0+q*b/2,.16,.5*np.sin(q*2))
            if br%2: add(wet,tom,t0+3*b,.5); add(wet,tom,t0+3.5*b,.6)
        if br%16==0 and race: add(wet,bell,t0,.2)
    r=ir(2.6 if race else 4,.6 if race else 1.3); w=np.stack([fftconvolve(wet[:,c],r[:,c])[:L+tail] for c in(0,1)],1)
    m=dry+(wet*.45+w*.9)*duck[:,None]; m[:tail]+=m[L:L+tail]; m=m[:L]; m=np.stack([hp(m[:,c],28) for c in(0,1)],1); m=np.tanh(m/np.percentile(np.abs(m),99.3)*.95); save('music_'+name,m,.85,5)
D=[(38,[62,65,69]),(38,[62,65,69]),(34,[62,65,70]),(36,[60,64,67]),(38,[62,65,69]),(43,[62,67,70]),(34,[58,62,65]),(33,[61,64,69])]
which=sys.argv[2]
if which=='race': music('race',154,D,64,'race')
else: music('menu',84,D,16,'menu')
