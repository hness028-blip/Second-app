// CP Love: neon heart with a couple that hugs inside. draw(ctx,S,t): t 0..1 is one loop. Own drawing, no outside picture.
const TAU=Math.PI*2, L=(a,b,u)=>a+(b-a)*u, sm=x=>{x=Math.max(0,Math.min(1,x));return x*x*(3-2*x)};
const hug=t=>sm((t-.20)/.20)*(1-sm((t-.80)/.17));
function heartPath(){const p=new Path2D();p.moveTo(500,300);
 p.bezierCurveTo(455,165,320,110,215,165);p.bezierCurveTo(85,235,90,410,175,545);p.bezierCurveTo(255,670,400,770,500,880);
 p.bezierCurveTo(600,770,745,670,825,545);p.bezierCurveTo(910,410,915,235,785,165);p.bezierCurveTo(680,110,545,165,500,300);p.closePath();return p}
const HP=heartPath();
const P=(d)=>new Path2D(d);
function glow(c,p,col,w,b,core='#fff6e0'){c.save();c.lineJoin=c.lineCap='round';c.shadowColor=col;c.shadowBlur=b*c.S;c.strokeStyle=col;c.lineWidth=w;c.stroke(p);c.shadowBlur=0;c.strokeStyle=core;c.lineWidth=w*.5;c.stroke(p);c.restore()}
function lg(c,x0,y0,x1,y1,...s){const g=c.createLinearGradient(x0,y0,x1,y1);s.forEach((k,i)=>g.addColorStop(i/(s.length-1),k));return g}
function rg(c,x,y,r,...s){const g=c.createRadialGradient(x,y,0,x,y,r);s.forEach((k,i)=>g.addColorStop(i/(s.length-1),k));return g}
function limb(c,a,e,b,w0,w1,fill,edge){ // arm: shoulder a, elbow e, hand b
 const n=18,l=[],r=[];for(let i=0;i<=n;i++){const u=i/n,x=(1-u)**2*a[0]+2*u*(1-u)*e[0]+u*u*b[0],y=(1-u)**2*a[1]+2*u*(1-u)*e[1]+u*u*b[1];
  let dx=2*(1-u)*(e[0]-a[0])+2*u*(b[0]-e[0]),dy=2*(1-u)*(e[1]-a[1])+2*u*(b[1]-e[1]);const d=Math.hypot(dx,dy)||1;const w=L(w0,w1,u)/2;l.push([x-dy/d*w,y+dx/d*w]);r.unshift([x+dy/d*w,y-dx/d*w])}
 const s0=Math.atan2(e[1]-a[1],e[0]-a[0]);for(let i=1;i<9;i++){const an=s0-Math.PI/2-i*Math.PI/9;r.push([a[0]+Math.cos(an)*w0/2,a[1]+Math.sin(an)*w0/2])}const p=new Path2D();[...l,...r].forEach((q,i)=>i?p.lineTo(...q):p.moveTo(...q));p.closePath();c.fillStyle=fill;c.fill(p);glow(c,p,edge,5,14);}
const SKIN='#ffc59a',SK2='#f08a5a';
// head looking right, origin in the middle of the head
const FACE=P('M-38 -50 C-5 -78 40 -66 52 -34 C55 -24 52 -16 53 -10 C60 0 70 9 69 14 C67 19 58 18 57 21 C64 25 65 30 59 32 C64 36 62 42 56 43 C58 56 50 64 36 64 C18 63 2 54 -8 44 L-34 30 Z');
function face(c,girl,closed){
 c.fillStyle=lg(c,60,-20,-30,40,'#ffe2bd','#ffb985','#d9683c');c.fill(FACE);glow(c,FACE,'#ffab52',4,10);
 c.strokeStyle='#6a2410';c.lineCap='round';c.lineWidth=6;
 if(closed>.5){c.stroke(P('M26 -4 Q36 5 47 -3'));if(girl){c.lineWidth=4;c.stroke(P('M45 -2 L52 3 M38 1 L42 8'))}}
 else{c.fillStyle='#4a1a10';c.beginPath();c.ellipse(39,-3,5,9,0,0,TAU);c.fill();c.fillStyle='#fff';c.beginPath();c.arc(41,-7,2.4,0,TAU);c.fill();c.lineWidth=girl?5:4;c.stroke(P('M27 -10 Q38 -18 49 -11'));}
 c.lineWidth=girl?4:6;c.strokeStyle='#b5622a';c.stroke(P('M25 -25 Q38 -33 50 -26'));
 c.strokeStyle=girl?'#e0213f':'#b5452c';c.lineWidth=5;c.stroke(P('M43 31 Q50 36 60 29'));
 c.fillStyle='rgba(255,70,90,.42)';c.beginPath();c.ellipse(26,17,13,9,0,0,TAU);c.fill();}
