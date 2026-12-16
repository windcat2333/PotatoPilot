import json,re
from lxml import html as LH
from copy import deepcopy
p=json.load(open(r'D:\game\brotato_tools\wiki_pages.json',encoding='utf-8'))
def lines(el):
    c=deepcopy(el); [setattr(b,'tail','\n'+(b.tail or '')) for b in c.xpath('.//br')]; return [re.sub(r'\s+',' ',x.replace('\xa0',' ')).strip() for x in c.text_content().split('\n') if x.strip()]
for t in ['Archaeologist','Alamosaurus']:
    root=LH.fromstring(p[t]['html'])
    box=root.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')[0]
    sc=box.xpath('./div[contains(@class,"stats-container")]')[0]
    print('===',t,'children',len(sc.xpath('./*')))
    for i,r in enumerate(sc.xpath('./*')): print(i,r.tag,r.get('class'),repr(lines(r))[:500])