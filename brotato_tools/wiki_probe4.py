import urllib.request, urllib.parse, json, re
API='https://brotato.wiki.spellsandguns.com/api.php'
def q(params):
    params=dict(params); params['format']='json'; params['formatversion']='2'
    req=urllib.request.Request(API+'?'+urllib.parse.urlencode(params),headers={'User-Agent':'BrotatoLocalDB/1.0'})
    return json.loads(urllib.request.urlopen(req,timeout=60).read().decode())
for title in ['Acid','Apprentice']:
    r=q({'action':'parse','page':title,'prop':'text','disablelimitreport':'1'}); h=r['parse']['text']
    print('='*30,title,len(h)); print(re.sub(r'<[^>]+>',' ',h)[:8000]); print('HTML HEAD',h[:2000])