function roses(c,x,y,rot){c.save();c.translate(x,y);c.rotate(rot);
 c.strokeStyle='#3fae58';c.lineWidth=7;c.lineCap='round';for(const k of[-14,0,14]){c.beginPath();c.moveTo(k,-35);c.lineTo(-k*.5,48);c.stroke()}
 c.fillStyle='#2f9a4c';for(const[a,b,r]of[[-46,-42,-.7],[46,-42,.7],[0,-20,0]]){c.beginPath();c.ellipse(a,b,20,10,r,0,TAU);c.fill()}
 for(const[a,b,r]of[[-30,-58,23],[30,-58,23],[0,-84,25],[-2,-48,25]]){c.save();c.shadowColor='#ff2a4a';c.shadowBlur=16*c.S;c.fillStyle=rg(c,a-5,b-7,r*1.3,'#ff8a92','#f3183c','#9c0524');c.beginPath();c.arc(a,b,r,0,TAU);c.fill();c.restore();
  c.strokeStyle='rgba(255,190,190,.85)';c.lineWidth=3;c.beginPath();for(let i=0;i<=22;i++){const q=i/22,an=q*TAU*1.5;c.lineTo(a+Math.cos(an)*r*.62*q,b+Math.sin(an)*r*.62*q)}c.stroke()}
 c.restore()}
function strands(c,p,x0,x1,y0,y1,n,t,col){c.save();c.clip(p);c.strokeStyle=col;c.lineWidth=3.5;c.lineCap='round';
 for(let i=0;i<n;i++){const q=(i+.5)/n,X=L(x0,x1,q),a=Math.sin(i*2.4+t*TAU)*11,b=Math.sin(i*4.1+1-t*TAU)*11;c.beginPath();c.moveTo(X+a*.5,y0-6);c.bezierCurveTo(X+a*1.6,L(y0,y1,.33),X+b*1.6,L(y0,y1,.66),X-a*.6,y1+6);c.stroke()}c.restore()}
