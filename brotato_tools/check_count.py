import re,json
E=json.load(open(r'D:\game\brotato_tools\pck_entries.json',encoding='utf-8')); P=r'D:\steam\steamapps\common\Brotato\Brotato.pck'; f=open(P,'rb')
ids=[]; good=0
for e in E:
 p,off,size=e[0],e[1],e[2]
 if p.endswith('_data.tres') and '/items/' in p:
  f.seek(off); b=f.read(size); m=re.search(rb'^my_id = "(item_[^"]+)"', b, re.M)
  if m: ids.append((p,m.group(1).decode()))
print(len(ids)); print(ids[:3]); print(ids[-3:])
# find ones where split parsing fails?
for p,m in ids[:200]:
  pass