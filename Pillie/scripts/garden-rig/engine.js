const PARTS = __PARTS__;
const $ = id => document.getElementById(id);
const cv = $('cv'); let ctx = cv.getContext('2d');
const clamp=(v,a,b)=>v<a?a:v>b?b:v, lerp=(a,b,t)=>a+(b-a)*t;
const ramp=(g,a,b)=>{const t=clamp((g-a)/(b-a),0,1);return t*t*(3-2*t)};
const interp4=(a,d)=>{const i=Math.min(a.length-2,Math.max(0,Math.floor(d)));return lerp(a[i],a[i+1],clamp(d-i,0,1));};
const INK='#1d1c19', GRAV=1500, TAU=6.2832;
const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
let seedN=7; const rnd=()=>{seedN=(seedN*16807)%2147483647;return seedN/2147483647;};
const hash=n=>{const s=Math.sin(n*12.9898)*43758.5453;return s-Math.floor(s);};

/* ---------- part data ---------- */
for(const n in PARTS){
  const p=PARTS[n]; p.half=Math.max(-p.box[0],p.box[2]);
  p.paths=p.layers.map(l=>{const P=new Path2D();
    for(const s of l.p){P.moveTo(s[0],s[1]);for(let k=2;k<s.length;k+=6)P.bezierCurveTo(s[k],s[k+1],s[k+2],s[k+3],s[k+4],s[k+5]);P.closePath();}return P;});
}
const IMG={};
for(const n of ['pot2','plank2','can','shears']){const i=new Image();i.src='sprites/'+n+'.webp';IMG[n]=i;}

/* ---------- colour ---------- */
const colCache=new Map();
const hex2rgb=h=>[parseInt(h.slice(1,3),16),parseInt(h.slice(3,5),16),parseInt(h.slice(5,7),16)];
const mix=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t];
const css=c=>'rgb('+(c[0]|0)+','+(c[1]|0)+','+(c[2]|0)+')';
function hueOf(rgb){const mx=Math.max(...rgb),mn=Math.min(...rgb),ch=mx-mn;let h=0;if(ch>0){if(mx===rgb[0])h=((rgb[1]-rgb[2])/ch)%6;else if(mx===rgb[1])h=(rgb[2]-rgb[0])/ch+2;else h=(rgb[0]-rgb[1])/ch+4;h*=60;if(h<0)h+=360;}return [h,ch,(mx+mn)/510];}
function dryRgb(rgb,d){
  const a=Math.min(1,d/2), b=clamp(d-2,0,1), e=clamp(d-3,0,1), [h,ch,l]=hueOf(rgb);
  if(ch<46 && l>.62){ rgb=mix(rgb,[232,212,160],.6*a); rgb=mix(rgb,[176,146,98],.75*b); }
  else if(h>=58 && h<170){ rgb=mix(rgb,[196,176,74],.62*a); rgb=mix(rgb,[150,116,64],.7*b); }
  else if(h<24||h>335){ rgb=mix(rgb,[182,92,58],.5*a); rgb=mix(rgb,[120,74,52],.65*b); }
  else { rgb=mix(rgb,[204,164,62],.5*a); rgb=mix(rgb,[142,112,60],.65*b); }
  if(e>0) rgb=mix(rgb,[112,98,84],.62*e);
  return rgb;
}
const GREEN={'#fc4a27':[168,186,52],'#f22412':[132,158,30],'#fd6843':[190,202,78],'#fdd4c9':[238,240,190]};
function col(hex,d,ripe,raw){          // paint colour for a wash layer, given dryness and (for fruit and buds) ripeness
  const dq=Math.round(d*16), rq=ripe===undefined?-1:Math.round(ripe*20), key=hex+'|'+dq+'|'+rq+(raw?raw.id:''); let c=colCache.get(key); if(c) return c;
  let rgb=hex2rgb(hex);
  if(rq>=0 && raw){ const r=rq/20, l=(rgb[0]*.3+rgb[1]*.59+rgb[2]*.11)/255, g=mix(raw.lo,raw.hi,clamp((l-.35)/.5,0,1)); rgb = raw.mid ? (r<.55 ? mix(g,raw.mid,r/.55*.8) : mix(mix(g,raw.mid,.8),rgb,(r-.55)/.45)) : mix(g,rgb,r); } else
  if(rq>=0 && GREEN[hex]){ const r=rq/20, g=GREEN[hex]; rgb = r<.55 ? mix(g,[236,170,58],r/.55*.75) : mix(mix(g,[236,170,58],.75),rgb,(r-.55)/.45); if(hex==='#fdd4c9') rgb=mix(g,rgb,r); }
  if(dq>0) rgb=dryRgb(rgb,dq/16);
  c=css(rgb); colCache.set(key,c); return c;
}

/* ---------- layout ---------- */
let W=390,H=500,dpr=1,q=1,plankTop=0,plankW=0,plankH=0,plankY=0,potW=0,potH=0,soilY=0;
let plants=[];
function layout(){
  const r=cv.getBoundingClientRect(); W=r.width; H=r.height; dpr=Math.min(3,window.devicePixelRatio||1);
  cv.width=Math.round(W*dpr); cv.height=Math.round(H*dpr);
  plankW=W*1.5; plankH=plankW*170/1498; plankY=H-plankH-12; plankTop=plankY+plankH*.335;      // plankTop is where things stand: the middle of the board's top face
  potW=Math.min(122,W*.31); potH=potW*397/374; soilY=plankTop-potH*280/397;
  q=Math.min(1,(soilY-8)/292);
  if(plants.length){ plants[0].x=W*.30; plants[1].x=W*.745; for(const p of plants) p.y=soilY; }
}
addEventListener('resize',layout);

/* =====================================================================
   A plant is a tree of chains. A chain is a row of joints with an angle each.
   Every joint feels gravity from everything it carries, a spring back to its
   rest angle, and damping. Dryness weakens the springs, so wilting is the
   plant losing the strength to hold its own weight.
   ===================================================================== */
const HABIT={                           // how a plant takes a drought
  soft:{limp:1,stemLimp:1,hookK:1,dropBase:4.3,dropSpan:.55,ageK:.9,tip:0,sag:0},            // soft annuals hang, then shrivel
  tender:{limp:1.6,stemLimp:1.35,hookK:1.25,dropBase:4.5,dropSpan:.4,ageK:.7,tip:0,sag:1},   // thin leaves with no reserve: flat on the first dry day
  woody:{limp:.35,stemLimp:.12,hookK:.18,dropBase:3.55,dropSpan:1.45,ageK:1,tip:0,sag:0},     // wood stays up; leaves brown and fall, oldest first
  mound:{limp:.7,stemLimp:.3,hookK:.5,dropBase:4.7,dropSpan:.25,ageK:.8,tip:0,sag:.2},   // low bedding plants: the flowers shrivel on the stem and it arches over the rim
  shrub:{limp:1.15,stemLimp:.15,hookK:.2,dropBase:4.2,dropSpan:.8,ageK:.9,tip:0,sag:.45},     // a leafy shrub: the wood stays up while the big leaves hang flat, then brown
  bulb:{limp:1.25,stemLimp:.9,hookK:.9,dropBase:9,dropSpan:0,ageK:.5,tip:1.1,sag:.4},          // strap leaves yellow from the tip and lie down
};
const START={                           // what goes into the soil. size is its height in points, nest and sink how deep it sits before and after
  seeds:{part:'goSeeds',size:13,nest:.3,sink:1,label:'seed'}, sun:{part:'goSun',size:17,nest:.25,sink:1,label:'seed'}, pea:{part:'goPea',size:11,nest:.3,sink:1,label:'seed'}, needle:{part:'goNeedle',size:17,nest:.3,sink:1,label:'seed'},
  bulb:{part:'goBulb',size:32,nest:.18,sink:1,label:'bulb',first:'shoot'}, set:{part:'goSet',size:25,nest:.2,sink:.62,keep:1,label:'set',first:'shoot'},
  corm:{part:'goBulb',size:26,nest:.18,sink:1,label:'corm',first:'shoot'}, tuber:{part:'goTuber',size:30,nest:.25,sink:1,label:'tuber',first:'shoot'}, clove:{part:'goClove',size:22,nest:.22,sink:1,label:'clove',first:'shoot'},
  root:{part:'goRoot',size:36,nest:.3,sink:.7,keep:1,label:'bare root',first:'red shoots'}, kernel:{part:'goKernel',size:13,nest:.3,sink:1,label:'seed'}, flat:{part:'goFlat',size:17,nest:.3,sink:1,label:'seed'},
  rhizome:{part:'goTuber',size:30,nest:.25,sink:1,label:'rhizome',first:'shoot'}, pip:{part:'goBulb',size:22,nest:.2,sink:1,label:'pip',first:'shoot'}, spud:{part:'goTuber',size:30,nest:.25,sink:1,label:'seed potato',first:'shoot'},
  crown:{part:'goCrown',size:34,nest:.3,sink:.55,keep:1,label:'crown',first:'new leaves'}, plug:{part:'goPlug',size:38,nest:.1,sink:.5,keep:1,label:'young plant',first:'settling in'},
};
const SPROUT={                          // seed leaves: left part, right part, size or 0, angle, length in points
  round:['sprout','sprout',.15,.8], narrow:['sdNarrow','sdNarrow',0,.95,21], oval:['sdOval','sdOval',0,.9,19], grass:['sdGrass','sdGrass',0,.5,25], heart:['raCot1','raCot2',0,.9,17], tiny:['sdRound','sdRound',0,.95,11],
  lavender:['lvL3','lvL3',0,.7,22], rose:['roL3','roL3',0,.95,16], strawberry:['stL4','stL4',0,.85,17],
};
const ONE={spear:['sdSpear',36],loop:['sdLoop',30],pea:['sdPea',28]};   // plants that come up as a single shoot
const GROWS={                           // kind: what goes in the soil, what comes up first, how it wilts
  daisy:['seeds','tiny','soft'], tulip:['bulb','spear','bulb'], daffodil:['bulb','spear','bulb'], sunflower:['sun','oval','soft'], poppy:['seeds','grass','soft'], rose:['plug','rose','woody'], lavender:['plug','lavender','woody'], bluebell:['bulb','spear','bulb'],
  marigold:['needle','narrow','soft'], zinnia:['needle','oval','soft'], cosmos:['needle','narrow','soft'], pansy:['seeds','tiny','mound'],
  tomato:['seeds','narrow','soft'], strawberry:['crown','strawberry','soft'], chili:['seeds','narrow','soft'], carrot:['seeds','grass','soft'], radish:['seeds','heart','tender'], lettuce:['seeds','tiny','tender'], onion:['set','none','bulb'], pea:['pea','pea','soft'],
  crocus:['corm','spear','bulb'], hyacinth:['bulb','spear','bulb'], snowdrop:['bulb','spear','bulb'], lily:['bulb','spear','soft'], dahlia:['tuber','none','soft'], peony:['root','none','soft'], foxglove:['seeds','tiny','soft'], geranium:['plug','none','woody'],
  cornflower:['needle','narrow','soft'], nasturtium:['pea','round','tender'], sweetpea:['pea','pea','soft'], hydrangea:['plug','none','shrub'],
  cucumber:['flat','oval','tender'], eggplant:['seeds','narrow','soft'], bellpepper:['seeds','narrow','soft'], pumpkin:['flat','oval','soft'], beetroot:['seeds','narrow','tender'], garlic:['clove','none','bulb'], corn:['kernel','spear','soft'], blueberry:['plug','none','woody'],
  parsley:['seeds','narrow','soft'], thyme:['plug','none','woody'], sage:['plug','none','woody'], dill:['seeds','grass','soft'],
  iris:['rhizome','spear','bulb'], ranunculus:['corm','none','soft'], anemone:['corm','none','soft'], allium:['bulb','spear','bulb'], lupin:['pea','oval','soft'], snapdragon:['seeds','tiny','soft'], fuchsia:['plug','none','woody'], morningglory:['pea','oval','soft'],
  coneflower:['needle','narrow','soft'], calla:['rhizome','none','soft'], lilyvalley:['pip','spear','bulb'], chrysanthemum:['plug','none','soft'],
  zucchini:['flat','oval','soft'], broccoli:['seeds','round','soft'], cabbage:['seeds','round','tender'], potato:['spud','none','soft'], greenbean:['pea','oval','soft'], leek:['seeds','loop','bulb'], raspberry:['plug','none','woody'], lemon:['plug','none','woody'],
  coriander:['seeds','narrow','soft'], oregano:['plug','none','woody'], chamomile:['seeds','tiny','soft'], bay:['plug','none','woody'],
  basil:['seeds','round','tender'], mint:['plug','none','tender'], rosemary:['plug','none','woody'], chives:['seeds','loop','bulb'],
};
function finish(pl){ const G=GROWS[pl.kind]||['seeds','round','soft']; pl.H=HABIT[G[2]]; pl.start=START[G[0]];
  pl.stages=(pl.stages||['seed','sprout','leaves','bud','bloom']).slice(); pl.stages[0]=pl.start.label; if(pl.start.first) pl.stages[1]=pl.start.first;
  const L=pl.chains.filter(c=>c.kind==='leaf'&&c.on&&!c.off); let lo=9,hi=0; for(const c of L){ lo=Math.min(lo,c.on[0]); hi=Math.max(hi,c.on[0]); }
  for(const c of L){ c.age=hi>lo?1-(c.on[0]-lo)/(hi-lo):0; c.dropAt=pl.H.dropBase-c.age*pl.H.dropSpan+(hash(c.seed*1.3)-.5)*.2; }   // the oldest leaves yellow and fall first
  return pl; }
function newPlant(kind,name){ return {H:HABIT.soft,kind,name,chains:[],heads:[],fruits:[],g:4,gT:4,dry:0,dryT:0,wet:0,water:0,cool:0,rise:0,items:[],x:0,y:0}; }
// Departs from the prototype on purpose (owner feedback, Dec 9 2026: touched plants were too bouncy): chain damping
// zeta .5 here, .6 on leaves and .55 on rachises and branches (were .2, .24, .22), petal damping 16 (was 9) and
// hanging-fruit damping 12 (was 3.2) in physics(). The Swift rig carries the same numbers.
function addChain(pl,o){
  const n=o.n||3, c=Object.assign({n,th:new Float32Array(n),om:new Float32Array(n),rest:new Float32Array(n),tx:new Float32Array(n),
    px:new Float32Array(n+1),py:new Float32Array(n+1),ang:new Float32Array(n),acc:new Float32Array(n),I:new Float32Array(n).fill(1),
    aM:new Float32Array(n),aSx:new Float32Array(n),aSy:new Float32Array(n),aS2:new Float32Array(n),
    sM:new Float32Array(n),sSx:new Float32Array(n),sSy:new Float32Array(n),sS2:new Float32Array(n),
    children:[],payload:[],beads:[],len:0,seg:1,at:0,vis:false,cutAt:1e9,gone:false,re:1,zeta:.5,f:1.6,mpl:1,lim:1.5,soft:.85,kmul:1,drag:.6,kb:2.5e7,
    bax:0,bay:0,bvx:0,bvy:0,bx0:0,by0:0,first:true,pl,id:pl.chains.length,seed:pl.chains.length*7.3+1},o);
  c.w=c.f*TAU; pl.chains.push(c); if(c.parent) c.parent.children.push(c); return c;
}
function stem(pl,o){ return addChain(pl,Object.assign({kind:'stem',n:6,dx:0,kink:.07,lim:.55,arch:0,upd(c,g,dry){ const i=Math.min(3,Math.floor(g)),t=g-i;
    c.len=lerp(c.lenAt[i],c.lenAt[i+1],t*t*(3-2*t))*q*(1-.04*dry)*(c.parent?c.re:1); if(c.parent) c.at=c.dAt*q; c.rest[0]=c.lean; const hk=(c.lenAt[4]<20?0:1)*interp4([0,.3,.95,1.75,2.2],dry)*c.pl.H.hookK*(c.hook||((c.lean+c.curve)<0?-1:1)); let ws=0; for(let k=1;k<c.n;k++) ws+=k*k; for(let k=1;k<c.n;k++) c.rest[k]=c.curve/(c.n-1)+(hk+c.arch)*k*k/ws+(hash(k*3.7+c.seed)-.5)*c.kink; c.mpl=.05*c.w0*c.w0; return c.len>1.5; }},o)); }
function leaf(pl,parent,o){ const P=PARTS[o.part];
  return addChain(pl,Object.assign({kind:'leaf',parent,n:3,z:1,flip:o.side,f:3.3,zeta:.6,curl:.16,lim:1.7,ph:rnd()*TAU,upd(c,g,dry){
    let amt=ramp(g,c.on[0],c.on[1]); if(c.off) amt*=1-ramp(g,c.off[0],c.off[1]); amt*=c.re; c.amt=amt;
    c.at=c.d==='tip'?parent.len:(c.frac!==undefined?c.frac*parent.len:c.d*q);
    c.sc=c.size*q*(.25+.75*amt); c.len=P.L*c.sc; c.mpl=.016*P.half*c.sc+.02;
    c.rest[0]=c.a0*(.55+.45*amt); const cu=(c.side*c.curl+c.side*(1-amt)*1.5)/(c.n-1); for(let k=1;k<c.n;k++) c.rest[k]=cu;
    const sg=c.pl.H.sag*interp4([0,.55,.85,1,1],dry); if(sg>0){ c.rest[0]+=c.side*sg*.6; for(let k=1;k<c.n;k++) c.rest[k]+=c.side*sg*.5/(c.n-1); }   // thin-leaved plants go flat as soon as they are thirsty
    if(c.flop){ const fl=ramp(g,c.flop[0],c.flop[1]); c.rest[0]+=c.side*c.flop[2]*fl; for(let k=1;k<c.n;k++) c.rest[k]+=c.side*c.flop[3]*fl/(c.n-1); }   // onion tops fall over when the bulb is ready
    return amt>.03; }},o)); }
function rachis(pl,parent,o){ return addChain(pl,Object.assign({kind:'rachis',parent,n:3,f:2.2,zeta:.55,w0:3.1,w1:2.1,lim:1.6,upd(c,g,dry){
    let amt=ramp(g,c.on[0],c.on[1])*c.re; c.amt=amt; c.at=c.d==='tip'?parent.len:c.d*q; c.len=c.L*q*(.2+.8*amt); c.mpl=.05*c.w0*c.w0;
    c.rest[0]=c.a0*(.55+.45*amt); const cu=c.side*(.22+(1-amt)*1.2)/(c.n-1); for(let k=1;k<c.n;k++) c.rest[k]=cu; return amt>.03; }},o)); }
const LEAVES={                          // leaflets along a stalk: part, how far along, side (0 = the end one), angle, length in points
  tomato:[['tl2',.42,-1,-1.15,20.3],['tl4',.42,1,1.1,21.1],['tl3',.74,-1,-.95,23.9],['tl2',.74,1,.98,19],['tl1',1,0,.05,32.1]],
  rose:[['roL2',.46,-1,-1.12,21],['roL1',.46,1,1.08,22],['roL1',.76,-1,-.98,22],['roL2',.76,1,1.0,21],['roL1',1,0,.05,27]],
  roseYoung:[['roL3',.5,-1,-1.1,15],['roL3',.5,1,1.05,15],['roL3',1,0,.05,19]],
  straw:[['stL1',1,-1,-1.22,30],['stL3',1,1,1.2,30],['stL2',1,0,.04,34]],
  strawSmall:[['stL4',1,-1,-1.2,20],['stL4',1,1,1.2,20],['stL4',1,0,.04,24]],
  frond:[['caF2',.3,-1,-1.0,34],['caF1',.3,1,.98,34],['caF1',.5,-1,-.92,33],['caF2',.5,1,.9,33],['caF5',.68,-1,-.84,28],['caF3',.68,1,.82,30],['caF6',.85,-1,-.76,19],['caF6',.85,1,.76,19],['caF4',1,0,.04,26]],
  frondSmall:[['caF6',.42,-1,-1.0,19],['caF6',.42,1,1.0,19],['caF5',.7,-1,-.85,20],['caF3',.7,1,.85,21],['caF1',1,0,.04,26]],
};
function compound(pl,st,o){            // a leaf made of leaflets: a thin stalk carrying each one on its own spring
  const r=rachis(pl,st,o), s=o.size||1, on=o.on;
  for(const [part,frac,side,a0,len] of (o.kit||LEAVES.tomato)) leaf(pl,r,{part,frac,side:side||o.side,a0:side?a0:a0*o.side,size:len/PARTS[part].L*s,on:[on[0]+.15*frac,on[1]+.1],z:o.z,f:3.4,n:2,curl:.1});
  return r; }
const HEAD={                            // what a flower head is made of. Sizes are in units of the head radius
  daisy:{N:15,parts:['petalA','petalB','petalA','petalC','petalD','petalA','petalB'],pw:.185,cen:'centre',cenR:.3,sep:['sepalB','sepalA'],sepA:[-1.05,-.62,-.2,.2,.62,1.05],lift:.3,r0:.2,plen:1,R:46},
  tulip:{N:5,parts:['tuP2','tuP2','tuP3','tuP3','tuP1'],phis:[[-.46,0],[.46,0],[-.2,0],[.2,0],[0,1]],flips:[1,-1,1,-1,1],wds:[.74,.74,.62,.62,1.04],pw:.37,sep:[],sepA:[],lift:0,r0:0,plen:.98,R:46,hit:.5,jit:.5,bud:{id:'tu',lo:[122,150,52],hi:[206,216,128]}},
  sunflower:{N:21,parts:['sfP1','sfP2','sfP1','sfP3','sfP2','sfP1','sfP3'],pw:.165,cen:'sfDisc',cenR:.55,sep:['sfBract'],sepA:[-1.35,-.95,-.55,-.18,.18,.55,.95,1.35],sepL:1.1,lift:.3,r0:.4,plen:.78,R:46,mass:1.35},
  poppy:{N:5,parts:['poP1','poP2','poP1','poP2','poP3'],pw:.6,cen:'poCen',cenR:.27,sep:['sepalB'],sepA:[-.45,.45],lift:.25,r0:.05,plen:1.02,R:46,mass:.6,jit:.6},
  rose:{N:9,parts:['roP1','roP2','roP3','roP1','roP2'],pw:.47,cen:'roHeart',cenR:.66,sep:['roSepal'],sepA:[-1.1,-.55,0,.55,1.1],sepL:1.15,lift:.3,r0:.08,plen:.98,R:46,mass:1.1},
};
function addHead(pl,st,o){
  const K=o.kit||HEAD.daisy, N=K.N, petals=[];
  for(let k=0;k<N;k++){ let phi, z=k%2, j=(rnd()-.5)*.16; if(K.phis){ phi=K.phis[k][0]+j*.4; z=K.phis[k][1]; } else { phi=(k/N)*TAU+j; if(phi>Math.PI) phi-=TAU; }
    const fl=rnd()<.5?-1:1;
    petals.push({phi,part:K.parts[k%K.parts.length],flip:K.flips?K.flips[k]:fl,z,len:.9+rnd()*.2,wd:(.88+rnd()*.24)*(K.wds?K.wds[k]:1),st:rnd(),o:0,v:0,lift:0,lv:0,gone:false,dropAt:2.05+rnd()*.9+(K.keep||0)}); }
  const sepals=K.sepA.map((a,i)=>({a,part:K.sep[i%K.sep.length],out:K.sepStay?(rnd(),a):(a<0?-1:1)*(1.9+rnd()*.7)}));
  const h=Object.assign({chain:st,kit:K,petals,sepals,gone:false,re:1,x:0,y:0,rot:0,R:1,open:0,bA:0,pay:{d:0,m:0}},o); h.kit=K; st.payload.push(h.pay); st.head=h; pl.heads.push(h); return h; }
const FRUIT={                           // a body hanging under a cap. Unripe colours run from lo (shade) to hi (highlight), through mid on the way to ripe
  tomato:{body:'tbody',cap:'calyx',capW:1.06,capK:.36,ball:true,name:'Tomato',unripe:'Green tomato cut'},
  strawberry:{body:'stBody',cap:'stCap',capW:1.0,capK:.42,ball:true,name:'Strawberry',unripe:'Unripe strawberry cut',raw:{id:'st',lo:[176,190,92],hi:[244,242,206],mid:[246,170,130]}},
  chili:{body:'chBody',cap:'chCap',capW:1.28,capK:.6,ball:false,name:'Chili',unripe:'Green chili cut',raw:{id:'ch',lo:[92,138,28],hi:[212,226,150],mid:[226,150,40]}},
  bell:{body:'bbB1',cap:null,ball:false,name:'Bell',pick:'Bell cut',unripe:'Bud cut',w0:1.7,w1:1.4,a0:1.25,a1:.55,raw:{id:'bb',lo:[120,150,84],hi:[206,214,170]}},
};
function addFruit(pl,st,o){
  const K=o.kit||FRUIT.tomato, a0=o.a0||K.a0||1.2, a1=o.a1||K.a1||.32;
  const br=addChain(pl,{kind:'branch',parent:st,n:2,f:2.4,zeta:.55,w0:K.w0||3,w1:K.w1||2.5,lim:1.4,soft:.6,col:st.col,upd(c,g,dry){ const gA=ramp(g,o.green[0],o.green[1])*c.re; c.gA=gA; c.at=o.d*q; c.len=o.out*q*(.4+.6*gA); c.mpl=.05*c.w0*c.w0;
      c.rest[0]=o.side*a0; c.rest[1]=o.side*a1; return gA>.03; }});
  const body=o.body||K.body, bs=o.len?o.len/PARTS[body].L:o.size*.27;
  const f=Object.assign({branch:br,kit:K,body,cap:K.cap,bs,psi:0,pv:0,gone:false,pay:{d:0,m:0},r:1,hr:1,x:0,y:0},o); br.payload.push(f.pay); br.fruit=f; pl.fruits.push(f); return f; }
const sprouts=(pl,st,off,type)=>{ type=type||(GROWS[pl.kind]||[])[1]||'round'; if(type==='none') return;
  if(ONE[type]){ const [part,len]=ONE[type]; leaf(pl,st,{part,d:1,side:1,a0:0,size:pt(part,len),on:[.3,1],off,n:2,curl:0,f:4.5,what:'Shoot'}); return; }
  const S=SPROUT[type]; for(const side of [-1,1]){ const part=S[side<0?0:1]; leaf(pl,st,{part,d:'tip',side,a0:side*S[3],size:S[2]||pt(part,S[4]),on:[side<0?.3:.4,1],off}); } };
const pt=(part,n)=>n/PARTS[part].L;

function daisy(){ const pl=newPlant('daisy','Daisy');
  const s0=stem(pl,{lenAt:[0,26,54,150,200],lean:-.04,curve:.10,w0:6.4,w1:4.6,f:1.45}); addHead(pl,s0,{size:1,bud:[2.2,3.0],opn:[3.12,3.95],tilt:.06});
  const s1=stem(pl,{lenAt:[0,0,0,92,150],lean:.40,curve:.22,w0:5.4,w1:4,dx:3,f:1.7}); addHead(pl,s1,{size:.8,bud:[2.55,3.2],opn:[3.3,3.98],tilt:.2});
  const s2=stem(pl,{lenAt:[0,0,0,64,112],lean:-.40,curve:-.14,w0:5.2,w1:3.8,dx:-3,f:1.85}); addHead(pl,s2,{size:.72,bud:[2.75,3.3],opn:[3.4,4.0],tilt:-.22});
  const lf=(part,d,side,a0,size,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,size,on},o));
  lf('sprout','tip',-1,-.80,.156,[.3,1],{off:[1.5,2.1]}); lf('sprout','tip',1,.80,.156,[.4,1],{off:[1.5,2.1]});
  lf('leafA',3,-1,-1.02,.294,[1.05,2.0],{z:-1}); lf('leafB',3,1,.84,.288,[1.15,2.0],{z:-1});
  lf('leafB',2,-1,-1.34,.21,[1.7,2.7],{z:-1});   lf('leafA',2,1,1.30,.216,[1.8,2.8],{z:-1});
  lf('leafC',6,-1,-.42,.285,[1.4,2.3]);          lf('leafC',6,1,.50,.264,[1.5,2.4]);
  lf('stemleaf',78,1,.62,.062,[2.5,3.2],{n:2,curl:.3}); lf('stemleaf',112,-1,-.58,.054,[2.8,3.5],{n:2,curl:.3});
  leaf(pl,s1,{part:'stemleaf',d:58,side:1,a0:.6,size:.05,on:[3.0,3.6],n:2,curl:.3});
  return pl; }
function tomato(){ const pl=newPlant('tomato','Tomato'); pl.stages=['seed','sprout','leaves','growing','ripe'];
  const st=stem(pl,{n:7,lenAt:[0,24,104,172,208],lean:.03,curve:-.10,w0:8.4,w1:5,f:1.25,kink:.16,hook:.6});
  leaf(pl,st,{part:'sprout',d:'tip',side:-1,a0:-.8,size:.15,on:[.3,1],off:[1.4,2.0]}); leaf(pl,st,{part:'sprout',d:'tip',side:1,a0:.8,size:.15,on:[.4,1],off:[1.4,2.0]});
  compound(pl,st,{d:34,side:-1,a0:-1.12,L:44,on:[1.2,2.0],z:-1,size:1.05}); compound(pl,st,{d:60,side:1,a0:1.05,L:46,on:[1.4,2.2],z:-1,size:1.08});
  compound(pl,st,{d:98,side:-1,a0:-.98,L:40,on:[1.9,2.8],z:-1});            compound(pl,st,{d:130,side:1,a0:.95,L:38,on:[2.3,3.1],z:-1,size:.95});
  compound(pl,st,{d:164,side:-1,a0:-.85,L:32,on:[2.8,3.5],z:1,size:.85});   compound(pl,st,{d:'tip',side:1,a0:.14,L:34,on:[1.6,2.5],z:1,size:.9});
  leaf(pl,st,{part:'tflower',d:186,side:-1,a0:-.75,size:.058,on:[2.4,3.0],off:[3.6,4.0],n:2,curl:.2}); leaf(pl,st,{part:'tflower',d:196,side:1,a0:.62,size:.052,on:[2.6,3.1],n:2,curl:.2});
  addFruit(pl,st,{d:84,side:1,out:42,size:.48,green:[2.5,3.3],ripe:[3.3,3.85]}); addFruit(pl,st,{d:116,side:-1,out:40,size:.52,green:[2.7,3.4],ripe:[3.4,3.92]}); addFruit(pl,st,{d:148,side:1,out:30,size:.4,green:[2.9,3.6],ripe:[3.55,4.0]});
  addFruit(pl,st,{d:66,side:-1,out:36,size:.46,green:[2.6,3.3],ripe:[3.35,3.9]}); addFruit(pl,st,{d:102,side:1,out:26,size:.4,green:[2.8,3.45],ripe:[3.45,3.95]}); addFruit(pl,st,{d:136,side:-1,out:28,size:.42,green:[2.95,3.6],ripe:[3.6,4.0]}); addFruit(pl,st,{d:172,side:1,out:22,size:.33,green:[3.1,3.7],ripe:[3.7,4.05]});
  return pl; }
function tulip(){ const pl=newPlant('tulip','Tulip'), G=['#86a558','#b4c98a','#63843c'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.tulip,size,bud,opn,tilt});
  const s0=stem(pl,{lenAt:[0,8,66,150,190],lean:.03,curve:.07,w0:6,w1:4.8,f:1.5,col:G}); hd(s0,1.16,[2.2,3.0],[3.15,3.95],.04);
  const s1=stem(pl,{lenAt:[0,0,36,112,154],lean:.27,curve:.10,w0:5.4,w1:4.3,dx:6,f:1.7,col:G}); hd(s1,1.02,[2.5,3.2],[3.3,3.98],.1);
  const s2=stem(pl,{lenAt:[0,0,26,90,124],lean:-.30,curve:-.08,w0:5.2,w1:4.1,dx:-6,f:1.8,col:G}); hd(s2,.94,[2.7,3.3],[3.4,4.0],-.12);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(st,part,d,side,a0,len,on,o)=>leaf(pl,st,Object.assign({part,d,side,a0,flip:side*.8,size:pt(part,len),on,n:4,f:3.1,curl:.5,z:-1},o));
  lf(s0,'tuL1',4,-1,-.34,122,[1.1,2.5]); lf(s0,'tuL2',5,1,.4,108,[1.25,2.6]);
  lf(s1,'tuL1',4,1,.3,96,[1.9,2.9],{z:1}); lf(s2,'tuL2',4,-1,-.32,82,[1.8,2.8],{z:1});
  lf(s0,'tuL3',7,1,.8,62,[1.5,2.4],{n:3,curl:.4,flip:.7}); lf(s0,'tuL3',7,-1,-.85,56,[1.6,2.5],{n:3,curl:.4,flip:-.7});
  return pl; }
