exec(open('page2.py').read().split('import os\nP={')[0])
O='/tmp/bl/o/'
T3={'moti':dict(pg='linear-gradient(#fff 26%,#f1f4f9 45%,#fbfcfe 70%,#e9eef5)',ink='#28304a',on='#c21543',bar='#ffffff,#dfe6f0 60%,#c9d3e2',btn='#e8486c,#b4123c',bl='#3a4460'),
 'firozi':dict(pg='linear-gradient(#fffdf2 26%,#e2faf6 45%,#f4fffc 70%,#c9f3ed)',ink='#083f45',on='#c21543',bar='#ffffff,#c4f3ec 60%,#8fdfd6',btn='#18b0ac,#0a7a80',bl='#0c4a50'),
 'cream':dict(pg='linear-gradient(#fffaf0 26%,#fbf1dc 45%,#fffaf0 70%,#f3e2c0)',ink='#4a3010',on='#b0123c',bar='#fffdf6,#f8e8c6 60%,#e6cd98',btn='#2aa57a,#0c6e4c',bl='#5a3c14')}
def ph(kind,l,c,s,x,y,top=None):
    d=s*.52; fr='cp' if kind=='cp' else kind; w=kind!='cp'; hh=s
    return f'<div style="position:absolute;left:{x}px;top:{y}px;width:{s}px;height:{s}px"><div style="position:absolute;left:{s*.5-d/2}px;top:{s*.477-d/2}px;width:{d}px;height:{d}px;border-radius:50%;background:radial-gradient(circle at 34% 26%,#fff9,#fff0 50%),{c};color:#fff;font-weight:900;font-size:{d*.5}px;display:flex;align-items:center;justify-content:center;text-shadow:0 1px 2px #0006">{l}</div><img src="{O}ph_{fr}.png" style="position:absolute;inset:0;width:100%;height:100%;filter:drop-shadow(0 1.5px 2px #0008)">'+(f'<div style="position:absolute;left:0;right:0;top:{s*(.815 if s>55 else .80)}px;transform:translateY(-50%);text-align:center;font-weight:900;font-size:{s*.115}px;color:#4a1a00">Top{top}</div>' if top else '')+'</div>'
def cards3():
    R=''
    for k,nm,jw in (('charm','Charm','star'),('cp','CP','heart'),('family','Family','crown')):
        if k=='cp': p=ph('cp','A','#f03a7a',65,2,45)+ph('cp','S','#3a80f0',65,62,45)
        else:
            L,cs=('ZKH',('#a02ce0','#e8467a','#0fa86a')) if k=='charm' else ('MRS',('#1c60e0','#e0a020','#d83a5a'))
            p=ph(k,L[1],cs[1],50,-1,59,2)+ph(k,L[2],cs[2],50,80,59,3)+ph(k,L[0],cs[0],67,31,44,1)
        jx=dict(star='width:66px;right:-7px;top:-5px',heart='width:66px;right:-6px;top:-6px',crown='width:66px;right:-7px;top:-9px')[jw]
        R+=f'<div style="position:relative;width:129px;height:112px"><img src="a/bgc_{k}.png" style="position:absolute;left:0;top:18px;width:129px;height:94px;filter:drop-shadow(0 3px 5px #0006)"><img src="{O}j_{jw}.png" style="position:absolute;{jx};filter:drop-shadow(0 2px 4px #0008)"><div style="position:absolute;left:11px;top:23px;color:#fff;font-weight:900;font-size:15.5px;text-shadow:0 1px 3px #000a">{nm}</div>{p}</div>'
    return R
def bar3(on,t):
    h=T3[t]
    f=''.join(f'<img src="a/fw_{c}.png" style="position:absolute;left:{x}px;top:{y}px;width:{w}px;opacity:.9;mix-blend-mode:multiply">' for c,x,y,w in ())
    return f'''<div style="position:absolute;left:3px;width:406px;height:90px;bottom:7px"><div style="position:absolute;left:10px;right:10px;top:21px;bottom:9px;border-radius:32px;background:linear-gradient(#ffffffcc,#fff0 45%),linear-gradient({h['bar']});box-shadow:0 5px 12px #0006,inset 0 -6px 10px #0001"></div><img src="a/fws1.png" style="position:absolute;left:62px;top:23px;width:38px"><img src="a/fws2.png" style="position:absolute;left:142px;top:42px;width:32px"><img src="a/fws3.png" style="position:absolute;right:64px;top:23px;width:38px"><img src="{O}nbar.png" style="position:absolute;inset:0;width:100%;height:100%;filter:drop-shadow(0 2px 3px #0006)"><div style="position:absolute;left:24px;right:24px;top:26px;display:flex">'''+''.join(f'<div style="flex:1;text-align:center;position:relative;line-height:13px;font-size:11.5px;font-weight:{900 if n==on else 700};color:{h["on"] if n==on else h["bl"]}"><img src="{O}ic_{n}.png" style="height:{31 if n==on else 28}px;margin:{0 if n==on else 3}px auto 0;display:block;filter:drop-shadow(0 2px 2px #0006){" drop-shadow(0 0 5px #ffd34d)" if n==on else ""}">{l}{"<span class=bg style=\'right:14px;top:0\'>9</span>" if n=="msg" else ""}</div>' for n,l in N)+'</div></div>'
