import json, re, os
from functools import lru_cache
from tres_parse import parse_tres, E
ROOT=r'D:\game\brotato_tools'
@lru_cache(None)
def tr(p): return parse_tres(p)
def conv(v):
    if isinstance(v, tuple): return list(v)
    if isinstance(v, list): return [conv(x) for x in v]
    if isinstance(v, dict): return {str(k):conv(x) for k,x in v.items()}
    return v
def ext_path(r,ref):
    if isinstance(ref,(list,tuple)) and len(ref)==2 and ref[0]=='Ext': return r['ext'].get(ref[1],{}).get('path')
    return None
def read_effects(r):
    out=[]
    for ref in r['props'].get('effects',[]) or []:
        pp=ext_path(r,ref)
        if not pp: continue
        try:
            er=tr(pp); p=er['props']; out.append({k:conv(v) for k,v in p.items() if k not in ('script',)})
        except Exception as e: out.append({'error':str(e),'path':pp})
    return out
def ref_paths(r,key):
    return [ext_path(r,x) for x in (r['props'].get(key,[]) or []) if ext_path(r,x)]
def weapon_info(r):
    p=r['props']; st=ext_path(r,p.get('stats'))
    sd={}
    if st:
        try: sd={k:conv(v) for k,v in tr(st)['props'].items() if k!='script'}
        except Exception as e: sd={'error':str(e)}
    sets=[os.path.basename(x).replace('_set_data.tres','') for x in ref_paths(r,'sets')]
    up=ext_path(r,p.get('upgrades_into')) if p.get('upgrades_into') else None
    return {'my_id':p.get('my_id'),'weapon_id':p.get('weapon_id'),'name_key':p.get('name'),'tier':p.get('tier'),'value':p.get('value'),'type':p.get('type'),'sets':sets,'upgrades_into':up,'stats_path':st,'stats':sd,'effects':read_effects(r)}
def item_info(r):
    p=r['props']; return {'my_id':p.get('my_id'),'name_key':p.get('name'),'tier':p.get('tier'),'value':p.get('value'),'tags':p.get('tags',[]),'unlocked_by_default':p.get('unlocked_by_default'),'is_lockable':p.get('is_lockable'),'can_be_looted':p.get('can_be_looted'),'is_cursed':p.get('is_cursed'),'max_nb':p.get('max_nb'),'minimum_difficulty':p.get('minimum_difficulty'),'effects':read_effects(r),'replaced_by':conv(p.get('replaced_by'))}
def char_info(r):
    p=r['props']; sw=[]
    for x in p.get('starting_weapons',[]) or []:
        pp=ext_path(r,x); mid=None; nm=None; wv=None
        if pp:
            try: q=tr(pp)['props']; mid=q.get('my_id'); nm=q.get('name'); wv=q.get('weapon_id')
            except: pass
        sw.append({'path':pp,'my_id':mid,'name_key':nm,'weapon_id':wv})
    return {'my_id':p.get('my_id'),'name_key':p.get('name'),'tier':p.get('tier'),'value':p.get('value'),'tags':p.get('tags',[]),'wanted_tags':p.get('wanted_tags',[]),'unlocked_by_default':p.get('unlocked_by_default'),'effects':read_effects(r),'starting_weapons':sw,'starting_items':[ext_path(r,x) for x in p.get('starting_items',[]) or []], 'banned_items':conv(p.get('banned_items',[])),'banned_upgrades':conv(p.get('banned_upgrades',[]))}
items=[]; weapons=[]; chars=[]
for e in E:
    p=e[0]
    if not p.endswith('_data.tres'): continue
    r=tr(p); mid=str(r['props'].get('my_id',''))
    if mid.startswith('item_'): items.append(item_info(r))
    elif mid.startswith('weapon_'): weapons.append(weapon_info(r))
    elif mid.startswith('character_'): chars.append(char_info(r))
print('counts',len(items),len(weapons),len(chars)); print('uniq ids',len({x['my_id'] for x in items}),len({x['weapon_id'] for x in weapons}),len({x['my_id'] for x in chars})); print('weapon ids missing',[(x['my_id'],x['weapon_id']) for x in weapons if not x['weapon_id']][:20])
from collections import defaultdict
g=defaultdict(list)
for w in weapons: g[w['weapon_id']].append(w)
print('groups',len(g),'names',list(g)[:20]); print('len groups',sorted([len(v) for v in g.values()])[:10],sorted([len(v) for v in g.values()])[-10:])
json.dump({'items':items,'weapons':weapons,'characters':chars},open(os.path.join(ROOT,'game_extracted.json'),'w',encoding='utf-8'),ensure_ascii=False)
print('saved')