function sunflower(){ const pl=newPlant('sunflower','Sunflower');
  const st=stem(pl,{n:7,lenAt:[0,26,98,176,222],lean:-.03,curve:.14,w0:9.4,w1:6.6,f:1.15,kink:.05});
  addHead(pl,st,{kit:HEAD.sunflower,size:1.08,bud:[2.3,3.05],opn:[3.15,3.95],tilt:.3});
  sprouts(pl,st,[1.4,2.0]);
  [[38,-1,'sfL1',66],[64,1,'sfL2',70],[94,-1,'sfL2',66],[124,1,'sfL1',60],[152,-1,'sfL3',50],[178,1,'sfL3',40],[200,-1,'sfL3',30]]
    .forEach(([d,side,part,len],i)=>leaf(pl,st,{part,d,side,a0:side*(1.12-.04*i),size:pt(part,len),on:[1.05+.3*i,1.9+.3*i],z:i<3?-1:1,curl:.3,f:2.8}));
  return pl; }
function poppy(){ const pl=newPlant('poppy','Poppy'), thin={w0:3.8,w1:3,kb:1.3e8,kink:.13,col:['#8fa75a','#bccb8c','#6c8540']};
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.poppy,size,bud,opn,tilt});
  const s0=stem(pl,Object.assign({},thin,{lenAt:[0,24,58,150,198],lean:.06,curve:-.14,f:1.5})); hd(s0,1,[2.2,3.0],[3.12,3.95],-.12);
  const s1=stem(pl,Object.assign({},thin,{lenAt:[0,0,0,98,154],lean:-.36,curve:-.08,dx:-3,f:1.7})); hd(s1,.86,[2.55,3.2],[3.3,3.98],-.2);
  const s2=stem(pl,Object.assign({},thin,{lenAt:[0,0,0,66,112],lean:.34,curve:.12,dx:3,f:1.85})); hd(s2,.74,[2.75,3.3],[3.4,4.0],.18);
  const s3=stem(pl,Object.assign({},thin,{lenAt:[0,0,0,50,90],lean:.14,curve:0,arch:1.9,dx:1,f:1.9,w0:3.2,w1:2.4,lim:.8}));
  leaf(pl,s3,{part:'poBud',d:'tip',side:1,a0:.15,size:pt('poBud',21),on:[2.6,3.3],n:2,curl:.05,what:'Bud'});
  sprouts(pl,s0,[1.4,2.0]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,size:pt(part,len),on,curl:.3},o));
  lf('poL1',3,-1,-1.0,82,[1.05,2.0],{z:-1}); lf('poL2',3,1,.92,76,[1.15,2.1],{z:-1}); lf('poL1',2,1,1.36,60,[1.7,2.7],{z:-1}); lf('poL2',2,-1,-1.4,58,[1.8,2.8],{z:-1});
  lf('poL3',6,-1,-.5,44,[1.4,2.3]); lf('poL3',6,1,.56,40,[1.5,2.4]); lf('poL3',72,1,.7,26,[2.5,3.2],{n:2}); lf('poL3',104,-1,-.66,22,[2.8,3.5],{n:2});
  return pl; }
function lavender(){ const pl=newPlant('lavender','Lavender'), G=['#9aab7c','#c2cdaa','#75895c'];
  [[0,190,0,1.5],[-.26,172,-4,1.65],[.25,176,4,1.6],[-.52,144,-7,1.8],[.5,150,7,1.75]].forEach(([lean,H,dx,f],i)=>{ const late=i?.2+.08*i:0;
    const st=stem(pl,{n:6,lenAt:i?[0,0,H*.2,H*.72,H]:[0,24,H*.36,H*.78,H],lean,curve:lean*.25,dx,w0:3.3,w1:2.3,f,kb:2.4e8,kink:.05,col:G});
    if(!i) sprouts(pl,st,[1.3,1.9]);
    [[10,1],[22,-1],[36,1],[50,-1],[64,1]].forEach(([d,side],k)=>{ const part=['lvL1','lvL2','lvL3'][(k+i)%3];
      leaf(pl,st,{part,d:d*(H/190),side,a0:side*(.62+.1*(k%2)),size:pt(part,40-4*k),on:[1.1+.12*k+late*.5,2.0+.15*k+late*.5],n:2,curl:.25}); });
    for(let j=0;j<6;j++) for(const side of [-1,1]){ const part=['lvF1','lvF2','lvF3'][(j+i+(side>0?1:0))%3];
      leaf(pl,st,{part,d:H*(.58+.068*j)+(side>0?3:0),side,a0:side*(.9-.07*j),size:pt(part,12.5-.5*j),on:[2.3+.1*j+late*.3,3.1+.14*j],n:2,f:4.5,curl:.05,what:'Floret'}); }
    leaf(pl,st,{part:'lvTip',d:'tip',side:1,a0:0,size:pt('lvTip',15),on:[2.5,3.5],n:2,f:4.5,curl:0,what:'Floret'});
  }); return pl; }
function rose(){ const pl=newPlant('rose','Rose'), G=['#7d9a40','#a9bf66','#58742a'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.rose,size,bud,opn,tilt});
  const s0=stem(pl,{n:6,lenAt:[0,24,78,148,188],lean:-.05,curve:.1,w0:6.4,w1:4.4,f:1.5,kb:5e7,kink:.15,col:G}); hd(s0,.98,[2.2,3.0],[3.12,3.95],.1);
  const s1=stem(pl,{n:5,parent:s0,dAt:58,lenAt:[0,0,0,62,104],lean:.62,curve:-.3,w0:4.6,w1:3.6,f:1.8,kb:6e7,col:G}); hd(s1,.74,[2.6,3.25],[3.35,4.0],.2);
  const s2=stem(pl,{n:5,parent:s0,dAt:88,lenAt:[0,0,0,40,72],lean:-.6,curve:.28,w0:4.2,w1:3.4,f:1.9,kb:6e7,col:G}); hd(s2,.6,[2.9,3.5],[3.75,4.5],-.2);
  sprouts(pl,s0,[1.4,2.0]);
  const cl=(st,d,side,a0,L,on,o)=>compound(pl,st,Object.assign({d,side,a0,L,on,kit:LEAVES.rose,w0:2.2,w1:1.6,col:G},o));
  cl(s0,30,-1,-1.1,34,[1.15,2.0],{z:-1}); cl(s0,52,1,1.05,36,[1.35,2.2],{z:-1}); cl(s0,84,-1,-1.0,32,[1.8,2.7]); cl(s0,116,1,.95,30,[2.2,3.0]); cl(s0,146,-1,-.9,22,[2.6,3.3],{kit:LEAVES.roseYoung});
  cl(s1,34,1,.9,24,[2.9,3.5],{size:.8}); cl(s2,22,-1,-.9,18,[3.0,3.6],{kit:LEAVES.roseYoung});
  return pl; }
function strawberry(){ const pl=newPlant('strawberry','Strawberry'); pl.stages=['seed','sprout','leaves','flowering','ripe'];
  const cr=stem(pl,{n:3,lenAt:[0,22,14,13,13],lean:0,curve:0,w0:6,w1:5.2,f:2.6,kink:0});
  sprouts(pl,cr,[1.3,1.9]);
  const tri=(a0,L,on,o)=>compound(pl,cr,Object.assign({d:7,side:a0<0?-1:1,a0,L,on,kit:LEAVES.straw,w0:2.4,w1:1.9,f:3.1,size:1.2},o));
  tri(-.36,70,[1.1,2.0],{z:-1}); tri(.3,76,[1.2,2.1],{z:-1}); tri(-.82,56,[1.5,2.4],{z:-1}); tri(.8,60,[1.6,2.5],{z:-1}); tri(-.03,86,[1.9,2.8],{z:-1});
  tri(-1.2,40,[2.2,3.0],{kit:LEAVES.strawSmall}); tri(1.18,42,[2.3,3.1],{kit:LEAVES.strawSmall}); tri(.56,48,[2.5,3.3],{size:1}); tri(-.58,44,[2.6,3.4],{size:.95});
  const fl=(a0,L,on)=>{ const r=rachis(pl,cr,{d:8,side:a0<0?-1:1,a0,L,on,w0:1.8,w1:1.4,f:3}); leaf(pl,r,{part:'stFlower',d:'tip',side:1,a0:.1,size:pt('stFlower',17),on:[on[0]+.2,on[1]+.2],n:2,curl:.05,what:'Flower'}); };
  fl(-.16,96,[2.3,3.0]); fl(.5,74,[2.5,3.2]);
  const fr=(side,out,len,green,ripe,a0,a1)=>addFruit(pl,cr,{kit:FRUIT.strawberry,d:8,side,out,len,green,ripe,a0:a0||1.0,a1:a1||.75});
  fr(1,60,27,[2.6,3.3],[3.3,3.85]); fr(-1,64,25,[2.75,3.4],[3.4,3.92]); fr(1,40,21,[2.95,3.6],[3.6,4.05]);
  fr(-1,42,23,[2.85,3.5],[3.5,3.98]); fr(1,78,24,[3.0,3.6],[3.6,4.02],.8,.9); fr(-1,82,23,[3.05,3.65],[3.65,4.04],.8,.9); fr(1,24,20,[3.1,3.7],[3.7,4.05],.5,1.1);
  return pl; }
function carrot(){ const pl=newPlant('carrot','Carrot'); pl.stages=['seed','sprout','leaves','growing','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,22,12,10,10],lean:0,curve:0,w0:6.5,w1:5.5,f:2.6,kink:0});
  pl.root={part:'caRoot',len:82,up:46,on:[2.7,3.9]};
  sprouts(pl,cr,[1.3,1.9]);
  const fr=(a0,L,on,o)=>compound(pl,cr,Object.assign({d:5,side:a0<0?-1:1,a0,L,on,kit:LEAVES.frond,w0:2.3,w1:1.5,f:3.2},o));
  fr(-.05,128,[1.1,2.3],{z:-1}); fr(-.36,112,[1.25,2.4],{z:-1}); fr(.32,116,[1.4,2.5],{z:-1}); fr(-.66,92,[1.8,2.8]); fr(.62,96,[1.9,2.9]);
  fr(-.98,62,[2.3,3.2],{kit:LEAVES.frondSmall}); fr(.95,66,[2.4,3.3],{kit:LEAVES.frondSmall}); fr(.12,100,[2.6,3.5]);
  return pl; }
function chili(){ const pl=newPlant('chili','Chili'); pl.stages=['seed','sprout','leaves','flowering','ripe'];
  const st=stem(pl,{n:7,lenAt:[0,24,92,156,192],lean:-.04,curve:.12,w0:7.2,w1:4.4,f:1.3,kink:.14});
  const b1=stem(pl,{n:5,parent:st,dAt:70,lenAt:[0,0,10,58,88],lean:.7,curve:-.25,w0:4.6,w1:3.4,f:1.8,kb:5e7});
  const b2=stem(pl,{n:5,parent:st,dAt:104,lenAt:[0,0,0,44,70],lean:-.72,curve:.3,w0:4.2,w1:3.2,f:1.9,kb:5e7});
  sprouts(pl,st,[1.4,2.0]);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*1.02,size:pt(part,len),on,curl:.3,f:3},o));
  lf(st,'chL1',30,-1,46,[1.1,2.0],{z:-1}); lf(st,'chL2',50,1,48,[1.3,2.2],{z:-1}); lf(st,'chL3',84,-1,44,[1.7,2.6],{z:-1}); lf(st,'chL2',122,1,42,[2.1,3.0]); lf(st,'chL1',150,-1,38,[2.5,3.3]); lf(st,'chL4',174,1,30,[2.8,3.5]); lf(st,'chL4','tip',-1,26,[1.6,2.5],{a0:-.3});
  lf(b1,'chL3',26,1,38,[2.5,3.2]); lf(b1,'chL1',50,-1,34,[2.8,3.4]); lf(b1,'chL4','tip',1,26,[2.9,3.5],{a0:.2});
  lf(b2,'chL2',22,-1,34,[2.7,3.3]); lf(b2,'chL4','tip',-1,24,[3.0,3.6],{a0:-.2});
  leaf(pl,st,{part:'chFlower',d:164,side:1,a0:.9,size:pt('chFlower',14),on:[2.4,3.0],off:[3.5,3.9],n:2,curl:.2,what:'Flower'}); leaf(pl,b1,{part:'chFlower',d:70,side:-1,a0:-.8,size:pt('chFlower',13),on:[2.7,3.2],n:2,curl:.2,what:'Flower'});
  const fr=(s,d,side,out,len,green,ripe)=>addFruit(pl,s,{kit:FRUIT.chili,d,side,out,len,green,ripe});
  fr(st,96,1,14,46,[2.5,3.3],[3.3,3.85]); fr(st,134,-1,13,42,[2.7,3.4],[3.4,3.92]); fr(b1,40,1,12,38,[2.9,3.6],[3.55,4.0]); fr(b2,36,-1,11,34,[3.0,3.65],[3.6,4.05]);
  fr(st,74,-1,13,42,[2.6,3.3],[3.35,3.9]); fr(st,116,1,12,40,[2.8,3.45],[3.45,3.95]); fr(st,158,1,11,34,[3.05,3.65],[3.65,4.03]); fr(b1,64,-1,11,34,[3.0,3.6],[3.6,4.02]); fr(b2,56,1,10,30,[3.1,3.7],[3.7,4.05]);
  return pl; }
function basil(){ const pl=newPlant('basil','Basil'), G=['#9bb83c','#c7d66a','#77962a']; pl.stages=['seed','sprout','leaves','bushy','ready'];
  const st=stem(pl,{n:6,lenAt:[0,24,82,128,160],lean:.02,curve:-.06,w0:6.2,w1:4,f:1.5,col:G});
  const b1=stem(pl,{n:4,parent:st,dAt:50,lenAt:[0,0,0,48,76],lean:.72,curve:-.4,w0:4.2,w1:3.2,f:1.9,kb:5e7,col:G});
  const b2=stem(pl,{n:4,parent:st,dAt:78,lenAt:[0,0,0,40,64],lean:-.74,curve:.42,w0:4,w1:3,f:2,kb:5e7,col:G});
  sprouts(pl,st,[1.4,2.0]);
  const pair=(s,d,pa,pb,len,on,o)=>{ for(const side of [-1,1]){ const part=side<0?pa:pb; leaf(pl,s,Object.assign({part,d,side,a0:side*1.18,size:pt(part,len),on:[on[0]+(side>0?.08:0),on[1]],curl:.38,f:3},o)); } };
  const tuft=(s,len,on)=>leaf(pl,s,{part:'baTuft',d:'tip',side:1,a0:0,size:pt('baTuft',len),on,n:2,curl:0,what:'Tip'});
  pair(st,26,'baL1','baL2',40,[1.05,1.9],{z:-1}); pair(st,52,'baL2','baL1',50,[1.3,2.2],{z:-1}); pair(st,80,'baL3','baL4',46,[1.6,2.5]); pair(st,108,'baL4','baL3',40,[2.0,2.9]); pair(st,134,'baL5','baL6',30,[2.4,3.2]); tuft(st,17,[1.5,2.4]);
  pair(b1,28,'baL3','baL4',36,[2.7,3.3]); pair(b1,54,'baL5','baL6',26,[3.0,3.5]); tuft(b1,14,[2.8,3.4]);
  pair(b2,24,'baL4','baL3',32,[2.8,3.4]); pair(b2,46,'baL6','baL5',24,[3.1,3.6]); tuft(b2,13,[2.9,3.5]);
  leaf(pl,st,{part:'baSpike',d:'tip',side:1,a0:.04,size:pt('baSpike',34),on:[3.45,4.0],n:3,curl:.1,what:'Flower'});
  return pl; }
function bluebell(){ const pl=newPlant('bluebell','Bluebell'), G=['#7a9c48','#a8c274','#577a30'];
  const bells=(st,H,side,n)=>{ for(let j=0;j<n;j++){ const body=['bbB1','bbB2','bbB3'][j%3];
      addFruit(pl,st,{kit:FRUIT.bell,body,d:H-12-16*(n-1-j),side,out:16-1.7*j,len:(26-1.6*j)*PARTS[body].L/404,green:[2.45+.1*j,3.1+.1*j],ripe:[3.0+.12*j,3.6+.1*j]}); }
    addFruit(pl,st,{kit:FRUIT.bell,body:'bbBud',d:H-2,side,out:5,len:15,green:[2.6,3.3],ripe:[3.5,4.2]}); };
  const s0=stem(pl,{n:7,lenAt:[0,8,70,156,204],lean:-.12,curve:.06,arch:1.1,w0:4.8,w1:3,f:1.45,kb:3.2e8,col:G}); bells(s0,204,1,6);
  const s1=stem(pl,{n:6,lenAt:[0,0,0,108,158],lean:.2,curve:-.06,arch:-1.1,dx:-3,w0:4.2,w1:2.8,f:1.6,kb:3.2e8,col:G}); bells(s1,158,-1,4);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,flip:side*.5,size:pt(part,len),on,n:4,f:3.2,curl:1.0,z:-1},o));
  lf('bbL1',3,-1,-.42,126,[1.1,2.5]); lf('bbL2',4,1,.5,114,[1.25,2.6]); lf('bbL1',3,1,.16,104,[1.6,2.8],{z:1,curl:.5}); lf('bbL3',5,-1,-.8,84,[1.5,2.5],{n:3,flip:-.6}); lf('bbL3',5,1,.86,76,[1.7,2.7],{n:3,flip:.6}); lf('bbL2',4,-1,-.14,96,[1.9,2.9],{z:1,curl:.6});
  return pl; }
const RECIPES={daisy,tulip,sunflower,poppy,rose,lavender,bluebell,tomato,strawberry,chili,carrot,basil};
/* ---------- twelve more plants ---------- */
HEAD.poppy.pod='sdPod'; HEAD.poppy.podL=.74;
Object.assign(HEAD,{
  daffodil:{N:6,parts:['dfP1','dfP2','dfP3'],pw:.31,cen:'dfCup',cenR:.44,sep:['dfSheath'],sepA:[-.5],sepL:.9,lift:.22,r0:.1,plen:.95,R:40,mass:.8,bud:{id:'df',lo:[150,172,70],hi:[226,228,140]}},
  marigold:{N:13,parts:['mgP1','mgP2','mgP3','mgP2'],pw:.3,cen:'mgPom',cenR:.64,sep:['mgBase'],sepA:[0],sepStay:true,sepL:1.7,lift:.95,r0:.24,plen:.6,R:34,mass:.9,jit:.5},
  zinnia:{N:16,parts:['znP1','znP2','znP3','znP1','znP2'],pw:.2,cen:'znDisc',cenR:.36,sep:['znBract'],sepA:[-1.0,-.5,0,.5,1.0],lift:.3,r0:.2,plen:.84,R:38,mass:.9},
  cosmos:{N:8,parts:['coP1','coP2','coP3'],pw:.33,cen:'coDisc',cenR:.2,sep:['coSepal'],sepA:[-1.0,-.35,.35,1.0],lift:.25,r0:.1,plen:.95,R:40,mass:.5,jit:.6},
  pansy:{keep:3,N:5,parts:['paUp','paUp','paSide','paSide','paLow'],phis:[[-.52,0],[.52,0],[-1.8,0],[1.8,0],[3.1416,1]],flips:[1,-1,1,-1,1],wds:[1,1,.92,.92,1.12],pw:.52,cen:'paEye',cenR:.13,sep:['paSepal'],sepA:[-.9,0,.9],lift:.12,r0:.02,plen:.9,R:27,mass:.5,jit:.25},
});
Object.assign(LEAVES,{
  pea:[['peL1',.42,-1,-1.12,23],['peL2',.42,1,1.1,23],['peL2',.76,-1,-1.0,19],['peL1',.76,1,1.0,19],['peTendril',1,0,.12,26]],
});
Object.assign(FRUIT,{
  pea:{body:'pePod1',cap:null,ball:false,name:'Pea pod',pick:'Pod picked for the basket',unripe:'Flat pod cut',w0:1.8,w1:1.5,a0:1.2,a1:.5,raw:{id:'pe',lo:[168,196,110],hi:[224,236,170]}},
});
const mkPair=(pl,ang,curl)=>(s,d,pa,pb,len,on,o)=>{ for(const side of [-1,1]){ const part=side<0?pa:pb; leaf(pl,s,Object.assign({part,d,side,a0:side*ang,size:pt(part,len),on:[on[0]+(side>0?.08:0),on[1]],curl,f:3},o)); } };

function daffodil(){ const pl=newPlant('daffodil','Daffodil'), G=['#7fa05a','#aec58a','#5c7c3e'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.daffodil,size,bud,opn,tilt});
  const s0=stem(pl,{lenAt:[0,8,60,150,186],lean:.02,curve:.05,w0:5.6,w1:4.6,f:1.5,col:G}); hd(s0,1,[2.3,3.0],[3.15,3.95],.25);
  const s1=stem(pl,{lenAt:[0,0,30,108,150],lean:-.24,curve:-.06,w0:5,w1:4.2,dx:-5,f:1.7,col:G}); hd(s1,.86,[2.6,3.2],[3.3,3.98],-.3);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,flip:side*.55,size:pt(part,len),on,n:4,f:3.5,curl:.3,z:-1},o));
  lf('dfL1',3,-1,-.2,150,[1.2,2.6]); lf('dfL2',4,1,.26,138,[1.3,2.7]); lf('dfL1',3,1,.06,128,[1.6,2.8],{z:1}); lf('dfL3',5,-1,-.5,100,[1.5,2.5]); lf('dfL3',5,1,.56,92,[1.7,2.7]); lf('dfL2',4,-1,-.1,116,[1.9,2.9],{z:1});
  return pl; }
function marigold(){ const pl=newPlant('marigold','Marigold'), G=['#6f9440','#a3bd6c','#4f722c'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.marigold,size,bud,opn,tilt});
  const st=stem(pl,{n:6,lenAt:[0,22,70,118,146],lean:.03,curve:-.08,w0:6,w1:4.2,f:1.5,kink:.1,col:G}); hd(st,1.08,[2.2,3.0],[3.1,3.9],.05);
  const b1=stem(pl,{n:4,parent:st,dAt:46,lenAt:[0,0,8,60,92],lean:.75,curve:-.5,w0:4.4,w1:3.4,f:1.9,kb:5e7,col:G}); hd(b1,.88,[2.6,3.2],[3.3,3.98],.2);
  const b2=stem(pl,{n:4,parent:st,dAt:66,lenAt:[0,0,0,48,78],lean:-.78,curve:.52,w0:4.2,w1:3.2,f:2,kb:5e7,col:G}); hd(b2,.8,[2.8,3.4],[3.45,4.0],-.2);
  sprouts(pl,st,[1.4,2.0]);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*1.0,size:pt(part,len),on,curl:.3,f:3},o));
  lf(st,'mgL1',24,-1,46,[1.05,1.9],{z:-1}); lf(st,'mgL2',34,1,48,[1.2,2.1],{z:-1}); lf(st,'mgL1',56,1,44,[1.6,2.5],{z:-1}); lf(st,'mgL2',80,-1,42,[1.9,2.8]); lf(st,'mgL3',104,1,34,[2.3,3.1]); lf(st,'mgL3',124,-1,28,[2.6,3.3]);
  lf(b1,'mgL2',30,1,36,[2.6,3.3]); lf(b1,'mgL3',58,-1,28,[2.9,3.5]); lf(b2,'mgL1',26,-1,34,[2.8,3.4]); lf(b2,'mgL3',50,1,26,[3.0,3.6]);
  return pl; }
function zinnia(){ const pl=newPlant('zinnia','Zinnia'), G=['#7da33a','#b3cc6c','#5a7d26'], pair=mkPair(pl,1.1,.32);
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.zinnia,size,bud,opn,tilt});
  const st=stem(pl,{n:6,lenAt:[0,24,84,146,180],lean:-.02,curve:.06,w0:6.2,w1:4.4,f:1.4,kink:.06,col:G}); hd(st,1.06,[2.2,3.0],[3.1,3.9],.12);
  const b1=stem(pl,{n:4,parent:st,dAt:74,lenAt:[0,0,0,56,92],lean:.6,curve:-.42,w0:4.2,w1:3.3,f:1.9,kb:5e7,col:G}); hd(b1,.8,[2.7,3.3],[3.4,4.0],.2);
  const b2=stem(pl,{n:4,parent:st,dAt:104,lenAt:[0,0,0,38,66],lean:-.62,curve:.44,w0:4,w1:3.1,f:2,kb:5e7,col:G}); hd(b2,.68,[2.9,3.5],[3.5,4.05],-.2);
  sprouts(pl,st,[1.4,2.0]);
  pair(st,30,'znL1','znL2',50,[1.05,1.9],{z:-1}); pair(st,62,'znL2','znL1',52,[1.35,2.2],{z:-1}); pair(st,96,'znL1','znL2',46,[1.8,2.7]); pair(st,128,'znL3','znL3',36,[2.3,3.1]); pair(st,156,'znL3','znL3',26,[2.7,3.4]);
  pair(b1,36,'znL3','znL3',28,[2.9,3.5]); pair(b2,26,'znL3','znL3',24,[3.0,3.6]);
  return pl; }
function cosmos(){ const pl=newPlant('cosmos','Cosmos'), thin={kb:1.5e8,kink:.1,col:['#7ea552','#b2cc86','#5a7f38']};
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.cosmos,size,bud,opn,tilt});
  const s0=stem(pl,Object.assign({},thin,{n:7,lenAt:[0,24,86,170,216],lean:.04,curve:-.1,w0:4.4,w1:2.8,f:1.4})); hd(s0,1,[2.3,3.0],[3.12,3.95],-.1);
  const b1=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:84,lenAt:[0,0,0,74,116],lean:.5,curve:-.3,w0:3.2,w1:2.4,f:1.8})); hd(b1,.84,[2.6,3.2],[3.3,3.98],.15);
  const b2=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:120,lenAt:[0,0,0,50,84],lean:-.55,curve:.32,w0:3,w1:2.3,f:1.9})); hd(b2,.72,[2.8,3.4],[3.45,4.0],-.2);
  sprouts(pl,s0,[1.4,2.0]);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*.95,size:pt(part,len),on,curl:.25,f:3.2},o));
  lf(s0,'coL1',26,-1,52,[1.05,2.0],{z:-1}); lf(s0,'coL2',44,1,54,[1.2,2.1],{z:-1}); lf(s0,'coL1',70,-1,50,[1.6,2.5]); lf(s0,'coL2',100,1,46,[1.9,2.8]); lf(s0,'coL3',136,-1,36,[2.3,3.1]); lf(s0,'coL3',166,1,30,[2.6,3.3]);
  lf(b1,'coL3',40,1,30,[2.8,3.4]); lf(b1,'coL3',78,-1,24,[3.0,3.6]); lf(b2,'coL3',30,-1,26,[3.0,3.6]);
  return pl; }
function pansy(){ const pl=newPlant('pansy','Pansy'), G=['#6f9a45','#a6c47a','#4e7530'];
  const S=(lean,H,dx,late,size,tilt)=>{ const st=stem(pl,{n:4,lenAt:late?[0,0,H*.25,H*.7,H]:[0,20,H*.4,H*.78,H],lean,curve:lean*.4,dx,w0:3.4,w1:2.4,f:1.9,kb:1.6e8,kink:.1,col:G});
    addHead(pl,st,{kit:HEAD.pansy,size,bud:[2.2+late,2.9+late],opn:[3.0+late,3.8+late],tilt}); return st; };
  const s0=S(.02,80,0,0,1.12,.05), s1=S(-.42,66,-5,.1,1,-.15), s2=S(.45,62,5,.14,.96,.15), s3=S(-.85,46,-8,.2,.86,-.25), s4=S(.88,44,8,.24,.84,.25);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*1.15,size:pt(part,len),on,curl:.3,f:3.2},o));
  lf(s0,'paL1',8,-1,30,[1.05,1.9],{z:-1}); lf(s0,'paL2',10,1,32,[1.15,2.0],{z:-1}); lf(s0,'paL3',30,-1,22,[1.8,2.6]); lf(s0,'paL3',44,1,20,[2.2,3.0]);
  lf(s1,'paL2',8,-1,30,[1.5,2.4],{z:-1}); lf(s1,'paL3',30,1,20,[2.3,3.0]); lf(s2,'paL1',8,1,30,[1.6,2.5],{z:-1}); lf(s2,'paL3',28,-1,20,[2.4,3.1]);
  lf(s3,'paL1',6,-1,28,[1.9,2.7],{z:-1}); lf(s3,'paL3',22,1,18,[2.6,3.2]); lf(s4,'paL2',6,1,28,[2.0,2.8],{z:-1}); lf(s4,'paL3',22,-1,18,[2.7,3.3]);
  return pl; }
