import urllib.request, urllib.parse, json
API='https://brotato.wiki.spellsandguns.com/api.php'
def q(params):
    params=dict(params); params['format']='json'; params['formatversion']='2'
    url=API+'?'+urllib.parse.urlencode(params)
    req=urllib.request.Request(url,headers={'User-Agent':'BrotatoLocalDB/1.0 (personal research)'})
    return json.loads(urllib.request.urlopen(req,timeout=30).read().decode())
r=q({'action':'query','list':'allcategories','aclimit':'500','acprop':'size'})
print(json.dumps(r.get('query',{}).get('allcategories',[]),ensure_ascii=False)[:10000])