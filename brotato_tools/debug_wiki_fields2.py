import json,re
from lxml import html as LH
p=json.load(open(r'D:\game\brotato_tools\wiki_pages.json',encoding='utf-8'))
for t in ['Archaeologist','Alamosaurus']:
    root=LH.fromstring(p[t]['html']); box=root.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')[0]
    print('===',t,'box direct children:',[(i,e.tag,e.get('class'),len(e.text_content())) for i,e in enumerate(box.xpath('./*'))])
    for e in box.xpath('.//*[contains(text(),"Unlocked") or contains(text(),"Minimum") or contains(text(),"Reward") or contains(text(),"Item Tags")]')[:20]: print(e.tag,e.get('class'),repr(e.text_content()[:200]),'parent',e.getparent().tag,e.getparent().get('class'))