function lettuce(){ const pl=newPlant('lettuce','Lettuce'); pl.stages=['seed','sprout','leaves','growing','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,18,8,8,9],lean:0,curve:0,w0:6,w1:5,f:2.6,kink:0,col:['#bcd27a','#dbe6a8','#93b354']});
  sprouts(pl,cr,[1.3,1.9]);
  const lf=(part,a0,len,on,o)=>leaf(pl,cr,Object.assign({part,d:4,side:a0<0?-1:1,a0,size:pt(part,len*1.08),on,n:3,f:4.6,curl:.3,z:-1},o));
  lf('leYoung',-.5,28,[1.05,1.7],{off:[2.2,2.8]}); lf('leYoung',.5,28,[1.1,1.8],{off:[2.2,2.8]});
  lf('leL2',-1.08,50,[2.5,3.4]); lf('leL3',1.05,50,[2.6,3.5]); lf('leL1',-.8,62,[1.6,2.6]); lf('leL2',.78,64,[1.7,2.7]); lf('leL3',-.5,68,[1.9,2.9]); lf('leL1',.5,66,[2.0,3.0]);
  lf('leL4',-.26,64,[2.3,3.2],{z:1}); lf('leL5',.26,62,[2.4,3.3],{z:1}); lf('leHeart',0,52,[2.7,3.7],{z:1,curl:0,n:2}); lf('leL6',-.14,42,[2.9,3.8],{z:1}); lf('leL6',.16,40,[3.0,3.9],{z:1});
  return pl; }
function radish(){ const pl=newPlant('radish','Radish'); pl.stages=['seed','sprout','leaves','growing','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,20,10,9,9],lean:0,curve:0,w0:5.5,w1:4.6,f:2.6,kink:0,col:['#b8cf70','#d8e4a0','#8fae4c']});
  pl.root={part:'raRoot',len:58,up:38,on:[2.5,3.9]};
  sprouts(pl,cr,[1.5,2.2]);
  const lf=(part,a0,len,on,o)=>leaf(pl,cr,Object.assign({part,d:5,side:a0<0?-1:1,a0,size:pt(part,len*1.12),on,n:3,f:4.2,curl:.3,z:-1},o));
  lf('raL4',-.3,30,[1.4,2.0],{off:[2.6,3.2]}); lf('raL3',-1.0,58,[2.2,3.1]); lf('raL1',1.0,62,[2.3,3.2]); lf('raL1',-.5,74,[1.8,2.8]); lf('raL2',.46,78,[1.9,2.9]);
  lf('raL2',-.08,84,[2.5,3.4],{z:1}); lf('raL3',.78,50,[2.8,3.6],{z:1}); lf('raL4',-.75,36,[3.0,3.7],{z:1});
  return pl; }
function onion(){ const pl=newPlant('onion','Onion'), G=['#6f9f6a','#a5c79a','#4d7c50']; pl.stages=['set','shoot','leaves','bulbing','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,8,10,10,10],lean:0,curve:0,w0:7,w1:6,f:2.8,kink:0,col:G});
  pl.root={part:'onBulb',len:70,up:50,on:[2.3,3.8]};
  const lf=(part,a0,len,on,o)=>leaf(pl,cr,Object.assign({part,d:6,side:a0<0?-1:1,a0,size:pt(part,len),on,n:4,f:3.4,curl:.14,z:-1,flip:(a0<0?-1:1)*1.0,flop:[3.55,4.0,.5,.9]},o));
  lf('onL3',.05,84,[.45,1.6],{flop:null}); lf('onL1',-.16,132,[1.2,2.5]); lf('onL2',.3,124,[1.4,2.7]); lf('onL1',.1,140,[1.9,3.0],{z:1,flop:null}); lf('onL2',-.42,112,[2.1,3.1]); lf('onL3',.56,92,[2.4,3.3]); lf('onL3',-.66,80,[2.7,3.5],{z:1});
  return pl; }
function chives(){ const pl=newPlant('chives','Chives'), G=['#6c9a4c','#a2c27c','#4c7634']; pl.stages=['seed','sprout','leaves','budding','in flower'];
  const cr=stem(pl,{n:3,lenAt:[0,8,8,8,8],lean:0,curve:0,w0:6,w1:5,f:2.8,kink:0,col:G});
  sprouts(pl,cr,[1.4,2.0]);
  const N=13; for(let i=0;i<N;i++){ const t=(i/(N-1))*2-1, a0=t*.6+(hash(i*3.3)-.5)*.12, side=a0<0?-1:1, part=i%2?'cvL1':'cvL2', len=98+hash(i*7.1)*34-Math.abs(t)*22, late=hash(i*1.7)*1.2;
    leaf(pl,cr,{part,d:3+i%3,side,a0,size:pt(part,len),on:[1.1+late,2.2+late],n:4,f:4.3,curl:.1+.32*Math.abs(t),z:i%3?-1:1,flip:side*1.9}); }
  const fs=(lean,H,dx,late)=>{ const st=stem(pl,{n:5,lenAt:[0,0,H*.3,H*.8,H],lean,curve:lean*.3,dx,w0:2.6,w1:2.2,f:1.8,kb:4e8,kink:.04,col:G});
    leaf(pl,st,{part:'cvBud',d:'tip',side:1,a0:0,size:pt('cvBud',17),on:[2.4+late,3.0+late],off:[3.25+late,3.6+late],n:2,curl:0,f:5,what:'Bud'});
    leaf(pl,st,{part:'cvFlower',d:'tip',side:1,a0:0,size:pt('cvFlower',27),on:[3.3+late,3.95+late],n:2,curl:0,f:5,what:'Flower'}); };
  fs(.03,152,1,0); fs(-.3,134,-3,.04); fs(.34,128,3,.06);
  return pl; }
function pea(){ const pl=newPlant('pea','Pea'), G=['#86ad5a','#b9d18c','#62863c']; pl.stages=['seed','shoot','climbing','flowering','ready']; pl.cane={h:230,dx:-6,lean:.012,on:[1.15,1.8]};
  const st=stem(pl,{n:8,lenAt:[0,10,96,170,214],lean:-.03,curve:.06,w0:3.6,w1:2.6,f:1.5,kb:5e8,kink:.22,col:G});
  sprouts(pl,st,[1.3,1.9]);
  const cl=(d,side,L,on,o)=>compound(pl,st,Object.assign({d,side,a0:side*1.05,L,on,kit:LEAVES.pea,w0:1.8,w1:1.3,col:G,f:3},o));
  const stip=(d,on)=>{ for(const side of [-1,1]) leaf(pl,st,{part:'peStip',d,side,a0:side*.95,size:pt('peStip',16),on,n:2,curl:.3,z:-1}); };
  [[26,-1,30],[52,1,34],[80,-1,36],[108,1,36],[136,-1,34],[162,1,30],[186,-1,26],[204,1,20]].forEach(([d,side,L],i)=>{ const on=[1.1+.28*i,1.9+.28*i]; cl(d,side,L,on,{z:i<3?-1:1}); stip(d,on); });
  const fl=(d,side,on,off)=>leaf(pl,st,{part:'peFlower',d,side,a0:side*.95,size:pt('peFlower',19),on,off,n:2,curl:.1,what:'Flower'});
  fl(122,-1,[2.4,3.0],[3.3,3.7]); fl(150,1,[2.5,3.1],[3.5,3.9]); fl(192,-1,[2.9,3.5]); fl(208,1,[3.3,3.9]);
  const fr=(d,side,out,len,green,ripe,body)=>addFruit(pl,st,{kit:FRUIT.pea,body:body||'pePod1',d,side,out,len,green,ripe});
  fr(96,1,12,48,[2.6,3.3],[3.3,3.85]); fr(124,-1,12,46,[2.8,3.4],[3.4,3.9]); fr(152,1,11,41,[3.0,3.6],[3.55,4.0]); fr(70,-1,12,48,[2.7,3.35],[3.35,3.9],'pePod2');
  fr(110,1,12,50,[2.75,3.4],[3.4,3.92],'pePod2'); fr(138,-1,12,48,[2.9,3.5],[3.5,3.96]); fr(166,1,11,43,[3.05,3.65],[3.65,4.02],'pePod2'); fr(84,1,12,50,[2.65,3.3],[3.3,3.88]); fr(180,-1,10,38,[3.1,3.7],[3.7,4.05]);
  return pl; }
function mint(){ const pl=newPlant('mint','Mint'), G=['#7fae4a','#b4d07c','#5b8832'], pair=mkPair(pl,1.12,.36); pl.stages=['young plant','settling in','leaves','bushy','ready'];
  const P=[['miL1','miL2',36],['miL2','miL1',40],['miL3','miL4',34],['miL4','miL3',30],['miL5','miL6',22]];
  const S=(lean,H,dx,late,n,early)=>{ const st=stem(pl,{n:6,lenAt:late?[0,0,H*.3,H*.75,H]:[0,22,H*.5,H*.82,H],lean,curve:-lean*.3,dx,w0:4.6,w1:3.2,f:1.6,kink:.06,col:G});
    for(let k=0;k<n;k++) pair(st,H*(.16+.17*k),P[k][0],P[k][1],P[k][2]*(late?.9:1),early&&!k?[.5,1.4]:[1.05+late+.3*k,1.9+late+.3*k],{z:k<2?-1:1});
    leaf(pl,st,{part:'miTip',d:'tip',side:1,a0:0,size:pt('miTip',17),on:early?[.4,1.2]:[1.3+late,2.2+late],n:2,curl:0,what:'Tip'}); return st; };
  const s0=S(.02,150,0,0,5,true); S(-.34,122,-6,.5,5); S(.36,116,6,.7,4); S(-.7,84,-10,1.2,3);
  leaf(pl,s0,{part:'miSpike',d:'tip',side:1,a0:.03,size:pt('miSpike',28),on:[3.5,4.0],n:3,curl:.1,what:'Flower'});
  return pl; }
function rosemary(){ const pl=newPlant('rosemary','Rosemary'), G=['#8a8a5c','#b3b088','#66683f']; pl.stages=['young plant','settling in','leaves','bushy','in flower'];
  const tuft=(st,d,side,i,on,sz)=>{ const part=['rmT1','rmT2','rmT3','rmT4'][i%4]; leaf(pl,st,{part,d,side,a0:side*(.7+.12*(i%3)),size:pt(part,sz),on,n:2,f:4.5,curl:.08,z:i%2?-1:1,flip:part==='rmT3'?side:(i%2?-1:1),what:'Needles'}); };
  const S=(o,H,n,late,early,inc)=>{ inc=inc||.22; const st=stem(pl,Object.assign({n:6,w0:4.2,w1:2.6,f:1.7,kb:3e8,kink:.08,col:G},o)), a=early?.5:1.05, b=early?1.3:1.9;
    for(let j=0;j<n;j++) for(const side of [-1,1]) tuft(st,H*(.1+.8*j/(n-1))+(side>0?4:0),side,j+(side>0?2:0),[a+late+inc*j,b+late+inc*j],20-5*j/n);
    leaf(pl,st,{part:'rmTip',d:'tip',side:1,a0:0,size:pt('rmTip',22),on:[(early?.4:1.2)+late,(early?1.2:2.0)+late],n:2,f:4.5,curl:0,what:'Tip'}); return st; };
  const s0=S({lenAt:[0,26,84,138,172],lean:.02,curve:.04},172,8,0,true);
  const s1=S({lenAt:[0,0,40,104,140],lean:-.3,curve:-.06,dx:-4},140,7,.8), s2=S({lenAt:[0,0,34,98,132],lean:.32,curve:.08,dx:4},132,7,.9);
  S({parent:s0,dAt:60,lenAt:[0,0,0,50,80],lean:.55,curve:-.3,w0:3,w1:2.2,n:4},80,5,1.6,false,.1); S({parent:s0,dAt:92,lenAt:[0,0,0,36,60],lean:-.55,curve:.3,w0:2.8,w1:2.1,n:4},60,4,1.8,false,.1);
  [[s0,120,1],[s0,146,-1],[s0,164,1],[s1,110,-1],[s1,128,1],[s2,104,1],[s2,122,-1]].forEach(([st,d,side],i)=>leaf(pl,st,{part:i%2?'rmF1':'rmF2',d,side,a0:side*.9,size:pt('rmF1',9.5),on:[3.4+.05*i,3.95],n:2,f:5,curl:.05,what:'Flower'}));
  return pl; }
Object.assign(RECIPES,{daffodil,marigold,zinnia,cosmos,pansy,lettuce,radish,onion,pea,mint,rosemary,chives});
/* ---------- twenty-four more plants ---------- */
Object.assign(HEAD,{
  crocus:{N:6,parts:['crP2','crP2','crP3','crP3','crP1','crP1'],phis:[[-.62,0],[.62,0],[-.32,0],[.32,0],[-.1,1],[.12,1]],flips:[1,-1,1,-1,1,-1],wds:[.78,.78,.68,.68,.95,.9],pw:.36,sep:[],sepA:[],lift:0,r0:0,plen:.98,R:36,hit:.5,jit:.5,mass:.5,bud:{id:'cr',lo:[168,150,196],hi:[232,224,240]}},
  lily:{N:6,parts:['liP1','liP2','liP3','liP1','liP2','liP3'],pw:.27,cen:'liCen',cenR:.46,sep:[],sepA:[],lift:.22,r0:.06,plen:1,R:44,mass:.9,jit:.5,bud:{id:'li',lo:[140,170,70],hi:[226,222,160]}},
  dahlia:{N:18,parts:['daP1','daP2','daP3','daP1','daP2'],pw:.2,cen:'daDisc',cenR:.52,sep:['daBud'],sepA:[-1.0,-.5,0,.5,1.0],lift:.3,r0:.2,plen:.84,R:42,mass:1.1},
  peony:{N:10,parts:['pnP1','pnP2','pnP3','pnP1','pnP2'],pw:.5,cen:'pnHeart',cenR:.7,sep:['pnSepal'],sepA:[-1.0,-.35,.35,1.0],sepL:1,lift:.3,r0:.08,plen:.98,R:48,mass:1.2},
  cornflower:{N:12,parts:['cfP1','cfP2','cfP3','cfP2'],pw:.26,cen:'cfDisc',cenR:.44,sep:['cfBase'],sepA:[0],sepStay:true,sepL:1.9,lift:.8,r0:.2,plen:.72,R:34,mass:.7,jit:.5},
  nasturtium:{keep:1,N:5,parts:['naP1','naP2','naP3','naP1','naP2'],pw:.5,cen:'naEye',cenR:.3,sep:['naSepal'],sepA:[-.8,0,.8],lift:.15,r0:.04,plen:.95,R:23,mass:.5,jit:.4},
  hydrangea:{keep:2,N:11,parts:['hdF1','hdF2','hdF3','hdF1','hdF2'],pw:.3,cen:'hdPom',cenR:.8,sep:['hdBud'],sepA:[0],sepStay:true,sepL:1.3,lift:.62,r0:.74,plen:.32,R:44,mass:1.2,jit:.3},
});
Object.assign(LEAVES,{
  sweetpea:[['swL1',.52,-1,-1.1,25],['swL2',.52,1,1.08,24],['swTendril',1,0,.12,26]],
  parsley:[['psF2',.6,-1,-1.0,24],['psF5',.6,1,1.0,24],['psF1',1,0,.04,30]],
  parsleyCurly:[['psF3',.62,-1,-1.0,22],['psF3',.62,1,1.0,22],['psF4',1,0,.04,33]],
  parsleySmall:[['psF6',1,-1,-1.1,18],['psF6',1,1,1.1,18],['psF1',1,0,.04,22]],
});
Object.assign(FRUIT,{
  snow:{body:'snB1',cap:null,ball:false,name:'Snowdrop',pick:'Flower cut',unripe:'Bud cut',w0:1.6,w1:1.3,a0:1.25,a1:.55,raw:{id:'sn',lo:[150,180,110],hi:[236,240,226]}},
  fox:{body:'fxB1',cap:null,ball:false,name:'Bell',pick:'Bell cut',unripe:'Bud cut',w0:1.8,w1:1.5,a0:1.2,a1:.5,raw:{id:'fx',lo:[150,176,96],hi:[226,224,190]}},
  cucumber:{body:'cuBody',cap:null,ball:false,name:'Cucumber',unripe:'Small cucumber cut',w0:2,w1:1.7,a0:1.2,a1:.5},
  eggplant:{body:'egBody',cap:'egCap',capW:.86,capK:.5,ball:false,name:'Eggplant',unripe:'Small eggplant cut',raw:{id:'eg',lo:[150,170,120],hi:[230,230,206],mid:[190,150,204]}},
  bellpepper:{body:'bpBody',cap:'bpCap',capW:.78,capK:.56,ball:false,name:'Pepper',unripe:'Green pepper cut',raw:{id:'bp',lo:[60,130,40],hi:[190,220,130],mid:[240,200,60]}},
  pumpkin:{body:'puBody',cap:'puCap',capW:.44,capK:.7,ball:true,name:'Pumpkin',unripe:'Green pumpkin cut',raw:{id:'pu',lo:[90,150,60],hi:[214,228,150],mid:[240,200,90]}},
  blueberry:{body:'blBody',cap:null,ball:true,name:'Blueberry',unripe:'Green berry cut',w0:1.4,w1:1.1,a0:1.1,a1:.6,raw:{id:'bl',lo:[120,170,90],hi:[224,236,190],mid:[214,130,170]}},
});

function crocus(){ const pl=newPlant('crocus','Crocus'), G=['#cfd6a8','#e6ead0','#a9b47e'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.crocus,size,bud,opn,tilt});
  const s0=stem(pl,{n:4,lenAt:[0,6,26,58,72],lean:.02,curve:.04,w0:4.4,w1:3.8,f:1.9,col:G}); hd(s0,1.1,[2.2,3.0],[3.15,3.95],.03);
  const s1=stem(pl,{n:4,lenAt:[0,0,14,44,60],lean:.36,curve:.08,w0:4,w1:3.4,dx:5,f:2,col:G}); hd(s1,.96,[2.5,3.2],[3.3,3.98],.1);
  const s2=stem(pl,{n:4,lenAt:[0,0,10,36,50],lean:-.4,curve:-.08,w0:4,w1:3.4,dx:-5,f:2.1,col:G}); hd(s2,.9,[2.7,3.3],[3.4,4.0],-.12);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,flip:side*.6,size:pt(part,len),on,n:4,f:3.6,curl:.35,z:-1},o));
  lf('crL1',2,-1,-.3,92,[1.2,2.6]); lf('crL2',3,1,.34,86,[1.3,2.7]); lf('crL1',2,1,.1,80,[1.6,2.8],{z:1}); lf('crL3',3,-1,-.62,62,[1.5,2.5]); lf('crL3',3,1,.66,58,[1.7,2.7]); lf('crL2',2,-1,-.12,74,[1.9,2.9],{z:1}); lf('crL1',2,1,.5,70,[2.2,3.1]);
  return pl; }
function hyacinth(){ const pl=newPlant('hyacinth','Hyacinth'), G=['#8fb04c','#bdd184','#6a8a32'], H=112;
  const st=stem(pl,{n:5,lenAt:[0,8,34,96,H],lean:.02,curve:.03,w0:8,w1:6.2,f:1.5,kb:8e7,col:G});
  sprouts(pl,st,[1.3,1.9]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,st,Object.assign({part,d,side,a0,flip:side*.55,size:pt(part,len),on,n:4,f:3.4,curl:.4,z:-1},o));
  lf('hyL1',3,-1,-.34,112,[1.2,2.6]); lf('hyL2',4,1,.38,104,[1.3,2.7]); lf('hyL3',5,-1,-.72,78,[1.5,2.5]); lf('hyL3',5,1,.76,74,[1.7,2.7]); lf('hyL1',3,1,.12,92,[1.9,2.9]); lf('hyL2',4,-1,-.14,86,[2.0,3.0]);
  for(let j=0;j<8;j++) for(const side of [-1,1]){ const part=(j+(side>0?1:0))%2?'hyF1':'hyF2', d=H*(.36+.078*j)+(side>0?4:0);
    leaf(pl,st,{part:'hyF3',d,side,a0:side*(1.0-.06*j),size:pt('hyF3',11),on:[2.2+.07*j,2.8+.07*j],off:[3.0+.09*j,3.4+.09*j],n:2,f:4.5,curl:.05,what:'Bud'});
    leaf(pl,st,{part,d,side,a0:side*(1.3-.07*j),size:pt(part,25-.8*j),on:[3.05+.09*j,3.6+.09*j],n:2,f:4.5,curl:.05,what:'Floret'}); }
  for(let j=0;j<8;j++){ const side=j%2?1:-1; leaf(pl,st,{part:'hyF2',d:H*(.4+.075*j),side,a0:side*.35,size:pt('hyF2',23-.7*j),on:[3.1+.09*j,3.7+.09*j],n:2,f:4.5,curl:.03,z:1,what:'Floret'}); }
  leaf(pl,st,{part:'hyTip',d:'tip',side:1,a0:0,size:pt('hyTip',24),on:[2.1,2.9],off:[3.5,3.95],n:2,curl:0,f:4.5,what:'Buds'});
  leaf(pl,st,{part:'hyF1',d:'tip',side:1,a0:.12,size:pt('hyF1',18),on:[3.55,4.0],n:2,curl:0,f:4.5,what:'Floret'});
  return pl; }
function snowdrop(){ const pl=newPlant('snowdrop','Snowdrop'), G=['#7fa650','#afc983','#5c8236'];
  const S=(o,H,side,body,late,len)=>{ const st=stem(pl,Object.assign({n:6,lenAt:late?[0,0,H*.3,H*.8,H]:[0,8,H*.45,H*.85,H],arch:side*1.05,w0:3.6,w1:2.4,f:1.6,kb:3.2e8,col:G},o));
    addFruit(pl,st,{kit:FRUIT.snow,body,d:H-3,side,out:9,len,green:[2.4+late,3.05+late],ripe:[3.0+late,3.6+late]});
    leaf(pl,st,{part:'snBract',d:H-9,side:-side,a0:-side*.25,size:pt('snBract',13),on:[2.3+late,3.0+late],n:2,curl:.1,what:'Bract'}); return st; };
  const s0=S({lean:-.1,curve:.05},118,1,'snB1',0,31); S({lean:.16,curve:-.05,dx:-3},100,-1,'snB2',.12,29); S({lean:-.34,curve:.04,dx:4},86,1,'snB3',.2,25); S({lean:.42,curve:-.04,dx:-5},74,-1,'snB1',.28,26);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,flip:side*.5,size:pt(part,len),on,n:4,f:3.3,curl:.6,z:-1},o));
  lf('snL1',3,-1,-.4,96,[1.1,2.5]); lf('snL2',4,1,.46,88,[1.25,2.6]); lf('snL1',3,1,.14,82,[1.6,2.8],{z:1,curl:.4}); lf('snL3',5,-1,-.78,64,[1.5,2.5],{n:3}); lf('snL3',5,1,.82,60,[1.7,2.7],{n:3}); lf('snL2',4,-1,-.14,76,[1.9,2.9],{z:1,curl:.4});
  return pl; }
function lily(){ const pl=newPlant('lily','Lily'), G=['#7ea548','#b0cb7e','#5a7f30'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.lily,size,bud,opn,tilt});
  const st=stem(pl,{n:7,lenAt:[0,10,84,164,204],lean:-.02,curve:.06,w0:6.4,w1:4.4,f:1.3,kink:.05,col:G}); hd(st,1.04,[2.3,3.05],[3.15,3.95],.2);
  const b1=stem(pl,{n:4,parent:st,dAt:160,lenAt:[0,0,0,34,56],lean:.75,curve:-.3,w0:3.8,w1:3,f:1.9,kb:5e7,col:G}); hd(b1,.86,[2.6,3.2],[3.35,4.0],.3);
  const b2=stem(pl,{n:4,parent:st,dAt:142,lenAt:[0,0,0,30,50],lean:-.8,curve:.3,w0:3.6,w1:2.8,f:2,kb:5e7,col:G}); hd(b2,.78,[2.8,3.4],[3.45,4.05],-.3);
  const b3=stem(pl,{n:3,parent:st,dAt:178,lenAt:[0,0,0,14,26],lean:-.55,curve:.1,w0:3,w1:2.4,f:2.2,kb:5e7,col:G}); leaf(pl,b3,{part:'liBud',d:'tip',side:-1,a0:-.1,size:pt('liBud',30),on:[2.9,3.6],n:2,curl:.03,what:'Bud'});
  sprouts(pl,st,[1.3,1.9]);
  for(let i=0;i<12;i++){ const side=i%2?1:-1, part=i%2?'liL2':'liL1'; leaf(pl,st,{part,d:22+12.2*i,side,a0:side*(1.05-.02*i),size:pt(part,48-1.7*i),on:[1.1+.16*i,1.9+.16*i],n:3,curl:.3,f:3.2,z:i<4?-1:1}); }
  leaf(pl,b1,{part:'liL3',d:22,side:1,a0:.9,size:pt('liL3',22),on:[2.9,3.5],n:2,curl:.2}); leaf(pl,b2,{part:'liL3',d:20,side:-1,a0:-.9,size:pt('liL3',20),on:[3.0,3.6],n:2,curl:.2});
  return pl; }
function dahlia(){ const pl=newPlant('dahlia','Dahlia'), G=['#7a9a46','#aac27a','#56762e'], pair=mkPair(pl,1.05,.3);
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.dahlia,size,bud,opn,tilt});
  const st=stem(pl,{n:6,lenAt:[0,22,80,138,172],lean:.02,curve:-.06,w0:6.6,w1:4.6,f:1.4,kink:.06,col:G}); hd(st,1.1,[2.2,3.0],[3.1,3.9],.1);
  const b1=stem(pl,{n:4,parent:st,dAt:70,lenAt:[0,0,0,56,92],lean:-.62,curve:.42,w0:4.4,w1:3.4,f:1.9,kb:5e7,col:G}); hd(b1,.84,[2.7,3.3],[3.4,4.0],-.2);
  const b2=stem(pl,{n:4,parent:st,dAt:98,lenAt:[0,0,0,40,68],lean:.64,curve:-.44,w0:4.2,w1:3.2,f:2,kb:5e7,col:G}); hd(b2,.72,[2.9,3.5],[3.5,4.05],.2);
  sprouts(pl,st,[1.4,2.0]);
  pair(st,30,'daL1','daL1',50,[1.05,1.9],{z:-1}); pair(st,60,'daL1','daL2',54,[1.35,2.2],{z:-1}); pair(st,92,'daL2','daL1',46,[1.8,2.7]); pair(st,124,'daL2','daL2',36,[2.3,3.1]); pair(st,150,'daL2','daL2',26,[2.7,3.4]);
  pair(b1,36,'daL2','daL2',28,[2.9,3.5]); pair(b2,26,'daL2','daL2',24,[3.0,3.6]);
  return pl; }
function peony(){ const pl=newPlant('peony','Peony'), G=['#8a9a44','#b9c478','#66762c'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.peony,size,bud,opn,tilt});
  const s0=stem(pl,{n:6,lenAt:[0,22,76,140,176],lean:-.04,curve:.1,w0:6.4,w1:4.6,f:1.5,kb:5e7,kink:.1,col:G}); hd(s0,1.02,[2.2,3.0],[3.12,3.95],.12);
  const s1=stem(pl,{n:5,lenAt:[0,0,40,104,138],lean:.4,curve:.06,dx:5,w0:5.4,w1:4,f:1.7,kb:5e7,col:G}); hd(s1,.84,[2.6,3.25],[3.35,4.0],.22);
  const s2=stem(pl,{n:5,lenAt:[0,0,30,86,116],lean:-.46,curve:-.06,dx:-5,w0:5.2,w1:3.8,f:1.8,kb:5e7,col:G}); hd(s2,.7,[2.9,3.5],[3.7,4.4],-.2);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*1.0,size:pt(part,len),on,curl:.28,f:3},o));
  lf(s0,'pnL1',30,-1,48,[1.15,2.0],{z:-1}); lf(s0,'pnL1',56,1,52,[1.35,2.2],{z:-1}); lf(s0,'pnL2',88,-1,46,[1.8,2.7]); lf(s0,'pnL1',118,1,42,[2.2,3.0]); lf(s0,'pnL2',146,-1,32,[2.6,3.3]);
  lf(s1,'pnL1',34,1,46,[1.7,2.6],{z:-1}); lf(s1,'pnL2',66,-1,40,[2.2,3.0]); lf(s1,'pnL2',98,1,34,[2.7,3.4]);
  lf(s2,'pnL1',28,-1,44,[1.8,2.7],{z:-1}); lf(s2,'pnL2',56,1,38,[2.4,3.1]); lf(s2,'pnL2',84,-1,30,[2.8,3.5]);
  return pl; }
function foxglove(){ const pl=newPlant('foxglove','Foxglove'), G=['#86a850','#b6cd86','#62843a'], H=212; pl.stages=['seed','sprout','rosette','spike','bloom'];
  const st=stem(pl,{n:7,lenAt:[0,14,22,150,H],lean:.03,curve:-.05,w0:6.4,w1:3.6,f:1.3,kb:1e8,kink:.04,col:G});
  sprouts(pl,st,[1.3,1.9]);
  const lf=(part,d,a0,len,on,o)=>leaf(pl,st,Object.assign({part,d,side:a0<0?-1:1,a0,size:pt(part,len),on,n:3,curl:.3,f:3,z:-1},o));
  lf('fxL1',4,-.9,72,[1.1,2.1]); lf('fxL2',5,.95,70,[1.2,2.2]); lf('fxL2',4,-.4,64,[1.5,2.5]); lf('fxL1',5,.42,66,[1.6,2.6]); lf('fxL1',4,-1.3,56,[1.9,2.8]); lf('fxL2',5,1.32,54,[2.0,2.9]);
  lf('fxL3',40,-1.0,38,[2.3,3.0],{z:1}); lf('fxL3',60,1.0,34,[2.5,3.2],{z:1}); lf('fxL3',80,-1.0,28,[2.7,3.4],{z:1});
  for(let j=0;j<11;j++){ const side=j%2?1:-1, body=j<5?'fxB1':j<8?'fxB2':'fxB3';
    addFruit(pl,st,{kit:FRUIT.fox,body,d:H*(.44+.048*j),side,out:12-.5*j,len:37-1.7*j,green:[2.55+.06*j,3.1+.06*j],ripe:[3.0+.09*j,3.5+.09*j]}); }
  addFruit(pl,st,{kit:FRUIT.fox,body:'fxBud',d:H*.965,side:-1,out:5,len:14,green:[2.9,3.5],ripe:[3.7,4.3]}); addFruit(pl,st,{kit:FRUIT.fox,body:'fxBud',d:H*.985,side:1,out:4,len:12,green:[3.0,3.6],ripe:[3.8,4.4]});
  leaf(pl,st,{part:'fxTip',d:'tip',side:1,a0:0,size:pt('fxTip',26),on:[2.3,3.1],n:2,curl:0,f:4.5,what:'Buds'});
  return pl; }
function geranium(){ const pl=newPlant('geranium','Geranium'), G=['#88a84c','#b8cd82','#648436']; pl.stages=['young plant','settling in','leaves','budding','in flower'];
  const pad=(s,d,side,a0,L,part,len,on,z)=>{ const r=rachis(pl,s,{d,side,a0,L,on,w0:2.2,w1:1.7,col:G,f:2.8,z}); leaf(pl,r,{part,d:'tip',side,a0:side*.3,size:pt(part,len),on:[on[0]+.1,on[1]+.1],n:2,curl:.12,z:z||1,f:3.4}); };
  const st=stem(pl,{n:5,lenAt:[0,26,54,74,88],lean:.03,curve:-.05,w0:7,w1:5.4,f:1.7,kb:8e7,kink:.1,col:G});
  const b1=stem(pl,{n:4,parent:st,dAt:30,lenAt:[0,0,16,44,60],lean:.8,curve:-.5,w0:5,w1:4,f:1.9,kb:8e7,col:G}), b2=stem(pl,{n:4,parent:st,dAt:44,lenAt:[0,0,10,38,52],lean:-.85,curve:.5,w0:4.8,w1:3.8,f:2,kb:8e7,col:G});
  pad(st,14,-1,-1.0,26,'gnL1',40,[.4,1.3],-1); pad(st,22,1,1.0,28,'gnL2',40,[.5,1.4],-1); pad(st,40,-1,-.8,26,'gnL3',36,[1.3,2.2],-1); pad(st,58,1,.8,24,'gnL1',38,[1.7,2.6]); pad(st,74,-1,-.7,22,'gnL2',34,[2.1,3.0]); pad(st,'tip',1,.3,16,'gnL4',24,[1.2,2.1]);
  pad(b1,18,1,.9,24,'gnL2',36,[2.0,2.9]); pad(b1,38,-1,-.7,20,'gnL3',34,[2.4,3.2]); pad(b1,'tip',1,.4,14,'gnL4',24,[2.6,3.3]);
  pad(b2,16,-1,-.9,24,'gnL1',36,[2.1,3.0]); pad(b2,34,1,.7,20,'gnL3',32,[2.5,3.3]); pad(b2,'tip',-1,-.4,14,'gnL4',22,[2.7,3.4]);
  const umbel=(s,dAt,lean,Hh,late)=>{ const fs=stem(pl,{n:5,parent:s,dAt,lenAt:[0,0,0,Hh*.6,Hh],lean,curve:-lean*.5,w0:2.8,w1:2.3,f:1.8,kb:2.4e8,kink:.05,col:G});
    leaf(pl,fs,{part:'gnBuds',d:'tip',side:1,a0:0,size:pt('gnBuds',24),on:[2.3+late,2.9+late],off:[3.2+late,3.6+late],n:2,curl:0,f:4.5,what:'Buds'});
    [-1.35,-.9,-.45,0,.45,.9,1.35].forEach((a,k)=>{ const part=k%2?'gnF2':'gnF1'; leaf(pl,fs,{part,d:'tip',side:a<0?-1:1,a0:a,size:pt(part,k%2?23:25),on:[3.15+late+.05*k,3.7+late+.05*k],n:2,curl:.04,f:4.5,z:k%2?-1:1,what:'Flower'}); });
    [-.65,.7].forEach((a,k)=>leaf(pl,fs,{part:'gnBud',d:'tip',side:a<0?-1:1,a0:a,size:pt('gnBud',18),on:[3.0+late,3.5+late],n:2,curl:.04,f:4.5,z:-1,what:'Bud'})); };
  umbel(st,80,.12,84,0); umbel(b1,52,.34,70,.12); umbel(b2,46,-.36,64,.2);
  return pl; }
function cornflower(){ const pl=newPlant('cornflower','Cornflower'), thin={kb:1.5e8,kink:.1,col:['#8cab6a','#bcd09a','#66854a']};
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.cornflower,size,bud,opn,tilt});
  const s0=stem(pl,Object.assign({},thin,{n:7,lenAt:[0,24,84,160,200],lean:-.04,curve:.1,w0:4.2,w1:2.8,f:1.4})); hd(s0,1.1,[2.3,3.0],[3.12,3.95],.1);
  const b1=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:80,lenAt:[0,0,0,70,108],lean:-.5,curve:.3,w0:3.2,w1:2.4,f:1.8})); hd(b1,.9,[2.6,3.2],[3.3,3.98],-.15);
  const b2=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:112,lenAt:[0,0,0,48,80],lean:.55,curve:-.32,w0:3,w1:2.3,f:1.9})); hd(b2,.78,[2.8,3.4],[3.45,4.0],.2);
  sprouts(pl,s0,[1.4,2.0]);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*.8,size:pt(part,len),on,n:3,curl:.3,f:3.2},o));
  lf(s0,'cfL1',22,-1,58,[1.05,2.0],{z:-1}); lf(s0,'cfL2',38,1,56,[1.2,2.1],{z:-1}); lf(s0,'cfL1',62,-1,52,[1.6,2.5]); lf(s0,'cfL2',92,1,46,[1.9,2.8]); lf(s0,'cfL3',128,-1,34,[2.3,3.1]); lf(s0,'cfL3',158,1,28,[2.6,3.3]);
  lf(b1,'cfL3',36,-1,30,[2.8,3.4]); lf(b1,'cfL3',70,1,24,[3.0,3.6]); lf(b2,'cfL3',30,1,26,[3.0,3.6]);
  return pl; }
