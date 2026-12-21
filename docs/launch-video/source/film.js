const {V,S}=TL,$=i=>document.getElementById(i),q=(e,s)=>e.querySelector(s);
const cl=(x,a=0,b=1)=>Math.max(a,Math.min(b,x)),pr=(t,a,d)=>cl((t-a)/d),mix=(a,b,p)=>a+(b-a)*p,ml=(a,b,p)=>a.map((x,i)=>mix(x,b[i],p));
const out=p=>1-Math.pow(1-p,4),io=p=>p<.5?8*p*p*p*p:1-Math.pow(-2*p+2,4)/2,inn=p=>p*p*p,sm=p=>p*p*(3-2*p),back=p=>{const c=1.7;return 1+(c+1)*Math.pow(p-1,3)+c*Math.pow(p-1,2)},spring=p=>p>=1?1:1-Math.exp(-6.5*p)*Math.cos(10*p);
const v=n=>V[n][0],ve=n=>V[n][0]+V[n][1];
const st=(e,o)=>{for(const k in o)e.style[k]=o[k]},op=(e,o)=>{e=typeof e=='string'?$(e):e;e.style.opacity=o;e.style.visibility=o<=.001?'hidden':'visible'};
let wait=[];const N={dash:127,notes:210,chat:142,mail:60,code:46};
const im=(e,s)=>{if(e._s===s)return;e._s=s;e.src=s;wait.push(e.decode().catch(()=>0))};
const app=(e,n,i)=>im(e,`cap/${n}/${String(cl(Math.round(i),0,N[n]-1)).padStart(4,'0')}.jpg`);
// camera clips: seconds inside clip a (0-18) or b (0-25)
const cam=(e,c,s)=>im(e,`cam/${c}${String(cl(Math.round(s*30),0,c=='a'?551:779)).padStart(4,'0')}.jpg`);
document.querySelectorAll('.t').forEach(e=>{e.innerHTML=e.innerHTML.split(/<br>/).map(l=>l.trim().split(/\s+/).map(w=>`<span>${w}</span>`).join('')).join('<br>');e.querySelectorAll('span').forEach(s=>{if(!s.nextSibling||s.nextSibling.tagName==='BR')s.style.marginRight=0})});
const words=(id,t,a,d,o={})=>{const e=$(id),L=[...e.querySelectorAll('span')],n=L.length;L.forEach((s,i)=>{const p=pr(t,a-.05+i*d/n*.85,.36),b=back(p);s.style.transform=`translateY(${(1-b)*80}px) scale(${mix(.75,1,b)})`;s.style.opacity=cl(p*4)});
  const x=o.end===undefined?0:inn(pr(t,o.end,.25));e.style.transform=`translateY(${-x*120}px)`;e.style.opacity=1-x};
