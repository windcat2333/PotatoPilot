from lxml import html as LH, etree
from copy import deepcopy
def lines(el):
    c=deepcopy(el)
    for br in c.xpath('.//br'): br.tail='\n'+(br.tail or '')
    return [x.replace('\xa0',' ').strip() for x in c.text_content().split('\n') if x.strip()]
for t in ['Apprentice','Anchor','Alamosaurus']:
    doc=LH.parse(r'D:\game\brotato_tools\wiki_sample_'+t+'.html').getroot(); box=doc.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')[0]
    print('='*20,t,'='*20)
    for i,r in enumerate(box.xpath('./div[contains(@class,"stats-container")]/*')):
        print('ROW',i,r.tag,lines(r)[:30])