function nasturtium(){ const pl=newPlant('nasturtium','Nasturtium'), G=['#93b85a','#c0d68e','#6c9040']; pl.stages=['seed','sprout','leaves','budding','in flower'];
  const cr=stem(pl,{n:3,lenAt:[0,22,14,13,13],lean:0,curve:0,w0:5.6,w1:4.8,f:2.6,kink:0,col:G});
  sprouts(pl,cr,[1.3,1.9]);
  const pad=(a0,L,part,len,on,z)=>{ const side=a0<0?-1:1, r=rachis(pl,cr,{d:6,side,a0,L,on,w0:2.8,w1:2,col:G,f:3.8,z}); leaf(pl,r,{part,d:'tip',side,a0:side*.5,size:pt(part,len),on:[on[0]+.1,on[1]+.1],n:2,curl:.1,f:3.2,z:z||1}); };
  pad(-.3,66,'naL1',46,[1.1,2.0],-1); pad(.34,72,'naL2',48,[1.2,2.1],-1); pad(-.8,56,'naL2',44,[1.5,2.4],-1); pad(.84,60,'naL1',44,[1.6,2.5],-1); pad(.02,88,'naL1',46,[1.9,2.8],-1);
  pad(-1.25,46,'naL3',32,[2.2,3.0]); pad(1.22,50,'naL3',34,[2.3,3.1]); pad(.58,44,'naL2',38,[2.5,3.3]); pad(-.56,42,'naL1',36,[2.6,3.4]); pad(-1.5,60,'naL2',36,[2.8,3.6]); pad(1.5,64,'naL1',36,[2.9,3.7]);
  const S=(lean,H,dx,late,size,tilt)=>{ const st=stem(pl,{n:4,lenAt:[0,0,H*.25,H*.7,H],lean,curve:lean*.4,dx,w0:2.6,w1:2,f:1.9,kb:1.6e8,kink:.1,col:G}); addHead(pl,st,{kit:HEAD.nasturtium,size,bud:[2.3+late,2.9+late],opn:[3.0+late,3.8+late],tilt}); };
  S(.14,108,1,0,1.12,.1); S(-.46,92,-4,.1,1,-.2); S(.66,86,5,.14,.96,.2); S(-1.05,66,-7,.2,.9,-.3); S(1.1,62,8,.24,.88,.3);
  return pl; }
function sweetpea(){ const pl=newPlant('sweetpea','Sweet pea'), G=['#86ad5a','#b9d18c','#62863c']; pl.stages=['seed','shoot','climbing','budding','in flower']; pl.cane={h:230,dx:-6,lean:.012,on:[1.15,1.8]};
  const st=stem(pl,{n:8,lenAt:[0,10,96,170,214],lean:-.03,curve:.06,w0:3.6,w1:2.6,f:1.5,kb:5e8,kink:.22,col:G});
  sprouts(pl,st,[1.3,1.9]);
  const cl=(d,side,L,on,o)=>compound(pl,st,Object.assign({d,side,a0:side*1.05,L,on,kit:LEAVES.sweetpea,w0:1.8,w1:1.3,col:G,f:3},o));
  [[26,-1,28],[52,1,32],[80,-1,34],[108,1,34],[136,-1,32],[162,1,28],[186,-1,24],[204,1,18]].forEach(([d,side,L],i)=>{ const on=[1.1+.28*i,1.9+.28*i]; cl(d,side,L,on,{z:i<3?-1:1});
    leaf(pl,st,{part:'swL3',d,side:-side,a0:-side*.9,size:pt('swL3',15),on,n:2,curl:.3,z:-1}); });
  const fl=(d,side,part,len,late)=>{ leaf(pl,st,{part:'swBud',d,side,a0:side*.9,size:pt('swBud',14),on:[2.3+late,2.9+late],off:[3.0+late,3.35+late],n:2,curl:.1,what:'Bud'});
    leaf(pl,st,{part,d,side,a0:side*.95,size:pt(part,len),on:[3.0+late,3.6+late],n:2,curl:.1,f:3.6,what:'Flower'}); };
  fl(96,1,'swF1',32,0); fl(122,-1,'swF2',31,.06); fl(150,1,'swF3',28,.12); fl(70,-1,'swF2',30,.04); fl(110,1,'swF2',29,.1); fl(138,-1,'swF1',30,.16); fl(166,1,'swF1',28,.22); fl(190,-1,'swF3',26,.3); fl(208,1,'swF2',24,.36);
  return pl; }
function hydrangea(){ const pl=newPlant('hydrangea','Hydrangea'), G=['#8a9a58','#b6c488','#66763c'], pair=mkPair(pl,1.08,.3); pl.stages=['young plant','settling in','leaves','budding','in flower'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.hydrangea,size,bud,opn,tilt});
  const s0=stem(pl,{n:6,lenAt:[0,30,70,112,138],lean:.03,curve:-.06,w0:6.6,w1:4.8,f:1.5,kb:6e7,kink:.1,col:G}); hd(s0,1.06,[2.2,3.0],[3.1,3.95],.08);
  const s1=stem(pl,{n:5,lenAt:[0,0,44,86,110],lean:-.5,curve:-.04,dx:-5,w0:5.4,w1:4,f:1.7,kb:6e7,col:G}); hd(s1,.9,[2.5,3.2],[3.3,4.0],-.2);
  const s2=stem(pl,{n:5,lenAt:[0,0,40,80,104],lean:.54,curve:.04,dx:5,w0:5.2,w1:3.8,f:1.8,kb:6e7,col:G}); hd(s2,.84,[2.7,3.3],[3.4,4.05],.22);
  pair(s0,26,'hdL1','hdL2',46,[.5,1.4],{z:-1}); pair(s0,56,'hdL2','hdL1',54,[1.2,2.1],{z:-1}); pair(s0,86,'hdL1','hdL2',50,[1.7,2.6]); pair(s0,114,'hdL3','hdL3',34,[2.2,3.0]);
  pair(s1,34,'hdL2','hdL1',48,[1.6,2.5],{z:-1}); pair(s1,64,'hdL1','hdL2',42,[2.1,2.9]); pair(s1,90,'hdL3','hdL3',30,[2.5,3.2]);
  pair(s2,30,'hdL1','hdL2',46,[1.7,2.6],{z:-1}); pair(s2,60,'hdL2','hdL1',40,[2.2,3.0]); pair(s2,86,'hdL3','hdL3',28,[2.6,3.3]);
  return pl; }
function cucumber(){ const pl=newPlant('cucumber','Cucumber'), G=['#7fae50','#b2d084','#5a8636']; pl.stages=['seed','sprout','climbing','flowering','ready']; pl.cane={h:226,dx:-6,lean:.012,on:[1.15,1.8]};
  const st=stem(pl,{n:8,lenAt:[0,12,92,168,210],lean:-.03,curve:.06,w0:4.6,w1:3,f:1.5,kb:5e8,kink:.2,col:G});
  sprouts(pl,st,[1.4,2.0]);
  [[26,-1,'cuL1',46],[54,1,'cuL2',50],[84,-1,'cuL1',52],[114,1,'cuL2',50],[144,-1,'cuL1',44],[170,1,'cuL3',36],[192,-1,'cuL3',28],[206,1,'cuL3',22]].forEach(([d,side,part,len],i)=>{ const on=[1.1+.28*i,1.9+.28*i];
    leaf(pl,st,{part,d,side,a0:side*1.05,size:pt(part,len),on,n:3,curl:.3,f:2.9,z:i<3?-1:1}); if(i%2) leaf(pl,st,{part:'cuTendril',d:d+4,side:-side,a0:-side*.8,size:pt('cuTendril',26),on:[on[0]+.2,on[1]+.2],n:2,curl:.1,z:-1,what:'Tendril'}); });
  const fl=(d,side,on,off)=>leaf(pl,st,{part:'cuFlower',d,side,a0:side*.9,size:pt('cuFlower',20),on,off,n:2,curl:.1,what:'Flower'});
  fl(120,-1,[2.4,3.0],[3.3,3.7]); fl(150,1,[2.5,3.1],[3.5,3.9]); fl(184,-1,[2.9,3.5]); fl(202,1,[3.3,3.9]);
  leaf(pl,st,{part:'cuBud',d:210,side:-1,a0:-.5,size:pt('cuBud',15),on:[3.2,3.8],n:2,curl:.1,what:'Bud'});
  const fr=(d,side,out,len,green,ripe,body)=>addFruit(pl,st,{kit:FRUIT.cucumber,body:body||'cuBody',d,side,out,len,green,ripe});
  fr(70,1,11,54,[2.6,3.4],[3.3,3.85]); fr(98,-1,11,50,[2.7,3.5],[3.4,3.9]); fr(128,1,10,46,[2.9,3.6],[3.5,3.95]); fr(158,-1,10,34,[3.1,3.75],[3.7,4.05],'cuBody2'); fr(180,1,9,28,[3.3,3.9],[3.8,4.1],'cuBody2');
  return pl; }
function fruitBush(kind,name,o){ const pl=newPlant(kind,name), p=o.p, H=o.H, k=o.leaf, G=o.G, L=n=>p+'L'+n; pl.stages=['seed','sprout','leaves','flowering','ripe'];
  const st=stem(pl,{n:7,lenAt:[0,24,H*.48,H*.82,H],lean:o.lean,curve:-o.lean*3,w0:7.4,w1:4.6,f:1.3,kink:.12,col:G});
  const b1=stem(pl,{n:5,parent:st,dAt:H*.36,lenAt:[0,0,10,H*.3,H*.46],lean:.72,curve:-.26,w0:4.8,w1:3.6,f:1.8,kb:5e7,col:G});
  const b2=stem(pl,{n:5,parent:st,dAt:H*.54,lenAt:[0,0,0,H*.23,H*.37],lean:-.74,curve:.3,w0:4.4,w1:3.4,f:1.9,kb:5e7,col:G});
  sprouts(pl,st,[1.4,2.0]);
  const S=[st,b1,b2], lf=(s,part,d,side,len,on,x)=>leaf(pl,s,Object.assign({part,d,side,a0:side*1.02,size:pt(part,len),on,curl:.3,f:3},x));
  lf(st,L(1),H*.16,-1,k,[1.1,2.0],{z:-1}); lf(st,L(2),H*.27,1,k*1.04,[1.3,2.2],{z:-1}); lf(st,L(3),H*.44,-1,k*.96,[1.7,2.6],{z:-1}); lf(st,L(2),H*.63,1,k*.9,[2.1,3.0]); lf(st,L(1),H*.78,-1,k*.82,[2.5,3.3]); lf(st,L(4),H*.9,1,k*.62,[2.8,3.5]); lf(st,L(4),'tip',-1,k*.55,[1.6,2.5],{a0:-.3});
  lf(b1,L(3),H*.14,1,k*.8,[2.5,3.2]); lf(b1,L(1),H*.27,-1,k*.72,[2.8,3.4]); lf(b1,L(4),'tip',1,k*.55,[2.9,3.5],{a0:.2});
  lf(b2,L(2),H*.12,-1,k*.74,[2.7,3.3]); lf(b2,L(4),'tip',-1,k*.5,[3.0,3.6],{a0:-.2});
  const F=p+'Flower', B=p+'Bud'; leaf(pl,st,{part:F,d:H*.85,side:1,a0:.9,size:pt(F,o.flower),on:[2.4,3.0],off:[3.5,3.9],n:2,curl:.2,what:'Flower'}); leaf(pl,b1,{part:F,d:H*.36,side:-1,a0:-.8,size:pt(F,o.flower*.92),on:[2.7,3.2],n:2,curl:.2,what:'Flower'});
  leaf(pl,b2,{part:B,d:H*.3,side:1,a0:.8,size:pt(B,o.flower*.72),on:[2.9,3.5],n:2,curl:.1,what:'Bud'});
  for(const [si,d,side,out,len,g0,r0] of o.fruit) addFruit(pl,S[si],{kit:o.kit,d:H*d,side,out,len,green:[g0,g0+.7],ripe:[r0,r0+.55]});
  return pl; }
function eggplant(){ return fruitBush('eggplant','Eggplant',{p:'eg',H:176,lean:-.04,leaf:54,flower:21,G:['#7d8f58','#b0bf8a','#58683a'],kit:FRUIT.eggplant,
  fruit:[[0,.5,1,15,54,2.5,3.3],[0,.7,-1,13,48,2.7,3.4],[1,.2,1,12,46,2.9,3.55],[2,.18,-1,11,40,3.0,3.6],[0,.38,-1,13,48,2.6,3.35]]}); }
function bellpepper(){ return fruitBush('bellpepper','Bell pepper',{p:'bp',H:162,lean:.04,leaf:48,flower:15,G:['#7fa844','#b2cc78','#5a802c'],kit:FRUIT.bellpepper,
  fruit:[[0,.46,-1,13,42,2.5,3.3],[0,.68,1,12,40,2.7,3.4],[1,.22,1,11,38,2.9,3.55],[2,.2,-1,10,34,3.0,3.6]]}); }
function pumpkin(){ const pl=newPlant('pumpkin','Pumpkin'), G=['#88ae4c','#b8d082','#628634']; pl.stages=['seed','sprout','leaves','flowering','ripe'];
  const cr=stem(pl,{n:3,lenAt:[0,24,16,14,14],lean:0,curve:0,w0:7,w1:6,f:2.6,kink:0,col:G});
  sprouts(pl,cr,[1.4,2.0]);
  const pad=(a0,L,part,len,on,z)=>{ const side=a0<0?-1:1, r=rachis(pl,cr,{d:7,side,a0,L,on,w0:3,w1:2.2,col:G,f:2.4,z}); leaf(pl,r,{part,d:'tip',side,a0:side*.35,size:pt(part,len),on:[on[0]+.1,on[1]+.1],n:2,curl:.12,f:3,z:z||1}); return r; };
  pad(-.34,62,'puL1',56,[1.1,2.0],-1); pad(.3,70,'puL2',58,[1.2,2.1],-1); pad(-.86,52,'puL2',52,[1.5,2.4],-1); pad(.84,56,'puL1',52,[1.6,2.5],-1); pad(-.02,86,'puL1',58,[1.9,2.8],-1);
  pad(-1.24,40,'puL3',36,[2.2,3.0]); pad(1.2,42,'puL3',38,[2.3,3.1]); pad(.56,50,'puL2',44,[2.5,3.3]); pad(-.6,46,'puL1',42,[2.6,3.4]);
  const fl=(a0,L,on,off)=>{ const r=rachis(pl,cr,{d:8,side:a0<0?-1:1,a0,L,on,w0:2.2,w1:1.7,col:G,f:3}); leaf(pl,r,{part:'puFlower',d:'tip',side:1,a0:.1,size:pt('puFlower',27),on:[on[0]+.2,on[1]+.2],off,n:2,curl:.05,what:'Flower'}); };
  fl(-.18,100,[2.3,3.0],[3.5,3.95]); fl(.5,78,[2.5,3.2]);
  const fr=(side,out,len,green,ripe,body,a0,a1)=>addFruit(pl,cr,{kit:FRUIT.pumpkin,body:body||'puBody',d:8,side,out,len,green,ripe,a0:a0||1.0,a1:a1||.75});
  fr(1,62,46,[2.6,3.4],[3.3,3.9]); fr(-1,66,34,[2.8,3.5],[3.45,3.98]); fr(1,30,24,[3.0,3.7],[3.6,4.05],'puBody2',.6,1.0);
  return pl; }
function beetroot(){ const pl=newPlant('beetroot','Beetroot'); pl.stages=['seed','sprout','leaves','growing','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,20,10,9,9],lean:0,curve:0,w0:5.5,w1:4.6,f:2.6,kink:0,col:['#c23a6e','#e07a9c','#8e2048']});
  pl.root={part:'beRoot',len:76,up:48,on:[2.5,3.9]};
  sprouts(pl,cr,[1.5,2.2]);
  const lf=(part,a0,len,on,o)=>leaf(pl,cr,Object.assign({part,d:5,side:a0<0?-1:1,a0,size:pt(part,len),on,n:3,f:4,curl:.3,z:-1},o));
  lf('beYoung',-.3,30,[1.4,2.0],{off:[2.6,3.2]}); lf('beL3',-1.0,66,[2.2,3.1]); lf('beL1',1.0,72,[2.3,3.2]); lf('beL1',-.5,88,[1.5,2.6]); lf('beL2',.46,92,[1.6,2.7]);
  lf('beL2',-.08,98,[2.5,3.4],{z:1}); lf('beL4',.76,64,[2.8,3.6],{z:1}); lf('beL5',-.74,62,[3.0,3.7],{z:1}); lf('beL6',.2,48,[3.1,3.8],{z:1});
  return pl; }
function garlic(){ const pl=newPlant('garlic','Garlic'), G=['#86b05a','#b6d08c','#5e883a']; pl.stages=['clove','shoot','leaves','bulbing','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,8,10,10,10],lean:0,curve:0,w0:7,w1:6,f:2.8,kink:0,col:G});
  pl.root={part:'gaBulb',len:62,up:34,on:[2.5,3.9]};
  const lf=(part,a0,len,on,o)=>leaf(pl,cr,Object.assign({part,d:6,side:a0<0?-1:1,a0,size:pt(part,len),on,n:4,f:3.4,curl:.3,z:-1,flip:(a0<0?-1:1)*.9,flop:[3.6,4.0,.35,.7]},o));
  lf('gaL5',.05,70,[.45,1.6],{flop:null}); lf('gaL1',-.2,128,[1.2,2.5]); lf('gaL2',.32,120,[1.4,2.7]); lf('gaL4',.1,134,[1.9,3.0],{z:1,flop:null}); lf('gaL2',-.46,108,[2.1,3.1]); lf('gaL3',.6,90,[2.4,3.3]); lf('gaL3',-.7,80,[2.7,3.5],{z:1});
  const sc=stem(pl,{n:7,lenAt:[0,0,0,84,138],lean:-.1,curve:.1,arch:3.4,w0:3,w1:2.3,f:1.8,kb:3e8,kink:.02,col:G,lim:1.2});
  leaf(pl,sc,{part:'gaScape',d:'tip',side:1,a0:0,size:pt('gaScape',30),on:[2.6,3.4],n:2,curl:0,f:4.5,what:'Scape'});
  return pl; }
function corn(){ const pl=newPlant('corn','Corn'), G=['#86b04a','#b8d27e','#5e8830'], H=226; pl.stages=['seed','shoot','leaves','tasselling','ripe'];
  const st=stem(pl,{n:7,lenAt:[0,10,92,182,H],lean:.02,curve:-.04,w0:9,w1:5,f:1.15,kink:.04,col:G});
  sprouts(pl,st,[1.3,1.9]);
  [[20,-1,'mzL1',78],[42,1,'mzL2',92],[70,-1,'mzL3',100],[100,1,'mzL2',104],[130,-1,'mzL1',98],[158,1,'mzL3',86],[184,-1,'mzL4',68],[206,1,'mzL4',50]].forEach(([d,side,part,len],i)=>
    leaf(pl,st,{part,d,side,a0:side*(.62+.03*i),flip:side,size:pt(part,len),on:[1.1+.26*i,2.0+.26*i],n:4,curl:.95,f:2.6,z:i%3?-1:1}));
  leaf(pl,st,{part:'mzTassel',d:'tip',side:1,a0:0,size:pt('mzTassel',42),on:[2.8,3.5],n:2,curl:0,f:3.6,what:'Tassel'});
  const ear=(d,side,late,len)=>{ leaf(pl,st,{part:'mzEar2',d,side,a0:side*.5,size:pt('mzEar2',len*.8),on:[2.6+late,3.2+late],off:[3.4+late,3.75+late],n:2,curl:0,f:3.4,z:1,what:'Young ear'});
    leaf(pl,st,{part:'mzEar',d,side,a0:side*.56,size:pt('mzEar',len),on:[3.4+late,3.95+late],n:2,curl:0,f:3,z:1,what:'Ear of corn'}); };
  ear(98,1,0,60); ear(130,-1,.1,52);
  return pl; }
function blueberry(){ const pl=newPlant('blueberry','Blueberry'), G=['#a07e54','#c8aa80','#725636']; pl.stages=['young plant','settling in','leaves','flowering','ripe'];
  const B=['blL1','blL2','blL3'];
  const S=(o,H,n,late,early)=>{ const st=stem(pl,Object.assign({n:6,w0:4.4,w1:2.6,f:1.7,kb:2.4e8,kink:.12,col:G},o));
    for(let j=0;j<n;j++){ const side=j%2?1:-1, part=B[j%3]; leaf(pl,st,{part,d:H*(.14+.8*j/n),side,a0:side*(.95-.03*j),size:pt(part,28-8*j/n),on:early&&j<3?[.4+.2*j,1.3+.2*j]:[1.05+late+.2*j,1.9+late+.2*j],n:2,curl:.25,f:3.6,z:j%2?-1:1}); }
    leaf(pl,st,{part:'blL4',d:'tip',side:1,a0:.1,size:pt('blL4',18),on:[(early?.4:1.3)+late,(early?1.2:2.2)+late],n:2,curl:.1}); return st; };
  const s0=S({lenAt:[0,30,84,130,160],lean:.03,curve:.05},160,9,0,true), s1=S({lenAt:[0,0,44,100,128],lean:-.36,curve:-.08,dx:-4},128,8,.7), s2=S({lenAt:[0,0,38,92,120],lean:.4,curve:.1,dx:4},120,8,.8);
  const b1=S({parent:s0,dAt:62,lenAt:[0,0,0,46,74],lean:.6,curve:-.3,w0:3,w1:2.1,n:4},74,5,1.5), b2=S({parent:s0,dAt:94,lenAt:[0,0,0,34,56],lean:-.6,curve:.3,w0:2.8,w1:2,n:4},56,4,1.7);
  const fl=(st,d,side,late)=>{ leaf(pl,st,{part:'blBud',d,side,a0:side*1.3,size:pt('blBud',15),on:[2.3+late,2.8+late],off:[2.9+late,3.2+late],n:2,curl:.1,what:'Buds'}); leaf(pl,st,{part:'blFlower',d,side,a0:side*1.5,size:pt('blFlower',21),on:[2.9+late,3.3+late],off:[3.45+late,3.8+late],n:2,curl:.1,what:'Flowers'}); };
  fl(s0,120,1,0); fl(s0,146,-1,.1); fl(s1,104,-1,.14); fl(s2,96,1,.2); fl(b1,56,1,.24);
  const fr=(st,d,side,out,len,late,body)=>addFruit(pl,st,{kit:FRUIT.blueberry,body:body||'blBody',d,side,out,len,green:[2.9+late,3.5+late],ripe:[3.4+late,3.9+late]});
  fr(s0,118,1,9,13,0); fr(s0,123,1,15,12,.06,'blBody2'); fr(s0,112,1,6,11,.14); fr(s0,144,-1,9,13,.04,'blBody2'); fr(s0,150,-1,14,11,.12); fr(s0,138,-1,6,11,.2);
  fr(s1,102,-1,9,13,.05); fr(s1,108,-1,14,12,.12,'blBody2'); fr(s1,84,1,8,11,.18); fr(s2,94,1,9,13,.08,'blBody2'); fr(s2,100,1,14,12,.14); fr(s2,78,-1,8,11,.2);
  fr(b1,54,1,8,12,.1); fr(b1,60,1,13,11,.18,'blBody2'); fr(b2,40,-1,8,12,.16); fr(b2,46,-1,12,11,.22,'blBody2');
  return pl; }
function parsley(){ const pl=newPlant('parsley','Parsley'), G=['#86b24a','#b6d27e','#5e8a30']; pl.stages=['seed','sprout','leaves','bushy','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,22,12,10,10],lean:0,curve:0,w0:6.2,w1:5.2,f:2.6,kink:0,col:G});
  sprouts(pl,cr,[1.3,1.9]);
  const fr=(a0,L,on,o)=>compound(pl,cr,Object.assign({d:5,side:a0<0?-1:1,a0,L,on,kit:LEAVES.parsley,w0:2.3,w1:1.6,f:3.2,col:G},o));
  fr(-.05,104,[1.1,2.3],{z:-1}); fr(-.38,92,[1.25,2.4],{z:-1,kit:LEAVES.parsleyCurly}); fr(.34,96,[1.4,2.5],{z:-1}); fr(-.7,78,[1.8,2.8],{kit:LEAVES.parsleyCurly}); fr(.66,82,[1.9,2.9]);
  fr(-1.02,56,[2.3,3.2],{kit:LEAVES.parsleySmall}); fr(1.0,58,[2.4,3.3],{kit:LEAVES.parsleySmall}); fr(.14,84,[2.6,3.5],{kit:LEAVES.parsleyCurly}); fr(-.2,70,[2.8,3.6]); fr(.5,64,[3.0,3.8],{kit:LEAVES.parsleySmall}); fr(-.52,60,[3.1,3.9],{kit:LEAVES.parsleySmall});
  return pl; }
function thyme(){ const pl=newPlant('thyme','Thyme'), G=['#a08c60','#c6b68c','#72643e']; pl.stages=['young plant','settling in','leaves','bushy','in flower'];
  const tuft=(st,d,side,i,on,sz)=>{ const part=['thT1','thT2','thT3','thT4'][i%4]; leaf(pl,st,{part,d,side,a0:side*(.75+.12*(i%3)),size:pt(part,sz),on,n:2,f:4.5,curl:.1,z:i%2?-1:1,flip:i%2?-1:1,what:'Sprig'}); };
  const S=(o,H,n,late,early)=>{ const st=stem(pl,Object.assign({n:5,w0:2.6,w1:1.8,f:1.9,kb:2.4e8,kink:.12,col:G},o)), a=early?.5:1.05, b=early?1.3:1.9;
    for(let j=0;j<n;j++) for(const side of [-1,1]) tuft(st,H*(.12+.76*j/(n-1))+(side>0?3:0),side,j+(side>0?2:0),[a+late+.2*j,b+late+.2*j],20-4*j/n);
    leaf(pl,st,{part:'thTip',d:'tip',side:1,a0:0,size:pt('thTip',15),on:[(early?.4:1.2)+late,(early?1.2:2.0)+late],n:2,f:4.5,curl:0,what:'Tip'});
    for(let k=0;k<3;k++) leaf(pl,st,{part:k%2?'thF2':'thF1',d:H*(.7+.12*k),side:k%2?1:-1,a0:(k%2?1:-1)*.8,size:pt('thF1',10),on:[3.35+.08*k+late*.1,3.95],n:2,f:5,curl:.05,what:'Flower'}); return st; };
  S({lenAt:[0,22,50,78,96],lean:.04,curve:.06},96,6,0,true); S({lenAt:[0,0,30,66,88],lean:-.42,curve:-.12,dx:-4},88,6,.6); S({lenAt:[0,0,28,62,84],lean:.46,curve:.14,dx:4},84,6,.7);
  S({lenAt:[0,0,16,52,76],lean:-.9,curve:-.3,dx:-8},76,5,1.0); S({lenAt:[0,0,14,50,74],lean:.95,curve:.32,dx:8},74,5,1.1); S({lenAt:[0,0,0,36,60],lean:-1.3,curve:-.4,dx:-10},60,4,1.5); S({lenAt:[0,0,0,34,58],lean:1.32,curve:.42,dx:10},58,4,1.6);
  return pl; }
function sage(){ const pl=newPlant('sage','Sage'), G=['#9fb08a','#c6d2b4','#77896a'], pair=mkPair(pl,1.05,.3); pl.stages=['young plant','settling in','leaves','bushy','in flower'];
  const P=[['sgL1','sgL2',44],['sgL2','sgL1',46],['sgL3','sgL4',38],['sgL4','sgL3',32],['sgL5','sgL6',24]];
  const S=(lean,H,dx,late,n,early)=>{ const st=stem(pl,{n:6,lenAt:late?[0,0,H*.3,H*.75,H]:[0,22,H*.5,H*.82,H],lean,curve:-lean*.3,dx,w0:4.6,w1:3.2,f:1.6,kb:1.2e8,kink:.06,col:G});
    for(let k=0;k<n;k++) pair(st,H*(.16+.17*k),P[k][0],P[k][1],P[k][2]*(late?.9:1),early&&!k?[.5,1.4]:[1.05+late+.3*k,1.9+late+.3*k],{z:k<2?-1:1});
    leaf(pl,st,{part:'sgTip',d:'tip',side:1,a0:0,size:pt('sgTip',19),on:early?[.4,1.2]:[1.3+late,2.2+late],n:2,curl:0,what:'Tip'}); return st; };
  const s0=S(.02,136,0,0,5,true), s1=S(-.36,112,-6,.5,5); S(.38,106,6,.7,4); S(-.74,78,-10,1.2,3); S(.76,74,10,1.3,3);
  leaf(pl,s0,{part:'sgSpike',d:'tip',side:1,a0:.03,size:pt('sgSpike',36),on:[3.4,3.95],n:3,curl:.1,what:'Flower'}); leaf(pl,s1,{part:'sgSpike',d:'tip',side:-1,a0:-.05,size:pt('sgSpike',28),on:[3.55,4.05],n:3,curl:.1,what:'Flower'});
  return pl; }
function dill(){ const pl=newPlant('dill','Dill'), G=['#8fb552','#bfd68a','#688a38'], thin={kb:1.3e8,kink:.08,col:G}; pl.stages=['seed','sprout','leaves','budding','in flower'];
  // a flower head is a fan of thin rays that turn up at the ends, each carrying one small yellow cluster, so the top is wide and nearly flat
  const head=(st,late,sz)=>{ leaf(pl,st,{part:'diF3',d:'tip',side:1,a0:0,size:pt('diF3',17*sz),on:[2.3+late,2.9+late],off:[3.0+late,3.35+late],n:2,curl:0,f:4.5,what:'Bud'});
    [-1.05,-.7,-.35,0,.35,.7,1.05].forEach((a,k)=>{ const up=a<0?1:-1, part=k%2?'diF2':'diF1', L=21/Math.pow(Math.cos(a),.75)*sz, t=late+.025*k;
      const r=rachis(pl,st,{d:'tip',side:a?up:1,a0:a,L,on:[3.0+t,3.6+t],w0:1.9,w1:1.4,col:G,f:4.4,z:k%2?-1:1});
      leaf(pl,r,{part,d:'tip',side:a<0?-1:1,a0:-a*.45,size:pt(part,(k%2?16:18)*sz),on:[3.1+t,3.8+t],n:2,curl:0,f:5,z:k%2?-1:1,what:'Flower'}); }); };
  const s0=stem(pl,Object.assign({},thin,{n:7,lenAt:[0,22,84,150,186],lean:.03,curve:-.07,w0:5.6,w1:3.2,f:1.5})); head(s0,0,1.12);
  const b1=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:92,lenAt:[0,0,0,62,96],lean:.52,curve:-.32,w0:3.6,w1:2.6,f:1.8})); head(b1,.06,.86);
  const b2=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:120,lenAt:[0,0,0,40,68],lean:-.58,curve:.34,w0:3.3,w1:2.5,f:1.9})); head(b2,.12,.76);
  sprouts(pl,s0,[1.4,2.0]);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*.78,size:pt(part,len),on,n:3,curl:.2,f:3,what:'Frond'},o));
  lf(s0,'diFr2',16,-1,84,[1.05,2.0],{z:-1}); lf(s0,'diFr1',26,1,88,[1.15,2.1],{z:-1}); lf(s0,'diFr3',46,-1,82,[1.5,2.4]); lf(s0,'diFr1',66,1,76,[1.8,2.7],{z:-1}); lf(s0,'diFr3',88,-1,68,[2.1,2.9]);
  lf(s0,'diFr4',110,1,58,[2.3,3.1]); lf(s0,'diFr4',134,-1,48,[2.5,3.2]); lf(s0,'diFr5',156,1,36,[2.7,3.3]);
  lf(b1,'diFr5',34,1,40,[2.8,3.4]); lf(b1,'diFr5',66,-1,30,[3.0,3.6]); lf(b2,'diFr5',28,-1,34,[3.0,3.6]);
  return pl; }