def top3(t): return f'<img class=hd src="a/header_{t}.png" style="-webkit-mask-image:linear-gradient(#000 74%,transparent)"><div class=st><span>12:00</span><span>5G ▮</span></div>'
M={1:'#fff6c8,#f0b32c 25%,#fff3b0 45%,#b8720c 65%,#ffd866 85%,#b06a08',2:'#fff,#a9b6c8 25%,#fff 45%,#7d8ba0 65%,#e8eef6 85%,#8492a8',3:'#ffe9da,#d08a62 25%,#ffe0cc 45%,#91502e 65%,#f0b494 85%,#8c4a2a'}
def rooms3(n=4):
    rooms=[('Mehfil-e-Lahore 🌸','🇵🇰','1002407','Khush aamdeed, sab ko salam',320,16,'rose','home_header_bg.jpg','RZHKN'),('Chill Vibes 😉','🇵🇰','1002417','WELCOME EveryOne',80,8,'crystal','bg_galaxy2.jpg','KN'),('Dhaka Adda 🔥','🇧🇩','1002427','Music and masti',240,5,'emerald','bg_desert.jpg','ZHKNB'),('City Point','🇦🇪','1002437','EVERYONE WELCOME ❤️',160,3,'amethyst','bg_stage.jpg','ASM')]
    R=''
    for i,(tt,f,nn,m,ht,l,fr,p,us) in enumerate(rooms[:n]):
        c1,c2,e=P5[(0,1,2,3)[i]]; g=M.get(i+1); us=''.join(f'<div style="margin-right:-7px">{av(u,cols[k],23)}</div>' for k,u in enumerate(us))
        bd=f'border:3px solid transparent;background:linear-gradient(165deg,#ffffff,{c1} 40%,{c2}) padding-box,linear-gradient(135deg,{g}) border-box;box-shadow:0 4px 10px #0004' if g else card('#fff',c2,e)
        cr=f'<img src="{O}crest{i+1}.png" style="position:absolute;right:-6px;top:-12px;width:57px;filter:drop-shadow(0 2px 3px #0006)">' if g else ''
        R+=f'''<div style="position:relative;height:108px;margin-bottom:12px"><div style="position:absolute;inset:0 0 0 20px;border-radius:17px;{bd}"></div><div style="position:absolute;left:6px;top:13px;width:80px;height:80px;background:url({A}{p}) center/cover"></div><img src="{O}rf_{fr}.png" style="position:absolute;left:-3px;top:4px;width:98px;height:98px;filter:drop-shadow(0 2px 4px #0005)"><div style="position:absolute;left:104px;top:8px;right:12px;color:#241830"><div style="font-size:16.5px;font-weight:800">{tt}</div><div style="font-size:13.5px;color:{e};font-weight:800;margin:3px 0;filter:brightness(.72)">{f} Room:{nn}</div><div style="display:flex">{us}</div><div style="font-size:12.5px;color:#544a60;margin-top:4px">{m}</div></div>
<div style="position:absolute;right:{13 if not g else 12}px;top:{13 if not g else 47}px;display:flex;align-items:center;gap:3px;font-weight:900;font-size:13px;color:#6a3a00"><img src="{O}crown.png" style="height:19px;filter:drop-shadow(0 1px 1px #0005)">Lv.{l}</div>
<div style="position:absolute;right:12px;bottom:9px;border-radius:14px;padding:2px 10px;color:#fff;font-weight:800;font-size:13.5px;border:1.4px solid #fff;background:linear-gradient(180deg,#ffffff77,#fff0 48%),{e};box-shadow:0 2px 4px {e}88">🔥 {ht}</div>{cr}</div>'''
    return R
