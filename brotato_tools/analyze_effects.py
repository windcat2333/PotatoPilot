import json,collections,os
from tres_parse import parse_tres,E
seen={}; top=[]
for e in E:
 p=e[0]
 if p.endswith('_data.tres') and ('/items/' in p or '/characters/' in p):
  r=parse_tres(p); mid=str(r['props'].get('my_id',''))
  if mid.startswith(('item_','character_')):
   for ref in r['props'].get('effects',[]) or []:
    if isinstance(ref,tuple) and ref[0]=='Ext':
     x=r['ext'].get(ref[1]);
     if x and x['path'].endswith('.tres'):
      try: q=parse_tres(x['path'])['props']; seen.setdefault(x['path'],q); top.append(q)
      except Exception as err: print('ERR',x['path'],err)
print('effect files',len(seen)); c=collections.Counter(k for q in seen.values() for k in q); print(c); print('text_key',collections.Counter(q.get('text_key') for q in seen.values()).most_common(30)); print('key',collections.Counter(q.get('key') for q in seen.values()).most_common(40)); print('sample',list(seen.values())[:10])