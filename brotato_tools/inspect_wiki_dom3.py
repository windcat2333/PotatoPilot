from lxml import html as LH, etree
doc=LH.parse(r'D:\game\brotato_tools\wiki_sample_Acid.html').getroot()
box=doc.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')[0]
print(len(etree.tostring(box,encoding='unicode')))
print(etree.tostring(box,encoding='unicode',pretty_print=True)[:12000])
for i,e in enumerate(box.iter()): print(i,e.tag,e.get('class'),repr(e.text_content().strip()[:80]))