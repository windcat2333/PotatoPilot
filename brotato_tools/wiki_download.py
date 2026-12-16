import json, os, time, concurrent.futures, sys
from wiki_api import api, ROOT
OUT=os.path.join(ROOT,'wiki_pages.json')
members=json.load(open(os.path.join(ROOT,'wiki_members.json'),encoding='utf-8'))
# 主分类并集，按分类记录
cats=['Characters','Items','Weapons','Enemies','Stats']
types={}
for c in cats:
    for title,ns in members[c]:
        if ns==0: types.setdefault(title,[]).append(c)
titles=sorted(types)
print('to fetch',len(titles),flush=True)
try:
    old=json.load(open(OUT,encoding='utf-8')); print('existing',len(old))
except Exception: old={}
def get(title):
    j=api({'action':'parse','page':title,'prop':'text|wikitext|displaytitle|revid','disablelimitreport':'1'})
    p=j['parse']; return title, {'title':p.get('title',title),'pageid':p.get('pageid'),'displaytitle':p.get('displaytitle'),'revid':p.get('revid'),'html':p['text'],'wikitext':p['wikitext']}
todo=[t for t in titles if t not in old]
print('todo',len(todo),flush=True)
if todo:
  with concurrent.futures.ThreadPoolExecutor(max_workers=5) as ex:
    futs={ex.submit(get,t):t for t in todo}
    for k,f in enumerate(concurrent.futures.as_completed(futs),1):
      try:
        t,d=f.result(); old[t]=d
      except Exception as e: print('FAILED',futs[f],repr(e),flush=True)
      if k%20==0: print('done',k,'/',len(todo),flush=True)
      if k%50==0: json.dump(old,open(OUT,'w',encoding='utf-8'),ensure_ascii=False)
json.dump(old,open(OUT,'w',encoding='utf-8'),ensure_ascii=False)
print('saved',len(old),'bytes',os.path.getsize(OUT),flush=True)