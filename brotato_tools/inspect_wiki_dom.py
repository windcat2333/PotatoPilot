from lxml import html as LH, etree
for t in ['Acid','Apprentice','Anchor','Alamosaurus']:
    doc=LH.parse(r'D:\game\brotato_tools\wiki_sample_'+t+'.html').getroot()
    box=doc.xpath('//div[contains(@class,"itembox")]')[1]
    print('\n'+'='*30,t,'='*30)
    print(etree.tostring(box,encoding='unicode',pretty_print=True)[:7000])