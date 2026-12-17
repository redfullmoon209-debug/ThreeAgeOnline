"""Cross-reference checks against the shipped catalog without importing the generator."""
from pathlib import Path
import json
tables={x.stem:json.loads(x.read_text()) for x in Path('data').glob('*.json')}
skills,items,drops=(tables[x] for x in ('skills','items','drop_tables'))
sources=set()
assert len(tables['shops'])==29
for m in range(6):
    keys=[k for k in tables['shops'] if k.startswith(f'n{m}_')]
    assert len(keys)==(9 if m==0 else 4)
    assert {tables['shops'][k]['role'] for k in keys}==({0,1,7,8,9,10,11,12,13} if m==0 else {7,8,9,10})
    for k in keys:
        loc=tables['spawn_points'][k]
        assert loc['x']**2+loc['z']**2 < tables['maps'][m]['safe']**2
        assert loc['zone']==tables['shops'][k]['zone']
assert sum(k.startswith('n') for k in tables['spawn_points'])==29
for key,shop in tables['shops'].items():
    assert key in tables['spawn_points']
    for k in shop['stock']:
        assert not items[k].get('rare',False),k
        assert shop['role']==items[k]['shop'] or (shop['role']==7 and 2<=items[k]['shop']<=7),k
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
