import sys,subprocess,os,re,json
from playwright.sync_api import sync_playwright
import page
FPS=30
LEN=dict(start=9,layouts=9,switch=8,pen=7,screens=8,send=10.5,screen=8.4,aside=3.6,hidden=6,sound=4.55)
DUR=dict(start=6.2,layouts=6.6,switch=5.6,pen=5,screens=5.4,send=7.4,screen=8.4,aside=3.6,hidden=6,sound=4.55)
src=open('film.js').read(); base=src[:src.index('const F={')]
X='''
<section id=c1 style="background:#c9d1ff">%s</section>
<section id=c2 style="background:#c9d1ff"><div class=abs id=lv2 style="inset:0;overflow:hidden"><img class="abs" id=l2a style="object-fit:cover"><div class=abs id=l2c style="overflow:hidden"><img style="width:100%%;height:100%%;object-fit:cover;object-position:50%% 40%%;display:block"></div></div></section>
<section id=c3 style="background:#ffc7d6"><div class=lab style="left:60px;top:150px">You see</div><div class=lab style="left:990px;top:150px">Your video gets</div><div class=vp id=v3a style="left:60px;top:250px;width:870px;height:470px">%s</div><div class=vp id=v3b style="left:990px;top:250px;width:870px;height:470px"><img class=fc id=f3>%s</div><div class=key id=k30 style="left:725px;top:800px">⌃</div><div class=key id=k31 style="left:895px;top:800px">⌘</div><div class=key id=k32 style="left:1065px;top:800px">E</div></section>
<section id=c4 style="background:#c9d1ff">%s<div class=abs id=nib4 style="width:22px;height:22px;margin:-11px;border-radius:50%%;background:#fff;box-shadow:0 0 18px 8px #ff1493,0 0 60px 26px rgba(255,20,147,.7)"></div></section>
<section id=c5 style="background:#ffd84d"><div class=abs id=m1 style="left:50px;top:330px;width:800px;height:500px;border:18px solid #0b0d0e;border-radius:28px;overflow:hidden;background:#8f9ae0">%s<div class=abs id=d51 style="inset:0"></div><div class="abs b5" id=b51>Record this screen</div></div><div class=abs style="left:0;top:852px;width:900px;height:26px;border-radius:4px 4px 22px 22px;background:#b08d00"></div><div class=abs style="left:1380px;top:800px;width:120px;height:110px;background:#b08d00"></div><div class=abs style="left:1270px;top:906px;width:340px;height:22px;border-radius:11px;background:#b08d00"></div><div class=abs id=m2 style="left:960px;top:200px;width:920px;height:532px;border:18px solid #0b0d0e;border-radius:22px;overflow:hidden;background:#8f9ae0">%s<div class=abs id=d52 style="inset:0"></div><div class="abs b5" id=b52>Record this screen</div></div><div class=abs id=c5c></div></section>
<section id=c6 style="background:#c9d1ff">%s%s</section>
<section id=c7 style="background:#c9d1ff">%s</section>
<section id=c8 style="background:#ffd84d">%s</section>
<section id=c9 style="background:#c9d1ff"><div class=lab style="left:60px;top:80px;color:#0c0c14">On your screen</div><div class=lab style="left:990px;top:80px;color:#0c0c14">In the video</div><div class=vp style="left:60px;top:190px;width:870px;height:760px">%s</div><div class=vp style="left:990px;top:190px;width:870px;height:760px">%s</div></section>
<section id=c10 style="background:#ffd84d"><style>#c10 #l1b{background:#3f51d8!important}</style><div class=abs id=sndbox style="left:0;top:-95px;width:1920px;height:1080px">%s</div></section>
<style>.lab{color:#0c0c14!important}.b5{left:50%%;top:50%%;transform:translate(-50%%,-50%%);background:#FF3B30;color:#fff;font:700 30px Inter;padding:20px 34px;border-radius:20px;white-space:nowrap}#d51,#d52{box-sizing:border-box}</style>
'''%(*[page.stage(i) for i in('g1s','g3a','g3b','g4','g5a','g5b','g6a','g6x','g7','g8','g9a','g9b')],page.SND)
i=src.index('snd(t){');SNDJS='const FS={'+src[i:src.index('\nstop(t){')]+'};document.getElementById("snd").remove();'
SNDJS=re.sub(r"words\('q1'.*?op\('q3',[^)]*\);",'',SNDJS)
base=base.replace('const cam=(e,c,s)=>im(','let slip=0;const cam=(e,c,s)=>(s-=slip)<-9?0:im(')
JS=base+SNDJS+r'''
const inkA=neon(q($('g4'),'.ink'),[THU,UND]);
const RR=[1745,800,240,240,120],SQ=[1700,810,380,238,18];
const path=(u,P)=>{let a=P[0],b=P[0];for(let i=0;i<P.length-1;i++)if(u>=P[i][0]){a=P[i];b=P[i+1]}const e=sm(pr(u,a[0],b[0]-a[0]||1));return[mix(a[1],b[1],e),mix(a[2],b[2],e)]};
const pp=u=>{const i=Math.min(u*30,252);return i<126?i:252-i};
const at=(root,e)=>{const n=root.querySelector('.panel');let x=e.offsetWidth/2,y=e.offsetHeight/2,o=e;while(o&&o!==n){x+=o.offsetLeft;y+=o.offsetTop;o=o.offsetParent}return[1430+(x-360)*1.5,46+y*1.5]};
const CL={
aside(u){const p=sm(pr(u,.2,.8))*(1-sm(pr(u,2.1,.8))),m=spring(pr(u,.8,.8))*(1-spring(pr(u,2.75,.8))),c=[mix(900,1735,p),mix(520,790,p)];mac('g8',{app:['dash',126],cur:c,bub:ml(R,LF,m),cam:['b',7+u],strip:{t:31+u}});view('g8',960,518,1,960,518);$('g8').style.borderRadius=0},
hidden(u){const i=pp(u*.7);for(const[g,on]of[['g9a',1],['g9b',0]]){mac(g,{app:['dash',i],cur:dcur(i),bub:RR,cam:['a',3+u],strip:on?{t:8+u,tools:1}:0,bc:on});view(g,1322,518,760/1036,435,380)}},
sound(u){const t=45.75+u;FS.snd(t);$('sun').setAttribute('cy',270)},
start(u){const s=$('g1s'),sp=[...s.querySelectorAll('.lys span')];sp.forEach((e,i)=>e.className=i==0&&u>2.9?'on':'');const A=at(s,sp[0]),Z=at(s,s.querySelector('.rec'));
 const c=path(u,[[0,900,600],[.4,900,600],[1.3,1424,20],[1.8,1424,20],[2.7,...A],[3.4,...A],[4.3,...Z],[4.8,...Z],[6,1250,600],[9,1200,620]]),pan=u<1.5?0:u<4.6?pr(u,1.5,.28):1-pr(u,4.6,.15),r=pr(u,4.75,.4);
 mac('g1s',{app:['dash',0],cur:[...c,Math.max(hit(u,1.5),hit(u,2.9),hit(u,4.5))],bub:RR,bo:cl((u-1.6)*3),cam:['a',4+u],panel:pan,strip:r?{t:u-4.75,o:r,tools:.9}:0});
 const a=io(pr(u,.9,.9)),b=io(pr(u,4.9,1)),d=io(pr(u,7.6,.9));let v=ml([960,518,1],[1180,400,1.3],a);v=ml(v,[1500,330,1.45],b);v=ml(v,[960,518,1],d);v[0]=Math.min(v[0],1920-960/v[2]);v[1]=Math.max(v[1],518/v[2]);view('g1s',v[0],v[1],v[2],960,518);s.style.borderRadius=0;
 s.style.boxShadow='none'},
layouts(u){const L=[{a:[0,0,1920,1036,0],c:[1580,700,280,280,140,8]},{a:[0,0,1920,1036,0],c:[1330,676,540,320,26,8]},{a:[56,178,1240,680,26],c:[1330,178,534,680,26,0]},{a:[0,0,1920,1036,0],c:[0,0,1920,1036,0,0]},{a:[0,0,1920,1036,0],c:[1960,1060,40,40,20,0]}];
 const n=1.8,i=Math.floor(u/n)%5,j=(i+1)%5,p=io(pr(u%n,n-.5,.5)),a=ml(L[i].a,L[j].a,p),c=ml(L[i].c,L[j].c,p);
 $('lv2').style.background='#8f9ae0';app($('l2a'),'dash',30+pp(u)*.5);st($('l2a'),{left:a[0]+'px',top:a[1]+'px',width:a[2]+'px',height:a[3]+'px',borderRadius:a[4]+'px'});
 st($('l2c'),{left:c[0]+'px',top:c[1]+'px',width:c[2]+'px',height:c[3]+'px',borderRadius:c[4]+'px',border:c[5]+'px solid #fff'});cam(q($('l2c'),'img'),'a',2+u)},
switch(u){const f=dcur(pp(u)),H=2.2,H2=5.6,m=io(pr(u,H,.55))*(1-io(pr(u,H2,.55))),i=pp(u);
 mac('g3a',{app:['dash',i],cur:f,bub:RR,cam:['a',3+u],strip:{t:12+u,tools:1,sw:(u>H&&u<H+.6)||(u>H2&&u<H2+.6)}});view('g3a',960,518,870/1920,435,235);
 cam($('f3'),'a',3+u);st($('f3'),{width:'870px',height:'470px',opacity:m,transform:`scale(${mix(1.3,1.02,m)})`});mac('g3b',{app:['dash',i],cur:f,bub:RR,cam:['a',3+u],bo:1-cl(m*3),bc:0});
 const z=mix(870/1920,.155,m);$('g3b').style.transform=`translate(${mix(0,555,m)}px,${mix(0,284,m)}px) scale(${z})`;$('g3b').style.boxShadow=`0 0 0 ${m*28}px #fff`;
 [0,1,2].forEach(k=>{const e=$('k3'+k),d=Math.max(cl(1-Math.abs(u-H)/.2),cl(1-Math.abs(u-H2)/.2));e.style.transform=`translateY(${d*9}px)`;e.style.borderBottomWidth=12-d*9+'px';e.style.background=d>.3?'#FF3B30':'#fff';e.style.color=d>.3?'#fff':'#15191a'})},
pen(u){const z=1,f=1-pr(u,4.9,.9),p1=dr(inkA[0],sm(pr(u,.9,1.3))),p2=dr(inkA[1],sm(pr(u,2.8,.8)));inkA.forEach(g=>g.style.opacity=f);mac('g4',{app:['dash',35],strip:{t:22+u,pen:u<6.4,tools:1},bub:RR,cam:['b',4+u]});const v=[960,518];view('g4',...v,z,960,518);$('g4').style.borderRadius=0;
 const w=sm(pr(u,2.2,.6));let p=u<.9?[mix(1000,690,sm(pr(u,.1,.75))),mix(430,678,sm(pr(u,.1,.75)))]:u<2.2?[p1.x,p1.y]:u<2.8?[mix(668,78,w),mix(688,462,w)]:u<3.7?[p2.x,p2.y]:[mix(372,620,sm(pr(u,3.8,1))),mix(456,560,sm(pr(u,3.8,1)))];st($('nib4'),{left:960+(p[0]-v[0])*z+'px',top:518+(p[1]-v[1])*z+'px'})},
screens(u){const P=path(u,[[0,1300,560],[.6,1300,560],[1.7,420,620],[2.9,470,560],[4,1400,520],[5.1,1440,478],[8,1440,478]]),r=P[0]>905,rec=u>5.4;
 mac('g5a',{app:['notes',150],bc:1});mac('g5b',{app:['dash',rec?pp(u-5.4):0],bub:RR,bo:r?1:0,cam:['b',2+u],strip:rec?{t:u-5.4,tools:1}:0,cur:0});view('g5a',960,518,764/1920,382,232);view('g5b',960,518,884/1920,442,248);
 [['d51','b51',!r],['d52','b52',r]].forEach(([d,b,on])=>{st($(d),{background:rec?'rgba(0,0,0,0)':on?'transparent':'rgba(0,0,0,.62)',border:on&&!rec?'9px solid #FF3B30':'0 solid'});op(b,on&&!rec?1:0)});
 $('b52').style.filter=`brightness(${1-.25*hit(u,5.2)})`;const c=$('c5c');if(!c.innerHTML)c.innerHTML=$('g5a').querySelector('.cur').outerHTML;const k=c.firstChild;st(k,{left:P[0]+'px',top:P[1]+'px',opacity:1,visibility:'visible',transform:`scale(${1.25-.25*hit(u,5.2)})`})},
send(u){const A=u<3.1,B=u>=3.1&&u<6.6;op('g6a',A?1:0);op('ql',B?1:0);op('g6x',!A&&!B?1:0);
 if(A){const c=path(u,[[0,1300,500],[.2,1300,500],[1,1858,172],[1.4,1858,172],[2.6,1700,880],[3.1,1700,880]]),th=pr(u,1.5,.45);mac('g6a',{app:['dash',126],cur:[...c,Math.max(hit(u,1.2),hit(u,2.9))],bub:RR,bo:1-pr(u,1.25,.15),cam:['b',10+u],strip:u<1.25?{t:41+u,tools:.9}:0,thumb:th?[mix(2000,1520,back(th)),790,1]:0});view('g6a',960,518,1,960,518)}
 if(B){const w=u-3.1,b=back(pr(w,0,.4));$('ql').style.transform=`translateY(${(1-b)*200-40}px) scale(${mix(.6,1,b)})`;mac('qs',{app:['dash',60+w*12],cur:dcur(60+w*12),bub:RR,cam:['a',8+w],bc:0});$('qs').style.transform=`scale(${1300/1920})`;$('qs').style.borderRadius=0;
  const x=$('qt');if(!x.children.length)for(let i=0;i<9;i++){const g=document.createElement('img');g.src=`cap/dash/${String(i*12).padStart(4,'0')}.jpg`;st(g,{width:'116px',height:'62px',objectFit:'cover'});wait.push(g.decode());x.append(g)}
  const p=io(pr(w,.9,1.3));st($('qb'),{left:mix(106,250,p)+'px',width:mix(1088,740,p)+'px'});$('q0').style.background=w>.6&&w<2.6?'#b08d00':'#3a4043';$('q1').style.background='#3a4043';$('q2').style.background='#3a4043';op(q($('ql'),'.smenu'),0)}
 if(!A&&!B){const w=u-6.6,p=sm(pr(w,.7,1.1)),x=mix(1520,700,p),y=mix(790,780,p),l=pr(w,2.05,.2);mac('g6x',{app:['chat',w<2.05?0:Math.min(141,12+(w-2.05)*70)],cur:[x+170,y+90,w>.5&&w<2.1?1:0],thumb:l<1?[x,y,mix(1,.2,inn(l)),-4*Math.sin(p*3.14)]:0});view('g6x',960,518,1,960,518)}},
screen(u){const i=pp(u);mac('g7',{app:['dash',i],cur:dcur(i),bc:1});view('g7',960,518,1,960,518);$('g7').style.borderRadius=0}
};
const SEC={start:'c1',layouts:'c2',switch:'c3',pen:'c4',screens:'c5',send:'c6',screen:'c7',aside:'c8',hidden:'c9',sound:'c10'};
document.getElementById('c6').append($('ql'));
window.clip=async(n,t)=>{wait=[];document.querySelectorAll('section').forEach(e=>e.style.display=e.id===SEC[n]?'block':'none');const u=t*LEN[n]/DUR[n];slip=u-t;CL[n](u);await Promise.all(wait)};
'''
H=page.H.replace('height:1080px;overflow:hidden;background:#000','height:1036px;overflow:hidden;background:#000',1)
open('clips.html','w').write(H+X+'<script>const LEN='+json.dumps(LEN)+',DUR='+json.dumps(DUR)+',TL='+open('tl.json').read()+';</script><script>'+JS+'</script>')
def go(p):
    b=p.chromium.launch();g=b.new_page(viewport={'width':1920,'height':1036},device_scale_factor=.75);g.on('pageerror',lambda e:print('ERR',str(e)[:400],flush=True));g.goto('file://'+os.path.abspath('clips.html'));g.evaluate('document.fonts.ready');return g
