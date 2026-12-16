import json, runpy
ns=runpy.run_path(r'D:\game\brotato_tools\decode_all.py'); load=ns['load']; entries_of=ns['entries_of']
ez=entries_of(load('zh')); ee=entries_of(load('en'))
a=[(x[0],x[1],x[2]) for x in ez]; b=[(x[0],x[1],x[2]) for x in ee]
print('same buckets keys funcs?',a==b,'lens',len(a),len(b)); print('diffs',sum(1 for x,y in zip(a,b) if x!=y))
pairs=[]; bad=0
for x,y in zip(ez,ee):
    z=x[6].rstrip('\x00'); s=y[6].rstrip('\x00'); pairs.append([s,z]); bad+=z==' ' or s==' '
print('pairs',len(pairs),'bad',bad); print(json.dumps(pairs[:15],ensure_ascii=False))
json.dump(pairs,open(r'D:\game\brotato_tools\translation_pairs.json','w',encoding='utf-8'),ensure_ascii=False)
print('saved')