import json,re,collections
from tres_parse import parse_tres,E
pairs=json.load(open(r'D:\game\brotato_tools\translation_pairs.json',encoding='utf-8'))
norm=lambda s:re.sub('[^a-z0-9]','',s.lower())
m={norm(en):zh for en,zh in pairs}
for pre in ['item_','weapon_','character_']:
 rs=[]
 for e in E:
  p=e[0]
  if p.endswith('_data.tres'):
   r=parse_tres(p); mid=str(r['props'].get('my_id',''))
   if mid.startswith(pre): rs.append((p,r['props'].get('name'),mid))
 print('\n',pre,len(rs),'unique names',len(set(x[1] for x in rs)))
 miss=[x for x in rs if norm(str(x[1])) not in m]
 print('miss',len(miss)); print('\n'.join(map(str,miss[:30])))
 ex=[(x[1],m.get(norm(str(x[1])))) for x in rs[:8]]; print(ex)