const say=(id,t,n,o)=>words(id,t,V[n||id][0],V[n||id][1],o);
const tag=(id,t,a,e,txt)=>{const x=$(id);if(txt)x.textContent=txt;const p=pr(t,a,.26),z=e===undefined?0:inn(pr(t,e,.18));op(x,p<=0?0:1-z);x.style.transform=`scale(${mix(.3,1,back(p))}) rotate(${mix(-9,-2.500,p)}deg)`};
const circ=(e,x,y,r)=>st(e,{left:x-r+'px',top:y-r+'px',width:2*r+'px',height:2*r+'px'});
const NS='http://www.w3.org/2000/svg';
const neon=(svg,ds)=>ds.map(d=>{const g=document.createElementNS(NS,'g');for(const[c,w,o]of[['#ff1493',26,.28],['#ff1493',12,1],['#ffe9f5',4,1]]){const p=document.createElementNS(NS,'path');p.setAttribute('d',d);p.setAttribute('stroke',c);p.setAttribute('stroke-width',w);p.setAttribute('stroke-opacity',o);g.append(p)}g.style.filter='drop-shadow(0 0 8px #ff1493) drop-shadow(0 0 22px rgba(255,20,147,.8))';svg.append(g);return g});
const THU='M690 678C640 676 606 730 608 782C610 840 650 872 698 870C750 868 786 826 782 766C778 706 738 666 668 688',UND='M78 462C160 454 280 466 372 456';
const dr=(g,k)=>{let pt;g.querySelectorAll('path').forEach(p=>{const L=p._L||(p._L=p.getTotalLength());p.style.strokeDasharray=L+' '+L;p.style.strokeDashoffset=L*(1-k);pt=p.getPointAtLength(L*k)});g.style.visibility=k<=0?'hidden':'visible';return pt};
const inks={ws:neon(q($('ws'),'.ink'),[THU]),ns:neon(q($('ns'),'.ink'),[THU,UND])};
// cursor path baked into the dashboard capture
const ez=p=>p*p*(3-2*p),DP=[[[1100,420],[563,590],30],[[563,590],[563,590],25],[[563,590],[700,470],18],[[700,470],[1290,340],34],[[1290,340],[1290,340],20]];
const dcur=i=>{i=cl(i,0,126);for(const[a,z,k]of DP){if(i<k){const e=ez((i+1)/k);return[(a[0]+(z[0]-a[0])*e)*1.25,(a[1]+(z[1]-a[1])*e)*1.25+36]}i-=k}return[1612,461]};
const R=[1745,800,240,240,120],B=[1700,810,380,238,18],LF=[180,860,240,240,120];
// draw one Mac screen
const mac=(id,o)=>{const e=$(id),f=s=>q(e,s);if(o.app)app(f('.app'),o.app[0],o.app[1]);op(f('.app'),o.app?1:0);
  const b=o.bub;op(f('.bub'),b?(o.bo===undefined?1:o.bo):0);if(b){st(f('.bub'),{left:b[0]-b[2]/2+'px',top:b[1]-b[3]/2+'px',width:b[2]+'px',height:b[3]+'px',borderRadius:b[4]+'px'});cam(q(f('.bub'),'img'),...o.cam)}
  const s=o.strip;op(f('.strip'),s?(s.o===undefined?1:s.o):0);if(s){f('.rd').style.opacity=(s.t%1)<.55?1:.2;q(f('.lv'),'i').style.width=30+45*Math.abs(Math.sin(s.t*9)*Math.sin(s.t*5.3))+'%';f('.tm').textContent='0:'+String(Math.floor(s.t)).padStart(2,'0');op(f('.tools'),s.tools===undefined?.35:s.tools);f('.pn').style.background=s.pen?'#ff1493':'#3a4043';f('.sw').style.background=s.sw?'#FF3B30':'#3a4043'}
  const p=o.panel||0;op(f('.panel'),p?cl(p*3):0);if(p)f('.panel').style.transform=`scale(${1.5*mix(.6,1,back(p))})`;
  op(f('.thumb'),o.thumb?1:0);if(o.thumb){const h=o.thumb;st(f('.thumb'),{left:h[0]+'px',top:h[1]+'px',transform:`scale(${h[2]}) rotate(${h[3]||0}deg)`});app(q(f('.thumb'),'.ta'),'dash',60);cam(q(f('.thumb'),'.tc'),'a',4)}
  op(f('.dock'),o.dock||0);op(f('.bc'),o.bc===0?0:1);f('.bc').style.background=o.panel?'rgba(255,255,255,.25)':'none';
  const c=o.cur;op(f('.cur'),c?1:0);if(c)st(f('.cur'),{left:c[0]+'px',top:c[1]+'px',transform:`scale(${1-.2*(c[2]||0)})`,transformOrigin:'4px 4px'})};
