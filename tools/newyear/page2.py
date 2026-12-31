A='/home/user/second-app/assets/'; O='/tmp/bl/o/'
exec(open('page.py').read().split("N=[('home'")[0].split('import html')[1].join(['','']) if 0 else '')
css=open('page.py').read().split("css='''")[1].split("'''")[0]
css+='''
.sh{border:1.6px solid transparent;border-radius:16px;position:relative}
.gl{position:absolute;left:3px;right:3px;top:2px;height:44%;border-radius:14px 14px 40% 40%/14px 14px 14px 14px;background:linear-gradient(#ffffffb0,#ffffff18);pointer-events:none}
.dk .gl{background:linear-gradient(#ffffff40,#ffffff08)}'''
G='linear-gradient(135deg,#fff,%s 25%%,#fff8 45%%,%s 70%%,#ffe9a8)'
def card(c1,c2,e): return f'background:linear-gradient(165deg,{c1},{c2}) padding-box,{G%(e,e)} border-box;box-shadow:0 4px 11px {e}66'
T={'neela':dict(pg='linear-gradient(#ffd9b0 26%,#f3dcff 42%,#dfe4ff 70%,#e9d8ff)',dk='linear-gradient(#2a1470,#150a42 50%,#2c1160)',on='#7a2cf0',bar='#4a1fb0,#24105e 60%,#5a1f9a',btn='#a45cff,#5a1fe0',bn='A: Neela aur jamni'),
   'gulabi':dict(pg='linear-gradient(#ffe0c0 26%,#ffd9ea 42%,#ffe4f1 70%,#ffd0e6)',dk='linear-gradient(#7a1050,#3c0830 50%,#6a1048)',on='#ee2a78',bar='#c01f70,#5a0c44 60%,#a01a5a',btn='#ff6aa8,#d81464',bn='B: Gulabi'),
   'sunset':dict(pg='linear-gradient(#ffe2b0 26%,#ffeedd 42%,#fff5ea 70%,#ffe2c8)',dk='linear-gradient(#6a1838,#2c0c20 50%,#5a1a20)',on='#f0641e',bar='#c23a2a,#5e1030 60%,#a8401a',btn='#ffa24a,#e0481a',bn='C: Hamara apna orange')}
P5=[('#fff0f6','#ffc4dc','#f0408a'),('#f0f7ff','#bfdcff','#2c80f0'),('#f1fff8','#b4f0d2','#10b070'),('#f7f1ff','#d6c0ff','#8a40f0'),('#fff6ea','#ffd8a4','#f58a20')]
D5=[('#c0287099','#5a104099','#ff7ab4'),('#2a62d099','#12256e99','#7ab8ff'),('#12906099','#06403a99','#5ae8b0'),('#8038d899','#34126899','#c79aff'),('#d0602099','#5a201899','#ffb870')]
N=[('home','Home'),('live','Live'),('games','Games'),('msg','Chat'),('me','Me')]
def top(t): return f'<img class=hd src="a/header_{t}.png" style="-webkit-mask-image:linear-gradient(#000 72%,transparent)"><div class=st><span>12:00</span><span>5G ▮</span></div>'
def bub(on):
    return '<div class=bub>'+''.join(f'<div><img src="{A}home_bubble.webp" style="{"filter:brightness(1.25) drop-shadow(0 0 7px #ffd34d)" if n==on else ""}"><img class=i src="a/cnav_{n}.png"><img src="{A}home_bubble_shine.webp">{"<span class=bg style=\'right:-2px;top:-2px\'>9</span>" if n=="msg" else ""}</div>' for n,l in N)+'</div>'
def bar(on,t):
    c=T[t]['bar']
    return f'<div class="bar" style="height:78px"><div class="in" style="inset:8px 9px;background:linear-gradient(180deg,#ffffff50,#ffffff10 42%,#0000 43%),linear-gradient(180deg,{c})"></div><div class="r">'+''.join(f'<div style="position:relative" class="{"on" if n==on else ""}"><img class=i src="a/cnav_{n}.png">{l}{"<span class=bg style=\'right:20%\'>9</span>" if n=="msg" else ""}</div>' for n,l in N)+f'</div><img class=fr src="{O}bar.png"></div>'
