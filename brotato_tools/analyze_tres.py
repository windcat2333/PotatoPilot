import json,re,collections
from tres_parse import parse_tres,E
cats={}
for e in E:
 p=e[0]
 if p.endswith('_data.tres') and ('/items/' in p or '/weapons/' in p or '/characters/' in p):
  r=parse_tres(p); mid=str(r['props'].get('my_id',''));
  if mid.startswith(('item_','weapon_','character_')): cats.setdefault(mid.split('_')[0],[]).append(r)
for k,rs in cats.items(): print(k,len(rs)); print(' fields',collections.Counter(x for r in rs for x in r['props']).most_common(80))
print('item ids sample', [r['props']['my_id'] for r in cats['item'][:20]], [r['props']['my_id'] for r in cats['item'][-10:]])
print('weapon unique',len({r['props'].get('weapon_id') for r in cats['weapon']}), 'ids sample', sorted({str(r['props'].get('weapon_id')) for r in cats['weapon']})[:10])
print('char sample',[ (r['props'].get('my_id'),r['props'].get('name')) for r in cats['character'][:10]])