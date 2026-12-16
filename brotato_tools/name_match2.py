import json,re,collections
from tres_parse import parse_tres,E
pairs=json.load(open(r'D:\game\brotato_tools\translation_pairs.json',encoding='utf-8'))
norm=lambda s:re.sub('[^a-z0-9]','',str(s).lower())
m={norm(en):zh for en,zh in pairs}
for pre in ['item_','weapon_','character_']:
 rs=[]
 for e in E:
  p=e[0]
  if p.endswith('_data.tres'):
   r=parse_tres(p); mid=str(r['props'].get('my_id',''))
   if mid.startswith(pre): rs.append((p,str(r['props'].get('name')),mid))
 key=lambda s: norm(s)[len(pre)-1:] if norm(s).startswith(pre[:-1]) else norm(s)
 miss=[x for x in rs if key(x[1]) not in m]; print(pre,'total',len(rs),'unique names',len({x[1] for x in rs}),'matched recs',len(rs)-len(miss),'miss records',len(miss),'miss names:',sorted(set(x[1] for x in miss))[:30])
 print('sample',[(x[1],m.get(key(x[1]))) for x in rs[:5]])