const {chromium}=require('playwright'),fs=require('fs');const A='/home/user/second-app/assets/';const d=(f,m)=>`data:image/${m};base64,`+fs.readFileSync(A+f).toString('base64');
const W=+process.argv[2],NW=4,N=60;(async()=>{fs.mkdirSync('/tmp/gem/f',{recursive:true});fs.mkdirSync('/tmp/cp/s',{recursive:true});
const b=await chromium.launch(),p=await b.newPage({viewport:{width:1080,height:1920}});
const k=1080/392,col=78*k,sz=78.4*.84*k,names=['Zoya','Sana','Ali','Bilal','','','','','',''];
const cols=[['#ffb48a','#b8527a'],['#ff9ec4','#a83b8f'],['#8fc4ff','#3f5fc4'],['#a5e0b0','#2f8b74']];
const pic=i=>`<div style="width:${sz}px;height:${sz}px;border-radius:50%;box-sizing:border-box;border:4px solid #ffd98a;overflow:hidden;background:linear-gradient(${cols[i]})"><svg viewBox="0 0 100 100"><circle cx="50" cy="40" r="17" fill="#fffd"/><path d="M16 100C18 70 34 62 50 62S82 70 84 100Z" fill="#fffd"/></svg></div>`;
let seats='';for(let i=0;i<10;i++)seats+=`<div style="width:${col}px;height:${sz+34*k}px;position:relative;display:flex;flex-direction:column;align-items:center">${i<4?pic(i):`<img src="${d('seat_empty.png','png')}" width=${sz} height=${sz} style="object-fit:contain">`}<div style="font:700 ${i<4?15*k:12*k}px 'Noto Sans','DejaVu Sans';margin-top:8px;color:${i<4?'#fff':'#fffa'}">${i<4?names[i]:'NO.'+(i+1)}</div></div>`;
const art=264*1; const w=sz*1.35;
await p.setContent(`<body style="margin:0;width:1080px;height:1920px;position:relative;overflow:hidden;background:#160720 url(${d('room_bg_royal.jpg','jpeg')}) center/cover;color:#fff;text-align:center"><div style="position:absolute;inset:0;background:linear-gradient(#12051ecc,#12051e88)"></div>
<div style="position:absolute;top:84px;width:100%;font:900 84px 'Noto Sans','DejaVu Sans';color:#ffe0ec;text-shadow:0 0 30px #ff2f8a">Crystal CP</div>
<canvas id=big width=960 height=960 style="position:absolute;left:60px;top:190px"></canvas>
<div style="position:absolute;top:1160px;width:100%;font:700 40px 'Noto Sans','DejaVu Sans';color:#ffd98a">Room mein, dono mic ke beech</div>
<div id=r style="position:absolute;left:${(1080-5*col)/2}px;top:1290px;width:${5*col+2}px;display:flex;flex-wrap:wrap">${seats}</div>
<canvas id=micart width=264 height=264 style="position:absolute;width:${w}px;height:${w}px;left:${(1080-5*col)/2+2*col-w/2}px;top:${1290+sz/2-w/2}px"></canvas></body>`);
for(const f of['/tmp/cp/art.js','/tmp/gem/bf.js'])await p.addScriptTag({content:fs.readFileSync(f,'utf8')});
const G={};for(const n of['red','pink'])G[n]=[...Array(8).keys()].map(i=>'data:image/png;base64,'+fs.readFileSync(`/tmp/gem/${n}${i}.png`).toString('base64'));
await p.evaluate(async G=>{window.I=Object.fromEntries(await Promise.all(Object.entries(G).map(async([n,l])=>[n,await Promise.all(l.map(async s=>{const i=new Image;i.src=s;await i.decode();return i}))])))},G);
for(let i=W;i<N;i+=NW){await p.evaluate(i=>{bf(big.getContext('2d'),960,i/60,I);bf(micart.getContext('2d'),264,i/60,I)},i);
 await p.screenshot({path:`/tmp/gem/f/${String(i).padStart(3,'0')}.png`});}
fs.mkdirSync('/tmp/gem/a',{recursive:true});for(let i=W;i<40;i+=NW){const u=await p.evaluate(i=>{bf(micart.getContext('2d'),264,i/40,I);return micart.toDataURL()},i);fs.writeFileSync(`/tmp/gem/a/${String(i).padStart(2,'0')}.png`,Buffer.from(u.split(',')[1],'base64'))}
await b.close()})()