// view: which point of the screen sits in the middle, and how close
const view=(id,cx,cy,z,ox=960,oy=540)=>{$(id).style.transform=`translate(${ox-cx*z}px,${oy-cy*z}px) scale(${z})`};
const hit=(u,a)=>{const p=1-Math.abs(u-a)/.1;return cl(p)};
const F={
hook(t){const bl=Math.max(0,1-((t+.5)%1)/.5),g=pr(t,3.1,S.wow-3.1),on=pr(t,.35,.2),sh=g?Math.sin(t*70)*g*g*10:0;circ($('dot'),960+sh,430,mix(15,18+bl*8,1)+io(g)*95);
  st($('dot'),{borderRadius:'50%',background:'#FF3B30',opacity:on*(g?1:mix(.4,1,bl)),boxShadow:`0 0 ${50+g*170}px ${8+g*40}px rgba(255,59,48,${.35+.3*g})`});
  [1,2].forEach(i=>{const p=((t+.5+(i-1)*.5)%1),e=$('ring'+i);circ(e,960+sh,430,20+p*(130+g*500));st(e,{borderRadius:'50%',border:`${3+g*5}px solid #FF3B30`,opacity:(1-p)*on*(i==1||g?.55:0)})});
  say('h1',t,'h1',{end:v('h2')-.2});say('h2',t)},
wow(t){const u=t-S.wow,k=Math.min(6,Math.floor(u/.5)),w=u-k*.5,z=1+.1*out(w/.5),fc=$('wf'),s=$('ws'),i=$('wi');op(fc,k==0||k==3||k==4?1:0);op(s,k==0||k==4?0:1);op(i,k==4?1:0);fc.style.clipPath='none';dr(inks.ws[0],0);s.style.borderRadius='0';
  if(k==0){cam(fc,'a',4.2+w);fc.style.transform=`scale(${mix(1.35,1.08,out(w/.5))})`;fc.style.clipPath=`circle(${mix(110,1250,out(pr(w,0,.34)))}px at 960px 430px)`;$('wow').style.background='#FF3B30'}else $('wow').style.background='#0B0D0E';
  if(k==1){mac('ws',{app:['dash',4+w*50],cur:dcur(4+w*50),bub:R,cam:['a',9+w],strip:{t:12+w}});view('ws',1010,518,.99*z)}
  if(k==2){mac('ws',{app:['dash',40],strip:{t:14}});dr(inks.ws[0],out(pr(w,.02,.36)));view('ws',720,740,1.75*z)}
  if(k==3){mac('ws',{app:['dash',60+w*40]});view('ws',760,518,1.05,640,540);cam(fc,'a',12+w);st(fc,{left:'1240px',width:'680px',transform:`scale(${z})`})}else if(k)st(fc,{left:0,width:'1920px'});s.style.zIndex=0;fc.style.zIndex=k==3?1:0;
  if(k==4){cam(fc,'a',13.6+w);fc.style.transform=`scale(${1.04*z})`;st(i,{left:'1190px',top:'590px',width:'660px',height:'400px'});app(q(i,'img'),'dash',80)}
  if(k==5){mac('ws',{app:['notes',60+w*130],bub:R,cam:['b',9+w],strip:{t:19}});view('ws',1010,518,.99*z)}
  if(k==6){mac('ws',{app:['chat',110]});view('ws',1000,500,1.08*z)}
  const TX=['','Show.','Point.','Explain.','Switch.','Type.','Send.'];if(k)tag('wt',w,.02,undefined,TX[k]);else op('wt',0)},
pain(t){const on=['pa','pb','pc','pd','pe'],at=[S.pain,v('p2')-.12,v('p3')-.12,v('p4')-.12,v('p5')-.1];let k=0;at.forEach((a,i)=>{if(t>=a)k=i});const w=t-at[k],p=pr(w,0,.34),b=back(p),sl=k?io(pr(w,0,.42)):1;on.forEach((x,i)=>{const e=$(x),s=i==k,o=i==k-1&&sl<1;op(x,s||o?1:0);st(e,{zIndex:s?2:1,transform:s?`translateX(${(1-sl)*1920}px)`:o?`translateX(${-sl*560}px)`:'none'})});
  if(k==0){cam($('pf'),'b',6+w);$('pf').style.transform=`translateX(440px) scale(${1.1+w*.03})`;say('p1',t)}
  if(k==1){say('p2',t);$('k2').style.transform=`translateY(${(1-b)*900}px) rotate(${mix(16,3,b)}deg)`}
  if(k==2){say('p3',t);$('k3').style.transform=`translateX(${(1-b)*900}px) rotate(${mix(-12,-2,b)}deg)`;const x=mix(4,9.400,out(pr(w,.1,.9)));$('pbar').style.width=x+'%';$('ppc').textContent=Math.floor(x)+'%'}
  if(k==3){say('p4',t);$('spin').setAttribute('transform',`rotate(${w*420-90} 50 50)`)}
  if(k==4){mac('ps',{app:['dash',20+w*22],cur:dcur(20+w*22),bc:0});view('ps',960,518,1.06+w*.02);$('ps').style.filter='grayscale(1)';say('p5',t)}},
made(t){const u=t-S.made,m=io(pr(t,v('m2')-.45,.5)),r=mix(mix(60,350,spring(pr(u,0,.7))),190,m),x=mix(1480,960,m),y=mix(540,430,m);say('m1',t,'m1',{end:v('m2')-.45});
  circ($('mr'),x,y,r);$('mr').style.boxShadow=`0 0 0 ${mix(24,30,m)}px #fff`;const ri=mix(r,118,m);circ($('mi'),r,r,ri);cam(q($('mi'),'img'),'a',6.2+u);$('mo').style.opacity=cl((m-.45)*2.4);circ($('mbk'),x,y,m*1500);say('m2',t)
  if(t>v('m2'))$('mr').style.transform=`scale(${1+.04*Math.exp(-(t-v('m2'))*5)*Math.cos((t-v('m2'))*18)})`;else $('mr').style.transform='none'},
click(t){const u=t-S.click,sp=[...document.querySelectorAll('#cs .lys span')],sq=u>1.5?1:0;sp.forEach((e,i)=>e.className=i==sq?'on':'');
  const at=e=>{const n=$('cs').querySelector('.panel');let x=e.offsetWidth/2,y=e.offsetHeight/2,o=e;while(o&&o!==n){x+=o.offsetLeft;y+=o.offsetTop;o=o.offsetParent}return[1430+(x-360)*1.5,46+y*1.5]},A=at(sp[1]),Z=at($('cs').querySelector('.rec'));const P=[[0,900,560],[.8,1424,20],[1.0,1424,20],[1.42,...A],[1.62,...A],[2.28,...Z],[2.5,...Z],[3.2,Z[0]+15,Z[1]+60],[9,Z[0]+15,Z[1]+60]];let a=P[0],b=P[1];for(let i=0;i<P.length-1;i++)if(u>=P[i][0]){a=P[i];b=P[i+1]}const e=sm(pr(u,a[0],b[0]-a[0]));
  const pan=u<.9?0:u<2.45?pr(u,.9,.22):1-pr(u,2.45,.12),rec=pr(u,2.5,.3);mac('cs',{app:['dash',0],cur:[mix(a[1],b[1],e),mix(a[2],b[2],e),Math.max(hit(u,.9),hit(u,1.5),hit(u,2.4))],bub:ml(R,B,back(pr(u,1.52,.35))),cam:['a',9+u],panel:pan,strip:rec?{t:cl(u-2.5,0,60),o:rec,tools:.35}:0});
  const q1=io(pr(u,.75,.6)),q2=io(pr(u,3.45,.6));let c=ml([960,518,.94],[1106,470,1.18],q1);c=ml(c,[1640,250,1.9],q2);view('cs',c[0],c[1],c[2],mix(960,1330,q2));
  const d=$('cs');d.style.boxShadow=rec&&u<3.2?`0 0 0 ${10*(1-pr(u,2.5,.7))}px #FF3B30`:'none';
  if(u<3.4){const k=u<1.45?0:u<2.35?1:2;tag('ct',u,[.85,1.45,2.35][k],k==2?3.25:undefined,['Click.','Pick.','Record.'][k])}else op('ct',0);
  op('c2',1);say('c2',t);$('cs').style.filter=`brightness(${1})`;$('click').style.setProperty('--x',0);$('cs').style.clipPath=q2?`inset(0 0 0 ${mix(0,1466,q2)}px round 20px)`:'none'},
lay(t){const u=t-S.lay,pos=[[-65,84],[560,84],[1185,84],[248,524],[873,524]];pos.forEach(([x,y],i)=>{const e=$('L'+i),p=pr(u,i*.28,.4),b=back(p);st(e,{left:x+'px',top:y+'px'});op(e,cl(p*4));e.style.transform=`scale(${.74*mix(.5,1,b)*(1+.012*u)}) rotate(${(1-b)*(i%2?7:-7)}deg)`;const a=q(e,'.ta'),c=q(e,'.tc');app(a,'dash',30+u*30);
  st(a,{left:'0',top:'0',width:'100%',height:'100%'});if(i==0)st(c,{left:'632px',top:'274px',width:'140px',height:'140px',borderRadius:'50%',border:'4px solid #fff'});if(i==1)st(c,{left:'552px',top:'266px',width:'230px',height:'146px',borderRadius:'12px',border:'4px solid #fff'});
  if(i==2){q(e,'.tv').style.background='linear-gradient(135deg,#9ea8cc,#616e99)';st(a,{position:'absolute',left:'16px',top:'64px',width:'561px',height:'303px',borderRadius:'10px'});st(c,{left:'587px',top:'64px',width:'197px',height:'303px',borderRadius:'10px'})}if(i==3)st(c,{opacity:0});if(i==4)st(c,{left:0,top:0,width:'100%',height:'100%'});
  cam(q(c,'img'),'a',[4.5,8.5,11,13.5,13.5][i]+u)})},
swap(t){const u=t-S.swap,h=v('s2')-.02,m=io(pr(t,h,.5)),g=io(pr(t,v('s4')+.3,.55)),f=dcur(60+u*8),cs=2+u*1;const I=back(pr(u,0,.4));
  mac('sa',{app:['dash',60+u*8],cur:f,bub:R,cam:['a',cs],strip:{t:20+u,tools:t>h-.5&&t<h+.8?1:.35,sw:t>h&&t<h+.7},bo:1});view('sa',960,518,870/1920,435,235);
  const b=ml([990,250,870,470],[0,0,1920,1080],g);st($('vb'),{left:b[0]+'px',top:b[1]+'px',width:b[2]+'px',height:b[3]+'px',borderRadius:26*(1-g)+'px'});
  const k=b[2]/870;cam($('sf'),'a',cs);st($('sf'),{width:b[2]+'px',height:b[3]+'px',opacity:m,transform:`scale(${mix(1.4,1.02,m)})`});
  mac('sb',{app:['dash',60+u*8],cur:f,bub:R,cam:['a',cs],bo:1-cl(m*3),bc:0});const z=mix(870/1920,.155,m)*k,w0=1920*z,h0=1036*z;$('sb').style.transform=`translate(${mix(0,(870-315)*k,m)}px,${mix(0,(470-186)*k,m)}px) scale(${z})`;$('sb').style.boxShadow=`0 0 0 ${m*28}px #fff`;
  ['va','vb'].forEach((x,i)=>{$(x).style.transform=`translateY(${(1-back(pr(u,i*.12,.4)))*500}px)`});['la','lb'].forEach((x,i)=>op(x,pr(u,.2+i*.12,.2)*(1-cl(g*3))));
  const s3=pr(t,v('s3')-.05,.2)*(1-pr(t,v('s4')-.1,.2));$('va').style.boxShadow=`0 0 0 ${s3*10}px #fff`;$('vb').style.filter=`brightness(${1-.6*s3})`;
  [0,1,2].forEach(i=>{const e=$('K'+i),p=pr(t,v('s1')+.35+i*.1,.3),dn=cl(1-Math.abs(t-h)/.16);op(e,cl(p*4)*(1-pr(t,v('s3')-.15,.2)));e.style.transform=`translateY(${(1-back(p))*160+dn*12}px)`;e.style.borderBottomWidth=12-dn*9+'px';e.style.background=dn>.3?'#FF3B30':'#fff';e.style.color=dn>.3?'#fff':'#15191a'});
  tag('s3',t,v('s3'),v('s4')-.15);tag('s4',t,v('s4')+.05)},
pen(t){const u=t-S.pen,a=v('n1'),z=1.45+u*.04,f=1-pr(t,a+2.15,.6);mac('ns',{app:['dash',35],strip:{t:26+u,pen:1,tools:1}});const p1=dr(inks.ns[0],sm(pr(t,a+.15,.7))),p2=dr(inks.ns[1],sm(pr(t,a+1.15,.45)));inks.ns.forEach(g=>g.style.opacity=f);view('ns',700,660,z);
  const x0=[900,560],w=pr(t,a+.85,.3);let p=t<a+.15?[mix(x0[0],690,sm(pr(u,0,.35))),mix(x0[1],678,sm(pr(u,0,.35)))]:t<a+.85?[p1.x,p1.y]:t<a+1.15?[mix(668,78,sm(w)),mix(688,462,sm(w))]:[p2.x,p2.y];st($('nib'),{left:960+(p[0]-700)*z+'px',top:540+(p[1]-660)*z+'px'});
  if(t<a+1.1)tag('n1',t,a+.1,undefined,'Point.');else tag('n1',t,a+1.1,undefined,'It fades.')},
two(t){const L=S.dodge-S.two,u=.4+(t-S.two)*6/L;say('t1',t);
 const P=[[0,1300,560],[.6,1300,560],[1.7,420,620],[2.9,470,560],[4,1400,520],[5.1,1440,478],[8,1440,478]];let a=P[0],b=P[0];for(let i=0;i<P.length-1;i++)if(u>=P[i][0]){a=P[i];b=P[i+1]}const ee=sm(pr(u,a[0],b[0]-a[0]||1)),px=mix(a[1],b[1],ee),r=px>905,rec=u>5.4,pq=x=>{const i=Math.min(x*30,252);return i<126?i:252-i};
 mac('t5a',{app:['notes',150],bc:1});mac('t5b',{app:['dash',rec?pq(u-5.4):0],bub:[1745,800,240,240,120],bo:r?1:0,cam:['b',2+u],strip:rec?{t:u-5.4,tools:1}:0,cur:0});view('t5a',960,518,764/1920,382,232);view('t5b',960,518,884/1920,442,248);
 [['td1','tb1',!r],['td2','tb2',r]].forEach(([d,b,on])=>{st($(d),{background:rec?'rgba(0,0,0,0)':on?'transparent':'rgba(0,0,0,.62)',border:on&&!rec?'9px solid #FF3B30':'0 solid'});op(b,on&&!rec?1:0)});
 $('tb2').style.filter=`brightness(${1-.25*hit(u,5.2)})`;const c=$('tc5');if(!c.innerHTML)c.innerHTML=$('t5a').querySelector('.cur').outerHTML;const k=c.firstChild;st(k,{left:px+'px',top:mix(a[2],b[2],ee)+'px',opacity:1,visibility:'visible',transform:`scale(${1.25-.25*hit(u,5.2)})`})},
dodge(t){const u=t-S.dodge,p=sm(pr(u,.15,.9)),m=spring(pr(u,.85,.8)),c=[mix(900,1735,p),mix(520,790,p)];mac('ds',{app:['dash',126],cur:c,bub:ml(R,LF,m),cam:['b',7+u],strip:{t:31+u}});const z=.835+.02*u;view('ds',960,0,z,960,215);say('g1',t)},
apps(t){const u=t-S.apps,n=t>=v('a2')-.1,w=t-v('a2')+.1;say('a1',t,'a1',{end:v('a2')-.3});say('a2',t);op('a1',n?0:1);op('a2',n?1:0);
  if(!n){const i=12+Math.min(u*38,38);mac('as',{app:['dash',i],cur:[...dcur(i),hit(u,.85)],bub:LF,cam:['b',9.5+u],strip:{t:34+u}});view('as',960,0,.835,960,215)}
  else{const i=8+w*62;mac('as',{app:['notes',i],cur:[1180,250],bub:R,cam:['b',11+w],strip:{t:36+w}});const g=io(pr(w,.1,.7));view('as',mix(960,820,g),0,mix(.835,1.2,g),960,215)}},
snd(t){const u=t-S.snd,d=v('q2'),e=ve('q2');words('q1',t,v('q1')+1.0,1.1,{end:d-.35});say('q2',t,'q2',{end:e+.05});words('q3',t,e+.3,.9);op('q1',t<d-.08?1:0);op('q2',t>=d-.1&&t<e+.3?1:0);op('q3',t>=e+.24?1:0);
  $('hA').setAttribute('transform',`translate(${-(u*40)%400} 0)`);$('hB').setAttribute('transform',`translate(${-(u*75)%300} 0)`);$('sun').setAttribute('cy',250+u*8);$('pbr').setAttribute('width',200+u*26);cam($('sc1'),'a',5+u);
  const low=sm(pr(t,d-.12,.22))*(1-sm(pr(t,e,.45))),on=sm(pr(t,d-.05,.12))*(1-sm(pr(t,e-.05,.2))),w=.5+.5*Math.sin(t*9.5)*Math.sin(t*6.1),y=.5+.5*Math.sin(t*17)*Math.sin(t*11.3);
  $('l1b').style.height=mix(62+30*w,12+5*w,low)+'%';$('l2b').style.height=mix(0,52+42*y,on)+'%';$('sb1').style.boxShadow=`0 0 0 ${on*(10+14*y)}px #FF3B30`;$('m1b').style.transform=`scale(${mix(1,.94,low)})`;$('m2b').style.transform=`scale(${mix(.94,1.04,on)})`},
stop(t){const u=t-S.stop,p=sm(pr(u,0,.42)),s=u<.55,th=pr(u,.95,.4);mac('os',{app:u<.95?['notes',209]:['notes',209],cur:[mix(1180,1858,p),mix(250,172,p)-0+ (u>.6?sm(pr(u,.6,.7))*560:0),hit(u,.5)],bub:R,bo:1-pr(u,.55,.15),cam:['b',15+u],strip:s?{t:41+u}:0,thumb:th?[mix(2000,1520,back(th)),790,1]:0});
  const a=io(pr(u,0,.4)),b=io(pr(u,.75,.6));let c=ml([960,518,1.02],[1300,340,1.55],a);c=ml(c,[1280,680,1.5],b);view('os',...c);tag('k1',t,v('k1')+.75)},
edit(t){const u=t-S.edit,b=back(pr(u,0,.4));$('ql').style.transform=`translateY(${(1-b)*200}px) scale(${mix(.6,1,b)})`;mac('qs',{app:['dash',60+u*20],cur:dcur(60+u*20),bub:R,cam:['a',8+u],bc:0});$('qs').style.transform=`scale(${1300/1920})`;$('qs').style.borderRadius=0;
  const x=$('qt');if(!x.children.length)for(let i=0;i<9;i++){const g=document.createElement('img');g.src=`cap/dash/${String(i*12).padStart(4,'0')}.jpg`;st(g,{width:'116px',height:'62px',objectFit:'cover'});wait.push(g.decode());x.append(g)}
  const p=io(pr(u,.35,.45));st($('qb'),{left:mix(106,250,p)+'px',width:mix(1088,740,p)+'px'});$('q0').style.background=u>.3&&u<1.05?'#b08d00':'#3a4043';$('q1').style.background=u>1.05&&u<1.6?'#6d777b':'#3a4043';$('q2').style.background=u>1.6?'#FF3B30':'#3a4043';const m=q($('ql'),'.smenu'),a=pr(u,1.08,.15)*(1-pr(u,1.55,.1));op(m,a);m.style.transform=`scale(${mix(.8,1,a)})`;m.style.transformOrigin='100% 0'},
drop(t){const u=t-S.drop,A=.95,B2=2.45,m=io(pr(u,1.85,.4));const p=sm(pr(u,.1,.8)),x=mix(1520,700,p),y=mix(790,780,p),l=pr(u,A,.18);
  mac('xa',{app:['chat',u<A?0:u<1.15?12:60+(u-1.15)*80],cur:[x+170,y+90,u<A+.05?1:0],thumb:l<1?[x,y,mix(1,.2,inn(l)),-4*Math.sin(p*3.14)]:0});view('xa',960,518,1.06);$('xa').style.transform+=` translateX(${-m*1900}px)`;
  const p2=sm(pr(u,1.95,.48)),x2=mix(700,1440,p2),y2=mix(800,200,p2),l2=pr(u,B2,.18);mac('xb',{app:['mail',u<B2+.1?0:40],cur:[x2+170,y2+90,u<B2+.05?1:0],thumb:l2<1?[x2,y2,mix(1,.2,inn(l2)),3]:0});const c=ml([960,518,1.06],[1209,420,1.35],io(pr(u,2.3,.6)));view('xb',...c);$('xb').style.transform=`translateX(${(1-m)*2040}px) `+$('xb').style.transform;op('xb',m>0?1:0);tag('k3',t,v('k3')+.1,S.drop+1.8)},
diff(t){[1,2,3].forEach(i=>{const a=v('d'+i)-.08,e=$(`d${i}b`),p=out(pr(t,a,.28));op(e,t>=a||i==1?1:0);const z=io(pr(t,a-.06,.44));op(e,t>=a-.06||i==1?1:0);e.style.transform=i==1?'none':`translateY(${(1-z)*1080}px)`;say('d'+i,t);$('d'+i).style.transform=`scale(${1+.05*(t-a)})`})},
yours(t){const u=t-S.yours;[0,1,2].forEach(i=>{const e=$('f'+i),b=back(pr(u,i*.12,.4));st(e,{left:260+i*500+'px',top:190+'px'});e.style.transform=`translateY(${(1-b)*-600}px) rotate(${(1-b)*12}deg)`;i==1?app(q(e,'.ta'),'notes',200):app(q(e,'.ta'),i?'code':'dash',i?45:60);cam(q(e,'.tc'),'a',4+i*4)});say('d4',t)},
end(t){const u=t-S.end,p=spring(pr(u,.1,.7)),bl=((u)%1)<.55?1:.75;circ($('er'),960,330,170*p);circ($('ed'),960,330,(98+(u<.5?0:4*Math.exp(-(u-.5)*5)*18*0))*spring(pr(u,.4,.6)));$('ed').style.opacity=mix(1,bl,cl(u-1));say('e1',t);say('e2',t);const c=pr(t,ve('e2')+.35,.4);op('cta',cl(c*4));$('cta').style.transform=`scale(${mix(.5,1,back(c))})`}
};
const O=['hook','wow','pain','made','click','lay','swap','pen','two','dodge','apps','snd','stop','edit','drop','diff','yours','end'];
// Scenes slide into each other: the new one comes in over the old one, which keeps moving.
const AX={pain:'y',made:'c',click:'x',lay:'y',swap:'x',pen:'x',two:'y',dodge:'x',apps:'x',snd:'x',stop:'y',edit:'x',drop:'x',diff:'y',yours:'y',end:'c'},PRE=.2,POST=.36;
window.frame=async t=>{wait=[];let i=0;O.forEach((n,j)=>{if(t>=S[n]-1e-6)i=j});let a=i,b=-1,at0=0;
  if(O[i+1]&&AX[O[i+1]]&&t>=S[O[i+1]]-PRE){b=i+1;at0=S[O[b]]-PRE}else if(AX[O[i]]&&t<S[O[i]]+POST){a=i-1;b=i;at0=S[O[i]]-PRE}
  O.forEach((n,j)=>{st($(n),{display:j===a||j===b?'block':'none',transform:'none',clipPath:'none',zIndex:j===b?2:1,filter:'none'})});
  F[O[a]](t);if(b>=0){F[O[b]](t);const e=io(pr(t,at0,PRE+POST)),k=AX[O[b]],N=$(O[b]),Q=$(O[a]);
    if(k=='x'){N.style.transform=`translateX(${(1-e)*1920}px)`;Q.style.transform=`translateX(${-e*600}px)`}
    else if(k=='y'){N.style.transform=`translateY(${(1-e)*1080}px)`;Q.style.transform=`translateY(${-e*330}px)`}
    else N.style.clipPath=`circle(${e*1250}px at ${O[b]=='made'?'1480px 540px':'960px 330px'})`}
  await Promise.all(wait)};
