import json, os
from wiki_api import api, paged, ROOT
cats=['Characters','Items','Weapons','Enemies','Stats','Base game characters','Base game items','Base game weapons','Abyssal Terrors characters','Abyssal Terrors items','Abyssal Terrors weapons','New Dawn characters','New Dawn items','New Dawn weapons','Paws & Claws items','Primal Dread characters','Primal Dread items','Primal Dread weapons']
out={}
for c in cats:
    pages=[]; cont={}
    while True:
        p={'action':'query','list':'categorymembers','cmtitle':'Category:'+c,'cmlimit':'500','cmnamespace':'0|14'}; p.update(cont)
        j=api(p); ms=j.get('query',{}).get('categorymembers',[]); pages += ms
        if 'continue' in j: cont=j['continue']
        else: break
    out[c]=[(x['title'],x['ns']) for x in pages]
    print(c,len(pages),'pages:',sum(1 for _,n in [(x['title'],x['ns']) for x in pages] if n==0),'sample:',[x['title'] for x in pages[:12]])
json.dump(out,open(os.path.join(ROOT,'wiki_members.json'),'w',encoding='utf-8'),ensure_ascii=False)
print('main union names' ,len({x[0] for c in ['Characters','Items','Weapons','Enemies','Stats'] for x in out[c] if x[1]==0}))