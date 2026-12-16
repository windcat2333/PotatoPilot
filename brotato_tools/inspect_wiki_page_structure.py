import json
from lxml import html as LH
p=json.load(open(r'D:\game\brotato_tools\wiki_pages.json',encoding='utf-8'))
for t in ['Acid','Apprentice','Anchor','Alamosaurus','Armor']:
 d=p[t]; root=LH.fromstring(d['html']); print('\n'+'='*20,t,'='*20)
 out=[x for x in root.xpath('//h1|//h2|//h3|//h4')]; print('headings:',[(x.tag,' '.join(x.text_content().split())[:80]) for x in out])
 print('top children of parserout:')
 blocks=root.xpath('//div[contains(@class,"mw-parser-output")]/*')
 for i,e in enumerate(blocks): print(i,e.tag,e.get('class'),len(e.text_content().strip()),' '.join(e.text_content().split())[:100])
 print('len text',len(' '.join(root.text_content().split())))