Object.assign(RECIPES,{crocus,hyacinth,snowdrop,lily,dahlia,peony,foxglove,geranium,cornflower,nasturtium,sweetpea,hydrangea,cucumber,eggplant,bellpepper,pumpkin,beetroot,garlic,corn,blueberry,parsley,thyme,sage,dill});
/* ---------- twenty-four more plants: round five (72 in all) ---------- */
Object.assign(HEAD,{
  ranunculus:{N:12,parts:['rnP1','rnP2','rnP3','rnP1','rnP2'],pw:.5,cen:'rnHeart',cenR:.74,sep:['rnSepal'],sepA:[-1.0,-.35,.35,1.0],sepL:1,lift:.3,r0:.08,plen:.92,R:40,mass:1},
  anemone:{N:7,parts:['anP1','anP2','anP3','anP1','anP2'],pw:.56,cen:'anEye',cenR:.42,sep:['anRuff'],sepA:[-.9,0,.9],sepL:1.1,lift:.22,r0:.06,plen:1,R:40,mass:.7,jit:.4},
  coneflower:{N:13,parts:['ecP1','ecP2','ecP3','ecP2'],pw:.2,cen:'ecCone',cenR:.5,sep:['sepalB','sepalA'],sepA:[-1.05,-.5,0,.5,1.05],lift:.3,r0:.3,plen:.9,R:42,mass:.9},
  mum:{N:22,parts:['muP1','muP2','muP3','muP2','muP1'],pw:.17,cen:'muDisc',cenR:.52,sep:['sepalB','sepalA'],sepA:[-1.05,-.5,0,.5,1.05],lift:.3,r0:.22,plen:.86,R:42,mass:1.1},
});
Object.assign(LEAVES,{
  bean:[['gbL3',1,-1,-1.2,26],['gbL2',1,1,1.2,27],['gbL1',1,0,.04,34]],
  coriander:[['ciL1',.55,-1,-1.0,22],['ciL2',.55,1,1.0,22],['ciL2',1,0,.04,28]],
  corianderSmall:[['ciL3',1,-1,-1.1,16],['ciL3',1,1,1.1,16],['ciL1',1,0,.04,21]],
});
Object.assign(FRUIT,{
  fuchsia:{body:'fuB1',cap:null,ball:false,name:'Fuchsia flower',pick:'Flower cut',unripe:'Bud cut',w0:1.5,w1:1.2,a0:1.25,a1:.55,raw:{id:'fu',lo:[196,70,110],hi:[250,180,200]}},
  valley:{body:'vyB1',cap:null,ball:false,name:'Bell',pick:'Bell cut',unripe:'Bud cut',w0:1.3,w1:1.1,a0:1.25,a1:.55,raw:{id:'vy',lo:[150,180,110],hi:[236,240,226]}},
  zucchini:{body:'zuBody',cap:null,ball:false,name:'Zucchini',unripe:'Small zucchini cut',w0:2.6,w1:2.2,a0:1.0,a1:.75},
  bean:{body:'gbPod',cap:null,ball:false,name:'Bean',unripe:'Small bean cut',w0:1.6,w1:1.3,a0:1.2,a1:.5},
  raspberry:{body:'rsBody',cap:null,ball:false,name:'Raspberry',unripe:'Green raspberry cut',w0:1.4,w1:1.1,a0:1.1,a1:.6,raw:{id:'rs',lo:[150,180,90],hi:[236,240,190],mid:[240,170,150]}},
  lemon:{body:'lmBody',cap:null,ball:false,name:'Lemon',unripe:'Green lemon cut',w0:2,w1:1.6,a0:1.15,a1:.55,raw:{id:'lm',lo:[80,150,50],hi:[200,226,130],mid:[190,214,70]}},
  bay:{body:'byBerry',cap:null,ball:false,name:'Bay berry',unripe:'Green berry cut',w0:1.3,w1:1.1,a0:1.1,a1:.6,raw:{id:'by',lo:[110,160,70],hi:[210,230,170]}},
});

function iris(){ const pl=newPlant('iris','Iris'), G=['#86a850','#b6cd86','#62843a']; pl.stages=['rhizome','shoot','leaves','budding','in flower'];
  // three petals stand up, two hang down at the sides and one hangs towards you
  const flower=(st,late,sz)=>{ const P=(part,a0,len,z,side)=>leaf(pl,st,{part,d:'tip',side:side||(a0<0?-1:1),a0,size:pt(part,len*sz),on:[3.05+late,3.75+late],n:2,curl:.04,f:4.5,z,what:'Petal'});
    leaf(pl,st,{part:'irBud',d:'tip',side:1,a0:0,size:pt('irBud',36*sz),on:[2.2+late,2.9+late],off:[3.0+late,3.35+late],n:2,curl:0,f:4.5,what:'Bud'});
    P('irStd1',-.44,34,-1); P('irStd2',.44,34,-1); P('irStd1',0,38,-1,1); P('irFall1',-1.9,34,1); P('irFall2',1.9,34,1); P('irFall1',3.05,23,1,1); };
  const s0=stem(pl,{n:6,lenAt:[0,8,40,128,160],lean:.02,curve:.04,w0:5.6,w1:4.2,f:1.5,kb:1e8,kink:.03,col:G}); flower(s0,0,1.12);
  const s1=stem(pl,{n:5,lenAt:[0,0,20,92,124],lean:-.3,curve:.07,dx:-4,w0:4.8,w1:3.6,f:1.7,kb:1e8,kink:.03,col:G}); flower(s1,.2,.9);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,flip:side*.6,size:pt(part,len),on,n:4,f:3.6,curl:.22,z:-1},o));
  lf('irL1',3,-1,-.3,130,[1.2,2.6]); lf('irL2',4,1,.34,122,[1.3,2.7]); lf('irL1',3,1,.1,114,[1.6,2.8],{z:1}); lf('irL3',4,-1,-.64,84,[1.5,2.5]); lf('irL3',4,1,.68,80,[1.7,2.7]); lf('irL2',3,-1,-.12,104,[1.9,2.9],{z:1});
  return pl; }
function ranunculus(){ const pl=newPlant('ranunculus','Ranunculus'), G=['#88a84c','#b8cd82','#648436']; pl.stages=['corm','shoot','leaves','budding','in flower'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.ranunculus,size,bud,opn,tilt});
  const s0=stem(pl,{n:6,lenAt:[0,18,62,114,146],lean:-.03,curve:.08,w0:5.2,w1:3.8,f:1.6,kb:8e7,kink:.08,col:G}); hd(s0,1.0,[2.2,3.0],[3.12,3.95],.1);
  const s1=stem(pl,{n:5,lenAt:[0,0,34,88,116],lean:.42,curve:.05,dx:5,w0:4.6,w1:3.4,f:1.7,kb:8e7,col:G}); hd(s1,.86,[2.6,3.25],[3.35,4.0],.22);
  const s2=stem(pl,{n:5,lenAt:[0,0,26,72,98],lean:-.48,curve:-.05,dx:-5,w0:4.4,w1:3.2,f:1.8,kb:8e7,col:G}); hd(s2,.74,[2.9,3.5],[3.6,4.2],-.2);
  const b3=stem(pl,{n:3,parent:s0,dAt:96,lenAt:[0,0,0,16,30],lean:.6,curve:-.2,w0:2.8,w1:2.3,f:2.2,kb:8e7,col:G}); leaf(pl,b3,{part:'rnBud',d:'tip',side:1,a0:.1,size:pt('rnBud',24),on:[2.9,3.6],n:2,curl:.03,what:'Bud'});
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*1.0,size:pt(part,len),on,curl:.28,f:3},o));
  lf(s0,'rnL1',14,-1,48,[1.1,2.0],{z:-1}); lf(s0,'rnL1',26,1,50,[1.25,2.1],{z:-1}); lf(s0,'rnL2',48,-1,44,[1.7,2.6]); lf(s0,'rnL1',74,1,40,[2.1,3.0]); lf(s0,'rnL2',112,-1,28,[2.6,3.3]);
  lf(s1,'rnL1',22,1,44,[1.6,2.5],{z:-1}); lf(s1,'rnL2',52,-1,38,[2.1,3.0]); lf(s1,'rnL2',84,1,28,[2.7,3.4]);
  lf(s2,'rnL1',18,-1,42,[1.8,2.7],{z:-1}); lf(s2,'rnL2',46,1,34,[2.4,3.1]);
  return pl; }
function anemone(){ const pl=newPlant('anemone','Anemone'), G=['#86a850','#b6cd86','#62843a']; pl.stages=['corm','shoot','leaves','budding','in flower'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.anemone,size,bud,opn,tilt});
  const s0=stem(pl,{n:6,lenAt:[0,14,50,104,134],lean:.03,curve:-.07,w0:4.2,w1:3,f:1.6,kb:1.2e8,kink:.08,col:G}); hd(s0,1.04,[2.2,3.0],[3.1,3.95],.1);
  const s1=stem(pl,{n:5,lenAt:[0,0,26,80,108],lean:-.44,curve:-.05,dx:-4,w0:3.8,w1:2.8,f:1.7,kb:1.2e8,col:G}); hd(s1,.9,[2.5,3.2],[3.3,4.0],-.2);
  const s2=stem(pl,{n:5,lenAt:[0,0,20,68,92],lean:.5,curve:.05,dx:4,w0:3.6,w1:2.6,f:1.8,kb:1.2e8,col:G}); hd(s2,.8,[2.8,3.4],[3.5,4.1],.24);
  const s3=stem(pl,{n:4,lenAt:[0,0,0,38,64],lean:.16,curve:.2,dx:2,w0:3,w1:2.4,f:2,kb:1.2e8,col:G}); leaf(pl,s3,{part:'anBud',d:'tip',side:1,a0:.5,size:pt('anBud',30),on:[3.0,3.7],n:2,curl:.05,what:'Bud'});
  const pad=(a0,L,part,len,on,z)=>{ const side=a0<0?-1:1, r=rachis(pl,s0,{d:5,side,a0,L,on,w0:2.2,w1:1.6,col:G,f:3,z}); leaf(pl,r,{part,d:'tip',side,a0:side*.3,size:pt(part,len),on:[on[0]+.1,on[1]+.1],n:2,curl:.14,f:3.2,z:z||1}); };
  pad(-.5,40,'anL1',46,[1.1,2.0],-1); pad(.55,44,'anL1',48,[1.2,2.1],-1); pad(-1.0,34,'anL2',42,[1.5,2.4],-1); pad(1.02,36,'anL2',42,[1.6,2.5],-1); pad(-.1,54,'anL1',44,[1.9,2.8],-1); pad(1.35,30,'anL2',34,[2.3,3.1]); pad(-1.36,30,'anL2',34,[2.4,3.2]);
  return pl; }
function allium(){ const pl=newPlant('allium','Allium'), G=['#86ac54','#b6d088','#5e8636']; pl.stages=['bulb','shoot','leaves','budding','in flower'];
  const ball=(st,late,sz)=>{ leaf(pl,st,{part:'alBud',d:'tip',side:1,a0:0,size:pt('alBud',30*sz),on:[2.3+late,3.0+late],off:[3.05+late,3.4+late],n:2,curl:0,f:4.5,what:'Bud'});
    leaf(pl,st,{part:'alGlobe2',d:'tip',side:1,a0:0,size:pt('alGlobe2',42*sz),on:[3.05+late,3.45+late],off:[3.5+late,3.85+late],n:2,curl:0,f:4.2,what:'Flower head'});
    leaf(pl,st,{part:'alGlobe',d:'tip',side:1,a0:0,size:pt('alGlobe',60*sz),on:[3.5+late,3.98+late],n:2,curl:0,f:4,what:'Flower head'}); };
  const s0=stem(pl,{n:7,lenAt:[0,8,30,150,194],lean:.02,curve:-.04,w0:5.4,w1:3.8,f:1.3,kb:2e8,kink:.03,col:G}); ball(s0,0,1);
  const s1=stem(pl,{n:6,lenAt:[0,0,16,112,150],lean:-.24,curve:.05,dx:-4,w0:4.6,w1:3.2,f:1.5,kb:2e8,kink:.03,col:G}); ball(s1,.1,.8);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,flip:side*.55,size:pt(part,len),on,n:4,f:3.4,curl:.45,z:-1},o));
  lf('alL1',3,-1,-.42,104,[1.2,2.6]); lf('alL2',4,1,.46,98,[1.3,2.7]); lf('alL3',5,-1,-.82,70,[1.5,2.5]); lf('alL3',5,1,.86,66,[1.7,2.7]); lf('alL1',3,1,.16,90,[1.9,2.9],{z:1}); lf('alL4',4,-1,-.1,40,[2.2,3.0],{z:1});
  return pl; }
function lupin(){ const pl=newPlant('lupin','Lupin'), G=['#86a850','#b6cd86','#62843a']; pl.stages=['seed','sprout','leaves','spike','in flower'];
  const pad=(s,d,side,a0,L,part,len,on,z)=>{ const r=rachis(pl,s,{d,side,a0,L,on,w0:2.2,w1:1.6,col:G,f:2.8,z}); leaf(pl,r,{part,d:'tip',side,a0:side*.3,size:pt(part,len),on:[on[0]+.1,on[1]+.1],n:2,curl:.1,z:z||1,f:3.4}); };
  const spike=(st,H,late,n,sz)=>{ for(let j=0;j<n;j++) for(const side of [-1,1]){ const part=(j+(side>0?1:0))%2?'luF1':'luF2', d=H*(.5+.42*j/n)+(side>0?4:0), t=late+.07*j;
      leaf(pl,st,{part:'luBud',d,side,a0:side*(1.0-.04*j),size:pt('luBud',13*sz),on:[2.3+t,2.9+t],off:[3.0+t,3.35+t],n:2,f:4.5,curl:.05,what:'Bud'});
      leaf(pl,st,{part,d,side,a0:side*(1.25-.05*j),size:pt(part,(22-.7*j)*sz),on:[3.05+t,3.6+t],n:2,f:4.5,curl:.05,what:'Floret'}); }
    for(let j=0;j<n;j++){ const side=j%2?1:-1; leaf(pl,st,{part:'luF3',d:H*(.53+.42*j/n),side,a0:side*.3,size:pt('luF3',(20-.7*j)*sz),on:[3.1+late+.07*j,3.7+late+.07*j],n:2,f:4.5,curl:.03,z:1,what:'Floret'}); }
    leaf(pl,st,{part:'luTip',d:'tip',side:1,a0:0,size:pt('luTip',30*sz),on:[2.2+late,3.0+late],n:2,curl:0,f:4.5,what:'Buds'}); };
  const H=196, st=stem(pl,{n:7,lenAt:[0,14,48,150,H],lean:.03,curve:-.05,w0:6.2,w1:3.6,f:1.3,kb:1e8,kink:.04,col:G}); spike(st,H,0,9,1);
  const s1=stem(pl,{n:6,lenAt:[0,0,24,104,146],lean:-.34,curve:.08,dx:-5,w0:5,w1:3.2,f:1.5,kb:1e8,kink:.04,col:G}); spike(s1,146,.2,7,.86);
  sprouts(pl,st,[1.3,1.9]);
  pad(st,8,-1,-1.0,34,'luL1',50,[1.1,2.0],-1); pad(st,14,1,1.0,36,'luL1',52,[1.2,2.1],-1); pad(st,30,-1,-.8,32,'luL2',44,[1.5,2.4],-1); pad(st,46,1,.8,30,'luL1',46,[1.8,2.7]); pad(st,62,-1,-.75,26,'luL2',40,[2.1,3.0]); pad(st,78,1,.7,22,'luL2',34,[2.4,3.2]); pad(st,90,-1,-.6,16,'luL3',26,[2.6,3.3]);
  pad(s1,16,-1,-1.1,30,'luL1',44,[1.8,2.7],-1); pad(s1,36,1,.7,24,'luL2',36,[2.3,3.1]); pad(s1,56,-1,-.8,20,'luL3',26,[2.7,3.4]);
  return pl; }
function snapdragon(){ const pl=newPlant('snapdragon','Snapdragon'), G=['#86a850','#b6cd86','#62843a'], pair=mkPair(pl,.95,.3); pl.stages=['seed','sprout','leaves','spike','in flower'];
  const S=(o,H,late,n,sz,first)=>{ const st=stem(pl,Object.assign({n:6,lenAt:late?[0,0,H*.3,H*.8,H]:[0,18,H*.42,H*.82,H],w0:4.8,w1:3,f:1.5,kb:1.2e8,kink:.05,col:G},o));
    for(let k=0;k<5;k++) pair(st,H*(.1+.09*k),k%2?'drL2':'drL1',k%2?'drL1':'drL2',(42-4*k)*sz,[1.05+late+.26*k,1.9+late+.26*k],{z:k<2?-1:1});
    pair(st,H*.56,'drL3','drL3',22*sz,[2.3+late,3.0+late]);
    for(let j=0;j<n;j++) for(const side of [-1,1]){ const part=(j+(side>0?1:0))%3===0?'drF3':'drF1', d=H*(.6+.34*j/n)+(side>0?4:0), t=late+.08*j;
      leaf(pl,st,{part:'drBud',d,side,a0:side*(1.0-.05*j),size:pt('drBud',15*sz),on:[2.3+t,2.9+t],off:[3.0+t,3.35+t],n:2,f:4.5,curl:.05,what:'Bud'});
      leaf(pl,st,{part,d,side,a0:side*(1.2-.06*j),size:pt(part,(26-1.1*j)*sz),on:[3.05+t,3.6+t],n:2,f:4.5,curl:.05,flip:side,what:'Floret'}); }
    for(let j=0;j<n;j++){ const side=j%2?1:-1; leaf(pl,st,{part:'drF2',d:H*(.63+.34*j/n),side,a0:side*.28,size:pt('drF2',(24-1.1*j)*sz),on:[3.1+late+.08*j,3.7+late+.08*j],n:2,f:4.5,curl:.03,z:1,what:'Floret'}); }
    leaf(pl,st,{part:'drTip',d:'tip',side:1,a0:0,size:pt('drTip',26*sz),on:[2.2+late,3.0+late],n:2,curl:0,f:4.5,what:'Buds'}); if(first) sprouts(pl,st,[1.3,1.9]); return st; };
  S({lean:.02,curve:-.04},176,0,6,1,true); S({lean:-.32,curve:.06,dx:-5},142,.2,5,.88); S({lean:.36,curve:-.06,dx:5},124,.3,4,.8);
  return pl; }
function fuchsia(){ const pl=newPlant('fuchsia','Fuchsia'), G=['#a0745a','#c8a088','#724c38'], pair=mkPair(pl,1.0,.3); pl.stages=['young plant','settling in','leaves','budding','in flower'];
  const S=(o,H,n,late,early)=>{ const st=stem(pl,Object.assign({n:6,w0:4.2,w1:2.4,f:1.7,kb:2.2e8,kink:.1,col:G},o));
    for(let j=0;j<n;j++) pair(st,H*(.14+.78*j/n),j%2?'fuL2':'fuL1',j%2?'fuL1':'fuL2',36-10*j/n,early&&j<2?[.4+.2*j,1.3+.2*j]:[1.05+late+.22*j,1.9+late+.22*j],{z:j%2?-1:1});
    leaf(pl,st,{part:'fuL4',d:'tip',side:1,a0:.1,size:pt('fuL4',18),on:[(early?.4:1.3)+late,(early?1.2:2.2)+late],n:2,curl:.1}); return st; };
  const s0=S({lenAt:[0,30,80,124,150],lean:.03,curve:.05},150,7,0,true), s1=S({lenAt:[0,0,44,98,128],lean:-.46,curve:-.12,dx:-4,arch:-.5},128,6,.6), s2=S({lenAt:[0,0,40,92,122],lean:.5,curve:.14,dx:4,arch:.5},122,6,.7);
  const fl=(st,d,side,body,len,late)=>addFruit(pl,st,{kit:FRUIT.fuchsia,body,d,side,out:9,len,green:[2.4+late,3.05+late],ripe:[3.0+late,3.6+late]});
  fl(s0,146,1,'fuB1',38,0); fl(s0,128,-1,'fuB2',36,.08); fl(s0,108,1,'fuB3',28,.2); fl(s1,124,-1,'fuB2',36,.05); fl(s1,104,-1,'fuB1',34,.14); fl(s1,84,1,'fuB3',26,.26); fl(s2,118,1,'fuB1',36,.1); fl(s2,98,1,'fuB2',34,.18); fl(s2,78,-1,'fuB3',26,.3);
  addFruit(pl,s0,{kit:FRUIT.fuchsia,body:'fuBud',d:88,side:-1,out:8,len:19,green:[3.0,3.6],ripe:[3.9,4.5]}); addFruit(pl,s1,{kit:FRUIT.fuchsia,body:'fuBud',d:64,side:-1,out:8,len:18,green:[3.1,3.7],ripe:[4.0,4.6]});
  return pl; }
function morningglory(){ const pl=newPlant('morningglory','Morning glory'), G=['#7fae50','#b2d084','#5a8636']; pl.stages=['seed','sprout','climbing','budding','in flower']; pl.cane={h:230,dx:-6,lean:.012,on:[1.15,1.8]};
  const st=stem(pl,{n:8,lenAt:[0,12,94,170,214],lean:-.03,curve:.06,w0:3.8,w1:2.6,f:1.5,kb:5e8,kink:.22,col:G});
  sprouts(pl,st,[1.4,2.0]);
  [[26,-1,'glL1',44],[54,1,'glL2',46],[84,-1,'glL1',46],[114,1,'glL2',44],[144,-1,'glL1',40],[170,1,'glL3',34],[192,-1,'glL3',28],[206,1,'glL3',22]].forEach(([d,side,part,len],i)=>{ const on=[1.1+.28*i,1.9+.28*i], r=rachis(pl,st,{d,side,a0:side*1.0,L:14,on,w0:1.9,w1:1.5,col:G,f:3,z:i<3?-1:1});
    leaf(pl,r,{part,d:'tip',side,a0:side*.35,size:pt(part,len),on:[on[0]+.1,on[1]+.1],n:2,curl:.2,f:3,z:i<3?-1:1}); });
  leaf(pl,st,{part:'glTip',d:'tip',side:1,a0:.1,size:pt('glTip',30),on:[1.5,2.4],n:2,curl:.05,what:'Shoot tip'});
  const fl=(d,side,part,len,late)=>{ leaf(pl,st,{part:'glBud',d,side,a0:side*.8,size:pt('glBud',24),on:[2.3+late,2.9+late],off:[3.0+late,3.35+late],n:2,curl:.08,what:'Bud'});
    leaf(pl,st,{part,d,side,a0:side*.85,size:pt(part,len),on:[3.0+late,3.6+late],n:2,curl:.08,f:3.6,flip:side,what:'Flower'}); };
  fl(100,1,'glF1',34,0); fl(128,-1,'glF2',32,.06); fl(156,1,'glF3',30,.12); fl(70,-1,'glF1',32,.04); fl(180,-1,'glF1',30,.2); fl(200,1,'glF2',28,.3); fl(40,1,'glF3',28,.1);
  return pl; }
function coneflower(){ const pl=newPlant('coneflower','Coneflower'), thin={kb:1.3e8,kink:.08,col:['#86a850','#b6cd86','#62843a']};
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.coneflower,size,bud,opn,tilt});
  const s0=stem(pl,Object.assign({},thin,{n:7,lenAt:[0,22,80,150,190],lean:-.03,curve:.08,w0:4.8,w1:3.2,f:1.4})); hd(s0,1.1,[2.3,3.0],[3.12,3.95],.1);
  const b1=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:74,lenAt:[0,0,0,66,104],lean:-.5,curve:.32,w0:3.6,w1:2.6,f:1.8})); hd(b1,.88,[2.6,3.2],[3.3,3.98],-.15);
  const b2=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:104,lenAt:[0,0,0,46,78],lean:.55,curve:-.34,w0:3.4,w1:2.5,f:1.9})); hd(b2,.76,[2.8,3.4],[3.45,4.0],.2);
  const b3=stem(pl,Object.assign({},thin,{n:3,parent:s0,dAt:138,lenAt:[0,0,0,16,32],lean:-.6,curve:.2,w0:2.6,w1:2.2,f:2.2})); leaf(pl,b3,{part:'ecBud',d:'tip',side:-1,a0:-.1,size:pt('ecBud',26),on:[2.9,3.6],n:2,curl:.03,what:'Bud'});
  sprouts(pl,s0,[1.4,2.0]);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*.85,size:pt(part,len),on,n:3,curl:.3,f:3.2},o));
  lf(s0,'ecL1',16,-1,62,[1.05,2.0],{z:-1}); lf(s0,'ecL2',28,1,60,[1.2,2.1],{z:-1}); lf(s0,'ecL1',52,-1,56,[1.6,2.5]); lf(s0,'ecL2',84,1,50,[1.9,2.8]); lf(s0,'ecL3',122,-1,36,[2.3,3.1]); lf(s0,'ecL3',156,1,28,[2.6,3.3]);
  lf(b1,'ecL3',34,-1,32,[2.8,3.4]); lf(b1,'ecL3',68,1,24,[3.0,3.6]); lf(b2,'ecL3',28,1,28,[3.0,3.6]);
  return pl; }
function calla(){ const pl=newPlant('calla','Calla lily'), G=['#7fae50','#b2d084','#5a8636']; pl.stages=['rhizome','shoot','leaves','budding','in flower'];
  const cr=stem(pl,{n:3,lenAt:[0,10,12,12,12],lean:0,curve:0,w0:7,w1:6,f:2.6,kink:0,col:G});
  const pad=(a0,L,part,len,on,z,o)=>{ const side=a0<0?-1:1, r=rachis(pl,cr,{d:6,side,a0,L,on,w0:3.4,w1:2.4,col:G,f:2.6,z}); leaf(pl,r,Object.assign({part,d:'tip',side,a0:side*.3,size:pt(part,len),on:[on[0]+.1,on[1]+.1],n:2,curl:.16,f:3,z:z||1},o)); };
  leaf(pl,cr,{part:'clL4',d:'tip',side:1,a0:.05,size:pt('clL4',52),on:[.5,1.6],off:[2.3,2.9],n:2,curl:.03,what:'Rolled leaf'});
  pad(-.32,74,'clL1',58,[1.1,2.0],-1); pad(.36,80,'clL2',60,[1.2,2.1],-1); pad(-.82,62,'clL2',54,[1.5,2.4],-1); pad(.86,64,'clL1',54,[1.6,2.5],-1); pad(.02,96,'clL1',56,[1.9,2.8],-1); pad(-1.1,42,'clL3',40,[2.2,3.0]); pad(1.12,44,'clL3',40,[2.3,3.1]);
  const S=(lean,H,dx,late,part,len)=>{ const st=stem(pl,{n:5,lenAt:[0,0,H*.3,H*.8,H],lean,curve:lean*.3,dx,w0:4.6,w1:3.6,f:1.7,kb:1.6e8,kink:.04,col:G});
    leaf(pl,st,{part:'clBud',d:'tip',side:1,a0:0,size:pt('clBud',36),on:[2.3+late,2.9+late],off:[3.0+late,3.35+late],n:2,curl:0,f:4.5,what:'Bud'});
    leaf(pl,st,{part,d:'tip',side:lean<0?-1:1,a0:lean*.3,size:pt(part,len),on:[3.0+late,3.7+late],n:2,curl:0,f:4.2,flip:lean<0?-1:1,what:'Flower'}); };
  S(.08,152,1,0,'clF1',50); S(-.34,128,-4,.14,'clF2',46); S(.38,114,5,.26,'clF3',40);
  return pl; }
function lilyvalley(){ const pl=newPlant('lilyvalley','Lily of the valley'), G=['#7fa650','#afc983','#5c8236']; pl.stages=['pip','shoot','leaves','budding','in flower'];
  const S=(o,H,side,late,n)=>{ const st=stem(pl,Object.assign({n:6,lenAt:late?[0,0,H*.3,H*.8,H]:[0,6,H*.42,H*.85,H],arch:side*.95,w0:3,w1:1.9,f:1.6,kb:3.2e8,col:G},o));
    for(let j=0;j<n;j++){ const body=j>=n-1?'vyBud':['vyB1','vyB2','vyB3'][j%3], t=late+.07*j; addFruit(pl,st,{kit:FRUIT.valley,body,d:H*(.44+.5*j/n),side,out:9-.4*j,len:body==='vyBud'?14:25-1.3*j,green:[2.4+t,3.0+t],ripe:body==='vyBud'?[3.9,4.6]:[3.0+t,3.55+t]}); }
    leaf(pl,st,{part:'vyTip',d:'tip',side,a0:side*.2,size:pt('vyTip',18),on:[2.3+late,3.0+late],n:2,curl:0,f:4.5,flip:side,what:'Buds'}); return st; };
  const s0=S({lean:-.08,curve:.05},124,1,0,7); S({lean:.18,curve:-.05,dx:-3},104,-1,.14,6);
  sprouts(pl,s0,[1.3,1.9]);
  const lf=(part,d,side,a0,len,on,o)=>leaf(pl,s0,Object.assign({part,d,side,a0,flip:side*.5,size:pt(part,len),on,n:4,f:3.3,curl:.4,z:-1},o));
  lf('vyL3',3,1,.06,78,[.9,1.9],{off:[2.4,3.0],curl:.1}); lf('vyL1',3,-1,-.42,108,[1.2,2.6]); lf('vyL2',4,1,.48,102,[1.35,2.7]); lf('vyL1',4,1,.9,84,[1.8,2.8],{n:3}); lf('vyL2',3,-1,-.86,80,[2.0,3.0],{n:3}); lf('vyL1',3,1,.14,92,[2.2,3.1],{z:1});
  return pl; }
function chrysanthemum(){ const pl=newPlant('chrysanthemum','Chrysanthemum'), G=['#7a9a46','#aac27a','#56762e']; pl.stages=['young plant','settling in','leaves','budding','in flower'];
  const hd=(st,size,bud,opn,tilt)=>addHead(pl,st,{kit:HEAD.mum,size,bud,opn,tilt});
  const s0=stem(pl,{n:6,lenAt:[0,28,76,124,152],lean:.02,curve:-.06,w0:6,w1:4.2,f:1.5,kb:8e7,kink:.07,col:G}); hd(s0,1.04,[2.2,3.0],[3.1,3.9],.1);
  const b1=stem(pl,{n:4,parent:s0,dAt:62,lenAt:[0,0,0,54,86],lean:-.62,curve:.42,w0:4.2,w1:3.2,f:1.9,kb:8e7,col:G}); hd(b1,.84,[2.6,3.2],[3.35,4.0],-.2);
  const b2=stem(pl,{n:4,parent:s0,dAt:86,lenAt:[0,0,0,40,66],lean:.64,curve:-.44,w0:4,w1:3,f:2,kb:8e7,col:G}); hd(b2,.74,[2.8,3.4],[3.5,4.05],.2);
  const s1=stem(pl,{n:5,lenAt:[0,0,36,84,110],lean:.46,curve:.06,dx:6,w0:4.6,w1:3.4,f:1.8,kb:8e7,col:G}); hd(s1,.8,[2.9,3.5],[3.6,4.2],.24);
  const b3=stem(pl,{n:3,parent:s0,dAt:114,lenAt:[0,0,0,14,26],lean:-.6,curve:.2,w0:2.8,w1:2.3,f:2.2,kb:8e7,col:G}); leaf(pl,b3,{part:'muBud',d:'tip',side:-1,a0:-.1,size:pt('muBud',24),on:[2.9,3.6],n:2,curl:.03,what:'Bud'});
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*1.0,size:pt(part,len),on,curl:.28,f:3},o));
  lf(s0,'muL1',20,-1,46,[.5,1.4],{z:-1}); lf(s0,'muL2',34,1,48,[.6,1.5],{z:-1}); lf(s0,'muL1',56,-1,46,[1.4,2.3],{z:-1}); lf(s0,'muL2',80,1,42,[1.8,2.7]); lf(s0,'muL1',104,-1,36,[2.2,3.0]); lf(s0,'muL3',130,1,28,[2.6,3.3]);
  lf(b1,'muL3',30,-1,30,[2.8,3.4]); lf(b1,'muL3',58,1,24,[3.0,3.6]); lf(b2,'muL3',26,1,28,[2.9,3.5]);
  lf(s1,'muL1',24,1,42,[1.7,2.6],{z:-1}); lf(s1,'muL2',52,-1,36,[2.2,3.0]); lf(s1,'muL3',80,1,28,[2.7,3.4]);
  return pl; }
