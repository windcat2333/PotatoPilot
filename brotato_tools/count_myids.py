import json,re,collections
E=json.load(open(r'D:\game\brotato_tools\pck_entries.json',encoding='utf-8')); P=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
f=open(P,'rb'); c=collections.Counter(); samples={}
for path,off,size in E:
  if not path.endswith('.tres'): continue
  f.seek(off); b=f.read(size); m=re.search(rb'^my_id = "([^"]+)"', b, re.M)
  if not m: continue
  k=m.group(1).decode(); prek=k.split('_')[0]; c[prek]+=1; samples.setdefault(prek,k)
print(c); print(samples); print('total',sum(c.values()))