from lxml import html as LH, etree
def lines(el):
    return [x.replace('\xa0',' ').strip() for x in el.text_content().split('\n') if x.strip()]
for t in ['Apprentice','Anchor','Alamosaurus']:
    doc=LH.parse(r'D:\game\brotato_tools\wiki_sample_'+t+'.html').getroot()
    print('\n'+'='*25,t,'='*25)
    box=doc.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')[0]
    rows=box.xpath('./div[contains(@class,"stats-container")]/*')
    for i,r in enumerate(rows): print('ROW',i,r.tag,r.get('class'),' :: ',repr(' / '.join(lines(r))[:1000]))
    print('HEADINGS:',[(' '.join(h.text_content().split())[:60]) for h in doc.xpath('//h2|//h3|//h4')][:30])