function zucchini(){ const pl=newPlant('zucchini','Zucchini'), G=['#88ae4c','#b8d082','#628634']; pl.stages=['seed','sprout','leaves','flowering','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,24,16,14,14],lean:0,curve:0,w0:7,w1:6,f:2.6,kink:0,col:G});
  sprouts(pl,cr,[1.4,2.0]);
  const pad=(a0,L,part,len,on,z)=>{ const side=a0<0?-1:1, r=rachis(pl,cr,{d:7,side,a0,L,on,w0:5,w1:3.6,col:G,f:2.4,z}); leaf(pl,r,{part,d:'tip',side,a0:side*.35,size:pt(part,len*1.14),on:[on[0]+.1,on[1]+.1],n:2,curl:.12,f:3,z:z||1}); return r; };
  pad(-.3,70,'zuL1',60,[1.1,2.0],-1); pad(.34,76,'zuL2',60,[1.2,2.1],-1); pad(-.8,58,'zuL2',56,[1.5,2.4],-1); pad(.82,62,'zuL1',56,[1.6,2.5],-1); pad(.02,96,'zuL1',58,[1.9,2.8],-1);
  pad(-1.22,42,'zuL3',42,[2.2,3.0]); pad(1.2,44,'zuL3',42,[2.3,3.1]); pad(.56,50,'zuL4',34,[2.5,3.3]); pad(-.6,46,'zuL4',32,[2.6,3.4]);
  const fl=(a0,L,part,len,on,off)=>{ const r=rachis(pl,cr,{d:8,side:a0<0?-1:1,a0,L,on,w0:3.2,w1:2.4,col:G,f:3}); leaf(pl,r,{part,d:'tip',side:1,a0:.1,size:pt(part,len*1.15),on:[on[0]+.2,on[1]+.2],off,n:2,curl:.05,what:part==='zuBud'?'Bud':'Flower'}); };
  fl(-.16,108,'zuFlower',32,[2.3,3.0],[3.5,3.95]); fl(.48,84,'zuFlower',30,[2.5,3.2]); fl(-.5,70,'zuBud',26,[2.9,3.6]);
  const fr=(side,out,len,green,ripe,body,a0,a1)=>addFruit(pl,cr,{kit:FRUIT.zucchini,body:body||'zuBody',d:8,side,out,len,green,ripe,a0:a0||1.0,a1:a1||.75});
  fr(1,46,70,[2.6,3.4],[3.3,3.9],0,1.25,1.1); fr(-1,48,60,[2.8,3.5],[3.45,3.98],0,1.25,1.1); fr(1,22,40,[3.0,3.7],[3.6,4.05],'zuBody2',.6,1.0);
  return pl; }
function broccoli(){ const pl=newPlant('broccoli','Broccoli'), G=['#b4d088','#d8e8b4','#8aac5c']; pl.stages=['seed','sprout','leaves','heading','ready'];
  const st=stem(pl,{n:5,lenAt:[0,18,46,78,98],lean:.02,curve:-.03,w0:9.5,w1:7.5,f:1.6,kb:6e7,kink:.03,col:G});
  sprouts(pl,st,[1.3,1.9]);
  const lf=(part,d,a0,len,on,o)=>leaf(pl,st,Object.assign({part,d,side:a0<0?-1:1,a0,size:pt(part,len),on,n:3,curl:.3,f:2.8,z:-1},o));
  lf('brL1',6,-.9,74,[1.1,2.1]); lf('brL2',8,.95,76,[1.2,2.2]); lf('brL3',14,-.45,80,[1.5,2.5]); lf('brL1',20,.5,82,[1.6,2.6]); lf('brL2',30,-1.22,72,[1.9,2.8]); lf('brL3',40,1.2,72,[2.0,2.9]);
  lf('brL4',56,-.82,58,[2.3,3.1],{z:1}); lf('brL4',70,.84,54,[2.5,3.2],{z:1}); lf('brL5',84,-.6,36,[2.7,3.4],{z:1}); lf('brL5',90,.62,34,[2.8,3.5],{z:1});
  leaf(pl,st,{part:'brHead2',d:'tip',side:1,a0:0,size:pt('brHead2',34),on:[2.5,3.1],off:[3.3,3.7],n:2,curl:0,f:4.5,z:1,what:'Young head'});
  leaf(pl,st,{part:'brHead',d:'tip',side:1,a0:0,size:pt('brHead',66),on:[3.3,3.95],n:2,curl:0,f:4,z:1,what:'Broccoli'});
  leaf(pl,st,{part:'brSide',d:62,side:-1,a0:-.7,size:pt('brSide',24),on:[3.5,4.0],n:2,curl:.03,z:1,what:'Side shoot'}); leaf(pl,st,{part:'brSide',d:74,side:1,a0:.7,size:pt('brSide',22),on:[3.6,4.1],n:2,curl:.03,z:1,what:'Side shoot'});
  return pl; }
function cabbage(){ const pl=newPlant('cabbage','Cabbage'); pl.stages=['seed','sprout','leaves','hearting','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,18,8,8,9],lean:0,curve:0,w0:7,w1:6,f:2.6,kink:0,col:['#c4dc98','#e0eec0','#9aba68']});
  sprouts(pl,cr,[1.3,1.9]);
  const lf=(part,a0,len,on,o)=>leaf(pl,cr,Object.assign({part,d:4,side:a0<0?-1:1,a0,size:pt(part,len),on,n:3,f:4.4,curl:.28,z:-1},o));
  lf('cbYoung',-.5,28,[1.05,1.7],{off:[2.2,2.8]}); lf('cbYoung',.5,28,[1.1,1.8],{off:[2.2,2.8]});
  lf('cbL1',-1.12,62,[2.5,3.4]); lf('cbL2',1.1,62,[2.6,3.5]); lf('cbL3',-.82,74,[1.6,2.6]); lf('cbL1',.8,76,[1.7,2.7]); lf('cbL2',-.5,80,[1.9,2.9]); lf('cbL3',.5,78,[2.0,3.0]); lf('cbL4',-.2,74,[2.2,3.1]); lf('cbL4',.22,72,[2.3,3.2]);
  lf('cbHead2',0,40,[2.5,3.1],{off:[3.25,3.6],z:1,curl:0,n:2,what:'Young heart'}); lf('cbHead',0,62,[3.25,3.95],{z:1,curl:0,n:2,what:'Cabbage'});
  lf('cbL5',-1.0,44,[3.0,3.7],{z:1}); lf('cbL5',1.0,42,[3.1,3.8],{z:1});
  return pl; }
function potato(){ const pl=newPlant('potato','Potato'), G=['#86a850','#b6cd86','#62843a']; pl.stages=['seed potato','shoot','leaves','flowering','ready'];
  pl.root={part:'ttRoot',len:60,up:24,on:[2.9,3.95]};
  const S=(o,H,n,late)=>{ const st=stem(pl,Object.assign({n:6,w0:5.2,w1:3.4,f:1.6,kb:8e7,kink:.1,col:G},o));
    for(let j=0;j<n;j++){ const side=j%2?1:-1, part=['ttL1','ttL2','ttL3'][j%3]; leaf(pl,st,{part,d:H*(.14+.74*j/n),side,a0:side*(.95-.03*j),size:pt(part,(54-16*j/n)*(late?.9:1)),on:[1.05+late+.24*j,1.9+late+.24*j],n:3,curl:.3,f:3,z:j<2?-1:1}); }
    leaf(pl,st,{part:'ttL4',d:'tip',side:1,a0:.1,size:pt('ttL4',26),on:[1.3+late,2.2+late],n:2,curl:.1}); return st; };
  const s0=S({lenAt:[0,16,64,112,136],lean:.03,curve:-.05},136,6,0), s1=S({lenAt:[0,0,36,86,112],lean:-.46,curve:-.06,dx:-5},112,5,.5), s2=S({lenAt:[0,0,30,78,104],lean:.5,curve:.06,dx:5},104,5,.6);
  const fl=(st,late)=>{ leaf(pl,st,{part:'ttBud',d:'tip',side:1,a0:.2,size:pt('ttBud',22),on:[2.4+late,3.0+late],off:[3.4+late,3.8+late],n:2,curl:.05,what:'Buds'});
    leaf(pl,st,{part:'ttFlower',d:'tip',side:-1,a0:-.5,size:pt('ttFlower',22),on:[3.0+late,3.5+late],n:2,curl:.05,what:'Flower'}); leaf(pl,st,{part:'ttFlower',d:'tip',side:1,a0:.6,size:pt('ttFlower',20),on:[3.2+late,3.7+late],n:2,curl:.05,what:'Flower'}); };
  fl(s0,0); fl(s1,.15);
  return pl; }
function greenbean(){ const pl=newPlant('greenbean','Green bean'), G=['#86ad5a','#b9d18c','#62863c']; pl.stages=['seed','sprout','climbing','flowering','ready']; pl.cane={h:230,dx:-6,lean:.012,on:[1.15,1.8]};
  const st=stem(pl,{n:8,lenAt:[0,10,96,170,214],lean:-.03,curve:.06,w0:3.8,w1:2.6,f:1.5,kb:5e8,kink:.22,col:G});
  sprouts(pl,st,[1.3,1.9]);
  const cl=(d,side,L,on,o)=>compound(pl,st,Object.assign({d,side,a0:side*1.05,L,on,kit:LEAVES.bean,w0:1.9,w1:1.4,col:G,f:3},o));
  [[26,-1,24],[54,1,26],[84,-1,28],[114,1,28],[144,-1,26],[170,1,22],[192,-1,18],[206,1,14]].forEach(([d,side,L],i)=>cl(d,side,L,[1.1+.28*i,1.9+.28*i],{z:i<3?-1:1,size:1-.05*i}));
  leaf(pl,st,{part:'gbTip',d:'tip',side:1,a0:.1,size:pt('gbTip',30),on:[1.5,2.4],n:2,curl:.05,what:'Shoot tip'});
  const fl=(d,side,late,stay)=>{ leaf(pl,st,{part:'gbBud',d,side,a0:side*.9,size:pt('gbBud',16),on:[2.3+late,2.9+late],off:[3.0+late,3.3+late],n:2,curl:.1,what:'Bud'});
    leaf(pl,st,{part:'gbFlower',d,side,a0:side*.95,size:pt('gbFlower',24),on:[2.95+late,3.4+late],off:stay?null:[3.5+late,3.85+late],n:2,curl:.1,flip:side,what:'Flower'}); };
  fl(120,-1,-.5); fl(148,1,-.4); fl(190,-1,.1,true); fl(208,1,.4,true); fl(164,-1,.2,true);
  const fr=(d,side,out,len,green,ripe,body)=>addFruit(pl,st,{kit:FRUIT.bean,body:body||'gbPod',d,side,out,len,green,ripe});
  fr(96,1,11,56,[2.6,3.3],[3.3,3.85]); fr(124,-1,11,54,[2.8,3.4],[3.4,3.9]); fr(152,1,10,46,[3.0,3.6],[3.55,4.0]); fr(70,-1,11,54,[2.7,3.35],[3.35,3.9]); fr(110,1,11,40,[2.75,3.4],[3.4,3.92],'gbPod2'); fr(138,-1,11,52,[2.9,3.5],[3.5,3.96]); fr(84,1,11,50,[2.65,3.3],[3.3,3.88]); fr(176,-1,9,34,[3.1,3.7],[3.7,4.05],'gbPod2');
  return pl; }
function leek(){ const pl=newPlant('leek','Leek'), G=['#a8c878','#d0e4a8','#7c9c50']; pl.stages=['seed','sprout','leaves','thickening','ready'];
  const cr=stem(pl,{n:3,lenAt:[0,8,8,7,7],lean:0,curve:0,w0:7,w1:6,f:2.8,kink:0,col:G});
  pl.root={part:'lkShaft',len:122,up:66,on:[1.9,3.9]};
  sprouts(pl,cr,[1.5,2.2]);
  const lf=(part,a0,len,on,o)=>leaf(pl,cr,Object.assign({part,d:4,side:a0<0?-1:1,a0,size:pt(part,len),on,n:4,f:3.4,curl:.3,z:-1,flip:(a0<0?-1:1)*.9},o));
  lf('lkYoung',.04,46,[.9,1.6],{off:[2.0,2.6],flip:1}); lf('lkL2',-.34,106,[1.3,2.6]); lf('lkL2',.38,100,[1.5,2.7]); lf('lkL3',.76,92,[2.0,3.0]); lf('lkL6',-.74,88,[2.1,3.1]); lf('lkL1',.04,98,[1.8,2.9],{z:1,flip:1}); lf('lkL4',-.16,70,[2.5,3.3],{z:1}); lf('lkL5',.2,52,[2.8,3.6],{z:1});
  return pl; }
function raspberry(){ const pl=newPlant('raspberry','Raspberry'), G=['#a08c58','#c8b684','#72603a']; pl.stages=['young plant','settling in','leaves','flowering','ripe'];
  const S=(o,H,n,late,early)=>{ const st=stem(pl,Object.assign({n:6,w0:4.6,w1:2.8,f:1.6,kb:2.2e8,kink:.1,col:G},o));
    for(let j=0;j<n;j++){ const side=j%2?1:-1, part=j%3===2?'rsL1':'rsL4'; leaf(pl,st,{part,d:H*(.14+.76*j/n),side,a0:side*(.95-.03*j),size:pt(part,(part==='rsL4'?44:34)-10*j/n),on:early&&j<3?[.4+.2*j,1.3+.2*j]:[1.05+late+.22*j,1.9+late+.22*j],n:2,curl:.25,f:3.2,z:j%2?-1:1}); }
    leaf(pl,st,{part:'rsL3',d:'tip',side:1,a0:.1,size:pt('rsL3',22),on:[(early?.4:1.3)+late,(early?1.2:2.2)+late],n:2,curl:.1}); return st; };
  const s0=S({lenAt:[0,30,90,140,172],lean:.03,curve:.05},172,8,0,true), s1=S({lenAt:[0,0,46,104,134],lean:-.36,curve:-.1,dx:-4,arch:-.3},134,7,.6), s2=S({lenAt:[0,0,40,96,124],lean:.42,curve:.12,dx:4,arch:.3},124,6,.7);
  const fl=(st,d,side,late)=>{ leaf(pl,st,{part:'rsBud',d,side,a0:side*1.2,size:pt('rsBud',15),on:[2.3+late,2.8+late],off:[2.9+late,3.2+late],n:2,curl:.1,what:'Bud'}); leaf(pl,st,{part:'rsFlower',d,side,a0:side*1.3,size:pt('rsFlower',19),on:[2.9+late,3.3+late],off:[3.45+late,3.8+late],n:2,curl:.1,what:'Flower'}); };
  fl(s0,130,1,0); fl(s0,156,-1,.1); fl(s1,108,-1,.14); fl(s2,100,1,.2);
  const fr=(st,d,side,out,len,late,body)=>addFruit(pl,st,{kit:FRUIT.raspberry,body:body||'rsBody',d,side,out,len,green:[2.9+late,3.5+late],ripe:[3.4+late,3.9+late]});
  fr(s0,128,1,10,19,0); fr(s0,136,1,16,16,.08,'rsBody2'); fr(s0,154,-1,10,18,.04,'rsBody2'); fr(s0,162,-1,15,16,.14); fr(s0,110,-1,9,17,.2);
  fr(s1,106,-1,10,19,.05); fr(s1,114,-1,15,16,.12,'rsBody2'); fr(s1,86,1,9,17,.18); fr(s2,98,1,10,19,.08,'rsBody2'); fr(s2,106,1,15,16,.16); fr(s2,80,-1,9,17,.22);
  return pl; }
function lemon(){ const pl=fruitBush('lemon','Lemon',{p:'lm',H:172,lean:.03,leaf:46,flower:21,G:['#a08a5a','#c8b488','#72603a'],kit:FRUIT.lemon,
  fruit:[[0,.5,1,12,40,2.6,3.3],[0,.7,-1,11,36,2.8,3.45],[1,.22,1,10,34,2.9,3.55],[2,.2,-1,10,32,3.0,3.6]]}); pl.stages=['young plant','settling in','leaves','in blossom','ripe']; return pl; }
function coriander(){ const pl=newPlant('coriander','Coriander'), G=['#86b24a','#b6d27e','#5e8a30']; pl.stages=['seed','sprout','leaves','bushy','in flower'];
  const cr=stem(pl,{n:3,lenAt:[0,22,12,10,10],lean:0,curve:0,w0:6,w1:5,f:2.6,kink:0,col:G});
  sprouts(pl,cr,[1.3,1.9]);
  const fr=(a0,L,on,o)=>compound(pl,cr,Object.assign({d:5,side:a0<0?-1:1,a0,L,on,kit:LEAVES.coriander,w0:2.2,w1:1.5,f:3.2,col:G},o));
  fr(-.1,84,[1.1,2.3],{z:-1}); fr(-.44,76,[1.25,2.4],{z:-1}); fr(.4,80,[1.4,2.5],{z:-1}); fr(-.8,64,[1.8,2.8]); fr(.76,66,[1.9,2.9]); fr(-1.12,48,[2.3,3.2],{kit:LEAVES.corianderSmall}); fr(1.1,50,[2.4,3.3],{kit:LEAVES.corianderSmall}); fr(.14,66,[2.6,3.5]);
  leaf(pl,cr,{part:'ciL4',d:5,side:-1,a0:-.26,size:pt('ciL4',52),on:[2.7,3.5],n:3,curl:.2,f:3.2,z:1}); leaf(pl,cr,{part:'ciL4',d:5,side:1,a0:.6,size:pt('ciL4',46),on:[2.9,3.7],n:3,curl:.2,f:3.2,z:1});
  const S=(lean,H,dx,late)=>{ const st=stem(pl,{n:6,lenAt:[0,0,0,H*.55,H],lean,curve:-lean*.3,dx,w0:2.8,w1:2,f:1.7,kb:1.6e8,kink:.08,col:G});
    leaf(pl,st,{part:'ciL5',d:H*.36,side:lean<0?1:-1,a0:(lean<0?1:-1)*.8,size:pt('ciL5',36),on:[2.6+late,3.3+late],n:2,curl:.2}); leaf(pl,st,{part:'ciL5',d:H*.62,side:lean<0?-1:1,a0:(lean<0?-1:1)*.8,size:pt('ciL5',28),on:[2.9+late,3.6+late],n:2,curl:.2});
    [-.62,0,.62].forEach((a,k)=>{ const part=k===1?'ciF1':'ciF2', r=rachis(pl,st,{d:'tip',side:a<0?-1:1,a0:a,L:k===1?16:14,on:[2.9+late,3.5+late],w0:1.6,w1:1.3,col:G,f:4.2,z:k===1?1:-1});
      leaf(pl,r,{part,d:'tip',side:a<0?-1:1,a0:-a*.4,size:pt(part,k===1?26:21),on:[3.05+late+.06*k,3.7+late+.06*k],n:2,curl:0,f:4.6,z:k===1?1:-1,what:'Flowers'}); }); };
  S(.08,158,1,0); S(-.4,128,-5,.14); S(.48,116,5,.24);
  return pl; }
function oregano(){ const pl=newPlant('oregano','Oregano'), G=['#a08c60','#c6b68c','#72643e'], pair=mkPair(pl,1.05,.3); pl.stages=['young plant','settling in','leaves','bushy','in flower'];
  const P=[['orL1','orL2',24],['orL2','orL1',26],['orL4','orL1',24],['orL1','orL4',21],['orL3','orL3',17],['orL3','orL3',14]];
  const S=(lean,H,dx,late,n,early,flower)=>{ const st=stem(pl,{n:6,lenAt:late?[0,0,H*.3,H*.75,H]:[0,22,H*.5,H*.82,H],lean,curve:-lean*.3,dx,w0:3.4,w1:2.2,f:1.7,kb:1.6e8,kink:.08,col:G});
    for(let k=0;k<n;k++) pair(st,H*(.14+.14*k),P[k][0],P[k][1],P[k][2]*(late?.92:1),early&&k<2?[.5+.2*k,1.4+.2*k]:[1.05+late+.26*k,1.9+late+.26*k],{z:k<2?-1:1});
    leaf(pl,st,{part:'orTip',d:'tip',side:1,a0:0,size:pt('orTip',15),on:early?[.4,1.2]:[1.3+late,2.2+late],off:flower?[3.0+flower,3.4+flower]:null,n:2,curl:0,what:'Tip'});
    if(flower){ leaf(pl,st,{part:'orBud',d:'tip',side:1,a0:0,size:pt('orBud',16),on:[2.9+flower,3.4+flower],off:[3.5+flower,3.8+flower],n:2,curl:0,f:4.5,what:'Buds'}); leaf(pl,st,{part:flower>.25?'orF2':'orF1',d:'tip',side:1,a0:.03,size:pt(flower>.25?'orF2':'orF1',flower>.25?22:27),on:[3.5+flower,3.98+flower],n:2,curl:.05,f:4.2,what:'Flowers'}); }
    return st; };
  S(.02,138,0,0,6,true,.01); S(-.3,118,-5,.4,6,false,.1); S(.34,112,5,.5,5,false,.2); S(-.62,92,-9,.9,4,false,.3); S(.66,88,9,1.0,4); S(-.96,64,-13,1.3,3); S(.98,60,13,1.4,3);
  return pl; }
function chamomile(){ const pl=newPlant('chamomile','Chamomile'), thin={kb:1.5e8,kink:.1,col:['#8fb552','#bfd68a','#688a38']}; pl.stages=['seed','sprout','leaves','budding','in flower'];
  const fl=(st,late,sz,sideView)=>{ leaf(pl,st,{part:'kmBud',d:'tip',side:1,a0:0,size:pt('kmBud',14*sz),on:[2.2+late,2.8+late],off:[2.9+late,3.2+late],n:2,curl:0,f:4.5,what:'Bud'});
    leaf(pl,st,{part:'kmF3',d:'tip',side:1,a0:0,size:pt('kmF3',21*sz),on:[2.9+late,3.25+late],off:[3.3+late,3.6+late],n:2,curl:0,f:4.5,what:'Flower'});
    const part=sideView?'kmF1':'kmF2'; leaf(pl,st,{part,d:'tip',side:1,a0:0,size:pt(part,27*sz),on:[3.3+late,3.85+late],n:2,curl:0,f:4.2,what:'Flower'}); };
  const s0=stem(pl,Object.assign({},thin,{n:7,lenAt:[0,18,66,122,152],lean:.03,curve:-.06,w0:3.8,w1:2.4,f:1.5})); fl(s0,0,1.1,true);
  const b1=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:58,lenAt:[0,0,0,60,92],lean:-.55,curve:.34,w0:2.8,w1:2,f:1.8})); fl(b1,.1,1);
  const b2=stem(pl,Object.assign({},thin,{n:5,parent:s0,dAt:80,lenAt:[0,0,0,46,74],lean:.58,curve:-.36,w0:2.7,w1:2,f:1.9})); fl(b2,.16,.95);
  const b3=stem(pl,Object.assign({},thin,{n:4,parent:s0,dAt:108,lenAt:[0,0,0,26,46],lean:-.5,curve:.3,w0:2.4,w1:1.9,f:2})); fl(b3,.28,.86);
  const s1=stem(pl,Object.assign({},thin,{n:6,lenAt:[0,0,34,88,118],lean:-.4,curve:-.05,dx:-5,w0:3.2,w1:2.2,f:1.7})); fl(s1,.2,1,true);
  const s2=stem(pl,Object.assign({},thin,{n:6,lenAt:[0,0,28,80,106],lean:.44,curve:.05,dx:5,w0:3.2,w1:2.2,f:1.7})); fl(s2,.26,.95);
  const b4=stem(pl,Object.assign({},thin,{n:4,parent:s1,dAt:66,lenAt:[0,0,0,24,42],lean:.5,curve:-.3,w0:2.3,w1:1.8,f:2})); fl(b4,.36,.84);
  sprouts(pl,s0,[1.4,2.0]);
  const lf=(s,part,d,side,len,on,o)=>leaf(pl,s,Object.assign({part,d,side,a0:side*.85,size:pt(part,len),on,n:3,curl:.2,f:3.2},o));
  lf(s0,'kmL1',12,-1,46,[1.05,2.0],{z:-1}); lf(s0,'kmL2',22,1,46,[1.15,2.1],{z:-1}); lf(s0,'kmL1',40,-1,42,[1.5,2.4]); lf(s0,'kmL2',62,1,38,[1.8,2.7]); lf(s0,'kmL3',92,-1,30,[2.2,3.0]); lf(s0,'kmL3',120,1,24,[2.5,3.2]); lf(s0,'kmL4',138,-1,16,[2.8,3.4]);
  lf(s1,'kmL1',16,-1,40,[1.6,2.5],{z:-1}); lf(s1,'kmL2',40,1,34,[2.0,2.9]); lf(s1,'kmL3',84,-1,24,[2.6,3.3]); lf(s2,'kmL2',14,1,40,[1.7,2.6],{z:-1}); lf(s2,'kmL1',38,-1,34,[2.1,3.0]); lf(s2,'kmL3',70,1,24,[2.6,3.3]);
  lf(b1,'kmL3',30,-1,24,[2.8,3.4]); lf(b2,'kmL3',26,1,22,[2.9,3.5]); lf(b1,'kmL4',58,1,16,[3.0,3.6]);
  return pl; }
function bay(){ const pl=newPlant('bay','Bay'), G=['#9a8458','#c4b086','#6c5a38']; pl.stages=['young plant','settling in','leaves','bushy','ready'];
  const B=['byL1','byL2','byL3'];
  const S=(o,H,n,late,early)=>{ const st=stem(pl,Object.assign({n:6,w0:5,w1:2.8,f:1.6,kb:2.6e8,kink:.08,col:G},o));
    for(let j=0;j<n;j++){ const side=j%2?1:-1, part=B[j%3]; leaf(pl,st,{part,d:H*(.16+.78*j/n),side,a0:side*(.8-.02*j),size:pt(part,40-10*j/n),on:early&&j<3?[.4+.2*j,1.3+.2*j]:[1.05+late+.18*j,1.9+late+.18*j],n:2,curl:.16,f:3.6,z:j%2?-1:1}); }
    leaf(pl,st,{part:'byTip',d:'tip',side:1,a0:.05,size:pt('byTip',28),on:[(early?.4:1.3)+late,(early?1.2:2.2)+late],n:2,curl:.08,what:'Tip'}); return st; };
  const s0=S({lenAt:[0,34,96,146,178],lean:.02,curve:.03},178,11,0,true);
  const b1=S({parent:s0,dAt:70,lenAt:[0,0,20,58,84],lean:.62,curve:-.34,w0:3.4,w1:2.3,n:4},84,6,.8), b2=S({parent:s0,dAt:92,lenAt:[0,0,12,50,76],lean:-.64,curve:.36,w0:3.2,w1:2.2,n:4},76,6,1.0);
  const b3=S({parent:s0,dAt:120,lenAt:[0,0,0,36,58],lean:.56,curve:-.3,w0:2.8,w1:2,n:4},58,5,1.4), b4=S({parent:s0,dAt:136,lenAt:[0,0,0,28,48],lean:-.58,curve:.3,w0:2.6,w1:2,n:4},48,4,1.6);
  const L4=(st,d,side,on)=>leaf(pl,st,{part:'byL4',d,side,a0:side*.9,size:pt('byL4',24),on,n:2,curl:.16,f:3.6}); L4(s0,160,1,[2.7,3.4]); L4(s0,170,-1,[2.9,3.6]); L4(b1,78,1,[3.0,3.6]); L4(b2,70,-1,[3.1,3.7]);
  const fl=(st,d,side,late)=>{ leaf(pl,st,{part:'byBud',d,side,a0:side*1.2,size:pt('byBud',16),on:[2.5+late,3.0+late],off:[3.1+late,3.4+late],n:2,curl:.1,what:'Buds'}); leaf(pl,st,{part:'byFlower',d,side,a0:side*1.25,size:pt('byFlower',20),on:[3.1+late,3.5+late],off:[3.75+late,4.1+late],n:2,curl:.1,what:'Flowers'}); };
  fl(s0,150,1,0); fl(b1,60,1,.1); fl(b2,54,-1,.16); fl(s0,112,-1,.2);
  const fr=(st,d,side,out,len,late)=>addFruit(pl,st,{kit:FRUIT.bay,d,side,out,len,green:[3.2+late,3.7+late],ripe:[3.6+late,3.98+late]});
  fr(s0,148,1,8,13,0); fr(s0,110,-1,8,13,.06); fr(b1,58,1,8,12,.04); fr(b2,52,-1,8,12,.08);
  return pl; }
Object.assign(RECIPES,{iris,ranunculus,anemone,allium,lupin,snapdragon,fuchsia,morningglory,coneflower,calla,lilyvalley,chrysanthemum,zucchini,broccoli,cabbage,potato,greenbean,leek,raspberry,lemon,coriander,oregano,chamomile,bay});
function make(kind){ seedN=7+3*Object.keys(RECIPES).indexOf(kind)+(kind==='tomato'?-18:0); return finish(RECIPES[kind]()); }
function settle(pl,g,d){ pl.g=pl.gT=g; pl.dry=pl.dryT=d; for(const c of pl.chains){ c.om.fill(0); c.first=true; } update(pl); for(const c of pl.chains) c.th.set(c.rest); for(let i=0;i<240;i++) physics(pl,1/120,0,true); return pl; }

