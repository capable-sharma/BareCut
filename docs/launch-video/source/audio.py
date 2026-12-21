import json,sys,os,numpy as np,soundfile as sf
from scipy.signal import butter,sosfilt,resample_poly,fftconvolve
SR=48000;rng=np.random.default_rng(7)
VO=[
("h1","This little red dot",.96),("h2","just made showing things easy.",1.0),
("p1","You just want to show someone something.",1.04),("p2","So you sign up.",1.02),("p3","You upload.",1.0),("p4","You wait.",.95),("p5","And is it even recording?",1.04),
("m1","So I made the recorder I always wanted.",1.02),("m2","Bare Cut.",.92),
("c1","Click the dot. Pick a layout. RECORD.",1.0),("c2","And now you always know it's on.",1.04),
("s1","Want the spotlight?",1.02),("s2","Switch!",.95),("s3","Your screen stays the same.",1.02),("s4","Your video changes. Live.",1.0),
("n1","Point at what matters. It fades by itself.",1.02),
("t1","Two screens? Point at one, and press RECORD.",1.02),
("g1","Your camera even moves out of the way.",1.04),
("a1","And the app you're recording?",1.02),("a2","Click it. Type in it. It just works.",1.0),
("q1","Playing a video? Its sound goes in too.",1.04),("q2","And when you talk, it gets quiet.",1.0),
("k1","Press stop. It's on your Desktop.",1.02),("k2","Trim it, share it, or bin it.",1.04),("k3","Drop it in a chat, or an email.",1.04),
("d1","No account.",1.0),("d2","No cloud.",1.0),("d3","No time limit.",1.0),("d4","Your videos stay yours.",.98),
("e1","Bare Cut.",.9),("e2","Just press RECORD.",.96)]
def make_vo():
    from kokoro_onnx import Kokoro
    k=Kokoro('tts/kokoro-v1.0.onnx','tts/voices-v1.0.bin');os.makedirs('vo',exist_ok=True)
    for n,t,s in VO:
        if os.path.exists(f'vo/{n}.wav'): continue
        ph=k.tokenizer.phonemize(t.replace('RECORD','XQ').replace('XQ','delay'),'en-us') if 'RECORD' in t else k.tokenizer.phonemize(t,'en-us')
        if 'RECORD' in t:
            d=k.tokenizer.phonemize('delay','en-us').strip();v='ɹᵻkˈɔːɹd'
            assert d in ph,(d,ph);ph=ph.replace(d,v)
        a,sr=k.create(ph,voice='am_fenrir',speed=s,is_phonemes=True)
        nz=np.where(np.abs(a)>.01)[0];a=a[max(0,nz[0]-300):nz[-1]+1800]
        a=resample_poly(a,2,1);f=np.linspace(0,1,600);a[:200]*=f[::3][:200];a[-600:]*=f[::-1]
        sf.write(f'vo/{n}.wav',a,SR);print(n,round(len(a)/SR,2),ph)
def timeline():
    D={n:sf.info(f'vo/{n}.wav').duration for n,_,_ in VO};V={};S={}
    up=lambda t,g=.5:np.ceil(t/g-1e-6)*g
    def put(n,t): V[n]=[round(float(t),3),round(D[n],3)];return t+D[n]
    S['hook']=0;e=put('h1',.9);e=put('h2',e+.12);S['wow']=up(e+.15);S['pain']=S['wow']+3.5
    e=put('p1',S['pain']+.15)
    for n in('p2','p3','p4'): e=put(n,up(e+.05,.25))
    e=put('p5',up(e+.15,.25));S['made']=up(e+.4);e=put('m1',S['made']+.15);e=put('m2',e+.25);S['click']=up(e+.5)
    e=put('c1',S['click']+.3);e=put('c2',max(S['click']+3.9,e+.5));S['lay']=up(e+.25);S['swap']=S['lay']+2.0
    e=put('s1',S['swap']+.1);e=put('s2',up(e+.1));e=put('s3',up(e+.25));e=put('s4',up(e+.1,.25));S['pen']=up(e+.7)
    e=put('n1',S['pen']+.2);S['two']=up(e+.6);e=put('t1',S['two']+.5);S['dodge']=up(e+1.6);e=put('g1',S['dodge']+.15);S['apps']=up(e+.5)
    e=put('a1',S['apps']+.1);e=put('a2',e+.15);S['snd']=up(e+.5);e=put('q1',S['snd']+.15);e=put('q2',e+1.25);S['stop']=up(e+2.0);e=put('k1',S['stop']+.15);S['edit']=up(e+.2);e=put('k2',S['edit']+.15);S['drop']=up(e+.35);e=put('k3',S['drop']+.15);S['diff']=up(max(e+.3,S['drop']+3.4))
    for i,n in enumerate(('d1','d2','d3')): e=put(n,S['diff']+i*1.0+.02)
    S['yours']=up(e+.1);e=put('d4',S['yours']+.15);S['end']=up(e+.4);e=put('e1',S['end']+.9);e=put('e2',e+.25);S['total']=float(up(e+2.6))
    return {'V':V,'S':{k:float(v) for k,v in S.items()}}
