import json,collections
from lxml import html as LH
from copy import deepcopy
p=json.load(open(r'D:\game\brotato_tools\wiki_pages.json',encoding='utf-8'))
m=json.load(open(r'D:\game\brotato_tools\wiki_members.json',encoding='utf-8')); typ={x[0]:c for c in ['Characters','Items','Weapons','Enemies','Stats'] for x in m[c] if x[1]==0}
def lines(el):
 c=deepcopy(el); [setattr(b,'tail','\n'+(b.tail or '')) for b in c.xpath('.//br')]; return [x.replace('\xa0',' ').strip() for x in c.text_content().split('\n') if x.strip()]
freq=collections.defaultdict(collections.Counter)
for t in p:
 root=LH.fromstring(p[t]['html']); bx=root.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')
 if bx:
  sc=bx[0].xpath('./div[contains(@class,"stats-container")]'); ls=lines(sc[0]) if sc else []
  for l in ls:
   if len(l)<35 and (':' in l or l in ['Stats','Price','Limit','Tags','Unlocked By','Unlocks','Item Tags','Minimum Danger','Reward']): freq[typ[t]][l]+=1
for k,v in freq.items(): print(k,v.most_common(50))