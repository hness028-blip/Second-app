// CP design "crystal hearts and butterflies", after the owner's video 6086: own drawing. bf(ctx,S,t): t 0..1 = one loop of 2 beats.
const sm1=x=>{x=Math.max(0,Math.min(1,x));return x*x*(3-2*x)};
const HH=(()=>{const p=new Path2D();for(let i=0;i<=90;i++){const t=i/90*TAU;p.lineTo(16*Math.sin(t)**3/16,-(13*Math.cos(t)-5*Math.cos(2*t)-2*Math.cos(3*t)-Math.cos(4*t)+2.5)/16)}p.closePath();return p})();
const at=(c,x,y,sx,sy,r,f)=>{c.save();c.translate(x,y);c.rotate(r);c.scale(sx,sy);f();c.restore()};
function neon(c,k,path,col,w,b,core){c.save();c.lineJoin=c.lineCap='round';c.strokeStyle=col;c.shadowColor=col;c.shadowBlur=b*k;c.lineWidth=w;c.stroke(path);c.stroke(path);c.shadowBlur=0;c.strokeStyle=core;c.lineWidth=w*.45;c.stroke(path);c.restore()}
function star(c,k,x,y,r,a,col='#fff'){if(a<=0)return;c.save();c.globalAlpha=a;c.fillStyle=col;c.shadowColor=col;c.shadowBlur=3*k;c.beginPath();for(let j=0;j<8;j++){const q=j%2?r*.13:r,an=j*TAU/8;c.lineTo(x+Math.cos(an)*q,y+Math.sin(an)*q)}c.fill();c.restore()}
function butterfly(c,k,x,y,s,rot,flap,a,tint){ // two big wings up, two small ones below, open and close
 if(a<=0)return;c.save();c.globalAlpha=a;c.translate(x,y);c.rotate(rot);c.scale(s,s);
 for(const d of[-1,1]){c.save();c.scale(d*(.35+.65*flap),1);
  const g=c.createLinearGradient(0,0,11,-12);g.addColorStop(0,tint);g.addColorStop(.45,'#ffe3fb');g.addColorStop(1,'#ffffff');c.fillStyle=g;c.shadowColor='#ff8fe6';c.shadowBlur=4*k;
  c.fill(new Path2D('M0 0 C1 -7 6 -15 11.5 -14 C15 -13 13.5 -4 8 -1 C5 .6 2 .8 0 0 Z'));c.fill(new Path2D('M0 0 C3 -.4 8 0 9 3.6 C9.6 7.4 6 9.4 3.6 7.4 C1.6 5.6 .4 3 0 0 Z'));
  c.shadowBlur=0;c.strokeStyle='rgba(226,110,214,.75)';c.lineWidth=.55;c.stroke(new Path2D('M0 0 C4 -3 7 -8 10.5 -12 M0 0 C4 -2 8 -3 11.5 -7 M0 0 C3 2 5 4 6 7'));c.restore()}
 c.fillStyle='#fff';c.beginPath();c.ellipse(0,0,.9,4,0,0,TAU);c.fill();c.restore()}
