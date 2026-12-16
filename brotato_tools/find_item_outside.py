import json,re
E=json.load(open(r'D:\game\brotato_tools\pck_entries.json',encoding='utf-8')); P=r'D:\steam\steamapps\common\Brotato\Brotato.pck'; f=open(P,'rb')
out=[]
for path,off,size in E:
  if not path.endswith('.tres'): continue
  f.seek(off); b=f.read(size); m=re.search(rb'^my_id = "(item_[^"]+)"', b, re.M)
  if m and '/items/' not in path: out.append((path,m.group(1).decode()))
print(len(out)); print('\n'.join(map(str,out[:100])))