def bp(x,lo,hi,o=2):
    if lo and hi: s=butter(o,[lo,hi],'band',fs=SR,output='sos')
    elif lo: s=butter(o,lo,'high',fs=SR,output='sos')
    else: s=butter(o,hi,'low',fs=SR,output='sos')
    return sosfilt(s,x)
tt=lambda d:np.arange(int(d*SR))/SR
def env(d,a,r): t=tt(d);return np.minimum(1,t/a)*np.exp(-t/r)
def kick(): t=tt(.35);return np.sin(2*np.pi*(48*t+ (150-48)*.028*(1-np.exp(-t/.028))))*np.exp(-t/.11)
def clap(): 
    n=bp(rng.standard_normal(int(.22*SR)),900,6000);t=tt(.22);return n*(np.exp(-t/.05)+.6*(np.exp(-((t-.012)%.012)/.004)*(t<.036)))*.5
def hat(d=.05): return bp(rng.standard_normal(int(.09*SR)),7500,None)*np.exp(-tt(.09)/d*2.2)*.35
def saw(f,d,det=.004,n=4):
    t=tt(d);o=np.zeros_like(t)
    for dt in np.linspace(-det,det,n):
        ph=rng.random();K=int(min(18,9000//f))
        for h in range(1,K+1): o+=np.sin(2*np.pi*h*(f*(1+dt)*t+ph))/h
    return o/n
def pluck(f,d=.35):
    t=tt(d);o=sum(np.sin(2*np.pi*f*h*t)*np.exp(-t*(7+5*h))/h for h in range(1,7));return o*np.minimum(1,t/.003)
def whoosh(d=.6):
    n=rng.standard_normal(int(d*SR));t=tt(d)/d;lo=bp(n,300,1800);hi=bp(n,1800,8000);return (lo*(1-t)+hi*t)*np.sin(np.pi*t)**2*.5
def boom(): t=tt(1.8);return (np.sin(2*np.pi*(34*t+60*.09*(1-np.exp(-t/.09))))*np.exp(-t/.5)+.35*bp(rng.standard_normal(len(t)),None,1200)*np.exp(-t/.12))
def clk(): t=tt(.05);return (bp(rng.standard_normal(len(t)),1500,6000)*np.exp(-t/.006)+.5*np.sin(2*np.pi*1800*t)*np.exp(-t/.008))
def pop(f=520): t=tt(.14);return np.sin(2*np.pi*(f*t+f*.8*t*t*4))*np.exp(-t/.04)
def blip(f=880): t=tt(.22);return np.sin(2*np.pi*f*t)*np.exp(-t/.06)*np.minimum(1,t/.002)
def mix():
    J=timeline();json.dump(J,open('tl.json','w'));V,S=J['V'],J['S'];N=int((S['total'])*SR)+SR
    mus=np.zeros((N,2));sfx=np.zeros((N,2));vo=np.zeros(N)
    def add(b,x,t,g=1,p=0):
        i=int(t*SR);x=x[:max(0,N-i)]
        if i<0 or not len(x): return
        b[i:i+len(x),0]+=x*g*np.sqrt((1-p)/2)*1.414;b[i:i+len(x),1]+=x*g*np.sqrt((1+p)/2)*1.414
    W=S['wow'];E=S['end'];hz=lambda m:440*2**((m-69)/12)
    CH=[(48,[60,64,67,71]),(43,[59,62,67,74]),(45,[60,64,69,72]),(41,[60,65,69,72])]
    zone=lambda t:'soft' if S['pain']<=t<V['p5'][0]-.1 else 'gap' if V['p5'][0]-.1<=t<S['made'] else 'pen' if S['pen']<=t<S['two'] else 'full'
    # intro
    for i in range(int(W)): 
        t=.5+i
        if t<W-.6: add(mus,kick(),t,.45);add(mus,kick(),t+.18,.25);add(sfx,blip(880),t,.12)
    d=W;t=tt(d);pad=sum(np.sin(2*np.pi*hz(m)*t+m) for m in(36,43,48))/3;add(mus,pad*(t/d)**.8*.22,0)
    r=tt(2.6);ris=bp(rng.standard_normal(len(r)),1200,9000)*(r/2.6)**3*.5+np.sin(2*np.pi*(200*r+260*r**2))*(r/2.6)**2*.12;add(sfx,ris,W-2.65,.6);
    add(sfx,boom(),W,.9)
    cr=bp(rng.standard_normal(int(1.6*SR)),3500,None)*np.exp(-tt(1.6)/.45);add(mus,cr,W,.32)
    side=np.ones(N);K,C,H=kick(),clap(),hat()
    b=0
    while W+b*.5<E:
        t=W+b*.5;z=zone(t);bar=(b//4)%4;root,ch=CH[bar]
        if z=='full':
            add(mus,K,t,.75);i=int(t*SR);L=int(.3*SR);side[i:i+L]=np.minimum(side[i:i+L],(.35+.65*np.linspace(0,1,L)**.7)[:len(side[i:i+L])])
            if b%2: add(mus,C,t,.42)
        if z=='pen' and b%4==0: add(mus,K,t,.6)
        if z in('full','soft'): add(mus,H,t+.25,.55 if z=='full' else .3,.25)
        if z=='full':
            for q in(0,.125,.25,.375): add(mus,hat(.03),t+q,.16,-.3)
        if z!='gap':
            for q in(0,.25):
                x=saw(hz(root-12 if z!='soft' else root),.24,.002,2);x=bp(x,None,420 if z!='pen' else 260);add(mus,x*env(.24,.004,.2),t+q,.5 if z=='full' else .28)
            for q in range(4):
                n=ch[(b*4+q*3)%4]+(12 if (b+q)%3 else 24 if z=='full' else 12);add(mus,pluck(hz(n)),t+q*.125,(.13 if z=='full' else .09),.5*np.sin(b+q))
        if b%4==0 and z in('full','pen'):
            x=sum(saw(hz(m),2.02,.006,3) for m in ch);x=bp(x,180,2600 if z=='full' else 900);e=np.minimum(1,tt(2.02)/.02)*np.minimum(1,(2.02-tt(2.02))/.05);x=x*e
            stop=min([S[k] for k in('pain','made','pen','dodge','end') if S[k]>t]+[q for q in(V['p5'][0]-.1,) if q>t]+[1e9]);m=int((stop-t)*SR)
            if m<len(x): x=x[:m]*np.minimum(1,(m-np.arange(m))/800)
            add(mus,x,t,.075)
        b+=1
    mus*=side[:,None]
    add(mus,boom(),E,.55);add(mus,cr,E,.25)
    t=tt(S['total']-E+.5);x=sum(saw(hz(m),len(t)/SR,.006,3) for m in(48,60,64,67,74));x=bp(x[:len(t)],120,2200);add(mus,x*np.exp(-t/2.6)*np.minimum(1,t/.01),E,.1)
    for i,n in enumerate((60,64,67,72,76,79,84)): add(mus,pluck(hz(n+12),1.2),E+i*.125,.13,(-1)**i*.4)
    for k in S:
        if k not in('hook','total','wow'): add(sfx,whoosh(),S[k]-.35,.32,rng.uniform(-.4,.4))
    for i in range(7): add(sfx,whoosh(.35),W+i*.5-.12,.16,(-1)**i*.6)
    for n in('p2','p3','p4'): add(sfx,boom()[:SR//2],V[n][0],.28);add(sfx,clk(),V[n][0],.5)
    for x in(.9,1.5,2.4): add(sfx,clk(),S['click']+x,.8)
    add(sfx,blip(660),S['click']+2.5,.25);add(sfx,blip(990),S['click']+2.62,.25)
    for i in range(5): add(sfx,pop(600+80*i),S['lay']+.05+i*.28,.3)
    add(sfx,clk(),V['s2'][0]-.05,.8);add(sfx,whoosh(.7),V['s2'][0]-.05,.7);add(sfx,whoosh(.6),V['s4'][0]+.3,.45)
    tb=tt(1.0);bz=bp(saw(98,1.0,.01,3),400,3500)*np.sin(np.pi*tb)**.6*.12
    add(sfx,bz,V['n1'][0]+.2,.9);add(sfx,bz[:SR*3//4],V['n1'][0]+1.2,.8)
    add(sfx,pop(420),S['dodge']+.9,.5);add(sfx,whoosh(.5),S['dodge']+.75,.5)
    t=V['a2'][0]+.5
    while t<S['snd']-.4: add(sfx,clk(),t,float(rng.uniform(.10,.2)),float(rng.uniform(-.3,.3)));t+=float(rng.choice([.07,.09,.12]))
    add(sfx,clk(),V['a1'][0]+.75,.6);add(sfx,clk(),S['stop']+.5,.9);add(sfx,pop(700),S['stop']+1.0,.4)
    for x in(.5,1.2,1.75): add(sfx,clk(),S['edit']+x,.5)
    add(sfx,pop(620),S['drop']+.95,.5);add(sfx,pop(700),S['drop']+2.45,.5)
    for n in('d1','d2','d3'): add(sfx,boom()[:SR],V[n][0]-.02,.5)
    add(sfx,blip(880),E+.5,.3);add(sfx,blip(880),V['e2'][0]+V['e2'][1]+.5,.2)
    for n,(a,dd) in V.items():
        x,_=sf.read(f'vo/{n}.wav');x=x/np.sqrt(np.mean(x[np.abs(x)>.02]**2))*.13;i=int(a*SR);vo[i:i+len(x)]+=x
    vo=bp(vo,75,None);vo=vo+.25*bp(vo,3000,9000)   # clarity
    vo=np.tanh(vo*1.6)/1.35
    ir=rng.standard_normal((int(.35*SR),2))*np.exp(-tt(.35)/.07)[:,None]*.012
    wet=np.stack([fftconvolve(vo,ir[:,c])[:N] for c in(0,1)],1);V2=vo[:,None]+wet*.5
    e=np.abs(vo);g=np.zeros(N);w=int(.02*SR);ee=np.sqrt(np.convolve(e**2,np.ones(w)/w,'same'));act=(ee>.015).astype(float);w=int(.28*SR);act=np.clip(np.convolve(act,np.hanning(w)/np.hanning(w).sum(),'same')*1.6,0,1)
    duck=1-.7*act
    # The ducking scene: the music plays loud, drops while the voice talks, and comes back.
    a0,a1=V['q1'][0]+V['q1'][1],S['stop'];T=np.arange(N)/SR;sm=lambda x:x*x*(3-2*x)
    up_=sm(np.clip((T-a0-.05)/.25,0,1))*(1-sm(np.clip((T-a1+.1)/.3,0,1)));b0,b1=V['q2'][0],V['q2'][0]+V['q2'][1]
    low=sm(np.clip((T-b0+.12)/.2,0,1))*(1-sm(np.clip((T-b1)/.45,0,1)))
    duck=duck*(1-up_)+up_*(1.55-1.38*low)
    out=V2*1.0+mus*duck[:,None]*.56+sfx*(1-.3*act)[:,None]*.7
    out=out[:int(S['total']*SR)];f=int(.8*SR);out[-f:]*=np.linspace(1,0,f)[:,None]
    import pyloudnorm as pl
    m=pl.Meter(SR);out*=10**((-13.2-m.integrated_loudness(out))/20);out=np.tanh(out*.95/.9)*.9
    print('LUFS',m.integrated_loudness(out),'peak',np.abs(out).max(),'vo/music',m.integrated_loudness(V2),m.integrated_loudness(mus*duck[:,None]*.62))
    sp=act>.8;print('speech vs music dB',20*np.log10(np.sqrt(np.mean(V2[sp]**2))/np.sqrt(np.mean((mus*duck[:,None]*.56)[sp]**2))),'vs sfx',20*np.log10(np.sqrt(np.mean(V2[sp]**2))/np.sqrt(np.mean((sfx*.49)[sp]**2))))
    sf.write('mix.wav',out,SR);print(json.dumps(J))
if __name__=='__main__':
    if 'vo' in sys.argv: make_vo()
    mix()
