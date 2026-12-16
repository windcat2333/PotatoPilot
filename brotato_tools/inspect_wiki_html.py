import json, os, re
from wiki_api import api, ROOT
from lxml import html as LH
for t in ['Acid','Apprentice','Anchor','Alamosaurus','Armor']:
    j=api({'action':'parse','page':t,'prop':'text','disablelimitreport':'1','disabletoc':'1'})
    p=j['parse']; print('===',t,list(p.keys()), type(p['text']))
    h=p['text']; open(os.path.join(ROOT,'wiki_sample_'+t.replace(' ','_')+'.html'),'w',encoding='utf-8').write(h)
    doc=LH.fromstring(h)
    for xp in ['//div[contains(@class,"itembox")]','//table[contains(@class,"infobox")]','//table[contains(@class,"wiki")]']:
        els=doc.xpath(xp); print(xp,len(els), (els[0].text_content()[:800].replace('\n',' | ') if els else ''))
    print('classes',sorted(set(doc.xpath('//*[@class]/@class')))[:80])