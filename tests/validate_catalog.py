"""Cross-reference checks against the shipped catalog without importing the generator."""
from pathlib import Path
import json
tables={x.stem:json.loads(x.read_text()) for x in Path('data').glob('*.json')}
skills,items,drops=(tables[x] for x in ('skills','items','drop_tables'))
sources=set()
assert len(tables['shops'])==38
for m,city in enumerate(tables['maps'][:6]):
    expected={5,7,8,9,10,14}|({0,1,11,12,13} if m==0 else {11} if m<4 else set())
    assert set(city['services'])==expected
    assert {a['role'] for k,a in tables['shops'].items() if k.startswith(f'n{m}_')}==expected-{14}
    for role in expected:
        k=f'n{m}_{role}'
        loc=tables['spawn_points'][k]
        x,z=loc['x'],loc['z']
        if m<4:
            assert max(abs(x),abs(z))<city['safe']==city['safe_z']
            if not m:
                assert x*x+z*z<city['safe']**2
                if role in (8,0,1):assert -z>abs(x)
                if role in (5,7,11):assert z>abs(x)
                if role in (9,13):assert x>abs(z)
                if role in (10,12):assert -x>abs(z)
            elif role in (7,9,10):assert x<0
            if m and role in (5,8,9,11):
                assert (x>0,z>0)=={5:(False,False),8:(True,False),9:(False,True),11:(True,True)}[role]
        else:
            assert ((x/city['safe'])**2+(z/city['safe_z'])**2<=1)==(role in (5,14))
            assert ((x/city['town_x'])**2+(z/city['town_z'])**2<=1)==(role!=10)
        if role!=14:assert loc['zone']==tables['shops'][k]['zone']

    for k,loc in tables['spawn_points'].items():
        if loc['map']==m and k[0] in 'mbt':
            assert (loc['x']/city['town_x'])**2+(loc['z']/city['town_z'])**2>1,k
assert sum(k.startswith('n') for k in tables['spawn_points'])==44
for key,shop in tables['shops'].items():
    assert key in tables['spawn_points']
    for k in shop['stock']:
        assert not items[k].get('rare',False),k
        assert shop['role']==items[k]['shop'] or (shop['role']==7 and items[k]['shop'] in (2,3,4)) or (shop['role']==5 and items[k]['shop']==6),k
        sources.add(k)
for key,pool in drops.items():
    assert key in tables['monsters'] or key in tables['bosses']
    for row in pool:
        assert 0<row['chance']*row['factor']<=100
        assert row['low']>0 and row['high']>=row['low']
        for k in row['items']:
            it=items[k]
            if it.get('rare') and it['slot']<2 and it['level']>=60:
                assert key in tables['bosses'] and row['condition']=='boss'
            sources.add(k)
for k,it in items.items():
    if it.get('craft_from'):
        assert it['craft_from'] in items
        assert not it.get('craft_prev') or it['craft_prev'] in items
        sources.add(k)
assert set(items)==sources,set(items)-sources
for k,it in items.items():
    assert k==it['id'] and 0<it['sell']<it['price'],k
    assert Path(it['icon_path'].removeprefix('res://')).is_file()
    if it.get('set_id'):assert it['set_id'] in tables['equipment_sets']
for skill in skills.values():
    assert all(any(weapon==t.get('weapon') and t['job']==skill['job'] and t['level']<=skill['level'] for t in items.values()) for weapon in skill['weapons']),skill
for k,q in tables['quests'].items():
    if q['kind'] in ('kill','boss'):assert q['target'] in drops,k
    if q['kind']=='collect':assert q['target'] in sources,k
print('PASS shop/drop coverage',len(sources),'items,',len(skills),'weapon and skill gates,',len(drops),'loot sources')

for m in range(4):
    r=tables["landscape"][str(m)]
    assert r["size"]==[1000,600,800,1000][m] and 8<=r["width"]<=12
    camps={tuple(pt):r["zones"][zone] for zone,_,points in r["camps"] for pt in points}
    assert len(camps)==[124,56,180,352][m]
    for key,loc in tables["spawn_points"].items():
        if loc['map']!=m or 'slots' not in loc:continue
        base=tables["monsters"].get(key) or tables["bosses"][key]
        for x,z in loc["slots"]:
            low,high=camps.pop((x,z))
            assert low<=base["level"]<=high and max(abs(x),abs(z))>r["safe"]
            if m==0:
                assert (z>=abs(x),x>=abs(z),-x>=abs(z),-z>=abs(x))[[1,16,26,36].index(low)]
    assert not camps
print("PASS 712 assigned anchors across four fields, 38 service NPCs")

for level in range(30,100):
    base=round(250*level**1.65 if level<60 else 800*level**1.95)
    assert tables["exp_curve"][level]==base*(10 if level==99 else level//10)
assert tables["exp_curve"][100]==0
for key in ("class","side","advance"):
    q=tables["quests"][key]
    assert q["count"]>0 and q["target"] in tables["monsters"]
    field=tables["spawn_points"][q["target"]]["map"]
    assert field<4 and tables["maps"][field]["low"]<=q["level"]
print("PASS decade XP costs, Lv.100 cap and accessible quest targets")

# All four pieces and every weapon (including offhands) advance together.
gear=[a for a in items.values() if a.get("slot",10)<6]
assert {a["level"] for a in gear}=={1,5,15,30,45,60,75,90}
for job,cls in enumerate(tables["classes"]):
    levels=[1,5] if not job else [15,30,45] if job<5 else [60,75,90]
    for i,level in enumerate(levels):
        city=0 if level<45 else 1 if level<60 else 2 if level<80 else 3
        stock=tables["shops"][f"n{city}_7"]["stock"]
        group=[a for a in gear if a["job"]==job and a["level"]==level]
        for rank in range(1,6):
            parts=[a for a in group if a.get("source")!="ล่าอสูร" and a["rarity"]==rank]
            assert sorted(a["slot"] for a in parts if not a["weapon"])==[2,3,4,5]
            assert sorted(a["weapon"] for a in parts if a["weapon"])==sorted(cls["weapons"])
            for a in parts:
                if rank==1:
                    assert a["id"] in stock
                else:
                    base=items[a["craft_from"]]
                    assert base["level"]==level and base["rarity"]==rank-1
                if rank==5 and i:
                    prev=items[a["craft_prev"]]
                    assert prev["level"]==levels[i-1] and prev["rarity"]==5
                    assert all(prev[f]==a[f] for f in ("job","slot","weapon"))
for key,rows in drops.items():
    pool=next(row["items"] for row in rows if row["group"]=="ธรรมดา")
    assert {items[k]["kind"] for k in pool}>={"อาวุธ","เกราะ"},key
    for row in rows:
        if row["group"] in ("แรร์","ตำนาน"):
            assert key in tables["bosses"] and row["condition"]=="boss"
            assert row["chance"]*row["factor"]==(2 if key=="world" else .05)
print("PASS 8 tiers, all armor slots, weapons, shops, 5 colors and red recipes")