function heartS(c,k,x,y,s,sx,a,col){if(a<=0)return;c.save();c.globalAlpha=a;c.translate(x,y);c.scale(s*sx,s);c.fillStyle=col;c.shadowColor=col;c.shadowBlur=5*k;c.fill(HH);c.restore()}
const PULSE='M122 285 L160 285 C168 284 173 262 180 259 C187 262 186 308 192 308 C198 308 200 262 207 262 C211 264 212 281 218 281 L300 284 C306 284 306 302 311 302 C316 302 315 285 319 285 C322 285 322 294 325 294 C328 294 329 272 333 272 C336 272 336 282 339 282 C341 282 342 276 344 276 C347 276 347 285 352 285 L379 285';
function bf(c,S,t,GEM){
 const k=S/320,T=t*2,p=T%1;c.setTransform(1,0,0,1,0,0);c.clearRect(0,0,S,S);c.setTransform(k,0,0,k,-93*k,-18*k);
 // soft violet light behind, with thin heart lines
 let g=c.createRadialGradient(253,185,10,253,185,112);g.addColorStop(0,'rgba(150,110,255,.62)');g.addColorStop(.55,'rgba(122,70,232,.40)');g.addColorStop(1,'rgba(110,60,230,0)');c.fillStyle=g;c.fillRect(93,18,320,320);
 g=c.createRadialGradient(262,250,5,262,250,85);g.addColorStop(0,'rgba(255,110,200,.50)');g.addColorStop(1,'rgba(255,90,200,0)');c.fillStyle=g;c.fillRect(93,18,320,320);
 const breathe=1+.03*Math.sin(t*TAU*2);
 [[26,.55],[33,.42],[39,.36],[45,.3],[62,.30],[92,.26]].forEach(([s,a],i)=>at(c,253,i>3?168:170,s*breathe,s*breathe,0,()=>{c.strokeStyle=`rgba(225,214,255,${a})`;c.lineWidth=(i>3?1.4:1)/s;c.stroke(HH)}));
 for(let i=0;i<34;i++){const a=i*2.399,r=28+((i*37)%66),x=253+Math.cos(a)*r*1.0,y=182+Math.sin(a)*r*.95,tw=.35+.65*Math.max(0,Math.sin(t*TAU*(1+i%3)+i*1.7));c.globalAlpha=tw*.9;c.fillStyle=i%5?'#fff':'#ffd98a';c.beginPath();c.arc(x,y,i%7?.9:1.7,0,TAU);c.fill()}c.globalAlpha=1;
 [[186,172],[203,218],[318,165],[263,128],[296,206],[176,240]].forEach(([x,y],i)=>star(c,k,x,y,10,Math.max(0,Math.sin(t*TAU*(1+i%2)+i*1.35))));
 // pulse line with a light that runs along it
 const P=new Path2D(PULSE);neon(c,k,P,'#ff5fc8',2.6,7,'#fff');
 c.save();c.lineCap='round';c.setLineDash([26,460]);c.lineDashOffset=30-p*470;c.strokeStyle='#fff';c.shadowColor='#ffd0f4';c.shadowBlur=9*k;c.lineWidth=3.6;c.stroke(P);c.restore();
 heartS(c,k,122,285,4.6,1,1,'#fff');heartS(c,k,379,285,6.2+1.2*Math.max(0,Math.sin(p*TAU)),1,1,'#fff');
 // the two stones beat in turn
 const big=sm1((p+.10)/.14)*(1-sm1((p-.17)/.16))+sm1((p-.90)/.14),B=Math.min(1,big);
 // a pink heart comes up out of them and turns round
 const q=((p-.34+1)%1),ra=sm1(q/.12)*(1-sm1((q-.62)/.14));heartS(c,k,256,234-9*Math.sin(Math.min(1,q/.75)*Math.PI),11,Math.max(.18,Math.abs(Math.cos(q*TAU*1.0+.6))),ra*.9,'#ff6f9c');
 const gem=(x,y,w,r,f)=>{const im=GEM.red[((Math.floor(f)%8)+8)%8];c.save();c.translate(x,y);c.rotate(r);c.shadowColor='#ff8a2a';c.shadowBlur=(5+6*B)*k;c.filter='contrast(1.38) saturate(1.22) brightness(.97)';c.drawImage(im,-w/2,-w*.47,w,w);c.restore()};
 // flying out at every beat: butterflies to both sides, small hearts after them
 const u=((p-.10+1)%1),e=1-(1-Math.min(1,u/.62))**2,al=sm1(u/.10)*(1-sm1((u-.50)/.22)),fl=f=>.5+.5*Math.cos(u*TAU*f);
 const odd=Math.floor(T-.10+2)%2;
 const back=()=>{
  heartS(c,k,300+12*e,262-4*e+10*u,10,1,al*.55,'#ff6a8d');
  heartS(c,k,275+14*e,246-14*e+(u>.5?(u-.5)*10:0),5.6,1,sm1((u-.12)/.1)*(1-sm1((u-.72)/.2))*.95,'#f4dcff');
  heartS(c,k,283+28*e,250-10*e+8*u,5,1,sm1((u-.25)/.1)*(1-sm1((u-.78)/.18))*.8,'#dcd0ff');
  heartS(c,k,228-22*e,248-8*e+6*u,5,1,sm1((u-.15)/.1)*(1-sm1((u-.7)/.2))*.9,'#d9c8ff')};
 back();
 gem(246,262,90+22*B,-.17,T*4+2);gem(288,274,76-12*B+3*Math.max(0,Math.sin((p-.35)*Math.PI/.55))*(p>.35&&p<.9?1:0),.12,T*4+6);
 butterfly(c,k,226-54*e,252-(odd?20:10)*e-5*Math.sin(u*9),1.5,-.35+.15*Math.sin(u*12),fl(4),al,'#ffb0ec');
 butterfly(c,k,284+54*e,250-(odd?10:20)*e-5*Math.sin(u*9+1),1.55,.35+.15*Math.sin(u*12+1),fl(4),al,'#ffc3f0');
 const u2=((p-.45+1)%1),e2=1-(1-Math.min(1,u2/.8))**2,a2=sm1(u2/.12)*(1-sm1((u2-.6)/.22))*.95;
 butterfly(c,k,(odd?236-46*e2:270+50*e2),236-62*e2+4*Math.sin(u2*14),.95,(odd?-.5:.5),.5+.5*Math.cos(u2*TAU*5),a2,'#e2b4ff');
 star(c,k,228,243,15,Math.max(0,Math.sin(p*TAU*1-.3))**2);star(c,k,304,262,12,Math.max(0,Math.sin(p*TAU+2.4))**2);
 // arrow and golden heart above, swinging
 const w=T*TAU,ux=256-16*Math.cos(w-.25),uy=118-5.5*Math.sin(w-.6);
 at(c,ux,uy,1,1,.05*Math.sin(w),()=>{
  const im=GEM.pink[((Math.floor(T*4)%8)+8)%8],W=154;
  c.save();c.globalAlpha=.9;c.shadowColor='#ffb030';c.shadowBlur=9*k;at(c,0,2,40,40,0,()=>{c.strokeStyle='rgba(255,180,50,.85)';c.lineWidth=2.2/40;c.stroke(HH)});c.restore();
  const gl=c.createRadialGradient(0,-2,4,0,-2,36);gl.addColorStop(0,'rgba(255,110,220,.55)');gl.addColorStop(1,'rgba(255,110,220,0)');c.fillStyle=gl;c.fillRect(-40,-42,80,80);
  c.save();c.shadowColor='#ff9df0';c.shadowBlur=4*k;c.filter='contrast(1.18) saturate(1.3)';c.drawImage(im,-W/2,-W/2+1.5,W,W);c.restore();
  // the blue water in the crystal, moving
  at(c,0,-1.6,21.3,21.3,0,()=>{c.save();c.clip(HH);const wv=x=>.30+.07*Math.sin(x*3.2+w)+.13*Math.sin(w)*x;c.beginPath();c.moveTo(-1.2,1.3);for(let x=-1.2;x<=1.21;x+=.1)c.lineTo(x,wv(x));c.lineTo(1.2,1.3);c.closePath();const b=c.createLinearGradient(0,.2,0,1.1);b.addColorStop(0,'rgba(150,215,255,.80)');b.addColorStop(1,'rgba(60,125,255,.62)');c.fillStyle=b;c.fill();
   const gx=-2+4*((T+.3)%2);c.fillStyle='rgba(255,255,255,.55)';c.beginPath();c.moveTo(gx,-1.2);c.lineTo(gx+.28,-1.2);c.lineTo(gx-.35,1.2);c.lineTo(gx-.63,1.2);c.fill();c.restore()});
  star(c,k,-11,-13,12,Math.max(0,Math.sin(w*1+1))**2);star(c,k,31,-16,11,Math.max(0,Math.sin(w+3.6))**2,'#fff3c0')});
}