with sync_playwright() as p:
    g=go(p)
    if sys.argv[1]=='stills':
        os.makedirs('cst',exist_ok=True)
        for f in os.listdir('cst'): os.remove('cst/'+f)
        for n in sys.argv[2].split(','):
            for k in range(6):
                t=DUR[n]*(k+.5)/6;g.evaluate('([n,t])=>clip(n,t)',[n,t]);g.screenshot(path=f'cst/{n}{k}.jpg',type='jpeg',quality=80)
    else:
        os.makedirs('out',exist_ok=True)
        for n in sys.argv[2].split(','):
            ff=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','image2pipe','-framerate','30','-c:v','mjpeg','-i','-','-vf','scale=1440:776:out_color_matrix=bt709:out_range=tv,format=yuv420p','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:v','libx264','-crf','24','-preset','slow','-threads','1','-movflags','+faststart',f'out/{n}.tmp.mp4'],stdin=subprocess.PIPE)
            for i in range(round(DUR[n]*FPS)): g.evaluate('([n,t])=>clip(n,t)',[n,i/FPS]);ff.stdin.write(g.screenshot(type='jpeg',quality=92))
            ff.stdin.close();assert ff.wait()==0;os.rename(f'out/{n}.tmp.mp4',f'out/{n}.mp4');print(n,flush=True)
