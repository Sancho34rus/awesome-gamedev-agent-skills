import math
def seg_d(p,a,b):
    ab=(b[0]-a[0],b[1]-a[1]); L2=ab[0]**2+ab[1]**2
    t=max(0,min(1,((p[0]-a[0])*ab[0]+(p[1]-a[1])*ab[1])/max(L2,1e-4)))
    q=(a[0]+ab[0]*t,a[1]+ab[1]*t); return math.hypot(p[0]-q[0],p[1]-q[1])
def norm(v):
    L=math.hypot(*v); return (v[0]/L,v[1]/L)
regions = {
 'desert_sun': ((0,70), [('dunes',(-72,40),14,1),('nomads',(76,44),15,1),('tomb',(-62,-44),18,1),('obelisks',(66,-40),15,1),('caravans',(0,0),14,-1),('colossus',(0,-96),24,1)]),
}
regions['ice_mountains']=((0,72),[('wolf_pass',(-74,42),14,1),('still_lake',(72,46),18,1),('barrow',(-64,-40),16,1),('troll_lair',(70,-38),15,1),('witch_abbey',(0,-2),16,-1),('giant_throne',(0,-96),24,1)])
regions['burning_hell']=((0,72),[('ash_waste',(-74,42),15,1),('lava_lakes',(72,46),18,1),('citadel',(-64,-40),18,1),('altars',(68,-40),15,1),('titan_bones',(0,-2),15,-1),('flame_throne',(0,-96),24,1)])
for rid,(camp,places) in regions.items():
    paths=[]
    for pid,pos,r,bend in places:
        d=(pos[0]-camp[0],pos[1]-camp[1]); L=math.hypot(*d); n=norm(d)
        o=norm((d[1],-d[0]))  # Godot orthogonal(): (y, -x)
        mid=(camp[0]+d[0]*0.5+o[0]*L*0.12*bend, camp[1]+d[1]*0.5+o[1]*L*0.12*bend)
        start=(camp[0]+n[0]*16,camp[1]+n[1]*16); stop=(pos[0]-n[0]*(r+2),pos[1]-n[1]*(r+2))
        paths.append((start,mid,stop))
    print(rid)
    for pid,pos,r,bend in places:
        best=None
        base=math.atan2(camp[1]-pos[1],camp[0]-pos[0])
        for k in range(-40,41):
            a=base+math.radians(k*2)
            for dd in (r+5,r+6,r+7):
                s=(pos[0]+math.cos(a)*dd,pos[1]+math.sin(a)*dd)
                pd=min(min(seg_d(s,p[0],p[1]),seg_d(s,p[1],p[2])) for p in paths)
                od=min([math.hypot(s[0]-q[1][0],s[1]-q[1][1])-q[2] for q in places if q[0]!=pid]+[math.hypot(s[0]-camp[0],s[1]-camp[1])-20])
                score=(-abs(k)-dd*0.1) if (pd>=7 and od>=6) else (-1000+min(pd,od))
                if best is None or score>best[0]: best=(score,s,pd,od)
        print('   %s: (%.0f, %.0f) path %.1f other %.1f' % (pid,best[1][0],best[1][1],best[2],best[3]))
