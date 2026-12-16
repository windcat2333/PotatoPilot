from lxml import html as LH, etree
from copy import deepcopy
def celltext(e):
    c=deepcopy(e); [setattr(br,'tail','\n'+(br.tail or '')) for br in c.xpath('.//br')]; return ' | '.join(x.strip() for x in c.text_content().split('\n') if x.strip())
doc=LH.parse(r'D:\game\brotato_tools\wiki_sample_Anchor.html').getroot(); box=doc.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')[0]; tb=box.xpath('./div[contains(@class,"stats-container")]//table')[0]
for i,tr in enumerate(tb.xpath('./tr|./tbody/tr')):
    cs=tr.xpath('./th|./td'); print('ROW',i,' :: ',' || '.join(celltext(c)[:400] for c in cs))