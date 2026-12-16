import urllib.request, urllib.parse, json
API='https://brotato.wiki.spellsandguns.com/api.php'
def q(params):
    params=dict(params); params['format']='json'; params['formatversion']='2'
    url=API+'?'+urllib.parse.urlencode(params)
    req=urllib.request.Request(url,headers={'User-Agent':'BrotatoLocalDB/1.0 (personal research)'})
    return json.loads(urllib.request.urlopen(req,timeout=60).read().decode())
for cat in ['Characters','Items','Weapons','Enemies','Stats']:
    r=q({'action':'query','list':'categorymembers','cmtitle':'Category:'+cat,'cmlimit':'500','cmtype':'page'})
    ms=[m['title'] for m in r['query']['categorymembers']]
    print('==',cat,len(ms)); print(ms[:40])