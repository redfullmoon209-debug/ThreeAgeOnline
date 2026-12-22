"""Deterministic Patch 1 catalog, run from project root. No network or art dependencies."""
import json, math, re
from pathlib import Path
doc=Path("docs/BLUEPRINT_PATCH1.md").read_text()
def part(n):
    return doc.split(f'# {n}. ',1)[1].split(f'# {n+1}. ',1)[0]
def table(n):
    return [[c.strip() for c in line.strip('|').split('|')] for line in part(n).splitlines() if line.startswith('| ')][1:]
def save(name,data):
    Path(f'data/{name}.json').write_text(json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('},' ,'},\n')+'\n')
def asset(icon='gem',anim='idle'):
    return dict(icon_path='res://assets/icons/'+icon+'.svg',model_path='',texture_path='',animation_profile=anim,vfx_path='')
def need(l):
    return round(100*l**1.35 if l<15 else 250*l**1.65 if l<60 else 800*l**1.95) if l<100 else 0
# Keep monster and quest payouts in the original XP units. Only the cost of
# reaching the next level changes. The terminal row remains a zero sentinel.
def pace(l):
    if l<15: return 1.82
    if l<30: return 2.78
    # Index = current level. Lv.100 is capped, so apply its cost to 99 -> 100.
    return 10 if l==99 else l//10
