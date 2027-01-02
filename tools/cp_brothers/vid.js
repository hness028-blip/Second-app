const {chromium}=require('playwright'),fs=require('fs');const A='/home/user/second-app/assets/';const d=(f,m)=>`data:image/${m};base64,`+fs.readFileSync(A+f).toString('base64');
const W=+process.argv[2],NW=4,N=69;(async()=>{fs.mkdirSync('/tmp/gb/f',{recursive:true});fs.mkdirSync('/tmp/cp/s',{recursive:true});
const b=await chromium.launch(),p=await b.newPage({viewport:{width:1080,height:1920}});
const k=1080/392,col=78*k,sz=78.4*.84*k,names=['Zoya','Sana','Ali','Bilal','','','','','',''];
const cols=[['#ffb48a','#b8527a'],['#ff9ec4','#a83b8f'],['#8fc4ff','#3f5fc4'],['#a5e0b0','#2f8b74']];
const pic=i=>`<div style="width:${sz}px;height:${sz}px;border-radius:50%;box-sizing:border-box;border:4px solid #ffd98a;overflow:hidden;background:linear-gradient(${cols[i]})"><svg viewBox="0 0 100 100"><circle cx="50" cy="40" r="17" fill="#fffd"/><path d="M16 100C18 70 34 62 50 62S82 70 84 100Z" fill="#fffd"/></svg></div>`;
let seats='';for(let i=0;i<10;i++)seats+=`<div style="width:${col}px;height:${sz+34*k}px;position:relative;display:flex;flex-direction:column;align-items:center">${i<4?pic(i):`<img src="${d('seat_empty.png','png')}" width=${sz} height=${sz} style="object-fit:contain">`}<div style="font:700 ${i<4?15*k:12*k}px 'Noto Sans','DejaVu Sans';margin-top:8px;color:${i<4?'#fff':'#fffa'}">${i<4?names[i]:'NO.'+(i+1)}</div></div>`;
const art=270; const w=sz*1.35;
await p.setContent(`<body style="margin:0;width:1080px;height:1920px;position:relative;overflow:hidden;background:#160720 url(${d('room_bg_royal.jpg','jpeg')}) center/cover;color:#fff;text-align:center"><div style="position:absolute;inset:0;background:linear-gradient(#12051ecc,#12051e88)"></div>
<div style="position:absolute;top:84px;width:100%;font:900 84px 'Noto Sans','DejaVu Sans';color:#eaffe0;text-shadow:0 0 30px #3fd02a">Brothers CP</div>
<canvas id=big width=960 height=960 style="position:absolute;left:60px;top:190px"></canvas>
<div style="position:absolute;top:1160px;width:100%;font:700 40px 'Noto Sans','DejaVu Sans';color:#ffd98a">Room mein, dono mic ke beech</div>
<div id=r style="position:absolute;left:${(1080-5*col)/2}px;top:1290px;width:${5*col+2}px;display:flex;flex-wrap:wrap">${seats}</div>
<canvas id=micart width=270 height=270 style="position:absolute;width:${w}px;height:${w}px;left:${(1080-5*col)/2+2*col-w/2}px;top:${1290+sz/2-w/2}px"></canvas></body>`);
await p.addScriptTag({path:'/tmp/gb/br.js'});
const G={};for(const n of['wl','wr','body'])G[n]='data:image/png;base64,'+fs.readFileSync(`/tmp/gb/${n}.png`).toString('base64');
await p.evaluate(async G=>{window.I={};for(const n in G){I[n]=new Image;I[n].src=G[n];await I[n].decode()}},G);
for(let i=W;i<N;i+=NW){await p.evaluate(i=>{br(big.getContext('2d'),960,i/34.5%1,I,'I');br(micart.getContext('2d'),270,i/34.5%1,I,'I')},i);
 await p.screenshot({path:`/tmp/gb/f/${String(i).padStart(3,'0')}.png`});}
if(W==0){for(let i=0;i<23;i++){const u=await p.evaluate(i=>{const c=document.createElement('canvas');c.width=c.height=264;br(c.getContext('2d'),264,i/23,I);return c.toDataURL()},i);fs.writeFileSync(`/tmp/gb/a/${String(i).padStart(2,'0')}.png`,Buffer.from(u.split(',')[1],'base64'))}}
await b.close()})()