function hand(c,x,y){c.fillStyle=SKIN;c.beginPath();c.arc(x,y,15,0,TAU);c.fill();}
function figures(c,t){
 const u=hug(t),sw=Math.sin(t*TAU*2),sw1=Math.sin(t*TAU+1),sway=Math.sin(t*TAU*2+.6)*5*u;
 const gx=L(352,432,u)+sway,gy=L(412,436,u),bx=L(648,580,u)+sway,by=L(352,350,u); // head centres
 const gt=L(.0,.30,u)+sw*.015,bt=L(.06,.24,u); // tilt forward
 const gsx=gx-14,gsy=gy+112,bsx=bx+22,bsy=by+118; // shoulders
 const Y='#ffb04a',PK='#ff6f9f';
 // ---- girl, hair behind
 const hw=k=>Math.sin(t*TAU*2+k)*12;
 let h=P(`M${gx+20} ${gy-72} C${gx-60} ${gy-98} ${gx-98} ${gy-40} ${gx-88} ${gy+20} C${gx-82} ${gy+70} ${gx-138+hw(0)} ${gy+80} ${gx-122+hw(.4)} ${gy+140} C${gx-112+hw(.8)} ${gy+180} ${gx-158+hw(1)} ${gy+190} ${gx-132+hw(1.4)} ${gy+236} C${gx-100} ${gy+222} ${gx-70} ${gy+232} ${gx-44} ${gy+190} C${gx-14} ${gy+140} ${gx-12} ${gy+80} ${gx+4} ${gy+40} Z`);
 // ---- boy body (behind her)
 let body=P(`M${bx-24} ${by+62} C${bx-52} ${by+92} ${bx-64} ${by+120} ${bx-62} ${by+170} C${bx-58} ${by+250} ${bx-52} ${by+290} ${bx-50} ${by+330} L${bx+74} ${by+330} C${bx+84} ${by+260} ${bx+94} ${by+190} ${bx+86} ${by+130} C${bx+80} ${by+92} ${bx+52} ${by+76} ${bx+30} ${by+58} Z`);
 let legs=P(`M${bx-50} ${by+322} C${bx-62} ${by+420} ${bx-50} ${by+500} ${bx-52} ${by+620} L${bx+40} ${by+620} C${bx+62} ${by+500} ${bx+82} ${by+420} ${bx+74} ${by+322} Z`);
 c.fillStyle=lg(c,0,by+320,0,by+560,'rgba(255,170,80,.50)','rgba(255,120,40,.35)');c.fill(legs);strands(c,legs,bx-50,bx+74,by+325,by+620,9,t,'rgba(255,200,110,.75)');glow(c,legs,'#ff9a2e',6,20,'#fff1c4');
 // his neck
 c.fillStyle=SK2;c.fill(P(`M${bx-26} ${by+30} L${bx-22} ${by+84} L${bx+32} ${by+80} L${bx+30} ${by+20} Z`));
 c.fillStyle=lg(c,bx-60,by+80,bx+90,by+300,'rgba(255,240,250,.95)','rgba(196,170,226,.90)','rgba(255,176,110,.85)');c.fill(body);
 strands(c,body,bx-58,bx+88,by+70,by+330,13,t,'rgba(255,250,235,.8)');
 glow(c,body,'#ffa03c',7,26,'#fff6dc');
 // his head (mirrored)
 c.save();c.translate(bx,by);c.scale(-1,1);c.rotate(bt);face(c,false,u);
 let bh=P('M60 -38 C70 -56 58 -74 42 -76 C30 -92 4 -94 -8 -88 C-28 -92 -48 -80 -56 -62 C-70 -50 -72 -32 -65 -16 C-68 4 -58 22 -44 32 C-36 34 -30 28 -30 16 C-34 2 -24 -6 -14 2 C-8 -6 -10 -20 0 -28 C18 -24 34 -36 40 -46 C46 -40 54 -38 60 -40 Z');
 c.fillStyle=lg(c,40,-80,-50,30,'#e0934a','#94491b','#571f0c');c.fill(bh);c.strokeStyle='rgba(255,205,120,.8)';c.lineWidth=3.5;
 c.stroke(P('M34 -66 Q6 -76 -18 -52 M10 -80 Q-34 -76 -48 -36 M-34 -56 Q-58 -26 -48 12'));glow(c,bh,Y,4,14);
 c.fillStyle=SKIN;c.beginPath();c.ellipse(-20,10,10,14,.1,0,TAU);c.fill();c.restore();
 // ---- girl
 c.fillStyle=lg(c,gx-100,gy-80,gx,gy+230,'#ffdc7a','#f29a35','#c95a1c');c.fill(h);
 c.strokeStyle='rgba(255,240,180,.85)';c.lineWidth=4;c.lineCap='round';
 c.lineWidth=3;for(let i=0;i<8;i++){const o=i*9;c.stroke(P(`M${gx-64+o} ${gy-30} C${gx-76+o} ${gy+60} ${gx-112+o+hw(i*.3)} ${gy+90} ${gx-98+o+hw(.5+i*.3)} ${gy+140} S${gx-120+o+hw(1)} ${gy+190} ${gx-108+o+hw(1.3)} ${gy+216}`))}
 glow(c,h,Y,5,18);
 // dress with wind
 const w=k=>Math.sin(t*TAU*2+k)*14;
 let dr=P(`M${gx-44} ${gy+92} C${gx-58} ${gy+140} ${gx-50} ${gy+180} ${gx-42} ${gy+212} C${gx-84} ${gy+290} ${gx-150+w(0)} ${gy+360} ${gx-176+w(.5)} ${gy+440} C${gx-90} ${gy+470+w(1)} ${gx-20} ${gy+450} ${gx+84} ${gy+470} C${gx+80} ${gy+380} ${gx+56} ${gy+290} ${gx+32} ${gy+212} C${gx+52} ${gy+180} ${gx+56} ${gy+150} ${gx+36} ${gy+104} C${gx+20} ${gy+86} ${gx-20} ${gy+84} ${gx-44} ${gy+92} Z`);
 c.fillStyle=SK2;c.fill(P(`M${gx-24} ${gy+34} L${gx-28} ${gy+100} L${gx+26} ${gy+100} L${gx+24} ${gy+40} Z`));
 c.fillStyle=lg(c,gx-60,gy+90,gx+30,gy+470,'rgba(255,238,250,.96)','rgba(214,160,222,.90)','rgba(255,160,110,.85)');c.fill(dr);
 strands(c,dr,gx-40,gx+34,gy+95,gy+212,7,t,'rgba(255,250,235,.8)');c.save();c.clip(dr);c.strokeStyle='rgba(255,244,214,.9)';c.lineWidth=3.5;for(let i=0;i<12;i++){c.beginPath();c.moveTo(gx-36+i*6,gy+210);c.bezierCurveTo(gx-66+i*11,gy+290,gx-130+i*19+w(i*.4),gy+360,gx-172+i*22+w(i*.4+.5),gy+470);c.stroke()}c.strokeStyle='#ffe28a';c.lineWidth=8;c.beginPath();c.moveTo(gx-50,gy+210);c.quadraticCurveTo(gx-4,gy+224,gx+40,gy+210);c.stroke();c.restore();
 glow(c,dr,'#ffa03c',7,26,'#fff6dc');
 // her head
 c.save();c.translate(gx,gy);c.rotate(gt);face(c,true,u);
 let gh=P('M56 -34 C52 -78 4 -92 -34 -74 C-72 -56 -82 -10 -72 34 C-62 60 -44 62 -30 50 C-18 30 -24 6 -8 -12 C12 -18 34 -24 42 -40 C48 -34 52 -32 56 -34 Z');
 c.fillStyle=lg(c,40,-80,-60,50,'#ffe795','#f7a63c','#d76a22');c.fill(gh);c.strokeStyle='rgba(255,246,200,.9)';c.lineWidth=3.5;c.stroke(P('M36 -56 Q-10 -66 -34 -20 T-50 44 M14 -74 Q-46 -68 -58 0'));glow(c,gh,Y,4,14);
 // little flower in the hair
 c.fillStyle='#ff3d68';for(let i=0;i<5;i++){c.beginPath();c.arc(-38+Math.cos(i*TAU/5)*9,-36+Math.sin(i*TAU/5)*9,8,0,TAU);c.fill()}c.fillStyle='#ffe28a';c.beginPath();c.arc(-38,-36,6,0,TAU);c.fill();c.restore();
 // ---- arms: first the roses between them, then around each other
 const mid=Math.sin(Math.PI*u);
 const bhx=L(508,gx-62,u),bhy=L(600,gy+196,u)-mid*20;
 const ghx=L(478,bx+70,u),ghy=L(614,by+182,u)+mid*16;
 if(u<.5)roses(c,bhx,bhy-22,0.05*sw1);
 limb(c,[gsx,gsy],[L(gsx-10,gsx+110,u),L(gsy+120,gsy+66,u)],[ghx,ghy],34,24,lg(c,gsx,gsy,ghx,ghy,'#ffd0a8',SKIN),'#ffab52');hand(c,ghx,ghy);
 if(u>=.5)roses(c,bhx-14,bhy-26,L(.05,-.45,(u-.5)*2));
 limb(c,[bsx,bsy],[L(bsx+6,bsx-60,u),L(bsy+150,bsy+100,u)],[bhx,bhy],46,30,lg(c,bsx,bsy,bhx,bhy,'rgba(255,246,250,1)','rgba(222,190,226,1)'),'#ffa03c');hand(c,bhx,bhy);
}
function miniHeart(c,x,y,r,rot,a,col){c.save();c.globalAlpha=a;c.translate(x,y);c.rotate(rot);c.scale(r/380,r/380);c.translate(-500,-500);c.lineWidth=90;c.strokeStyle=col;c.shadowColor=col;c.shadowBlur=14*c.S;c.fillStyle=col;c.fill(HP);c.restore()}
// points of the line: left beat, heart, right beat
let PTS=null,LAY=null;
function pts(){if(PTS)return PTS;const s=document.createElementNS('http://www.w3.org/2000/svg','path');
 s.setAttribute('d','M0 770 L70 770 L88 738 L106 812 L126 690 L148 830 L166 770 L215 770 L400 782 C330 715 240 640 175 545 C90 410 85 235 215 165 C320 110 455 165 500 300 C545 165 680 110 785 165 C915 235 910 410 825 545 C760 640 670 715 600 782 L785 770 L834 770 L852 830 L874 690 L894 812 L912 738 L930 770 L1000 770');
 const n=s.getTotalLength();PTS=[];for(let i=0;i<=600;i++){const p=s.getPointAtLength(n*i/600);PTS.push([p.x,p.y])}return PTS}