/* ---------- per frame: sizes from growth, then where everything is ---------- */
function update(pl){
  const g=pl.g, dry=pl.dry;
  for(const c of pl.chains){
    const ok=c.upd(c,g,dry) && !c.gone;
    if(c.parent){ const p=c.parent; c.vis=ok && p.vis && c.at<=Math.min(p.len,p.cutAt)+.5; } else c.vis=ok;
    c.seg=c.len/c.n;
    if(c.growBack){ c.cutAt+=90*q/60; if(c.cutAt>=c.len){ c.cutAt=1e9; c.growBack=false; if(c.head&&c.head.gone){c.head.gone=false;c.head.re=.05;} } }
  }
  pl.rise=pl.root?pl.root.up*q*ramp(g,pl.root.on[0],pl.root.on[1]):0;
  for(const h of pl.heads){ h.bA=ramp(g,h.bud[0],h.bud[1])*h.re; h.open=ramp(g,h.opn[0],h.opn[1]); h.R=h.kit.R*h.size*q*(.5+.5*h.bA)*(1-.05*dry);
    h.vis=h.chain.vis && !h.gone && h.bA>.03 && h.chain.cutAt>=h.chain.len; h.pay.d=h.chain.len; h.pay.m=h.vis?(26+70*h.open)*h.size*h.size*h.bA*(h.kit.mass||1):0; if(h.re<1) h.re=Math.min(1,h.re+.02); }
  for(const f of pl.fruits){ const c=f.branch, gA=c.gA||0, r=ramp(g,f.ripe[0],f.ripe[1]); f.rp=r; f.vis=c.vis && !f.gone && c.cutAt>=c.len;
    f.r=PARTS[f.body].half*f.bs*q*gA*(.62+.38*r)*(1-.07*dry); f.pay.d=c.len; f.pay.m=f.vis?.2*f.r*f.r*(f.kit.ball?1:.45):0; }
}
function fk(pl){
  for(const c of pl.chains){ if(!c.vis) continue; let x,y,a;
    if(c.parent){ const p=c.parent, f=clamp(c.at/p.seg,0,p.n-1e-4), i=Math.floor(f), u=f-i; x=lerp(p.px[i],p.px[i+1],u); y=lerp(p.py[i],p.py[i+1],u); a=p.ang[i]; }
    else { x=pl.x+(c.dx||0)*q; y=pl.y+2-pl.rise; a=0; }
    c.px[0]=x; c.py[0]=y; const s=c.seg;
    for(let i=0;i<c.n;i++){ a+=c.th[i]; c.ang[i]=a; x+=Math.sin(a)*s; y-=Math.cos(a)*s; c.px[i+1]=x; c.py[i+1]=y; }
  }
}
function pointAt(c,d,out){ const f=clamp(d/c.seg,0,c.n-1e-4), i=Math.floor(f), u=f-i; out[0]=lerp(c.px[i],c.px[i+1],u); out[1]=lerp(c.py[i],c.py[i+1],u); out[2]=c.ang[i]; return out; }
const _p=[0,0,0];
function masses(pl){
  const ch=pl.chains;
  for(let k=ch.length-1;k>=0;k--){ const c=ch[k]; if(!c.vis) continue;
    let M=0,Sx=0,Sy=0,S2=0,m=0,sx=0,sy=0,s2=0; const vis=Math.min(c.len,c.cutAt), s=c.seg;
    for(let i=c.n-1;i>=0;i--){ const d0=i*s, d1=Math.min(d0+s,vis), last=i===c.n-1;
      if(d1>d0){ const mm=c.mpl*(d1-d0), u=(d1-d0)/(2*s), x=lerp(c.px[i],c.px[i+1],u), y=lerp(c.py[i],c.py[i+1],u), r2=x*x+y*y; M+=mm;Sx+=mm*x;Sy+=mm*y;S2+=mm*r2; m+=mm;sx+=mm*x;sy+=mm*y;s2+=mm*r2; }
      for(const p of c.payload) if(p.m>0 && p.d>=d0 && (p.d<d0+s||last) && p.d<=vis+.5){ pointAt(c,p.d,_p); const x=_p[0]+(p.ox||0), y=_p[1]+(p.oy||0); M+=p.m;Sx+=p.m*x;Sy+=p.m*y;S2+=p.m*(x*x+y*y); }
      for(const b of c.beads){ const d=b.u*c.len; if(d>=d0 && (d<d0+s||last)){ pointAt(c,d,_p); M+=b.m;Sx+=b.m*_p[0];Sy+=b.m*_p[1];S2+=b.m*(_p[0]*_p[0]+_p[1]*_p[1]); } }
      for(const k2 of c.children) if(k2.vis && k2.at>=d0 && (k2.at<d0+s||last)){ M+=k2.aM[0];Sx+=k2.aSx[0];Sy+=k2.aSy[0];S2+=k2.aS2[0]; m+=k2.sM[0];sx+=k2.sSx[0];sy+=k2.sSy[0];s2+=k2.sS2[0]; }
      c.aM[i]=M;c.aSx[i]=Sx;c.aSy[i]=Sy;c.aS2[i]=S2; c.sM[i]=m;c.sSx[i]=sx;c.sSy[i]=sy;c.sS2[i]=s2;
    }
  }
}
let windT=0;
function physics(pl,dt,time,quiet){
  fk(pl); masses(pl);
  const tmin=clamp(lerp(1,interp4([1,.42,.15,.05,.03],pl.dry),pl.H.limp),.02,1), wind=(quiet||reduce)?0:(Math.sin(time*.9)+.6*Math.sin(time*2.3+1.7)+.4*Math.sin(time*4.1+.4))*26;
  for(const c of pl.chains){ if(!c.vis){ c.first=true; continue; }
    // how the point this chain grows from is being thrown about
    const bx=c.px[0], by=c.py[0];
    if(c.first||quiet){ c.bx0=bx; c.by0=by; c.bvx=c.bvy=c.bax=c.bay=0; c.first=false; }
    else { const vx=(bx-c.bx0)/dt, vy=(by-c.by0)/dt, ax=clamp((vx-c.bvx)/dt,-9000,9000), ay=clamp((vy-c.bvy)/dt,-9000,9000); c.bax+=(ax-c.bax)*.35; c.bay+=(ay-c.bay)*.35; c.bvx=vx; c.bvy=vy; c.bx0=bx; c.by0=by; }
    let abs=0; if(c.parent){ const p=c.parent; abs=p.acc[Math.min(p.n-1,Math.floor(c.at/p.seg))]||0; }
    const low=c.kind!=='stem'&&c.kind!=='branch'&&c.py[0]>pl.y-16*q-pl.rise;   // grows from the soil, so it can lie on it but not swing below it
    let Iref=0; const wmax=.8/dt, stemT=clamp(lerp(1,interp4([1,.6,.3,.15,.07],pl.dry),pl.H.stemLimp),.03,1);
    for(let i=0;i<c.n;i++){ const x=c.px[i], y=c.py[i], M=c.aM[i], r2=x*x+y*y;
      const Imin=c.mpl*c.seg*c.seg*c.seg*.33+.5;
      const I=Math.max(Imin,c.aS2[i]-2*(x*c.aSx[i]+y*c.aSy[i])+r2*M);
      if(i===0) Iref=c.kind==='leaf'?Math.max(Imin,c.mpl*c.len*c.len*c.len/3):I;
      const rx=c.aSx[i]-x*M, ry=c.aSy[i]-y*M, t=(i+.5)/c.n;
      let K;
      if(c.kind==='stem'){ const wd=lerp(c.w0,c.w1,t); K=c.kb*wd*wd*wd*wd/Math.max(8,c.seg)*lerp(1,stemT,Math.sqrt(t)); }   // a stalk: stiffness from its thickness
      else K=c.w*c.w*Iref*(1-.5*t)*lerp(1,tmin,c.soft);                                                                  // leaves and side stalks: tuned by how fast they bounce
      K=Math.min(K*c.kmul,I*wmax*wmax);
      const tau=GRAV*rx - (rx*c.bay-ry*c.bax) - ry*wind*(c.kind==='stem'?.5:1.6) + c.tx[i];
      const C=2*c.zeta*Math.sqrt(K*I)+c.drag*I;
      const al=(tau-K*(c.th[i]-c.rest[i])-C*c.om[i])/I-.55*abs;
      const th0=c.th[i]; c.om[i]=clamp(c.om[i]+al*dt,-40,40); c.th[i]+=c.om[i]*dt;
      if(low){ const base=c.ang[i]-th0, A=base+c.th[i]; if(A>1.5){ c.th[i]=1.5-base; if(c.om[i]>0) c.om[i]*=-.15; } else if(A<-1.5){ c.th[i]=-1.5-base; if(c.om[i]<0) c.om[i]*=-.15; } }
      const lo=c.rest[i]-c.lim, hi=c.rest[i]+c.lim; if(c.th[i]<lo){c.th[i]=lo;if(c.om[i]<0)c.om[i]*=-.2;} else if(c.th[i]>hi){c.th[i]=hi;if(c.om[i]>0)c.om[i]*=-.2;}
      abs+=al; c.acc[i]=clamp(abs,-400,400); c.I[i]=I; c.tx[i]=0;
    }
    // drops of water resting on a leaf roll downhill
    for(const b of c.beads){ pointAt(c,b.u*c.len,_p); b.v+=(-GRAV*Math.cos(_p[2])*.5-b.v*5)*dt; b.u+=b.v*dt/Math.max(8,c.len); b.age+=dt; }
    if(c.beads.length){ c.beads=c.beads.filter(b=>{ const end=Math.min(1,c.cutAt/c.len);
      if(b.u>=end){ pointAt(c,end*c.len,_p); drops.push({x:_p[0],y:_p[1],vx:Math.sin(_p[2])*30,vy:20,r:b.r,life:2,spent:true,skip:c}); return false; }
      if(b.u<=.03){ pl.water+=.01; return false; } return b.age<9; }); }
  }
  for(const h of pl.heads){ if(!h.vis) continue; const c=h.chain, a=c.acc[c.n-1]||0;
    for(const p of h.petals){ p.v+=(-260*p.o-16*p.v-a*.04*(1+p.st))*dt; p.o=clamp(p.o+p.v*dt,-.6,.6); p.lv+=(-300*p.lift-12*p.lv)*dt; p.lift=clamp(p.lift+p.lv*dt,-.25,.5); } }
  for(const f of pl.fruits){ if(!f.vis) continue; const c=f.branch, l=Math.max(6,f.r*1.1);
    f.pv+=(-(GRAV/l)*Math.sin(f.psi)*.5-12*f.pv-(c.bax+ (c.acc[c.n-1]||0)*c.len*Math.cos(c.ang[c.n-1]))*Math.cos(f.psi)/l*.22)*dt; f.pv=clamp(f.pv,-8,8); f.psi=clamp(f.psi+f.pv*dt,-1.05,1.05); }
}
function impulse(c,d,Jx,Jy){            // a knock at one point turns every joint between it and the root
  pointAt(c,d,_p); const X=_p[0], Y=_p[1]; let cc=c, dd=d, k=1;
  while(cc){ const n=Math.min(cc.n,Math.floor(dd/cc.seg)+1); for(let i=0;i<n;i++){ const rx=X-cc.px[i], ry=Y-cc.py[i]; cc.om[i]+=k*(rx*Jy-ry*Jx)/cc.I[i]; } dd=cc.at; cc=cc.parent; k*=.8; }
}
function shove(c,d,nx,ny,pen,k){        // something solid is in the way: bend the joints so this point moves out of it
  pointAt(c,d,_p); const X=_p[0], Y=_p[1], n=Math.min(c.n,Math.floor(d/c.seg)+1);
  if(c.kind==='stem') k*=clamp(d/(70*q),.12,1);   // a stalk hardly gives near the soil
  const cap=c.kind==='stem'?.02:.05, maxP=c.kind==='stem'?.3:1.1;
  for(let i=0;i<n;i++){ const rx=X-c.px[i], ry=Y-c.py[i], rr=rx*rx+ry*ry+(c.kind==='stem'?900:120), dev=c.th[i]-c.rest[i]; let dth=clamp((rx*ny-ry*nx)*pen/rr*k/n*1.6,-cap,cap); if(dth*dev>0) dth*=Math.max(0,1-Math.abs(dev)/maxP);   // past a point the stalk slips round the finger
    c.th[i]+=dth; c.om[i]+=dth*(c.kind==='stem'?3:10); }
  if(c.parent && k>.1) shove(c.parent,c.at,nx,ny,pen,k*.3);
}

/* ---------- display list ---------- */
function smooth(c,d0,d1,m){             // m samples of x, y, angle along a chain, with the corners rounded off
  const T=new Float32Array(m*3), s=c.seg, A=d=>{ const f=d/s-.5, i=Math.floor(f); if(i<0) return c.ang[0]; if(i>=c.n-1) return c.ang[c.n-1]; return lerp(c.ang[i],c.ang[i+1],f-i); };
  pointAt(c,d0,_p); let x=_p[0], y=_p[1]; const ds=(d1-d0)/(m-1);
  for(let k=0;k<m;k++){ const a=A(d0+ds*k); T[k*3]=x; T[k*3+1]=y; T[k*3+2]=a; const a2=A(d0+ds*(k+.5)); x+=Math.sin(a2)*ds; y-=Math.cos(a2)*ds; }
  return T;
}
function pose(pl){
  const items=[], dry=pl.dry, back=[], tubes=[], thin=[], front=[];
  for(const c of pl.chains){ if(!c.vis) continue; const vis=Math.min(c.len,c.cutAt);
    if(c.kind==='leaf'){ const P=PARTS[c.part], tab=smooth(c,0,c.len,13); tab.len=c.len; let bend=0; for(let i=1;i<c.n;i++) bend+=Math.abs(c.th[i]);
      const cap=Math.max(3,dry), ld=c.age===undefined?dry:Math.min(cap,dry+c.age*pl.H.ageK*Math.min(1,dry));
      const it={t:'bent',part:c.part,tab,sc:c.sc,flip:c.flip,u0:0,u1:Math.min(1,c.cutAt/c.len),dry:ld,tipDry:pl.H.tip&&c.age!==undefined&&c.len>40*q?Math.min(cap,ld+pl.H.tip*Math.min(1,dry)):0,chain:c,len:c.len,bend};
      if(dry>c.dropAt){ if(!c.fell&&!pl.silent&&c.amt>.5) addBody([Object.assign({},it,{bend:1})],{light:true,vy:8,vx:(rnd()-.5)*24,w:(rnd()-.5)*2}); c.fell=true; continue; }
      if(c.fell){ c.fell=false; c.re=.05; continue; }
      (c.z<0?back:front).push(it); }
    else { const m=c.kind==='stem'?22:8, it={t:'tube',col:c.col,s:smooth(c,0,vis,m),m,w0:c.w0*q,w1:lerp(c.w0,c.w1,vis/c.len)*q,dry,chain:c,cutEnd:c.cutAt<c.len,seed:c.seed,vis}; (c.kind==='stem'?tubes:thin).push(it); }
  }
  if(pl.root){ const R=pl.root, up=pl.rise; if(up>.5) items.push({t:'root',part:R.part,x:pl.x,y:pl.y+3-up,rot:0,sx:R.len*q/PARTS[R.part].L,sy:R.len*q/PARTS[R.part].L,dry,ox:-(PARTS[R.part].box[0]+PARTS[R.part].box[2])/2,floor:pl.y+3,chain:pl.chains[0]}); }
  items.push(...back,...thin,...tubes,...front);
  for(const f of pl.fruits){ if(!f.vis) continue; const c=f.branch, K=f.kit, B=PARTS[f.body], x=c.px[c.n], y=c.py[c.n]; f.x=x; f.y=y; const bs=f.r/B.half, bw=(B.box[2]-B.box[0])/2*bs, bh=B.L*bs;
    const sx=-Math.sin(f.psi), sy=Math.cos(f.psi), Cp=f.cap&&PARTS[f.cap], cs=Cp?bw*K.capW/Cp.half:0, st=Cp?Cp.L*cs*K.capK:0, mid=K.ball?f.r*.9:bh*.5; f.hr=K.ball?f.r:(bw+bh*.5)*.5; f.cx=x+sx*(st+mid); f.cy=y+sy*(st+mid);
    items.push({t:'rigid',part:f.body,body:true,x:x+sx*st,y:y+sy*st,rot:f.psi,sx:bs,sy:bs*(1-.1*clamp(dry-1.5,0,1)-.2*clamp(dry-3,0,1)),dry,ripe:f.rp,raw:K.raw,ox:-(B.box[0]+B.box[2])/2,fruit:f,chain:c});
    if(Cp) items.push({t:'rigid',part:f.cap,x,y,rot:f.psi,sx:cs,sy:cs,dry,ox:K.ball?-(Cp.box[0]+Cp.box[2])/2:0,fruit:f,chain:c}); }
  for(const h of pl.heads){ if(!h.vis) continue; const c=h.chain, K=h.kit, tx=c.px[c.n], ty=c.py[c.n], ax=c.ang[c.n-1]+h.tilt*h.open, R=h.R, op=h.open;
    const cx=tx+Math.sin(ax)*R*K.lift*op, cy=ty-Math.cos(ax)*R*K.lift*op; h.x=cx+Math.sin(ax)*R*(K.hit||0); h.y=cy-Math.cos(ax)*R*(K.hit||0); h.rot=ax; h.cr=R*(.5+.5*op)*(K.hit?.8:1);
    const droop=interp4([0,.1,.42,.78],dry), limp=1-.1*dry, hi=[], lo=[], sep=[];
    for(const s of h.sepals){ const a=lerp(s.a,s.out,ramp(op,.1,.75)), sl=R*lerp(.66,.40,op)*(K.sepL||1)/PARTS[s.part].L;
      sep.push({t:'rigid',part:s.part,x:tx-Math.sin(ax)*R*.04,y:ty+Math.cos(ax)*R*.04,rot:ax+a,sx:sl*lerp(1,.8,op),sy:sl,dry,head:h,chain:c}); }
    for(const p of h.petals){ p.vis=!p.gone; if(dry>p.dropAt && !p.gone){ p.gone=true; if(op>.5 && !pl.silent) shed(h,p,ax,R,cx,cy); } else if(dry<p.dropAt-.25 && p.gone){ p.gone=false; } if(p.gone) continue;
      const o=ramp(op,p.st*.34,p.st*.34+.66); let a=lerp(p.phi*.11,p.phi,o)+p.o*(K.jit||1); let wa=ax+a;
      let fold=1; if(droop>0){ let dd=Math.PI-wa; dd=Math.atan2(Math.sin(dd),Math.cos(dd)); fold=1-droop*.5*o*Math.max(0,Math.cos(wa)); wa+=dd*droop*.4*o; }
      const len=R*lerp(.58,1,o)*p.len*(1-p.lift)*limp*fold*K.plen, r0=R*lerp(.03,K.r0,o), P=PARTS[p.part], sy=len/P.L, sx=R*K.pw*p.wd/P.half;
      p.tx=cx+Math.sin(wa)*(r0+len*.7); p.ty=cy-Math.cos(wa)*(r0+len*.7);
      (p.z?hi:lo).push({t:'rigid',part:p.part,x:cx+Math.sin(wa)*r0,y:cy-Math.cos(wa)*r0,rot:wa,sx:sx*lerp(.7,1,o)*p.flip*(1+p.lift*.3),sy,dry,ripe:K.bud?ramp(op,.05,.7):undefined,raw:K.bud,head:h,petal:p,chain:c}); }
    const cup={t:'cup',x:tx,y:ty,r:Math.max(2.2,R*.16),dry,head:h,chain:c};
    if(op<.45) items.push(cup,...lo,...hi,...sep); else { items.push(...sep,cup,...lo,...hi); if(K.cen){ const cs=R*K.cenR*lerp(.25,1,ramp(op,.25,.9))/PARTS[K.cen].half; items.push({t:'rigid',part:K.cen,x:cx,y:cy,rot:ax,sx:cs,sy:cs,dry,head:h,chain:c}); }
      if(K.pod){ const pk=ramp(dry,1.9,2.9); if(pk>.02){ const ps=R*K.podL*(.35+.65*pk)/PARTS[K.pod].L; items.push({t:'rigid',part:K.pod,x:tx,y:ty,rot:ax,sx:ps,sy:ps,dry:Math.max(0,dry-2.2),head:h,chain:c}); } } }   // a poppy that has lost its petals leaves a seed pod
  }
  pl.items=items; return items;
}

/* ---------- drawing ---------- */
function drawTube(it){
  const s=it.s, m=it.m, L=[], R=[], Li=[], Ri=[], ink=clamp(it.w0*.24,1.25,1.8);
  for(let k=0;k<m;k++){ const t=k/(m-1), w=lerp(it.w0,it.w1,t)*(1+.1*(hash(k+it.seed)-.5)), x=s[k*3], y=s[k*3+1], a=s[k*3+2], nx=Math.cos(a), ny=Math.sin(a), hw=w/2, hi=Math.max(.4,hw-ink*(1+.3*(hash(k*3.1+it.seed)-.5)));
    L.push(x-nx*hw,y-ny*hw); R.push(x+nx*hw,y+ny*hw); Li.push(x-nx*hi,y-ny*hi); Ri.push(x+nx*hi,y+ny*hi); }
  const poly=(A,B)=>{ ctx.beginPath(); ctx.moveTo(A[0],A[1]); for(let k=2;k<A.length;k+=2) ctx.lineTo(A[k],A[k+1]); for(let k=B.length-2;k>=0;k-=2) ctx.lineTo(B[k],B[k+1]); ctx.closePath(); };
  poly(L,R); ctx.fillStyle=INK; ctx.fill();
  const TC=it.col||TUBE; poly(Li,Ri); ctx.fillStyle=col(TC[0],it.dry); ctx.fill();
  const strip=(f0,f1,c,al)=>{ ctx.beginPath(); for(let k=0;k<m;k++){ const x=lerp(Li[k*2],Ri[k*2],f0), y=lerp(Li[k*2+1],Ri[k*2+1],f0); k?ctx.lineTo(x,y):ctx.moveTo(x,y); } for(let k=m-1;k>=0;k--) ctx.lineTo(lerp(Li[k*2],Ri[k*2],f1),lerp(Li[k*2+1],Ri[k*2+1],f1)); ctx.closePath(); ctx.globalAlpha=al; ctx.fillStyle=col(c,it.dry); ctx.fill(); ctx.globalAlpha=1; };
  strip(.08,.42,TC[1],.85); strip(.74,1,TC[2],.6);
  if(it.cutEnd){ const k=m-1, x=s[k*3], y=s[k*3+1], a=s[k*3+2], hw=it.w1/2; ctx.beginPath(); ctx.ellipse(x,y,hw,hw*.5,a,0,TAU); ctx.fillStyle=INK; ctx.fill(); ctx.beginPath(); ctx.ellipse(x,y,Math.max(.5,hw-ink*.9),Math.max(.3,hw*.5-ink*.7),a,0,TAU); ctx.fillStyle=col('#e3e9a8',it.dry); ctx.fill(); }
}
const TUBE=['#8ea83a','#b9c95c','#6c8a2a'];
const _w=[0,0];
function warp(tab,sc,flip,X,Y,out){ const n=12,u=clamp((-Y*sc)/(tab.len||1),-.2,1.2)*n; let i=Math.floor(u); if(i<0)i=0; if(i>n-1)i=n-1; const f=u-i,o=i*3;
  const x=tab[o]+(tab[o+3]-tab[o])*f, y=tab[o+1]+(tab[o+4]-tab[o+1])*f, th=tab[o+2]+(tab[o+5]-tab[o+2])*f, lat=X*sc*flip; out[0]=x+Math.cos(th)*lat; out[1]=y+Math.sin(th)*lat; }
function bentPath(it,layer){ const P=new Path2D(),tab=it.tab,sc=it.sc,fl=it.flip;
  for(const s of layer.p){ warp(tab,sc,fl,s[0],s[1],_w); P.moveTo(_w[0],_w[1]);
    for(let k=2;k<s.length;k+=6){ warp(tab,sc,fl,s[k],s[k+1],_w); const a=_w[0],b=_w[1]; warp(tab,sc,fl,s[k+2],s[k+3],_w); const c=_w[0],d=_w[1]; warp(tab,sc,fl,s[k+4],s[k+5],_w); P.bezierCurveTo(a,b,c,d,_w[0],_w[1]); } P.closePath(); }
  return P; }
function bandPath(it,u0,u1){ const part=PARTS[it.part],hw=part.half*1.3,P=new Path2D(),m=10,tab=it.tab;
  for(let i=0;i<=m;i++){const u=lerp(u0,u1,i/m); warp(tab,it.sc,it.flip,-hw,-u*part.L,_w); i?P.lineTo(_w[0],_w[1]):P.moveTo(_w[0],_w[1]);}
  for(let i=m;i>=0;i--){const u=lerp(u0,u1,i/m); warp(tab,it.sc,it.flip,hw,-u*part.L,_w); P.lineTo(_w[0],_w[1]);} P.closePath(); return P; }
function drawBent(it){ if(it.tipDry>it.dry+.2 && it.u0<=0 && it.u1>=1){ const d0=it.dry, d1=it.tipDry;
    for(const b of [[-.25,.38,d0],[.38,.68,(d0+d1)/2],[.68,1.25,d1]]){ ctx.save(); ctx.clip(bandPath(it,b[0],b[1])); drawBent1(Object.assign({},it,{dry:b[2],tipDry:0,bend:1})); ctx.restore(); } return; }
  drawBent1(it); }
function drawBent1(it){
  const part=PARTS[it.part],clip=it.u0>0||it.u1<1;
  if(!clip && it.bend<(it.len<34?.3:.04)){ ctx.save(); ctx.translate(it.tab[0],it.tab[1]); ctx.rotate(Math.atan2(it.tab[36]-it.tab[0],it.tab[1]-it.tab[37])); ctx.scale(it.sc*it.flip,it.sc); part.layers.forEach((l,i)=>{ctx.fillStyle=l.ink?INK:col(l.f,it.dry); ctx.fill(part.paths[i],'evenodd');}); ctx.restore(); return; }
  if(clip){ctx.save();ctx.clip(bandPath(it,it.u0>0?it.u0:-.25,it.u1<1?it.u1:1.25));}
  let sil=null; part.layers.forEach((l,i)=>{const P=bentPath(it,l); if(i===0)sil=P; ctx.fillStyle=l.ink?INK:col(l.f,it.dry); ctx.fill(P,'evenodd');});
  if(clip){ ctx.clip(sil); ctx.strokeStyle=INK; ctx.lineWidth=Math.max(1.4,5.5*it.sc*(part.L>350?1.8:1)); ctx.beginPath();
    for(const u of [it.u0>0?it.u0:null,it.u1<1?it.u1:null]) if(u!==null){ warp(it.tab,it.sc,it.flip,-part.half*1.3,-u*part.L,_w); ctx.moveTo(_w[0],_w[1]); warp(it.tab,it.sc,it.flip,part.half*1.3,-u*part.L,_w); ctx.lineTo(_w[0],_w[1]); }
    ctx.stroke(); ctx.restore(); }
}
function drawRigid(it){ const part=PARTS[it.part]; ctx.save(); ctx.translate(it.x,it.y); ctx.rotate(it.rot); ctx.scale(it.sx,it.sy); if(it.ox) ctx.translate(it.ox,0);
  part.layers.forEach((l,i)=>{ctx.fillStyle=l.ink?INK:col(l.f,it.dry,it.ripe,it.raw); ctx.fill(part.paths[i],'evenodd');}); ctx.restore(); }
function drawItems(items){ for(const it of items){ if(it.t==='tube')drawTube(it); else if(it.t==='root'){ ctx.save(); ctx.beginPath(); ctx.rect(it.x-80,it.floor-200,160,200); ctx.clip(); drawRigid(it); ctx.restore(); } else if(it.t==='bent')drawBent(it); else if(it.t==='cup'){ ctx.beginPath();ctx.arc(it.x,it.y,it.r+1.3,0,TAU);ctx.fillStyle=INK;ctx.fill();ctx.beginPath();ctx.arc(it.x,it.y,it.r,0,TAU);ctx.fillStyle=col('#8ea83a',it.dry);ctx.fill(); } else drawRigid(it);} }
function drawBeads(pl){ for(const c of pl.chains){ if(!c.vis||!c.beads.length) continue; for(const b of c.beads){ pointAt(c,b.u*c.len,_p); const x=_p[0]+Math.cos(_p[2])*b.off, y=_p[1]+Math.sin(_p[2])*b.off;
    ctx.beginPath(); ctx.ellipse(x,y,b.r*1.25,b.r,_p[2]+1.57,0,TAU); ctx.fillStyle='rgba(176,220,244,.92)'; ctx.fill(); ctx.lineWidth=.9; ctx.strokeStyle='#31617f'; ctx.stroke();
    ctx.beginPath(); ctx.arc(x-b.r*.35,y-b.r*.35,b.r*.3,0,TAU); ctx.fillStyle='#fff'; ctx.fill(); } } }
function drawSoil(pl){ if(pl.g<.25) return; const k=q*ramp(pl.g,.25,1.4); for(let i=0;i<7;i++){ const x=pl.x+(hash(i+pl.x)-.5)*30*k, y=pl.y+1+hash(i*2.3)*4, r=(2.2+hash(i*5.1)*2.6)*k;
    ctx.beginPath(); ctx.ellipse(x,y,r*1.4,r,0,0,TAU); ctx.fillStyle=i%3?'#3a2a20':'#5b4030'; ctx.fill(); } }

/* ---------- the shelf, and pots that sit on it ---------- */
function glow(x,y,rx,ry,a,c){ if(rx<=0||ry<=0) return; c=c||'58,30,12'; ctx.save(); ctx.translate(x,y); ctx.scale(1,ry/rx); const g=ctx.createRadialGradient(0,0,0,0,0,rx);
  g.addColorStop(0,'rgba('+c+','+a+')'); g.addColorStop(.55,'rgba('+c+','+a*.6+')'); g.addColorStop(1,'rgba('+c+',0)'); ctx.fillStyle=g; ctx.beginPath(); ctx.arc(0,0,rx,0,TAU); ctx.fill(); ctx.restore(); }
function drawShelf(x,y,w,xs,pw,img){     // light comes from the upper left, so every shadow falls down and to the right
  const h=w*170/1498, back=y+h*.085, front=y+h*.59, surf=y+h*.335, pk=img||IMG.plank2;
  const g=ctx.createLinearGradient(0,y+h*.92,0,y+h*.92+w*.05); g.addColorStop(0,'rgba(74,50,30,.22)'); g.addColorStop(1,'rgba(74,50,30,0)'); ctx.fillStyle=g; ctx.fillRect(x+w*.025,y+h*.92,w*.97,w*.05);   // the board on the wall
  for(const px of xs) glow(px+pw*.2,surf-pw*.52,pw*.56,pw*.64,.11,'74,50,30');                                              // each pot on the wall
  if(pk.complete&&pk.naturalWidth) ctx.drawImage(pk,x,y,w,h);
  ctx.save(); ctx.beginPath(); ctx.moveTo(x+w*.03,back); ctx.lineTo(x+w*.97,back); ctx.lineTo(x+w,front); ctx.lineTo(x,front); ctx.closePath(); ctx.clip();
  for(const px of xs){ glow(px+pw*.34,surf+pw*.03,pw*.7,pw*.12,.3); glow(px+pw*.05,surf+pw*.04,pw*.5,pw*.1,.55); }                 // each pot on the board: a long soft one, and a dark one where the saucer touches
  ctx.restore(); return surf; }
function drawPot(x,surf,pw,dry,wet){ const ph=pw*397/374, py=surf-ph*348/397, sy=py+ph*68/397, im=IMG.pot2; if(!(im.complete&&im.naturalWidth)) return sy;
  ctx.drawImage(im,x-pw/2,py,pw,ph);
  const soil=(a,c)=>{ ctx.globalAlpha=a; ctx.fillStyle=c; ctx.beginPath(); ctx.ellipse(x,sy,pw*.368,ph*.064,0,0,TAU); ctx.fill(); ctx.globalAlpha=1; }, dd=clamp(dry/2.4-wet,0,1);
  if(dd>.01) soil(dd*.5,'#c9a67c'); if(wet>.02) soil(wet*.4,'#22140d'); return sy; }
function drawStart(pl){ const S=pl.start; if(!S) return; const a=1-(S.keep?ramp(pl.g,.8,1.35):ramp(pl.g,.5,.95)); if(a<.02) return;     // the seed, bulb or young plant, sinking into the soil
  const P=PARTS[S.part], h=S.size*q, sc=h/(P.box[3]-P.box[1]), down=h*(S.nest+(S.sink-S.nest)*ramp(pl.g,.1,.7));
  ctx.save(); ctx.beginPath(); ctx.rect(pl.x-70,pl.y-140,140,142.5); ctx.clip(); ctx.globalAlpha=a; ctx.translate(pl.x,pl.y+2.5-h/2+down); ctx.scale(sc,sc);
  P.layers.forEach((l,i)=>{ ctx.fillStyle=l.ink?INK:l.f; ctx.fill(P.paths[i],'evenodd'); }); ctx.restore(); }
function drawCane(pl){ const C=pl.cane; if(!C) return; const k=ramp(pl.g,C.on[0],C.on[1]); if(k<.02) return;       // something for the pea to climb
  const x0=pl.x+C.dx*q, y0=pl.y+2, h=C.h*q*k, x1=x0+h*(C.lean||0), y1=y0-h, w=3.6*q;
  ctx.lineCap='round'; ctx.strokeStyle=INK; ctx.lineWidth=w+2.4; ctx.beginPath(); ctx.moveTo(x0,y0); ctx.lineTo(x1,y1); ctx.stroke(); ctx.strokeStyle=col('#d8b968',0); ctx.lineWidth=w; ctx.stroke();
  ctx.strokeStyle='#f0dc9c'; ctx.lineWidth=w*.3; ctx.beginPath(); ctx.moveTo(x0-w*.2,y0); ctx.lineTo(x1-w*.2,y1); ctx.stroke();
  ctx.strokeStyle='#8a6a2c'; ctx.lineWidth=1.1; for(let d=34*q;d<h-6;d+=46*q){ const x=x0+d*(C.lean||0), y=y0-d; ctx.beginPath(); ctx.moveTo(x-w*.5,y); ctx.lineTo(x+w*.5,y); ctx.stroke(); } ctx.lineCap='butt'; }

/* ---------- loose pieces ---------- */
let frags=[],drops=[],fx=[];
function ptsOf(items){ const P=[]; for(const it of items){ if(it.t==='tube'){ for(let k=0;k<it.m;k+=3) P.push(it.s[k*3],it.s[k*3+1]); P.push(it.s[(it.m-1)*3],it.s[(it.m-1)*3+1]); }
    else if(it.t==='bent'){ for(let k=Math.round(it.u0*12);k<=Math.round(it.u1*12);k+=3) P.push(it.tab[k*3],it.tab[k*3+1]); }
    else if(it.petal){ P.push(it.petal.tx,it.petal.ty); } else if(it.body){ const f=it.fruit; for(let a=0;a<6;a++) P.push(f.cx+Math.cos(a*1.047)*f.hr,f.cy+Math.sin(a*1.047)*f.hr); } } return P; }
