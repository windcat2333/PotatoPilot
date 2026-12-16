import urllib.request, urllib.parse, json
API='https://brotato.wiki.spellsandguns.com/api.php'
def q(params):
    params=dict(params); params['format']='json'; params['formatversion']='2'
    url=API+'?'+urllib.parse.urlencode(params)
    req=urllib.request.Request(url,headers={'User-Agent':'BrotatoLocalDB/1.0'})
    return json.loads(urllib.request.urlopen(req,timeout=60).read().decode())
r=q({'action':'query','prop':'revisions','rvslots':'main','rvprop':'content','titles':'Apprentice|Acid|Anchor|Alamosaurus|Armor'})
for p in r['query']['pages']:
    print('='*30, p['title'], '='*30); print(p['revisions'][0]['slots']['main']['content'][:6000])