def ban(): return f'<div style="position:relative;height:100%;border-radius:13px;border:2.5px solid transparent;background:linear-gradient(135deg,{M[1]}) border-box;box-shadow:0 4px 9px #0005"><div style="position:absolute;inset:0;border-radius:10.5px;background:url(a/ban2027.png) center/cover;overflow:hidden"></div><img src="a/hello3.png" style="position:absolute;right:10px;top:3px;height:92px"><div style="position:absolute;bottom:5px;left:0;right:0;text-align:center;font-size:0">'+''.join(f'<i style="display:inline-block;width:{12 if k==0 else 5}px;height:5px;border-radius:3px;margin:0 2px;background:{"#fff" if k==0 else "#fff9"}"></i>' for k in range(4))+'</div></div>'
def home3(t):
    h=T3[t]; b=f'background:linear-gradient(#ffffff66,#fff0 48%),linear-gradient({h["btn"]});border:1.6px solid #fff;box-shadow:0 2px 6px #0005'
    chips=''.join(f'<div style="border-radius:22px;padding:7px 15px;font-weight:700;font-size:14.5px;'+(b+';color:#fff' if k==0 else f'{card("#fff",P5[k*2][1],P5[k*2][2])};border:1.6px solid transparent;color:#241830')+f'">{c}</div>' for k,c in enumerate(['🔥 Hot','🇵🇰 Pakistan','🇧🇩 Bangladesh']))
    ic=lambda d:f'<div style="width:37px;height:37px;border-radius:50%;{b};display:flex;align-items:center;justify-content:center"><svg width=21 height=21 viewBox="0 0 24 24" fill="#fff"><path d="{d}"/></svg></div>'
    return f'''<div class=s style="background:{h['pg']}">{top3(t)}
<div class=ab style="left:20px;right:12px;top:96px;display:flex;align-items:center;gap:17px;color:{h['ink']};font-weight:800;font-size:17px;text-shadow:0 0 5px #fff,0 0 10px #fff"><span>My</span><span style="font-size:24px;font-weight:900">Popular<i style="display:block;height:4px;border-radius:2px;background:{h['on']}"></i></span><span>New</span><span style="flex:1">Video</span>{ic("M12 3 2 12h3v8h6v-6h2v6h6v-8h3z")}{ic("M10 3a7 7 0 1 0 4.3 12.5l5 5 1.7-1.7-5-5A7 7 0 0 0 10 3zm0 2.4a4.6 4.6 0 1 1 0 9.2 4.6 4.6 0 0 1 0-9.2z")}</div>
<div class=ab style="left:11px;width:390px;top:141px;height:100px">{ban()}</div>
<div class=ab style="left:7px;right:7px;top:243px;display:flex;justify-content:space-between">{cards3()}</div>
<div class=ab style="left:12px;top:366px;display:flex;gap:8px">{chips}</div><div class=ab style="left:12px;right:14px;top:420px">{rooms3()}</div>{bar3("home",t)}</div>'''
def old():
    R=''
    for a,nm,hol in [('charm','Charm',[('Z',.501,.597,.385)]),('cp','CP',[('A',.292,.552,.30),('S',.709,.552,.30)]),('family','Family',[('M',.501,.577,.335)])]: R+=f'<div style="position:relative;width:129px;height:112px">'+''.join(f'<div style="position:absolute;left:{(x-d/2)*129}px;top:{y*116-d*64.5}px;width:{d*129}px;height:{d*129}px;border-radius:50%;background:#d8542c;color:#fff;font-weight:800;font-size:15px;display:flex;align-items:center;justify-content:center">{u}</div>' for u,x,y,d in hol)+f'<img src="old/{a}.webp" style="position:absolute;left:0;width:129px;height:116px"></div>'
    return R
cap=lambda x:f'<div style="font-weight:900;font-size:17px;color:#28304a;margin:0 0 6px 4px">{x}</div>'
Q={f'h3_{t}':home3(t) for t in T3}
Q['c3']=f'<div class=s style="height:660px;background:#f3f5f9;padding:12px 7px 0">{cap("Pehle (app mein abhi)")}<div style="display:flex;justify-content:space-between;height:120px">{old()}</div>{cap("Naya")}<div style="display:flex;justify-content:space-between">{cards3()}</div><div style="padding:16px 5px 0">{rooms3(2)}</div>{bar3("home","moti").replace("bottom:7px","bottom:10px")}</div>'
for k,v in Q.items(): open(f'q_{k}.html','w').write(f'<meta charset=utf8><style>{css}</style>{v}')


