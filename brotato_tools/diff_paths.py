from tres_parse import parse_tres,E
out=[]
for e in E:
 p=e[0]
 if p.endswith('_data.tres'):
  r=parse_tres(p); mid=str(r['props'].get('my_id',''))
  if mid.startswith('item_') and '/items/' not in p: out.append((p,mid))
print('items outside /items/:',len(out)); print('\n'.join(map(str,out[:100])))
out2=[]
for e in E:
 p=e[0]
 if p.endswith('_data.tres'):
  r=parse_tres(p); mid=str(r['props'].get('my_id',''))
  if mid.startswith('weapon_') and '/weapons/' not in p: out2.append((p,mid))
print('weapons outside /weapons/:',len(out2)); print('\n'.join(map(str,out2[:50])))