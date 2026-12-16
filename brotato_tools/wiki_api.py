import json, urllib.parse, urllib.request, time, os
API = 'https://brotato.wiki.spellsandguns.com/api.php'
HDR = {'User-Agent': 'BrotatoLocalDB/1.0 (personal offline lookup helper)'}
ROOT = r'D:\game\brotato_tools'
def api(params, retries=3):
    p = dict(params); p['format']='json'; p['formatversion']='2'
    url = API + '?' + urllib.parse.urlencode(p)
    for k in range(retries):
        try:
            req = urllib.request.Request(url, headers=HDR)
            with urllib.request.urlopen(req, timeout=40) as f:
                j = json.loads(f.read().decode('utf-8'))
            if 'error' in j: raise RuntimeError(j['error'])
            return j
        except Exception as e:
            if k == retries-1: raise
            time.sleep(1.5*(k+1))
def paged(params, key='query'):
    out=[]; cont={}
    while True:
        p=dict(params); p.update(cont); j=api(p)
        q=j.get(key,{}); out.append(j)
        if 'continue' in j: cont=j['continue']
        else: break
    return out
if __name__=='__main__':
    j=api({'action':'query','list':'allcategories','aclimit':'500','acprop':'size|hidden'})
    cats=j['query']['allcategories']; json.dump(cats,open(os.path.join(ROOT,'wiki_categories.json'),'w',encoding='utf-8'),ensure_ascii=False)
    print('categories',len(cats))
    for c in cats[:200]: print(c['category'], c.get('size'), c.get('pages'))