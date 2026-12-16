import json,sys
E=json.load(open(r'D:\game\brotato_tools\pck_entries.json',encoding='utf-8'))
P=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
def show(sub):
 x=next(x for x in E if sub in x[0]); f=open(P,'rb'); f.seek(x[1]); b=f.read(x[2]); print('='*20,x[0],x[2],'='*20); print(b.decode('utf-8','replace')[:5000])
for s in sys.argv[1:]: show(s)