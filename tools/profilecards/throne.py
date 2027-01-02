# small golden thrones for the people a user has a CP with (photo goes in the ring), one colour per kind of CP
import sys; sys.path.insert(0,'/tmp/w/src')
from d2 import *
C={'love':((.45,.0,.20),(1,.05,.42),(1,.55,.8)),'brother':((.0,.22,.07),(.02,.68,.25),(.5,1,.6)),'friend':((.0,.10,.45),(.03,.38,1),(.45,.85,1)),'sister':((.20,.0,.45),(.52,.08,1),(.85,.6,1))}
for n,c in C.items():
    reset(330,24); s=bpy.context.scene; s.camera.data.ortho_scale=4.3; s.camera.location=(0,-.28,10); s.render.threads=4
    g,d,p=metal('gold'),metal('dgold'),metal('pale'); A=ramp_mat('A',c,emit=.3); J=gemm('j',c[1]); R=gemm('r',(1,.05,.12)); W=metal('silver')
    ring(1.04,.075,W,.5); ring(1.16,.06,g,.42)
    for i in range(13):
        a=math.radians(-108+18*i); x,y=1.05*math.sin(a),1.05*math.cos(a); e=1-abs(i-6)/6
        blade(.52+.22*e,.17,g,(x,y,.1+.02*e),-a,0,shape='leaf',inlay=A)
        if 1<i<11: gem((1.42*math.sin(a+.157),1.42*math.cos(a+.157),.3),.085,.11,J if i%2 else R,p)
    gem((0,1.48,.5),.14,.19,R if n!='brother' else J,p,pointed=True)
    for f in(1,-1):
        V,F=blade_mesh(np.array([(.1,-1.02,.05),(.6,-1.05,.05),(1.05,-1.0,.05),(1.4,-.82,.05)]),[.42,.42,.36,.16],[.3,.3,.26,.1],'round',f); obj(V,F,A,True)
        a=np.linspace(0,1.5*2*math.pi,40); r=.27*(1-.72*a/a.max()); V,F=blade_mesh(np.stack([1.55+r*np.cos(a-1.57),-.58+r*np.sin(a-1.57),.3+0*a],1),.075*(1-.4*a/a.max()),.1+0*a,'round',f); obj(V,F,g,True)
        sb(1.05,.15,g,p,(1.56,-.82,.28),math.pi+.22,-.5,f,shape='leaf'); sb(.55,.13,p,None,(1.30,-1.72,.3),math.pi-.9,.9,f,shape='horn'); sb(.75,.13,g,A,(1.36,-.45,.0),-.5,.6,f,shape='leaf')
    def rr(w,h,r,k=8): return [(cx+r*math.cos(math.radians(a0+90*i/k)),cy+r*math.sin(math.radians(a0+90*i/k))) for cx,cy,a0 in((w-r,h-r,0),(-w+r,h-r,90),(-w+r,-h+r,180),(w-r,-h+r,270)) for i in range(k+1)]
    plate(rr(1.16,.36,.34),g,.52,.05,.05,loc=(0,-1.52,0)); plate(rr(1.06,.27,.26),mat('pl'+n,tuple(q*.55 for q in c[1]),.3,.3,.12,c[1],1),.62,.03,.02,loc=(0,-1.52,0))
    anim(.55); render(f'/tmp/w/th_{n}.png')
