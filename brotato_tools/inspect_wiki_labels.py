import json,random
from lxml import html as LH
from copy import deepcopy
p=json.load(open(r'D:\game\brotato_tools\wiki_pages.json',encoding='utf-8'))
def lines(el):
 c=deepcopy(el); [setattr(b,'tail','\n'+(b.tail or '')) for b in c.xpath('.//br')]; return [x.replace('\xa0',' ').strip() for x in c.text_content().split('\n') if x.strip()]
groups={}
for t,d in p.items(): groups.setdefault(t,d)
for typ in ['Item','Character','Weapon','Enemy','Stat']: pass
# use categories from wiki_members
m=json.load(open(r'D:\game\brotato_tools\wiki_members.json',encoding='utf-8')); typ={x[0]:c for c in ['Characters','Items','Weapons','Enemies','Stats'] for x in m[c] if x[1]==0}
seen={}
for t in list(p): seen.setdefault(typ.get(t,'?'),[]).append(t)
for tp,ts in seen.items():
 print('\n'+'='*20,tp,len(ts),'='*20)
 for t in ts[:3]:
  root=LH.fromstring(p[t]['html']); box=root.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')[0]; sc=box.xpath('./div[contains(@class,"stats-container")]'); print('---',t,lines(sc[0])[:60] if sc else 'NO SC')