def av(l,c,s,b='#fff'): return f'<div class=av style="width:{s}px;height:{s}px;background:radial-gradient(circle at 35% 28%,#fffa,#fff0 45%),{c};font-size:{int(s*.42)}px;border-color:{b};box-shadow:0 1px 4px #0005">{l}</div>'
cols=['#4a5ae8','#9a34d8','#0fa86a','#2288f0','#f03a6a']
def cards():
    R=''
    for art,nm,hol,rb,tx in [('charm','Charm',[('Z',.504,.561,.40,'#a02ce0')],.843,'#4a1080'),('cp','CP',[('A',.304,.514,.285,'#f03a7a'),('S',.722,.514,.285,'#3a80f0')],.80,'#c01858'),('family','Family',[('M',.50,.525,.35,'#1c60e0')],.812,'#10306a')]:
        R+='<div style="position:relative;width:129px;height:116px">'+f'<img src="a/card_{art}.png" style="position:absolute;inset:0;width:100%;height:100%;filter:drop-shadow(0 3px 5px #0005)">'+''.join(f'<div style="position:absolute;left:{(x-d/2)*129}px;top:{y*116-d*64.5}px">{av(u,c,round(d*129),"#ffe28a")}</div>' for u,x,y,d,c in hol)+f'<div style="position:absolute;top:{rb*116-7}px;width:100%;text-align:center;font-weight:900;font-size:10.5px;color:{tx}">TOP 1</div></div>'
    return R
