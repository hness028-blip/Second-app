// Brothers CP after the owner's recording (1 Jan): the winged handshake bobs, its wings beat, a green star is born behind
// it again and again and grows, the flag below waves. One loop = 1.15 s, like the recording. 100 units = one mic.
const TAU=Math.PI*2;
function starPath(c,r){const P=[];for(let i=0;i<10;i++){const a=-Math.PI/2+i*Math.PI/5,q=i%2?r*.50:r;P.push([q*Math.cos(a),q*Math.sin(a)])}
 c.beginPath();const mid=(a,b)=>[(a[0]+b[0])/2,(a[1]+b[1])/2];let m=mid(P[9],P[0]);c.moveTo(...m);for(let i=0;i<10;i++){const n=P[(i+1)%10];c.arcTo(P[i][0],P[i][1],n[0],n[1],r*(i%2?.05:.085))}c.closePath()}
function spark(c,x,y,s,a,col='#e9ffb0'){if(a<=.02)return;c.save();c.translate(x,y);c.globalAlpha=a;const g=c.createRadialGradient(0,0,0,0,0,s*1.1);g.addColorStop(0,'rgba(190,255,90,.8)');g.addColorStop(1,'rgba(190,255,90,0)');c.fillStyle=g;c.fillRect(-s*1.2,-s*1.2,s*2.4,s*2.4);c.fillStyle=col;c.beginPath();for(let i=0;i<8;i++){const q=i%2?s*.26:s,an=i*Math.PI/4;c.lineTo(q*Math.cos(an),q*Math.sin(an))}c.fill();c.restore()}
// u = 0..1 in the loop, S = pixels of the square, num = the number on the flag ('' = the app writes it)
function br(ctx,S,u,I,num=''){const k=S/135,w=u*TAU;ctx.clearRect(0,0,S,S);ctx.save();ctx.scale(k,k);ctx.translate(67.5,67.5);
 // stars: a new one every half loop, four alive
 const L=new OffscreenCanvas(S,S),c=L.getContext('2d');c.scale(k,k);c.translate(67.5,67.5);
 const fog=c.createRadialGradient(0,2,2,0,2,58);fog.addColorStop(0,'rgba(150,220,70,.40)');fog.addColorStop(.45,'rgba(70,130,40,.26)');fog.addColorStop(1,'rgba(40,80,20,0)');c.fillStyle=fog;c.fillRect(-67,-67,134,134);
 c.globalCompositeOperation='lighter';c.lineJoin='round';
 for(let i=0;i<4;i++){const p=((i+u*2)%4)/4,r=13+54*Math.pow(p,1.35),al=Math.min(1,p*6)*Math.pow(1-p,.55);
  c.save();c.translate(0,3);starPath(c,r);
  c.filter=`blur(${2.2*k}px)`;c.globalAlpha=al*.55;c.strokeStyle='#8fe03a';c.lineWidth=6;c.stroke();c.filter=`blur(${.8*k}px)`;c.globalAlpha=al*.75;c.strokeStyle='#a4e84e';c.lineWidth=4;c.stroke();c.filter=`blur(${.25*k}px)`;c.globalAlpha=al*.95;c.strokeStyle='#d9ff9a';c.lineWidth=1.5;c.stroke();
  if(p<.3){c.globalAlpha=al*.35*(1-p/.3);c.fillStyle='#b6f060';c.fill()}c.restore()}
 // over the two pictures the stars are faint, as if they ran behind them
 c.globalCompositeOperation='destination-out';for(const s of[-1,1]){const g=c.createRadialGradient(s*59,0,42,s*59,0,51);g.addColorStop(0,'rgba(0,0,0,.6)');g.addColorStop(1,'rgba(0,0,0,0)');c.fillStyle=g;c.beginPath();c.arc(s*59,0,51,0,TAU);c.fill()}
 // soft end at the rim of the square
 c.globalCompositeOperation='destination-in';const e=c.createRadialGradient(0,2,46,0,2,65);e.addColorStop(0,'#000');e.addColorStop(1,'rgba(0,0,0,0)');c.fillStyle=e;c.fillRect(-68,-68,136,136);
 ctx.drawImage(L,-67.5,-67.5,135,135);
 // the emblem
 const Q=19.5/114/ (1269/700),sc=Q, W=I.body.width*sc,H=I.body.height*sc, ox=(527-360)*(1269/700)*sc, oy=(273-105)*(1269/700)*sc;
 ctx.save();ctx.translate(0,-25-2.5*Math.cos(w));
 ctx.imageSmoothingQuality='high';
 for(const s of[-1,1]){ctx.save();ctx.translate(s*12,11);ctx.rotate(s*(.01+.10*Math.cos(w)));ctx.scale(1+.05*Math.cos(w),1);ctx.translate(-s*12,-11);ctx.shadowColor='rgba(200,255,160,.7)';ctx.shadowBlur=1.6*k;ctx.drawImage(s<0?I.wl:I.wr,-ox,-oy,W,H);ctx.restore()}
 ctx.shadowColor='rgba(10,40,0,.55)';ctx.shadowBlur=1.6*k;ctx.drawImage(I.body,-ox,-oy,W,H);ctx.shadowBlur=0;
 // a light runs over the medal once a loop
 const M=new OffscreenCanvas(S,S),m=M.getContext('2d');m.scale(k,k);m.translate(67.5,67.5);m.drawImage(I.body,-ox,-oy,W,H);m.globalCompositeOperation='source-in';const gx=-60+120*u,g=m.createLinearGradient(gx-7,-4,gx+7,4);g.addColorStop(0,'rgba(255,255,255,0)');g.addColorStop(.5,'rgba(255,255,255,.62)');g.addColorStop(1,'rgba(255,255,255,0)');m.fillStyle=g;m.fillRect(-68,-68,136,136);ctx.drawImage(M,-67.5,-67.5,135,135);
 ctx.restore();
 // the flag: cloth in thin strips, the wave runs down, its foot swings
 const fw=20,fh=23,fy=18,N=60,F=new OffscreenCanvas(240,300),f=F.getContext('2d');f.scale(10,10);f.translate(12,1);
 const tip=q=>{f.beginPath();f.moveTo(-fw/2+q,q*.6);f.lineTo(fw/2-q,q*.6);f.lineTo(fw/2-q,fh*.76-q*.3);f.lineTo(0,fh-q*1.2);f.lineTo(-fw/2+q,fh*.76-q*.3);f.closePath()};
 tip(0);let lg=f.createLinearGradient(0,0,0,fh);lg.addColorStop(0,'#c8ffc0');lg.addColorStop(.5,'#3ad060');lg.addColorStop(1,'#9dffae');f.fillStyle=lg;f.fill();
 tip(1.1);lg=f.createLinearGradient(-8,0,8,fh);lg.addColorStop(0,'#1fae49');lg.addColorStop(.5,'#0d7c30');lg.addColorStop(1,'#27b955');f.fillStyle=lg;f.fill();
 f.save();tip(1.1);f.clip();f.fillStyle='rgba(6,70,26,.55)';f.beginPath();f.moveTo(-9,0);f.lineTo(0,7.5);f.lineTo(9,0);f.fill();f.strokeStyle='rgba(170,255,180,.35)';f.lineWidth=.5;f.beginPath();f.moveTo(-9,.4);f.lineTo(0,8);f.lineTo(9,.4);f.stroke();
 for(let i=0;i<2;i++){const y=((u+i*.5)%1)*34-6;const b=f.createLinearGradient(0,y-4,3,y+4);b.addColorStop(0,'rgba(190,255,190,0)');b.addColorStop(.5,'rgba(190,255,190,.38)');b.addColorStop(1,'rgba(190,255,190,0)');f.fillStyle=b;f.fillRect(-10,0,20,fh)}f.restore();
 if(num){f.font='900 14px "Liberation Serif","DejaVu Serif",serif';f.textAlign='center';f.fillStyle='rgba(0,50,15,.8)';f.fillText(num,.4,17.5);f.fillStyle='#effff0';f.fillText(num,0,17.1)}
 ctx.save();ctx.translate(0,fy);ctx.shadowColor='rgba(0,30,5,.5)';ctx.shadowBlur=0;
 for(let i=0;i<N;i++){const t=i/N,dx=1.25*(.25+.75*t)*Math.sin(w-t*2.2),h=30/N;ctx.drawImage(F,0,i*300/N,240,300/N+1,-12+dx,-1+i*h,24,h*1.12)}
 // its rod and the stone
 const rg=ctx.createLinearGradient(0,-1,0,1.4);rg.addColorStop(0,'#ffe3cf');rg.addColorStop(1,'#a85a3c');ctx.fillStyle=rg;ctx.beginPath();ctx.roundRect(-11.6,-.8,23.2,1.9,.9);ctx.fill();
 const ge=(s,a,b)=>{ctx.fillStyle=a;ctx.beginPath();ctx.moveTo(0,-5.2*s);ctx.lineTo(3.5*s,0);ctx.lineTo(0,5.2*s);ctx.lineTo(-3.5*s,0);ctx.fill();if(b){ctx.fillStyle=b;ctx.beginPath();ctx.moveTo(0,-5.2*s);ctx.lineTo(0,5.2*s);ctx.lineTo(-3.5*s,0);ctx.fill()}};ge(1,'#b9694a','#e9a98a');ge(.66,'#ffd9c6','#fff6ef');ctx.restore();
 // sparks
 const b=(ph,n=3)=>Math.max(0,Math.sin(w+ph))**n;
 spark(ctx,-25,-44,5,b(0));spark(ctx,24,-50,4,b(3));spark(ctx,-23,40,4,b(2));spark(ctx,25,34,4.5,b(4.6));spark(ctx,-30,-8,3,b(5.4));spark(ctx,0,-48,4.2,b(1.2),'#fff');
 ctx.restore()}
if(typeof module!=='undefined')module.exports={br}