save('exp_curve',[0]+[round(need(l)*pace(l)) for l in range(1,101)])
save('stat_scaling',dict(points=[3,5,10,15,20,25,30,36,42,48],base=25,main=20,armor=28,hp=540,sta_hp=4,sta_def=.25,hit=.92,crit=.05,crit_damage=1.65))
save('balance',dict(training_xp=[1,1,1.10,1.45,1],ActivePatchCap=100,MaxSupportedLevel=1000,slots=4,bag=80,bank=120,initial_gold=2200,death=.02,options=[.60,.50,.20],pvp=.76,party_radius=28,skill_bonus=[30,60],speed=6,fee=2,walk=3,element=.12))
save('growth',dict(threshold=[0,500,1500],bonus=[0,.075,.15],names=['วัยเด็ก','วัยเด็กโต','วัยผู้ใหญ่'],points=[10,20,35,60,100],cost=[500,900,1500,2500,4000]))
save('enhancement',dict(chance=[100,100,70,50,40,30,20,10,5,2],gain=[0,.04,.09,.15,.23,.32,.42,.54,.68,.83,1],attack=.35,defense=.12,hp=.16))
save('elements',dict(names=['ไร้ธาตุ','ไฟ','น้ำ','สายฟ้า','ลม','ดิน'],beats=[0,4,1,2,5,3]))
names=[x.split(' —')[0] for x in re.findall(r'^## (.*)$',part(19),re.M)]
weapons=['ไม้ มีดพก','ดาบ ขวาน','ธนู อาวุธขว้าง','คทา สนับมือ','ไม้เท้า','ดาบคู่','ดาบใหญ่ โล่','ธนู หน้าไม้','มีดสั้น อาวุธขว้าง','คทา เครื่องพิธี','สนับมือ กรงเล็บ','ไม้เท้า','ลูกแก้ว']
classes=[dict(id=i,name=n,weapons=weapons[i].split(),parent=max(0,(i-3)//2),level=1 if not i else 15 if i<=4 else 60,magic=i in (3,4,9,11,12)) for i,n in enumerate(names)]
assert len(classes)==13
save('classes',classes)
skills={}
effects=['hit thrust agility finish','double power taunt smash armor spin stun aura','arrow sight poison agility throw rain evade','heal punch str dex sta int haste revive','fire ice bolt wind earth focus blink','twin cross spin frenzy','guard quake weaken reflect','pierce fan root hawk','flurry ambush spin mark','groupheal barrier cleanse spirit','stun quake power tiger','inferno storm frost chaos','mind root absorb burst']
support='agility power taunt armor aura sight evade heal str dex sta int haste revive focus blink frenzy guard reflect groupheal barrier cleanse spirit absorb'.split()
for c,section in enumerate(part(19).split('## ')[1:]):
    rows=re.findall(r'^\| (\d+) \| (.*?) \| (.*?) \|$',section,re.M)+re.findall(r'^- Lv\.(\d+) (.*?) — (.*)$',section,re.M)
    for j,((lv,name,desc),fx) in enumerate(zip(rows,effects[c].split(),strict=True)):
        aoe=fx in 'spin rain quake fan inferno storm frost chaos taunt groupheal barrier aura'.split()
        buff=fx in support
        ranged=c in (2,4,7,11,12) or fx in ('throw','flurry','mark','heal','revive')
        magic=classes[c]['magic'] and fx!='punch'
        hits=dict(double=2,twin=2,cross=4,throw=2,flurry=3).get(fx,1)
        elem=dict(fire=1,inferno=1,ice=2,frost=2,bolt=3,storm=3,wind=4,earth=5).get(fx,0)
        sid=f's{len(skills)+1:02}'
        allowed=classes[c]['weapons']
        if fx in ('punch','throw','poison','arrow','rain','weaken','heal','revive'):
            allowed=[{'punch':'สนับมือ','throw':'อาวุธขว้าง','poison':'อาวุธขว้าง','arrow':'ธนู','rain':'ธนู','weaken':'โล่','heal':'คทา','revive':'คทา'}[fx]]
        skills[sid]=dict(id=sid,name=name,job=c,level=int(lv),max_level=20,cost=1,description=desc,effect=fx,element=elem,hits=hits,utility=buff,mult=0 if buff else round((1.3+.013*int(lv)+.25*(hits-1))*(.8 if aoe else 1),3),cooldown=2 if fx in ('heal','hit','punch') else 12 if buff else 6 if aoe else 3+j%3,mp=8+j*2 if magic else 0,fp=0 if magic else 6+j*2,reach=16 if ranged else 10 if fx in ('thrust','stun','ambush','blink') else 5 if aoe else 3.6,radius=6 if aoe else 0,targets=8 if aoe else 1,duration=32 if buff else 4,impact=.32 if magic or aoe else .19,weapons=allowed,**asset('orb' if magic else 'sword',fx))
assert len(skills)==66
save('skills',skills)
maps=[]
for i,((n,_),(a,b)) in enumerate(zip(table(22),[(1,44),(45,59),(60,79),(80,100),(43,69),(73,100),(100,100),(100,100)],strict=True)):
    maps.append(dict(id=i,name=n,low=a,high=b,safe=15 if i<6 else 0,safe_z=10 if i<6 else 0,town_x=44 if i<6 else 0,town_z=24 if i<6 else 0,density={4:2,5:3}.get(i,1),exp={4:1.25,5:1.5}.get(i,1),drop={4:1.5,5:2}.get(i,1),ground=['548b61','608b46','b1d0e5','69444b','daa967','a2bed6','4d4667','5e3b54'][i]))
items={}; sets={}; cards={};tickets={};pets={};mounts={}
def item(k,n,kind,price,shop=7,l=1,icon='gem',**kw):
    assert k not in items
    items[k]=dict(id=k,name=n,kind=kind,price=price,sell=max(1,price//4),shop=shop,level=l,source='ร้านค้า' if shop>=0 else 'ล่าอสูร',**asset(icon),**kw)
for i,t in enumerate(['hp','mp','fp']):
    item(t,['น้ำทิพย์โลหิต','น้ำค้างผลึก','ชารากโสม'][i],'ยา',15+i*2,5,icon='potion',restore=t,amount=.38)
for i,price in enumerate([500,900,1500,2500,4000]):
    item('food'+str(i),f'อาหารวิญญาณขั้น {i+1}','อาหาร',price,6,icon='food',growth=i)
for k,n,p in [('sun','หินสุริยัน',380),('moon','หินจันทรา',480),('safe','ใบกันแตก',1600),('hole','เหล็กเจาะดารา',850),('reset','ใบรีเซ็ตสเตตัส',6000),('reskill','ใบรีเซ็ตสกิล',6000),('return','ใบคืนถิ่น',35),('guild','ตราอุทิศกิล',250),('seed','เมล็ดแก่นไพร',90),('silk','เส้นใยจันทรา',70)]:
    item(k,n,'ของทั่วไป',p,-1 if k in ('guild','seed','silk') else 7,icon='ticket' if k in ('safe','reset','reskill','return') else 'gem')
for i,n in enumerate(['ไฟ','น้ำ','สายฟ้า','ลม','ดิน'],1):
    item('e'+str(i),'ศิลาธาตุ'+n,'ธาตุ',580,element=i)
for i,n in enumerate(['พละกำลัง','ทรหด','ปราดเปรียว','ปัญญา']):
    k='card'+str(i);cards[k]=dict(stat=i,value=5)
    item(k,'การ์ด'+n,'การ์ด',1200,icon='card')
for m in (4,5):
    for days,price in [(1,18000),(7,91000),(30,320000)]:
        k=f't{m}_{days}';tickets[k]=dict(map=m,days=days)
        item(k,'ตั๋ว'+maps[m]['name']+f' {days} วัน','ตั๋ว',price*(m-3),10,maps[m]['low'],'ticket')
for i,n in enumerate(['ภูตกระต่ายจันทร์','จิ้งจอกแก้ว']):
    k='pet'+str(i);pets[k]=dict(reach=10+i*5)
    item(k,n,'สัตว์เลี้ยง',3000+i*4000,12,1,'pet')
for i,n in enumerate(['กวางไผ่เงิน','หมาป่าฟ้าคราม','พยัคฆ์เมฆา']):
    k='mount'+str(i);mounts[k]=dict(speed=9+2*i)
    item(k,n,'สัตว์ขี่',5000*(1+i)**2,12,[10,30,60][i],'pet')
for name,d in [('cards',cards),('tickets',tickets),('pets',pets),('mounts',mounts)]:save(name,d)
# The four armor shares sum to the full reference, including rounding.
pieces=['ศีรษะ','เสื้อ','ถุงมือ','รองเท้า'];icons=['helm','shirt','glove','boot']
titles='ไผ่อ่อน น้ำค้าง อรุณ ใบหยก จันทร์เสี้ยว พงหมอก ลมเหนือ หยาดพิรุณ ตะวันฉาย ธารเงิน ปีกหงส์ ขุนเขา เหมันต์ เมฆา สุริยัน ราตรี นภา อนันต์'.split()
def equipment(k,n,slot,job,l,icon,rare=False,atk=0,defn=0,hp=0,set_id='',weapon='',two=False):
    kind=['อาวุธ','เกราะ','ประดับ','แฟชั่น'][0 if slot<2 else 1 if slot<6 else 2 if slot<10 else 3]
    shop=-1 if rare else 2 if slot<2 else 3 if slot<6 else 4 if slot<10 else 7
    item(k,n,kind,(60+16*l+2*l*l)*(3 if rare else 1),shop,l,icon,slot=slot,job=job,rare=rare,attack_min=round(.95*atk),attack_max=round(1.05*atk),defense_min=round(.95*defn),defense_max=round(1.05*defn),hp=round(hp),set_id=set_id,weapon=weapon,two=two)
for i in range(4):equipment(f'f{i}',pieces[i]+'เทศกาลจันทร์',10+i,-1,1,icons[i])
gear_levels=[1,5,15,30,45,60,75,90]
for j,c in enumerate(classes):
    tiers=gear_levels[:2] if j==0 else gear_levels[2:5] if j<5 else gear_levels[5:]
    rares=[l for l in tiers if l>=5]
    for rare,levels in [(False,tiers),(True,rares)]:
        for t,l in enumerate(levels):
            key=f'a{j}_{l}_'+('r' if rare else 'n')
            title=(['เขี้ยวหยก','เนตรมังกร','วิญญาณฟ้า'][t] if rare else titles[gear_levels.index(l)])+c['name']
            if rare:sets[key]=dict(name=title,job=j,level=l,two={'def':.02},four={'hp':.025,'attack':.025,'stat':(2 if j in (2,7,8) else 3 if c['magic'] else 0),'points':max(1,l//6)})
            grade=(min(100,l+10) if rare else l)**2
            for p,w in enumerate([.2,.4,.2,.2]):
                equipment(key+str(p),pieces[p]+title,2+p,j,l,icons[p],rare,defn=80*grade*w,hp=960*grade*w,set_id=key if rare else '')
    for wi,weapon in enumerate(c['weapons']):
        for rare,levels in [(False,tiers),(True,rares if j else [])]:
            for t,l in enumerate(levels):
                off=weapon in ['โล่','เครื่องพิธี']
                icon={'โล่':'shield','ขวาน':'axe','ธนู':'bow','หน้าไม้':'bow','คทา':'staff','ไม้เท้า':'staff','ลูกแก้ว':'orb','สนับมือ':'glove','กรงเล็บ':'glove','เครื่องพิธี':'orb','อาวุธขว้าง':'star'}.get(weapon,'sword')
                grade=(min(100,l+10) if rare else l)**2
                title=(['อสูรตื่น','จิตพยัคฆ์','ราชันมังกร'][t] if rare else titles[gear_levels.index(l)])
                equipment(f'w{j}_{wi}_{l}_'+('r' if rare else 'n'),weapon+title+c['name'],int(off),j,l,icon,rare,atk=0 if off else 32*grade,defn=3*grade if off else 0,weapon=weapon,two=weapon in ('ดาบคู่','ธนู','หน้าไม้','ไม้เท้า'))
for p,n in enumerate(['สร้อย','แหวน','ต่างหู']):
    for i,l in enumerate([1,10,20,30,40,50,60,70,80,90,100]):
        equipment(f'j{p}_{l}',n+titles[i],(6,7,9)[p],-1,l,('neck','ring','ear')[p],atk=.6*l*l,defn=l*l,hp=12*l*l)
save('equipment_sets',sets)

def save_catalog():
    # Keep base drops separate from crafted colors. Each red upgrade takes
    # the prior red of the same job, armor slot or weapon type.
    previous={}
    catalog=items.copy()
    for k,a in items.items():
        if a.get('slot',10)>=10:continue
        if a['rare']:
            a['rarity']=5 if a['slot']<2 else 3
            continue
        a['rarity']=1
        line=(a['job'],a['slot'],a['weapon'])
        ingredient=k
        for rank,percent in enumerate([108,116,125,135],2):
            key=f'{k}_q{rank}'
            stats={f:(a[f]*percent+50)//100 for f in ('attack_min','attack_max','defense_min','defense_max','hp')}
            prior=previous.get(line,'') if rank==5 else ''
            catalog[key]=dict(a,id=key,shop=-1,rare=rank>=3,rarity=rank,source='คราฟต์',
                              craft_from=ingredient,craft_prev=prior,**stats)
            ingredient=key
        previous[line]=ingredient
    save('items',catalog)
    return len(catalog)

item_count=save_catalog()
shops={};spawns={}
# North is -Z. Role 14 is the travel pad, not an extra merchant.
common={5:(-3,-6,"ลานสมุนไพร","ffdc31"),14:(-3,5,"วาร์ปในเมือง","91e8ff"),
        7:(-23,-16,"ตลาดอาวุธ","b3e638"),8:(-30,-11,"ลานตีบวก","b3e638"),
        9:(-37,-6,"คลังหลวง","ff91b9"),10:(-72,-37,"ประตูวาร์ป","ff902f")}
capital={0:(33,-10,"สำนักอาชีพ","16baff"),11:(36,-2,"ลานเควสต์","16baff"),
         1:(26,-15,"สำนักฝ่าย","16baff"),12:(-21,13,"ลานสัตว์","bba0ed"),13:(21,13,"ลานกิล","bba0ed")}
# Compact geometry source in metres. Keep the two ticket towns on their own layout.
land=json.loads(Path("data/landscape.json").read_text())
for key,r in land.items():
    m=maps[int(key)]
    m.update(size=r["size"],safe=r["safe"],safe_z=r["safe"],town_x=r["safe"],town_z=r["safe"],arrival=r["arrival"],road=r["width"])
city_places={5:(14,42),14:(-6,20),7:(-14,42),8:(-14,-42),9:(42,-14),10:(-42,-14),
             0:(14,-42),11:(26,35),1:(-26,-35),12:(-42,14),13:(42,14)}
outpost={5:(-36,-24),14:(0,0),7:(-26,-34),8:(36,-24),9:(-36,24),10:(-10,8),11:(36,24)}
services=[line.strip('| ').split(' | ') for line in part(25).splitlines() if line.startswith('| ')][-14:]
for m in maps[:6]:
    layout=common
    if m['id']<4:
        roles=common|capital
        positions=city_places if m['id']==0 else outpost
        layout={j:(x,z,*roles[j][2:]) for j,(x,z) in positions.items()}
    m['services']=list(layout)
    for j,(x,z,zone,color) in layout.items():
        k=f"n{m['id']}_{j}"
        spawns[k]=dict(map=m['id'],x=x,z=z,zone=zone,color=color)
        if j==14:continue
        n,service=services[j]
        if j==7:service='อาวุธและอุปกรณ์'
        if j==5:service='ยาและอาหาร'
        categories={5:[5,6],7:[2,3,4,7]}.get(j,[j])
        stock=[u for cat in categories for u,a in items.items() if u not in ('sun','moon') and a['shop']==cat and (cat not in (2,3,4) or m['low']-10<=a['level']<=m['high'])]
        shops[k]=dict(id=k,name=n,service=service,role=j,stock=stock,zone=zone,**asset())
save('maps',maps);save('shops',shops)
monsters={};bosses={};drops={};quests={}
chances={'ยา':[20,30,50,80],'ธรรมดา':[5,8,15,30],'กิล':[5,10,20,40],'หิน':[2,4,8,20],'ธาตุ':[1,2,5,15],'การ์ด':[.5,1,3,10],'เซ็ต':[.1,.2,.8,5],'แรร์':[0,0,0,.05],'ตำนาน':[0,0,0,.05],'เควสต์':[35,45,65,100],'วัสดุ':[20,25,35,70]}
def position(ix,rank):
    return ((rank-1)*8,-(34+ix*19)) if rank!=3 else (24,-(36+ix*19))
# Comparable-level pressure. Stats are baked once and independent of the current player.
curve=[(1,.32,.68,2.3,0,0),(5,.4,.76,2.15,0,0),(14,.56,.88,2,0,0),
       (15,.58,.89,1.98,1.6,3),(30,.72,.95,1.85,2.2,4),(45,.85,1,1.75,2.8,5),
       (60,1,1,1.6,3.6,5.6),(80,1.16,1.04,1.52,4.1,6.4),(100,1.32,1.08,1.44,4.8,7)]
save("difficulty",dict(fields=["level","attack","life","interval","normal_detection","leader_detection"],anchors=curve))
def pressure(l):
    for a,b in zip(curve,curve[1:]):
        if a[0]<=l<=b[0]:
            k=(l-a[0])/(b[0]-a[0])
            return [round(x+(y-x)*k,3) for x,y in zip(a[1:],b[1:])]
def enemy(k,n,m,l,r,x,z,respawn):
    # Reference normal hit with a shop weapon, invested STR, target armor, accuracy & crit.
    weapon=max(x for x in gear_levels if x<=l)
    dps=((25+20*(l-1)/l)*l*l+32*weapon**2)*(1-18/(18+180))*.92*1.0325
    power,life,interval,near,lead=pressure(l)
    if r>=3:
        power=.78 if l==14 else max(.9,power)
        life,interval=1,1.6
    target=[3,6,15,120,600,200][r]
    a=dict(id=k,name=n,map=m,level=l,rank=r,hp=round(dps*target*life),interval=interval,atk=round((47+5*r)*l*l*power),defense=18*l*l,exp=max(1,round(need(min(99,l))*[.65,1,2,10,15,12][r]/(4+.32*l))),gold=[35+10*l,65+18*l],element=1+(l+r)%5,speed=2.2+r*.25,reach=2 if r<3 else 4,aggro=[0,near,lead,8,14,10][r],respawn=respawn,skill=['กัด','พุ่งชน','คำราม','คลื่น'+n,'ขวัญป่าแตกดับ','พิพากษา'+n][r],**asset('pet','beast'))
    (monsters if r<3 else bosses)[k]=a
    spawns[k]=dict(map=m,x=x,z=z)
    pools={'ยา':['hp','mp','fp'],'ธรรมดา':[],'กิล':['guild'],'หิน':['sun','moon'],'ธาตุ':['e'+str(i) for i in range(1,6)],'การ์ด':list(cards),'เซ็ต':[],'แรร์':[],'ตำนาน':[],'เควสต์':['seed'],'วัสดุ':['silk']}
    for u,it in items.items():
        if 'slot' not in it or it['slot']>=10:continue
        rare=it['rare']; lv=it['level']
        window=15 if rare else 14 if it['slot']<6 else 9
        if not l-window<=lv<=l+2:continue
        group='ธรรมดา' if not rare else 'เซ็ต' if it['slot']>=2 else 'แรร์' if lv<60 else 'ตำนาน'
        if group in ('แรร์','ตำนาน') and r<3:continue
        pools[group].append(u)
    drops[k]=[dict(group=g,chance=2 if k=='world' and g=='ตำนาน' else chances[g][min(3,r)],items=us,low=1,high=3 if g=='ยา' else 1,level=l,condition='boss' if g in ('แรร์','ตำนาน') else 'owner',factor=10 if m==7 and g=='เซ็ต' else 1) for g,us in pools.items() if us]
def quest(k,name,l,kind,target,count,story):
    quests[k]=dict(id=k,name=name,level=l,kind=kind,target=target,count=count,gold=450+250*l,exp=round(need(l)*.4),story=story)
rows=re.findall(r'^- (.+)$',part(26),re.M)
assert len(rows)==25
for i,n in enumerate(rows):
    m=0 if i<11 else 1 if i<15 else 2 if i<20 else 3
    ix=i-[0,11,15,20][m]
    for r,prefix in enumerate(['ตัวอ่อน','ตัวปกติ','จ่าฝูง']):
        l=1+i*4+2*r if r<2 else 4+i*4
        if i<3: l=[[1,1,3],[4,6,8],[9,11,14]][i][r]
        elif i in (3,7,11,15,20): l=[15,30,45,60,80][(3,7,11,15,20).index(i)]+r
        elif i in (6,10,14,19,24) and r==2: l=[29,44,59,79,100][(6,10,14,19,24).index(i)]
        l=min(l,maps[m]['high'])
        k=f'm{i:02}_{r}'
        enemy(k,n+' · '+prefix,m,l,r,*position(ix,r),6+r*3)
        if r==0:quest('q'+k,'แกะรอย'+n,l,'kill',k,3,'ปกป้องเส้นทางของคาราวาน ล่า'+n+'ตัวอ่อน 3 ตัว')
    quest('seed'+str(i),'เมล็ดพันธุ์ของ'+n,monsters[f'm{i:02}_0']['level'],'collect','seed',3+i,'ส่งเมล็ดแก่นไพรเพื่อฟื้นฟูต้นกำเนิดวิญญาณ')
for i,(_,n) in enumerate(table(28)):
    l=[14,29,37,44,51,59,67,79,85,92,100][i]
    m=next(a['id'] for a in maps if a['low']<=l<=a['high'])
    k=f'b{i:02}';enemy(k,n,m,l,3,*position((l-1)//4-[0,11,15,20][m],3),300)
    quest('hunt'+k,'พันธสัญญาแห่ง'+n,l,'boss',k,1,'หยุดความคลุ้มคลั่งของ'+n)
enemy('world','มหาอสูรวิญญาณบรรพกาล',6,100,4,0,0,86400)
for i,n in enumerate('เงาสุริยคราส นาคราชหมอก วานรเกราะเพชร ราชินีบุปผาพิษ อสูรกระจก มารกระเรียนดำ สุนัขสวรรค์ กิเลนเพลิง เหยี่ยวอสนี ยักษ์คีรี ผีเสื้อโลหิต เขี้ยวจันทรา มัจฉาหิมะ ปีศาจทราย จอมปลวกศิลา อสูรขนนิล คชสารวายุ เทพอสูรเจ็ดตา แมงมุมดารา มังกรสูญสิ้น'.split()):
    # Leave the gate and the four diagonal cover pillars clear.
    radius=20 if i<8 else 43
    angle=math.tau*(i/8 if i<8 else (i-8)/12)
    enemy(f'x{i:02}',n,7,100,5,round(radius*math.cos(angle),2),round(radius*math.sin(angle),2),21600)
# A camp can contain several ranks. Sort radially so the easiest encounters are close.
for m in range(4):
    region=land[str(m)]
    for z,(lo,hi) in enumerate(region['zones']):
        points=[p for sector,_,group in region['camps'] if sector==z for p in group]
        points.sort(key=lambda p:math.hypot(*p))
        enemies=sorted((v for v in [*monsters.values(),*bosses.values()] if v['map']==m and lo<=v['level']<=hi),key=lambda v:v['level'])
        counts=[1 for a in enemies]
        while sum(counts)<len(points):
            index=min((j for j,a in enumerate(enemies) if a["rank"]<2),key=lambda j:counts[j])
            counts[index]+=1
        assert sum(counts)==len(points)
        for a,count in zip(enemies,counts):
            slots,points=points[:count],points[count:]
            spawns[a["id"]]=dict(map=m,x=slots[0][0],z=slots[0][1],slots=slots)
for m in maps[4:6]:
    for k,a in monsters.items():
        if m['low']<=a['level']<=m['high']:
            s=f"t{m['id']}:{k}"
            x,z=position((a['level']-m['low'])//4,a['rank'])
            spawns[s]=dict(map=m['id'],x=x,z=z,base=k)
for i,m in enumerate(maps[:6]):
    for j in range(3):spawns[f'd{i}_{j}']=dict(map=i,x=(j-1)*5,z=[36,16,16,16,16,16][i])
    quest('visit'+str(i),'แสวงบุญที่'+m['name'],m['low'],'visit',i,1,'ไปยัง'+m['name']+' แล้วกลับมาพบผู้เฒ่าที่เมืองหลัก')
quest('hello','คำสาบานใต้ร่มไพร',1,'talk',11,1,'พบผู้เฒ่าที่ลานเควสต์ทางตะวันออกเฉียงใต้')
quest('daily','ผู้พิทักษ์ประจำวัน',1,'daily','*',10,'กำจัดอสูร 10 ตัวก่อนเที่ยงคืน')
for k,l,title,target,count in [
        ('class',15,'เส้นทางแห่งพลัง','m02_0',5),
        ('side',15,'เลือกเทพหรือมาร','m03_0',3),
        ('advance',60,'บรรลุวิชาขั้นสูง','m14_0',8)]:
    role='ผู้พิทักษ์' if k=='side' else 'อาจารย์'
    quest(k,title,l,k,target,count,f"ล่า {monsters[target]['name']} {count} ตัว แล้วพบ{role}ที่เมืองหลัก")
assert len(monsters)==75 and len(bosses)==32 and len(shops)==38
assert all(it['shop']>=0 or any(u in row['items'] for pool in drops.values() for row in pool) for u,it in items.items())
for n,d in [('monsters',monsters),('bosses',bosses),('drop_tables',drops),('quests',quests),('spawn_points',spawns)]:save(n,d)
print('catalog',item_count,len(skills),len(drops),len(quests))