function addBody(items,o){            // a cut piece becomes one stiff body that falls, tumbles and lands on what sticks out
  const P=ptsOf(items); if(P.length<2) return; let cx=0,cy=0; for(let i=0;i<P.length;i+=2){cx+=P[i];cy+=P[i+1];} cx/=P.length/2; cy/=P.length/2;
  if(o.centre){ cx=o.centre[0]; cy=o.centre[1]; }
  let I=0; const L=[]; for(let i=0;i<P.length;i+=2){ const x=P[i]-cx,y=P[i+1]-cy; L.push(x,y); I+=x*x+y*y; } I=I/(P.length/2)+20; let span=0; for(let i=0;i<L.length;i+=2) span=Math.max(span,Math.hypot(L[i],L[i+1])); span*=2;
  frags.push(Object.assign({items,cx0:cx,cy0:cy,x:cx,y:cy,a:0,vx:0,vy:-30,w:0,I,L,span,light:false,ball:0,rest:0,alpha:1,age:0,calm:0,ph:rnd()*6},o)); }
function stepFrags(dt){ const gy=plankTop+3;
  for(const f of frags){ f.age+=dt; if(f.rest>0){ f.rest+=dt; if(f.rest>1.3) f.alpha=Math.max(0,1-(f.rest-1.3)/.5); continue; }
    if(f.light){ // thin things: air pushes hard on the flat side, so they slip sideways and rock
      const tx=Math.cos(f.a), ty=Math.sin(f.a), vt=f.vx*tx+f.vy*ty, vn=-f.vx*ty+f.vy*tx;
      f.vx+=(-1.1*vt*tx+7.5*vn*ty)*dt; f.vy+=(GRAV*.42-1.1*vt*ty-7.5*vn*tx)*dt; f.w+=(-2.6*f.w+.055*vt*vn+Math.sin(f.age*5+f.ph)*1.2)*dt;
    } else { f.vy+=GRAV*dt; f.vx*=1-.4*dt; f.w*=1-.5*dt; }
    f.x+=f.vx*dt; f.y+=f.vy*dt; f.a+=f.w*dt;
    if(f.ball){ // a tomato: bounces a little, then rolls
      if(f.y+f.ball>gy){ f.y=gy-f.ball; if(f.vy>0){ if(f.vy>160) haptic('soft'); f.vy=f.vy>70?-.36*f.vy:0; } f.vx*=1-1.6*dt; f.w+=(f.vx/f.ball-f.w)*Math.min(1,dt*14);
        f.calm=Math.abs(f.vx)<7&&f.vy===0?f.calm+dt:0; if(f.calm>.3) f.rest=.001; }
    } else {
      const c=Math.cos(f.a), s=Math.sin(f.a); let deep=0, bx=0, by=0;
      let lo=1e9, hi=-1e9; for(let i=0;i<f.L.length;i+=2){ const rx=f.L[i]*c-f.L[i+1]*s, ry=f.L[i]*s+f.L[i+1]*c, d=f.y+ry-gy; if(d>-4){ if(rx<lo)lo=rx; if(rx>hi)hi=rx; } if(d>deep){ deep=d; bx=rx; by=ry; } }
      if(deep>0){ f.y-=deep; const vpx=f.vx-f.w*by, vpy=f.vy+f.w*bx;     // only the lowest point pushes back
        if(vpy>0){ const e=f.light?0:.12, jn=-(1+e)*vpy/(1+bx*bx/f.I); f.vy+=jn; f.w+=bx*jn/f.I;
          const jt=clamp(-vpx/(1+by*by/f.I),-.7*Math.abs(jn),.7*Math.abs(jn)); f.vx+=jt; f.w+=-by*jt/f.I; if(jn<-170&&!f.light) haptic('soft'); }
        f.vx*=1-6*dt; f.w*=1-2.2*dt; if(f.light){ f.vx*=.8; f.w*=.8; }
        const flat=hi-lo>f.span*.3||f.light||f.age>4.5, sp=Math.abs(f.vx)+Math.abs(f.vy)+Math.abs(f.w)*24; f.calm=sp<60&&flat?f.calm+dt:0; if(f.calm>.25||f.light&&f.calm>.05) f.rest=.001; }
    }
    if(f.x<-80||f.x>W+80||f.age>7) f.alpha=0;
  }
  frags=frags.filter(f=>f.alpha>0);
}
function drawFrags(){ for(const f of frags){ ctx.save(); ctx.globalAlpha=f.alpha; ctx.translate(f.x,f.y); ctx.rotate(f.a); ctx.translate(-f.cx0,-f.cy0); drawItems(f.items); ctx.restore(); } }
function shed(h,p,ax,R,cx,cy){ const K=h.kit, wa=ax+p.phi, P=PARTS[p.part], sy=R*p.len*K.plen/P.L; addBody([{t:'rigid',part:p.part,x:cx+Math.sin(wa)*R*K.r0,y:cy-Math.cos(wa)*R*K.r0,rot:wa,sx:R*K.pw*p.wd/P.half*p.flip,sy,dry:2.4,petal:{tx:cx+Math.sin(wa)*R*.8,ty:cy-Math.cos(wa)*R*.8}},{t:'rigid',part:p.part,x:cx,y:cy,rot:0,sx:0,sy:0,dry:0,petal:{tx:cx+Math.sin(wa)*R*.3,ty:cy-Math.cos(wa)*R*.3}}],{light:true,vy:10,vx:(rnd()-.5)*30}); }

/* ---------- water ---------- */
const distSeg=(px,py,ax,ay,bx,by)=>{const vx=bx-ax,vy=by-ay,l=vx*vx+vy*vy||1,t=clamp(((px-ax)*vx+(py-ay)*vy)/l,0,1),dx=px-ax-vx*t,dy=py-ay-vy*t;return [Math.sqrt(dx*dx+dy*dy),t];};
function nearTab(tab,px,py){let best=1e9,bu=0;for(let i=0;i<12;i++){const r=distSeg(px,py,tab[i*3],tab[i*3+1],tab[i*3+3],tab[i*3+4]);if(r[0]<best){best=r[0];bu=(i+r[1])/12;}}return [best,bu];}
function nearS(s,m,px,py){let best=1e9,bk=0;for(let k=0;k<m-1;k++){const r=distSeg(px,py,s[k*3],s[k*3+1],s[k*3+3],s[k*3+4]);if(r[0]<best){best=r[0];bk=(k+r[1])/(m-1);}}return [best,bk];}
let patterT=0;
function splash(d,n,nx,ny){ for(let i=0;i<n;i++){ const sp=70+rnd()*110, a=(rnd()-.5)*1.9; drops.push({x:d.x,y:d.y-1,vx:(nx*Math.cos(a)-ny*Math.sin(a))*sp+d.vx*.15,vy:(nx*Math.sin(a)+ny*Math.cos(a))*sp,r:Math.min(1.5,d.r*.5),life:1.3,spent:true}); } }
function stepDrops(dt,time){
  for(const d of drops){ d.vy+=GRAV*dt; d.x+=d.vx*dt; d.y+=d.vy*dt; d.life-=dt; if(d.done) continue;
    for(const pl of plants){ if(Math.abs(d.x-pl.x)>potW*1.4) continue;
      if(!d.spent) for(const it of pl.items){
        if(it.t==='bent'){ const P=PARTS[it.part], r=nearTab(it.tab,d.x,d.y); if(r[0]<P.half*it.sc*.6 && r[1]<it.u1 && r[1]>.08){ const c=it.chain, lm=c.mpl*c.len;
            impulse(c,r[1]*c.len,d.vx*lm*.05,d.vy*lm*.085*(d.r/3));
            if(c.beads.length<3 && rnd()<.6){ c.beads.push({u:r[1],v:0,m:lm*.3,r:1.5+rnd()*.9,off:(rnd()-.5)*P.half*it.sc*.5,age:0}); splash(d,1,0,-1); } else splash(d,2+(rnd()<.4?1:0),-Math.cos(it.tab[2]),-Math.abs(Math.sin(it.tab[2]))-.3);
            d.done=true; d.life=0; if(time-patterT>.07){patterT=time;haptic('patter');} break; } }
        else if(it.petal && it.head.open>.4){ const h=it.head, dx=d.x-h.x, dy=d.y-h.y; if(dx*dx+dy*dy<h.cr*h.cr*.85){ let best=null,bd=1e9; for(const p of h.petals){ if(p.gone) continue; const e=(p.tx-d.x)**2+(p.ty-d.y)**2; if(e<bd){bd=e;best=p;} }
            if(best){ best.lv+=5.5; best.v+=(rnd()-.5)*6; for(const p of h.petals){ const e=(p.tx-d.x)**2+(p.ty-d.y)**2; if(p!==best && e<bd+h.R*h.R*.5) p.lv+=2; } }
            impulse(h.chain,h.chain.len,d.vx*h.pay.m*.03,d.vy*h.pay.m*.04); splash(d,2,dx>0?.6:-.6,-.8); d.done=true; d.life=0; if(time-patterT>.07){patterT=time;haptic('patter');} break; } }
        else if(it.body){ const f=it.fruit, dx=d.x-f.cx, dy=d.y-f.cy; if(dx*dx+dy*dy<f.hr*f.hr){ f.pv+=(dx>0?1:-1)*1.4; impulse(f.branch,f.branch.len,0,d.vy*f.pay.m*.03); const l=Math.hypot(dx,dy)||1; splash(d,2,dx/l,dy/l-.4); d.done=true; d.life=0; break; } }
      }
      if(d.done) break;
      if(d.y>pl.y-2 && Math.abs(d.x-pl.x)<potW*.36){ d.done=true; d.life=0; pl.wet=Math.min(1,pl.wet+.05); pl.water+=d.r*.012;
        if(d.r>1.6) for(let i=0;i<2;i++) fx.push({x:d.x,y:pl.y,vx:(rnd()-.5)*90,vy:-60-rnd()*70,life:.32,r:1.1+rnd()*.6,c:rnd()<.5?'#6b4a36':'#a9d6ee'}); if(time-patterT>.07){patterT=time;haptic('patter');} break; }
    }
    if(!d.done && d.y>plankTop+3){ d.done=true; d.life=0; fx.push({x:d.x,y:plankTop+2,vx:(rnd()-.5)*80,vy:-60,life:.25,r:1.2,c:'#9cc9e6'}); }
  }
  drops=drops.filter(d=>d.life>0); for(const p of fx){p.vy+=900*dt;p.x+=p.vx*dt;p.y+=p.vy*dt;p.life-=dt;} fx=fx.filter(p=>p.life>0);
}
function drawDrops(){
  for(const d of drops){ if(d.done) continue; const a=Math.atan2(d.vy,d.vx)-Math.PI/2, len=clamp(Math.hypot(d.vx,d.vy)/170,1,2.8);
    ctx.save();ctx.translate(d.x,d.y);ctx.rotate(a);ctx.beginPath();ctx.moveTo(0,-d.r*len*1.2);ctx.quadraticCurveTo(d.r*1.25,d.r*.2,0,d.r);ctx.quadraticCurveTo(-d.r*1.25,d.r*.2,0,-d.r*len*1.2);
    ctx.fillStyle='#a9d6ee';ctx.fill();ctx.lineWidth=.9;ctx.strokeStyle='#31617f';ctx.stroke();ctx.restore(); }
  for(const p of fx){ctx.globalAlpha=clamp(p.life*4,0,1);ctx.beginPath();ctx.arc(p.x,p.y,p.r,0,TAU);ctx.fillStyle=p.c;ctx.fill();} ctx.globalAlpha=1;
}

/* ---------- tools ---------- */
let tool='touch', ptr=null;
const HINT={touch:'Push the leaves and flowers with your finger.',water:'Hold the can over a plant.',shears:'Swipe across a leaf, a stem or a fruit stalk.'};
function setTool(t){ tool=t; document.querySelectorAll('#tools button').forEach(b=>b.classList.toggle('on',b.dataset.tool===t)); $('hint').textContent=HINT[t]; haptic('tick'); }
document.querySelectorAll('#tools button').forEach(b=>b.addEventListener('click',()=>setTool(b.dataset.tool)));
$('hint').textContent=HINT.touch;
const local=e=>{const r=cv.getBoundingClientRect();return {x:e.clientX-r.left,y:e.clientY-r.top};};
cv.addEventListener('pointerdown',e=>{ if(ptr) return; cv.setPointerCapture(e.pointerId); const p=local(e);
  ptr={id:e.pointerId,x:p.x,y:p.y,px:p.x,py:p.y,vx:0,vy:0,t:performance.now(),down:performance.now(),touching:new Set(),snip:0,emit:0,tilt:0,tv:0};
  if(tool==='shears'){ const b=blade(ptr); cutNear(b.x,b.y,12); haptic('tick'); } if(tool==='water') haptic('soft'); showFinger(e); });
cv.addEventListener('pointermove',e=>{ if(!ptr||e.pointerId!==ptr.id) return; const p=local(e),now=performance.now(),dt=Math.max(1,now-ptr.t)/1000;
  ptr.px=ptr.x; ptr.py=ptr.y; ptr.x=p.x; ptr.y=p.y; ptr.vx=lerp(ptr.vx,(ptr.x-ptr.px)/dt,.5); ptr.vy=lerp(ptr.vy,(ptr.y-ptr.py)/dt,.5); ptr.t=now;
  if(tool==='shears'){ const a=blade({x:ptr.px,y:ptr.py}), b=blade(ptr); cutAcross(a.x,a.y,b.x,b.y); } showFinger(e); });
const up=e=>{ if(!ptr||e.pointerId!==ptr.id) return; ptr=null; $('finger').style.display='none'; };
cv.addEventListener('pointerup',up); cv.addEventListener('pointercancel',up);
function showFinger(e){ if(location.hash!=='#finger') return; const f=$('finger'); f.style.display='block'; f.style.left=e.clientX+'px'; f.style.top=e.clientY+'px'; }

/* touch: the fingertip is a solid ball, and whatever it meets has to bend out of its way */
function fingerPush(){
  const FR=15, seen=new Set(), fx_=ptr.x, fy_=ptr.y;
  for(const pl of plants){ if(Math.abs(fx_-pl.x)>potW*1.6) continue;
    for(const c of pl.chains){ if(!c.vis) continue; const rad=FR+(c.kind==='leaf'?PARTS[c.part].half*c.sc*.38:c.w0*q*.5), vis=Math.min(c.len,c.cutAt);
      for(let k=1;k<=c.n*2;k++){ const d=k*c.seg*.5; if(d>vis) break; pointAt(c,d,_p); const dx=_p[0]-fx_, dy=_p[1]-fy_, dd=dx*dx+dy*dy; if(dd<rad*rad){ const l=Math.sqrt(dd)||1; shove(c,d,dx/l,dy/l,(rad-l)*.5,1); seen.add(c); if(!ptr.touching.has(c)) haptic('tick'); } } }
    for(const h of pl.heads){ if(!h.vis) continue; const dx=h.x-fx_, dy=h.y-fy_, l=Math.hypot(dx,dy)||1, rad=FR+h.cr*.45; if(l<rad){ shove(h.chain,h.chain.len,dx/l,dy/l,(rad-l)*.5,1); seen.add(h); if(!ptr.touching.has(h)) haptic('tick'); }
      if(l<FR+h.cr*1.1) for(const p of h.petals){ if(p.gone) continue; const ex=p.tx-fx_, ey=p.ty-fy_, e=Math.hypot(ex,ey); if(e<FR+3){ p.lv+=(FR+3-e)*.5; p.v+=clamp((ex*Math.cos(h.rot+p.phi)+ey*Math.sin(h.rot+p.phi))*.6,-3,3); } } }
    for(const f of pl.fruits){ if(!f.vis) continue; const dx=f.cx-fx_, dy=f.cy-fy_, l=Math.hypot(dx,dy)||1, rad=FR+f.hr; if(l<rad){ f.pv+=(dx>0?-1:1)*(rad-l)*.35+ptr.vx*.002; shove(f.branch,f.branch.len,dx/l,dy/l,(rad-l)*.3,1); seen.add(f); if(!ptr.touching.has(f)) haptic('tick'); } }
  }
  ptr.touching=seen;
}
/* water */
function canPose(dt){ const cw=Math.min(132,W*.34), ch=cw*230/349, held=(performance.now()-ptr.down)/1000, target=-.52*ramp(held,0,.2)+clamp(ptr.vx*.0005,-.18,.18);
  if(dt){ ptr.tv+=(180*(target-ptr.tilt)-17*ptr.tv)*dt; ptr.tilt+=ptr.tv*dt; }
  const tilt=ptr.tilt, cx=ptr.x+8, cy=ptr.y-46-ch/2, c=Math.cos(tilt), s=Math.sin(tilt), at=(u,v)=>{const lx=(u-.5)*cw, ly=(v-.5)*ch; return [cx+lx*c-ly*s, cy+lx*s+ly*c];};
  return {cw,ch,cx,cy,tilt,at,pouring:tilt<-.3}; }
const HOLES=[[.07,.14],[.105,.20],[.14,.26],[.085,.25],[.13,.16]];
function pour(dt){ const c=canPose(dt); if(!c.pouring) return; ptr.emit+=dt*78;
  while(ptr.emit>1){ ptr.emit--; const h=HOLES[Math.floor(rnd()*HOLES.length)], p=c.at(h[0],h[1]); const hi=HOLES.indexOf(h); drops.push({x:p[0]+(rnd()-.5)*1.5,y:p[1],vx:-52+hi*7+(rnd()-.5)*9+ptr.vx*.3,vy:78+hi*6+rnd()*26+ptr.vy*.2,r:1.9+rnd()*1.1,life:2}); } }
/* shears */
const blade=p=>({x:p.x,y:p.y-62});
function segX(ax,ay,bx,by,cx,cy,dx,dy){ const r1=bx-ax,r2=by-ay,s1=dx-cx,s2=dy-cy,den=r1*s2-r2*s1; if(Math.abs(den)<1e-6) return null;
  const t=((cx-ax)*s2-(cy-ay)*s1)/den,u=((cx-ax)*r2-(cy-ay)*r1)/den; return (t>=0&&t<=1&&u>=0&&u<=1)?u:null; }
let lastCut=0;
function cutAcross(ax,ay,bx,by){ if(performance.now()-lastCut<110) return;
  for(const pl of plants) for(const it of pl.items.slice()){
    if(it.t==='bent'){ const T=it.tab; for(let i=0;i<12;i++){ const u=segX(ax,ay,bx,by,T[i*3],T[i*3+1],T[i*3+3],T[i*3+4]); if(u!==null){ cutLeaf(pl,it,(i+u)/12); return; } } }
    else if(it.t==='tube'){ const s=it.s; for(let k=0;k<it.m-1;k++){ const u=segX(ax,ay,bx,by,s[k*3],s[k*3+1],s[k*3+3],s[k*3+4]); if(u!==null){ cutChain(pl,it.chain,(k+u)/(it.m-1)*it.vis); return; } } }
  } }
function cutNear(x,y,r){ let best=null,bd=r;
  for(const pl of plants) for(const it of pl.items){
    if(it.t==='bent'){ const n=nearTab(it.tab,x,y); if(n[0]<bd){bd=n[0];best=()=>cutLeaf(pl,it,n[1]);} }
    else if(it.t==='tube'){ const n=nearS(it.s,it.m,x,y); if(n[0]<bd){bd=n[0];best=()=>cutChain(pl,it.chain,n[1]*it.vis);} } }
  if(best) best(); }
function snipFx(){ lastCut=performance.now(); if(ptr) ptr.snip=performance.now(); haptic('snip'); }
function kick(o){ const sx=ptr?clamp(ptr.vx*.12,-70,70):0; return Object.assign({vx:sx+(rnd()-.5)*30,vy:-30,w:(rnd()-.5)*2.4},o); }
function cutLeaf(pl,it,u){ const c=it.chain, end=Math.min(1,c.cutAt/c.len); if(u>=end-.05) return; u=Math.max(u,.07);
  const piece=Object.assign({},it,{u0:u,u1:end,bend:1}); c.cutAt=u*c.len; c.beads=c.beads.filter(b=>b.u<u);
  addBody([piece],kick({light:true,vy:-10})); impulse(c,u*c.len,0,-c.mpl*c.len*60); snipFx(); toast(c.what?c.what+' cut':u<.2?'Leaf cut off':'Leaf trimmed'); }
function cutChain(pl,c,d){
  if(c.kind==='leaf') return; const vis=Math.min(c.len,c.cutAt); d=Math.max(d,c.kind==='stem'?5*q:3*q); if(d>=vis-2) return;
  const gone=new Set(), walk=x=>{ gone.add(x); for(const k of x.children) walk(k); }; for(const k of c.children) if(k.at>=d) walk(k);
  const m=Math.max(3,Math.round((vis-d)/vis*(c.kind==='stem'?22:8))), tube={t:'tube',col:c.col,s:smooth(c,d,vis,m),m,w0:lerp(c.w0,c.w1,d/c.len)*q,w1:lerp(c.w0,c.w1,vis/c.len)*q,dry:pl.dry,seed:c.seed+1,cutEnd:false,vis:vis-d};
  const mine=pl.items.filter(it=>it.chain!==c ? gone.has(it.chain) : (it.head||it.fruit));
  const items=[...mine.filter(it=>it.t==='bent'&&it.chain.z<0), tube, ...mine.filter(it=>!(it.t==='bent'&&it.chain.z<0))];
  const hadHead=c.head&&c.head.vis, fruit=c.fruit&&c.fruit.vis?c.fruit:null, ripe=fruit&&fruit.rp>.6;
  let om=0; for(let i=0;i<=Math.min(c.n-1,Math.floor(d/c.seg));i++) om+=c.om[i];
  if(fruit&&fruit.kit.ball){ addBody(items,kick({ball:fruit.r,centre:[fruit.cx,fruit.cy],w:om+(rnd()-.5)*2,vy:0})); }
  else addBody(items,kick({w:om*.6+(rnd()<.5?-1:1)*(.8+rnd()*1.2)}));
  c.cutAt=d; for(const g of gone) g.gone=true; if(c.head) c.head.gone=true; if(c.fruit) c.fruit.gone=true; for(const g of gone){ if(g.fruit) g.fruit.gone=true; }
  snipFx();
  toast(fruit?(ripe?(fruit.kit.pick||fruit.kit.name+' picked for the basket'):fruit.kit.unripe):hadHead?(c.head.open>.7?'Flower picked for the vase':'Bud cut'):c.kind==='rachis'?'Leaf cut off':(c.kind==='stem'&&!c.parent&&d<26*q?(pl.chains.some(k=>k.kind==='stem'&&!k.parent&&k!==c&&k.vis&&k.cutAt>26*q)?'Stem cut at the soil':'Cut at the soil. The pot is free.'):'Stem cut'));
}
function regrow(){ for(const pl of plants){ for(const c of pl.chains){ if(c.gone){ c.gone=false; c.re=.05; } if(c.cutAt<1e8){ if(c.kind==='leaf'){ c.cutAt=1e9; c.re=.3; } else c.growBack=true; } }
    for(const f of pl.fruits) if(f.gone){ f.gone=false; f.branch.re=.05; } for(const h of pl.heads) if(h.gone && h.chain.cutAt>=1e8){ h.gone=false; h.re=.05; } }
  haptic('medium'); toast('Growing back'); }

/* ---------- controls ---------- */
const STAGES=['Planted','Sprout','Leaves','Budding','Grown'], CONDS=['Fresh','Thirsty','Wilting','Dried','Dead'];
function label(){ $('groO').textContent=STAGES[Math.round(+$('gro').value)]; $('dryO').textContent=CONDS[Math.round(+$('dry').value)]; }
function syncSliders(pl){ $('gro').value=pl.gT; $('dry').value=pl.dryT; label(); }
let lastTick=-1;
$('gro').addEventListener('input',e=>{ for(const p of plants) p.gT=+e.target.value; label(); const s=Math.round(+e.target.value*2); if(s!==lastTick){lastTick=s;haptic('tick');} });
$('dry').addEventListener('input',e=>{ for(const p of plants) p.dryT=+e.target.value; label(); const s=Math.round(+e.target.value*2)+20; if(s!==lastTick){lastTick=s;haptic('tick');} });
$('regrow').addEventListener('click',regrow);
const HAP={tick:['selection tick',[4]],soft:['soft impact',[10]],medium:['medium impact',[18]],patter:['water patter',[3]],success:['success',[12,40,22]],snip:['rigid impact',[14]]};
let hapT=0, quietUI=false;
function haptic(k){ if(quietUI) return; const h=HAP[k]; if(!h) return; const el=$('hap'); el.textContent=h[0]; el.classList.add('on'); clearTimeout(hapT); hapT=setTimeout(()=>el.classList.remove('on'),650); try{navigator.vibrate&&navigator.vibrate(h[1]);}catch(e){} }
let toastT=0; function toast(t){ if(quietUI) return; const el=$('toast'); el.textContent=t; el.classList.add('on'); clearTimeout(toastT); toastT=setTimeout(()=>el.classList.remove('on'),1500); }

/* ---------- frame ---------- */
let clock=0,last=0;
function stepPlant(pl,dt){
  pl.g+=(pl.gT-pl.g)*(1-Math.exp(-dt*2.2)); pl.dry+=(pl.dryT-pl.dry)*(1-Math.exp(-dt*1.6)); pl.wet=Math.max(0,pl.wet-dt*.12); pl.cool=Math.max(0,pl.cool-dt);
  if(pl.water>=1 && pl.cool<=0){ pl.water=0; pl.cool=1.1;
    if(pl.dryT>3.5){ haptic('soft'); toast(pl.name+' has died. Cut it at the soil and plant again.'); }
    else if(pl.dryT>.4){ pl.dryT=Math.max(0,Math.round(pl.dryT)-1); haptic('soft'); toast(pl.name+' perks up'); }
    else if(pl.gT<3.99){ pl.gT=Math.min(4,Math.floor(pl.gT+1.001)); haptic('medium'); toast(pl.name+': '+(pl.stages||['seed','sprout','leaves','bud','bloom'])[Math.round(pl.gT)]); }
    syncSliders(pl); }
  for(const c of pl.chains) if(c.re<1) c.re=Math.min(1,c.re+dt*1.3);
  for(const h of pl.heads){ const st=h.open>.93?2:h.open>.3?1:0; if(h.st!==undefined && st===2 && h.st<2 && h.vis){ haptic('success'); toast(pl.name+' in bloom'); } h.st=st; }
  update(pl);
}
function frame(ts){
  const dt=Math.min(.033,(ts-last)/1000||.016); last=ts; clock+=dt;
  if(ptr&&tool==='water') pour(dt);
  for(const pl of plants) stepPlant(pl,dt);
  const SUB=4; for(let i=0;i<SUB;i++){ for(const pl of plants) physics(pl,dt/SUB,clock); if(ptr&&tool==='touch') fingerPush(); stepFrags(dt/SUB); }
  for(const pl of plants) fk(pl);
  stepDrops(dt,clock);
  ctx.setTransform(dpr,0,0,dpr,0,0); ctx.clearRect(0,0,W,H);
  drawShelf((W-plankW)/2,plankY,plankW,plants.map(p=>p.x),potW);      // a close view: the board runs off both sides
  for(const pl of plants){ drawPot(pl.x,plankTop,potW,pl.dry,pl.wet); drawStart(pl); }
  for(const pl of plants){ drawCane(pl); drawItems(pose(pl)); drawBeads(pl); drawSoil(pl); }
  drawFrags(); drawDrops();
  if(ptr){
    if(tool==='water'&&IMG.can.naturalWidth){ const c=canPose(0); ctx.save(); ctx.translate(c.cx,c.cy); ctx.rotate(c.tilt); ctx.drawImage(IMG.can,-c.cw/2,-c.ch/2,c.cw,c.ch); ctx.restore(); }
    if(tool==='shears'&&IMG.shears.naturalWidth){ const b=blade(ptr), sw=40, sh=sw*198/113, s=clamp((performance.now()-ptr.snip)/160,0,1), sq=1-.22*Math.sin(s*Math.PI);
      ctx.save(); ctx.translate(b.x,b.y-6+sh/2); ctx.rotate(clamp(ptr.vx/2600,-.4,.4)); ctx.scale(sq,1); ctx.drawImage(IMG.shears,-sw/2,-sh/2,sw,sh); ctx.restore(); }
  }
  requestAnimationFrame(frame);
}
function renderPose(kind,g,dry,mod){
  const keep=[ctx,q,W], CW=520, CH=440, S=2, c=document.createElement('canvas'); c.width=CW*S; c.height=CH*S; quietUI=true;
  ctx=c.getContext('2d'); ctx.setTransform(S,0,0,S,0,0); q=1;
  const pl=make(kind); pl.x=CW/2; pl.y=CH-70; pl.silent=true; settle(pl,g,dry);
  if(mod){ fk(pl); pose(pl); const r=new Function('pl','PARTS','cutChain','cutLeaf','pose',mod)(pl,PARTS,cutChain,cutLeaf,pose); frags=[]; update(pl); if(r!=='raw') for(let i=0;i<240;i++) physics(pl,1/120,0,true); }
  fk(pl); drawStart(pl); drawCane(pl); drawItems(pose(pl)); drawSoil(pl); const url=c.toDataURL('image/png'); ctx=keep[0]; q=keep[1]; quietUI=false; return {url,ax:CW/2,ay:CH-70};
}
function renderBit(){ const keep=ctx, c=document.createElement('canvas'); c.width=c.height=600; ctx=c.getContext('2d'); ctx.setTransform(2,0,0,2,0,0);
  const r=22, bs=r/PARTS.tbody.half, cs=r*1.02/PARTS.calyx.half, st=PARTS.calyx.L*cs*.36;
  drawRigid({part:'tbody',x:150,y:60+st,rot:0,sx:bs,sy:bs,dry:0,ripe:1,ox:-(PARTS.tbody.box[0]+PARTS.tbody.box[2])/2}); drawRigid({part:'calyx',x:150,y:60,rot:0,sx:cs,sy:cs,dry:0,ox:-(PARTS.calyx.box[0]+PARTS.calyx.box[2])/2});
  const url=c.toDataURL('image/png'); ctx=keep; return {url,ax:150,ay:60}; }
/* ---------- choosing what grows in the two pots ---------- */
let slots=(location.hash.match(/^#(\w+),(\w+)/)||[]).slice(1).filter(k=>RECIPES[k]); if(slots.length!==2) slots=['daffodil','pea'];
let nextSlot=0;
function chips(){ document.querySelectorAll('#pick button').forEach(b=>b.classList.toggle('on',slots.includes(b.dataset.kind))); }
function plant(kind){ if(slots.includes(kind)) return; const i=nextSlot; nextSlot=1-nextSlot; slots[i]=kind; const pl=make(kind); pl.g=0; pl.gT=+$('gro').value; pl.dry=pl.dryT=+$('dry').value; plants[i]=pl; layout(); frags=[]; chips(); haptic('soft'); toast(pl.name+' '+pl.start.label+' planted'); }
const SHOP=[['Flowers',['daisy','tulip','daffodil','sunflower','poppy','rose','lavender','bluebell','marigold','zinnia','cosmos','pansy','crocus','hyacinth','snowdrop','lily','dahlia','peony','foxglove','geranium','cornflower','nasturtium','sweetpea','hydrangea','iris','ranunculus','anemone','allium','lupin','snapdragon','fuchsia','morningglory','coneflower','calla','lilyvalley','chrysanthemum']],['Food',['tomato','strawberry','chili','carrot','radish','lettuce','onion','pea','cucumber','eggplant','bellpepper','pumpkin','beetroot','garlic','corn','blueberry','zucchini','broccoli','cabbage','potato','greenbean','leek','raspberry','lemon']],['Herbs',['basil','mint','rosemary','chives','parsley','thyme','sage','dill','coriander','oregano','chamomile','bay']]];
const NAMES={sweetpea:'Sweet pea',bellpepper:'Bell pepper',morningglory:'Morning glory',calla:'Calla lily',lilyvalley:'Lily of the valley',greenbean:'Green bean'};
for(const [grp,ks] of SHOP){ const t=document.createElement('span'); t.textContent=grp; $('pick').appendChild(t);
  for(const k of ks){ const b=document.createElement('button'); b.dataset.kind=k; b.textContent=NAMES[k]||k[0].toUpperCase()+k.slice(1); b.addEventListener('click',()=>plant(k)); $('pick').appendChild(b); } }
layout(); plants=slots.map(make); layout(); for(const p of plants){ p.silent=true; settle(p,4,0); p.silent=false; } chips(); label(); requestAnimationFrame(frame);
window.__rig={renderPose,renderBit,drawShelf,drawPot,make,settle,fk,pose,drawItems,drawSoil,drawStart,drawCane,IMG,setQ:v=>{q=v;},setCtx:c=>{const k=ctx;ctx=c;return k;},quiet:v=>{quietUI=v;},RECIPES,plant,get plants(){return plants},setTool,get frags(){return frags},get drops(){return drops},layout,settle};
