from lxml import html as LH, etree
for t in ['Acid','Apprentice','Anchor','Alamosaurus']:
    doc=LH.parse(r'D:\game\brotato_tools\wiki_sample_'+t+'.html').getroot()
    boxes=doc.xpath('//div[contains(@class,"itembox")]'); print('\n'+'='*25,t,[ (i,b.get('class'),len(b.text_content())) for i,b in enumerate(boxes)])
    print(etree.tostring(boxes[-1],encoding='unicode',pretty_print=True)[:12000])