function draw(c,S,t){
 const k=S/1000;c.S=k;c.setTransform(1,0,0,1,0,0);c.clearRect(0,0,S,S);
 const beat=1+.03*Math.max(0,Math.sin(t*TAU*4))**3;
 c.setTransform(k*beat,0,0,k*beat,S/2*(1-beat),S/2*(1-beat));
 // glass heart
 c.save();c.shadowColor='#ff1e7a';c.shadowBlur=60*k;c.fillStyle=rg(c,500,420,520,'rgba(96,14,60,.94)','rgba(48,5,46,.95)','rgba(18,1,28,.96)');c.fill(HP);c.restore();
 c.save();c.clip(HP);
 c.fillStyle=rg(c,500,520,330,'rgba(255,150,70,.62)','rgba(255,70,90,.22)','rgba(255,40,120,0)');c.fillRect(0,0,1000,1000);
 for(let i=0;i<9;i++){const q=(t*(1+i%2)+i*.37)%1;miniHeart(c,130+((i*283)%760)+Math.sin(q*6+i)*16,820-q*680,13+(i%3)*6,Math.sin(q*5+i)*.3,Math.sin(q*Math.PI)*.85,i%2?'#ff8fb4':'#ffc27a')}
 const o=LAY||(LAY=document.createElement('canvas'));if(o.width!==S)o.width=o.height=S;const g=o.getContext('2d');g.S=k;g.setTransform(1,0,0,1,0,0);g.clearRect(0,0,S,S);g.setTransform(k,0,0,k,0,0);
 g.translate(500,560);g.scale(1.17,1.17);g.translate(-503,-560);figures(g,t);
 c.save();c.globalCompositeOperation='lighter';c.globalAlpha=.55;c.filter=`blur(${22*k}px)`;c.drawImage(o,0,0,1000,1000);c.restore();c.drawImage(o,0,0,1000,1000);
 c.save();c.globalCompositeOperation='lighter';c.globalAlpha=.16;c.filter=`blur(${7*k}px)`;c.drawImage(o,0,0,1000,1000);c.restore();
 // feet fade into light at the tip
 c.fillStyle=lg(c,0,690,0,880,'rgba(255,90,110,0)','rgba(255,90,120,.45)','rgba(255,205,190,.9)');c.fillRect(0,690,1000,200);
 // glass shine
 c.fillStyle=lg(c,200,150,420,420,'rgba(255,255,255,.30)','rgba(255,255,255,0)');c.fill(P('M150 400 C120 270 190 190 300 185 C230 220 180 290 150 400 Z'));
 c.restore();
 // neon line; a light runs along it
 glow(c,HP,'#ff2f8a',13,34,'#ffd3e6');
 const p=pts(),N=600;c.lineCap=c.lineJoin='round';
 const side=(a,b)=>{c.beginPath();for(let i=a;i<=b;i++)c[i==a?'moveTo':'lineTo'](...p[i]);};
 const inHeart=i=>{const q=p[i];return q[1]<781&&q[0]>215&&q[0]<785||(q[1]<690)};
 let a0=p.findIndex(q=>q[0]>=398),a1=N-a0;
 c.globalCompositeOperation='source-over';
 for(const[a,b]of[[0,a0],[a1,N]]){c.save();side(a,b);c.shadowColor='#ff2f8a';c.shadowBlur=22*k;c.strokeStyle='#ff4f9c';c.lineWidth=9;c.stroke();c.restore()}
 const hd=((t*2)%1)*(N+140);
 for(let j=0;j<110;j+=2){const i=Math.round(hd-j);if(i<1||i>N)continue;const f=1-j/110;c.save();c.globalAlpha=f*f;c.shadowColor='#ff9cc8';c.shadowBlur=30*k;c.strokeStyle='#fff';c.lineWidth=5+12*f;c.beginPath();c.moveTo(...p[Math.max(0,i-3)]);c.lineTo(...p[i]);c.stroke();c.restore()}
 // stars
 for(let i=0;i<5;i++){const a=Math.max(0,Math.sin(t*TAU*2+i*1.9)),x=[165,838,500,250,760][i],y=[250,255,262,640,640][i],r=26*a;c.save();c.globalAlpha=a;c.fillStyle='#fff8e0';c.shadowColor='#ffd070';c.shadowBlur=20*k;c.beginPath();for(let j=0;j<8;j++){const rr=j%2?r*.22:r,an=j*TAU/8;c.lineTo(x+Math.cos(an)*rr,y+Math.sin(an)*rr)}c.fill();c.restore()}
}