def msgs3(t):
    h=T3[t]; P=[('Ayesha','Room mein aa jao','100245','22:31',2),('Hamza','Happy New Year! 🎆','100318','21:50',1),('Noor','[Picture]','100127','20:14',0),('Bilal','Kal milte hain','100562','18:02',0),('Zara','You followed Zara - say hi!','100733','30/12',0),('Usman','ok boss','100410','30/12',0),('Maryam','Shukriya gift ke liye 🌹','100298','29/12',0),('Saad','Salam','100654','29/12',0)]
    q=[('Official','M4 10v4h3l6 4V6L7 10zM16 8a5 5 0 0 1 0 8',3),('Coins','M12 4a8 8 0 1 0 .01 0M12 8v8M9.500 10h4a1.500 1.500 0 0 1 0 3h-3',2)]
    TL=''.join(f'<div style="flex:1;height:60px;border-radius:18px;border:2px solid transparent;background:linear-gradient(#ffffff70,#fff0 46%) padding-box,linear-gradient(120deg,{c}) padding-box,linear-gradient(135deg,{M[1]}) border-box;box-shadow:0 4px 9px #0004;display:flex;align-items:center;gap:11px;padding-left:20px;color:#fff;font-weight:800;font-size:16px;text-shadow:0 1px 2px #0006"><svg width=32 height=32 viewBox="0 0 24 24" fill=none stroke="#fff" stroke-width=1.9 stroke-linecap=round stroke-linejoin=round><path d="{d}"/></svg>{n}</div>' for (n,d,_),c in zip(q,('#7a2ad8,#b070ff','#0b8a5a,#3ad09a')))
    R=''.join(f'<div style="height:65px;margin-bottom:8px;border-radius:17px;border:2px solid transparent;background:linear-gradient(165deg,#fff,{P5[i%5][0]} 45%,{P5[i%5][1]}) padding-box,{G%(P5[i%5][2],P5[i%5][2])} border-box;box-shadow:0 3px 8px #0003;display:flex;align-items:center;gap:12px;padding:0 13px 0 10px;color:#241830">{av(n[0],P5[i%5][2],46)}<div style="flex:1"><div style="font-weight:800;font-size:15.5px">{n} <span style="color:{P5[i%5][2]};font-size:11px;filter:brightness(.72)">ID {d}</span></div><div style="color:#544a60;font-size:13.5px;margin-top:3px">{m}</div></div><div style="text-align:right;color:#544a60;font-size:11.5px">{tm}{"<br><span style=\'display:inline-block;margin-top:5px;background:linear-gradient(#ff5a80,#d01040);color:#fff;border-radius:10px;padding:2px 7px;font-weight:800\'>%d</span>"%u if u else ""}</div></div>' for i,(n,m,d,tm,u) in enumerate(P))
    return f'<div class=s style="background:{h["pg"]}">{top3(t)}<div class=ab style="left:18px;top:104px;color:{h["ink"]};font-weight:900;font-size:22px;text-shadow:0 0 6px #fff,0 0 10px #fff">Messages</div><div class=ab style="left:12px;right:12px;top:146px;display:flex;gap:10px">{TL}</div><div class=ab style="left:12px;right:12px;top:219px">{R}</div>{bar3("msg",t)}</div>'
def games3(t):
    T[t]=dict(pg=T3[t]['pg'],btn=T3[t]['btn']); g=games(t); g=g[:g.index('<div class=bub>')]; return g+bar3('games',t)+'</div>'
W=lambda t,l,p=None:f'<div style="width:412px"><div style="font-weight:900;font-size:25px;text-align:center;color:#28304a;padding:12px 0">{l}</div><div style="border-radius:26px;overflow:hidden;box-shadow:0 6px 18px #0004">{p or home3(t)}</div></div>'
v='<div id=w style="width:1320px;background:#fff;padding:0 18px 18px;display:flex;justify-content:space-between">'+W('moti','1. Moti safed, silver')+W('firozi','2. Halka firozi')+W('cream','3. Cream champagne')+'</div>'
open('q_all.html','w').write(f'<meta charset=utf8><style>{css}</style>{v}')

v='<div id=w style="width:890px;background:#fff;padding:0 18px 18px;display:flex;justify-content:space-between">'+W('moti','Messages',msgs3('moti'))+W('moti','Games',games3('moti'))+'</div>'
open('q_mg.html','w').write(f'<meta charset=utf8><style>{css}</style>{v}')