NM='<div style="display:flex;justify-content:space-between;padding:0 6px">'+''.join(f'<span style="width:129px;text-align:center;font-weight:900;font-size:14px;color:{c}">{n}</span>' for n,c in [('Charm','#7a24d8'),('CP','#e8286e'),('Family','#1c62e0')])+'</div>'
def home(t,bot):
    h=T[t]
    rooms=[('Mehfil-e-Lahore 🌸','🇵🇰','1002407','Khush aamdeed, sab ko salam',320,16,'rose','home_header_bg.jpg','RZHKN'),('Chill Vibes 😉','🇵🇰','1002417','WELCOME EveryOne',80,8,'crystal','bg_galaxy2.jpg','KN'),('Dhaka Adda 🔥','🇧🇩','1002427','Music and masti',240,5,'emerald','bg_desert.jpg','ZHKNB'),('City Point','🇦🇪','1002437','EVERYONE WELCOME ❤️',160,3,'amethyst','bg_stage.jpg','ASM')]
    R=''
    for i,(tt,f,n,m,ht,l,fr,p,us) in enumerate(rooms):
        c1,c2,e=P5[i]
        us=''.join(f'<div style="margin-right:-7px">{av(u,cols[k],23)}</div>' for k,u in enumerate(us))
        R+=f'''<div style="position:relative;height:110px;margin-bottom:9px"><div class=sh style="position:absolute;inset:0 0 0 22px;{card(c1,c2,e)}"><div class=gl></div></div><div style="position:absolute;left:6px;top:14px;width:80px;height:80px;background:url({A}{p}) center/cover"></div><img src="{O}rf_{fr}.png" style="position:absolute;left:-3px;top:5px;width:98px;height:98px;filter:drop-shadow(0 2px 4px #0005)"><div style="position:absolute;left:104px;top:7px;right:12px;color:#2a1030"><div style="font-size:16.5px;font-weight:800">{tt}</div><div style="font-size:13.5px;color:{e};font-weight:800;margin:4px 0;filter:brightness(.82)">{f} Room:{n}</div><div style="display:flex">{us}</div><div style="font-size:12.5px;color:#5a4a66;margin-top:5px">{m}</div></div>
<div style="position:absolute;right:12px;top:10px;display:flex;align-items:center;gap:3px;font-weight:900;font-size:13px;color:{e};filter:brightness(.85)"><img src="{O}crown.png" style="height:22px;filter:brightness(1.25) drop-shadow(0 1px 1px #0005)">Lv.{l}</div>
<div style="position:absolute;right:11px;bottom:8px;border-radius:14px;padding:2px 10px;color:#fff;font-weight:800;font-size:13.5px;border:1.4px solid #fff;background:linear-gradient(180deg,#ffffff88,#fff0 48%),{e};box-shadow:0 2px 4px {e}88">🔥 {ht}</div></div>'''
    chips=''.join(f'<div class=sh style="border-radius:22px;padding:7px 15px;font-weight:700;font-size:14.5px;{card(*P5[k])};color:{"#fff" if k==0 else "#2a1030"};{"background:linear-gradient(#ffffff66,#fff0 48%),linear-gradient("+h["btn"]+");border-color:#fff" if k==0 else ""}">{c}</div>' for k,c in enumerate(['🔥 Hot','🇵🇰 Pakistan','🇧🇩 Bangladesh']))
    ic=lambda d:f'<div style="width:37px;height:37px;border-radius:50%;border:2px solid #fff;background:linear-gradient(180deg,#ffffff99,#fff0 48%),linear-gradient({h["btn"]});display:flex;align-items:center;justify-content:center;box-shadow:0 2px 6px #0007"><svg width=21 height=21 viewBox="0 0 24 24" fill="#fff"><path d="{d}"/></svg></div>'
    return f'''<div class=s style="background:{h['pg']}">{top(t)}
<div class=ab style="left:20px;right:12px;top:98px;display:flex;align-items:center;gap:17px;color:#fff;font-weight:700;font-size:17px;text-shadow:0 1px 5px #204"><span>My</span><span style="font-size:24px;font-weight:900">Popular<i style="display:block;height:4px;border-radius:2px;background:#fff"></i></span><span>New</span><span style="flex:1">Video</span>{ic("M12 3 2 12h3v8h6v-6h2v6h6v-8h3z")}{ic("M10 3a7 7 0 1 0 4.3 12.5l5 5 1.7-1.7-5-5A7 7 0 0 0 10 3zm0 2.4a4.6 4.6 0 1 1 0 9.2 4.6 4.6 0 0 1 0-9.2z")}</div>
<div class=ab style="left:11px;top:143px;width:390px;height:97px"><div style="position:absolute;inset:9px;border-radius:9px;background:url({A}home_gift_banner.webp) center/cover"></div><img src="{O}banner.png" style="position:absolute;inset:0;width:100%;height:100%;filter:drop-shadow(0 3px 5px #0005)"><div style="position:absolute;left:52px;top:27px;font-weight:900;text-align:center;font-size:12px;color:#fff;text-shadow:0 1px 4px #700">Come and get your<br><span style="font-size:20px">Custom Gift !</span></div></div>
<div class=ab style="left:7px;right:7px;top:243px;display:flex;justify-content:space-between">{cards()}</div><div class=ab style="left:0;right:0;top:360px">{NM}</div>
<div class=ab style="left:12px;top:383px;display:flex;gap:8px">{chips}</div><div class=ab style="left:12px;right:12px;top:430px">{R}</div>{bot}</div>'''
def msgs(t):
    h=T[t]
    q=[('Official','M4 10v4h3l6 4V6L7 10zM16 8a5 5 0 0 1 0 8'),('Coins','M12 4a8 8 0 1 0 .01 0M12 8v8M9.500 10h4a1.500 1.500 0 0 1 0 3h-3')]
    dc=lambda k:f'background:linear-gradient(110deg,{D5[k][0]},{D5[k][1]}) padding-box,linear-gradient(135deg,#fff,{D5[k][2]} 25%,#ffffff55 45%,{D5[k][2]} 75%,#ffe9a8) border-box;box-shadow:0 3px 10px #0006'
    tiles=''.join(f'<div class="sh dk" style="flex:1;height:60px;border-radius:18px;display:flex;align-items:center;gap:11px;padding-left:20px;color:#fff;font-weight:700;font-size:15px;{dc(k)};background-color:#201050"><div class=gl></div><svg width=32 height=32 viewBox="0 0 24 24" fill=none stroke="#fff" stroke-width=1.7 stroke-linecap=round stroke-linejoin=round><path d="{d}"/></svg>{n}</div>' for k,(n,d) in zip((3,1),q))
    P=[('Ayesha','Room mein aa jao','100245','22:31',2),('Hamza','Happy New Year! 🎆','100318','21:50',1),('Noor','[Picture]','100127','20:14',0),('Bilal','Kal milte hain','100562','18:02',0),('Zara','You followed Zara - say hi!','100733','30/12',0),('Usman','ok boss','100410','30/12',0),('Maryam','Shukriya gift ke liye 🌹','100298','29/12',0),('Saad','Salam','100654','29/12',0)]
    R=''.join(f'<div class="sh dk" style="height:65px;margin-bottom:8px;display:flex;align-items:center;gap:12px;padding:0 13px 0 10px;color:#fff;{dc(i%5)}"><div class=gl></div>{av(n[0],D5[i%5][0][:7],46)}<div style="flex:1"><div style="font-weight:800;font-size:15.5px">{n} <span style="color:{D5[i%5][2]};font-size:11px;filter:brightness(1.25)">ID {d}</span></div><div style="color:#f0e4ff;font-size:13.5px;margin-top:3px">{m}</div></div><div style="text-align:right;color:#eaddff;font-size:11.5px">{tm}{"<br><span style=\'display:inline-block;margin-top:5px;background:linear-gradient(#ff6a9a,#f01458);color:#fff;border-radius:10px;padding:2px 7px;font-weight:800\'>%d</span>"%u if u else ""}</div></div>' for i,(n,m,d,tm,u) in enumerate(P))
    return f'''<div class=s style="background:{h['dk']}">{top(t)}
<div class=ab style="left:18px;top:104px;color:#fff;font-weight:900;font-size:22px;text-shadow:0 1px 6px #203">Messages</div>
<img class=fw src="a/fw_blue.png" style="right:-40px;top:500px;width:170px;opacity:.7"><img class=fw src="a/fw_rose.png" style="left:-60px;top:640px;width:190px;opacity:.7"><img class=fw src="a/fw_green.png" style="right:60px;top:300px;width:90px;opacity:.7">
<div class=ab style="left:12px;right:12px;top:146px;display:flex;gap:10px">{tiles}</div><div class=ab style="left:12px;right:12px;top:219px">{R}</div>{bub("msg")}</div>'''
def games(t):
    h=T[t]
    L=[('dt','Dragon Tiger'),('fr','Fast Racers'),('ft','Fruit Turntable'),('s7','Super 777'),('ol','Olympus'),('mj','Mega Jackpot'),('gs','Gem Slot'),('sr','Speed Racing'),('gk','Greedy King'),('tt','Tic Tac Toe'),('qz','Quiz Battle'),('wd','Word Challenge')]
    V=[('#ff6aa8','#c01060'),('#5ab0ff','#1450d0'),('#4ae0a0','#0a8a5a'),('#b07aff','#5a1cd0'),('#ffb04a','#e05a10')]
    c=''.join(f'<div style="position:relative;height:128px"><div class=sh style="position:absolute;inset:14px 0 0;border-radius:18px;border-width:2.2px;background:radial-gradient(80% 50% at 50% 30%,#ffffff66,#fff0) padding-box,linear-gradient({V[(i*2+i//3)%5][0]},{V[(i*2+i//3)%5][1]}) padding-box,linear-gradient(135deg,#fff,{V[(i*2+i//3)%5][0]} 30%,#fff 50%,{V[(i*2+i//3)%5][0]} 75%,#ffe9a8) border-box;box-shadow:0 5px 10px {V[(i*2+i//3)%5][1]}66,inset 0 -8px 12px #0002"><div class=gl style="height:38%;background:linear-gradient(#ffffff90,#ffffff08)"></div></div><img src="{A}wg_g_{k}.webp" style="position:absolute;left:50%;margin-left:-40px;width:80px;height:80px;object-fit:contain;filter:drop-shadow(0 3px 5px #0006)"><div style="position:absolute;bottom:13px;left:2px;right:2px;text-align:center;color:#fff;font-weight:800;font-size:14px;text-shadow:0 1px 3px #0009">{n}</div></div>' for i,(k,n) in enumerate(L))
    pill=lambda i,n:f'<div style="border:1.4px solid #fff;border-radius:16px;padding:3px 12px 3px 4px;background:linear-gradient(#ffffff50,#fff0 48%),#30105acc;color:#fff;font-weight:800;font-size:14px;display:flex;gap:5px;align-items:center"><img src="{A}{i}" style="width:23px;height:23px;object-fit:contain">{n}</div>'
    b=f'background:linear-gradient(#ffffff77,#fff0 48%),linear-gradient({h["btn"]});border:1.4px solid #fff'
    return f'''<div class=s style="background:{h['pg']}">{top(t)}
<div class=ab style="left:14px;right:14px;top:106px;display:flex;gap:9px">{pill('coin.png','152,400')}{pill('wg_bean.webp','3,260')}<span style="flex:1"></span><div style="border-radius:16px;padding:5px 12px;color:#fff;font-weight:800;font-size:13px;{b}">Beans shop</div></div>
<div class=ab style="left:12px;width:388px;top:152px;height:48px;border-radius:24px;display:flex;font-weight:900;font-size:17px;align-items:center;text-align:center;background:#ffffffd8;box-shadow:0 3px 9px #0003"><div style="flex:1;margin:4px;height:40px;line-height:37px;border-radius:20px;color:#fff;{b}">Game center</div><div style="flex:1;color:#6a4a80">Game room</div></div>
<div class=ab style="left:10px;right:10px;top:208px;height:73px;filter:drop-shadow(0 3px 5px #0004)"><img src="{A}wg_banner.webp" style="width:100%;height:100%"></div>
<div class=ab style="left:16px;right:16px;top:290px;display:grid;grid-template-columns:repeat(3,1fr);gap:12px 20px">{c}</div>{bub("games")}</div>'''
import os
P={f'home_{t}':home(t,bub('home')) for t in T}; P['bar']=home('neela',bar('home','neela')); P['msg']=msgs('neela'); P['games']=games('neela')
P['cards']='<div class=s style="height:150px;background:#fff0e4;padding:12px 7px 0"><div style="display:flex;justify-content:space-between">'+cards()+'</div>'+NM.replace('<div style="','<div style="margin-top:2px;')+'</div>'
for k,v in P.items(): open(f'q_{k}.html','w').write(f'<meta charset=utf8><style>{css}</style>{v}')
