import json, re, os, urllib.parse
from copy import deepcopy
from lxml import html as LH
ROOT = r'D:\game\brotato_tools'
pages=json.load(open(os.path.join(ROOT,'wiki_pages.json'),encoding='utf-8'))
members=json.load(open(os.path.join(ROOT,'wiki_members.json'),encoding='utf-8'))
KIND={'Characters':'character','Items':'item','Weapons':'weapon','Enemies':'enemy','Stats':'stat'}
kind_of={x[0]:KIND[c] for c in KIND for x in members[c] if x[1]==0}
def lines(el):
    c=deepcopy(el)
    for b in c.xpath('.//br'): b.tail='\n'+(b.tail or '')
    return [re.sub(r'\s+',' ',x.replace('\xa0',' ')).strip() for x in c.text_content().split('\n') if x.strip()]
def clean(s): return re.sub(r'\s+',' ',s.replace('\xa0',' ')).strip()
def cell(e): return ' / '.join(lines(e)) if e.xpath('.//br') else clean(e.text_content())
def parse_textblocks(root):
    blocks=root.xpath('//div[contains(@class,"mw-parser-output")]/*')
    texts=[]
    for e in blocks:
        cls=e.get('class') or ''
        if ('toc' in cls.split() or 'navbox' in cls or 'noticebox' in cls): continue
        if e.tag in ('h1','h2','h3','h4'):
            h=clean(e.text_content()); h=re.sub(r'\[.*?\]$','',h).strip(); texts.append('## '+h); continue
        t=clean(e.text_content())
        if t: texts.append(t)
    return '\n'.join(texts)
def parse_box_fields(root, kind):
    bx=root.xpath('//div[contains(concat(" ",normalize-space(@class)," ")," itembox ")]')
    if not bx: return None
    box=bx[0]; hdr=box.xpath('./div[contains(@class,"itemboxheader")]')[0]
    hlines=lines(hdr); name=clean(hdr.xpath('.//div[contains(@class,"bold")]')[0].text_content())
    out={'name':name,'header_lines':hlines}
    m=re.search(r'Tier\s*(\d+)',clean(hdr.text_content()));
    if m: out['tier']=int(m.group(1))
    scs=box.xpath('./div[contains(@class,"stats-container")]')
    if not scs: return out
    if kind=='weapon':
        fields={}; plain=[]
        for sc in scs:
            tbl=sc.xpath('.//table')[0] if sc.xpath('.//table') else None
            if tbl is not None:
                for tr in tbl.xpath('./tr|./tbody/tr'):
                    cs=tr.xpath('./th|./td'); vals=[cell(x) for x in cs]
                    if not vals: continue
                    lab=vals[0].rstrip(':').strip(); rest=vals[1:]
                    fields[lab]=rest
            plain+=lines(sc)
        out['weapon_table']=fields
        out['stats_container_lines']=plain
        return out
    # generic label -> values from top-level blocks in ALL stats-containers
    blocks=[]
    for sc in scs: blocks.extend(sc.xpath('./*'))
    fields={}; cur=None
    labels=set(['Stats','Price','Limit','Tags','Unlocked By','Unlocks','Item Tags','Minimum Danger','Reward']);
    for r in blocks:
        ls=lines(r)
        if not ls: continue
        if ls[0] in labels:
            cur=ls[0]; fields.setdefault(cur,[]); fields[cur]+=ls[1:]
        elif cur: fields[cur]+=ls
    out['stats']=fields.get('Stats',[])
    if kind=='item':
        if 'Price' in fields:
            try: out['price']=int(fields['Price'][0])
            except: out['price']=fields['Price']
        if 'Limit' in fields:
            try: out['limit']=int(fields['Limit'][0])
            except: out['limit']=fields['Limit']
        if 'Tags' in fields: out['tags']=[x.strip() for x in ','.join(fields['Tags']).split(',') if x.strip()]
    if kind=='character':
        out['unlocked_by']=' '.join(fields.get('Unlocked By',[])) or None
        out['unlocks']=' '.join(fields.get('Unlocks',[])) or None
        out['item_tags']=[x.strip() for x in ','.join(fields.get('Item Tags',[])).split(',') if x.strip()]
    if kind=='enemy':
        out['minimum_danger']=' '.join(fields.get('Minimum Danger',[])) or None
        out['reward']=fields.get('Reward',[])
    out['_fields']=fields
    return out
def brief(text,n=500): return text if len(text)<=n else text[:n].rstrip()+'…'
parsed={}
for title,d in pages.items():
    k=kind_of.get(title); root=LH.fromstring(d['html'])
    fd=parse_box_fields(root,k) if k in ('item','character','weapon','enemy') else None
    text=parse_textblocks(root)
    paras=[p for p in text.split('\n') if p and not p.startswith('##')];
    summary=next((p for p in paras if len(p)>30 and ('in-game' in p.lower() or 'playable' in p.lower() or 'weapon' in p.lower() or 'enemy' in p.lower())), paras[0][:600] if paras else '')
    parsed[title]={'kind':k,'title':title,'pageid':d.get('pageid'),'revid':d.get('revid'),'url':'https://brotato.wiki.spellsandguns.com/wiki/'+urllib.parse.quote(title.replace(' ','_')),'summary':summary,'text':text,'fields':fd}
json.dump(parsed,open(os.path.join(ROOT,'wiki_parsed.json'),'w',encoding='utf-8'),ensure_ascii=False)
print('parsed',len(parsed)); from collections import Counter; print(Counter(x['kind'] for x in parsed.values()));
for k in ['item','character','weapon','enemy','stat']:
 xs=[v for v in parsed.values() if v['kind']==k]; print('\n',k,'sample',xs[0]['title'],str(xs[0])[:2000])
print('missing fields',Counter(v['kind'] for v in parsed.values() if v['kind']!='stat' and not v['fields']))