import runpy
ns=runpy.run_path(r'D:\game\brotato_tools\decode_all.py')
r=ns['load']('zh'); e=ns['entries_of'](r)
def hf(d,bs):
    x=d if d else 0x1000193
    for c in bs: x=((x*0x1000193)&0xffffffff)^c
    return x & 0xffffffff
for s in ['Turrets spawned: {0}','Bait','Music']:
    bs=s.encode(); h=hf(0,bs); print(repr(s),'h0',h,'idx',h%len(r['ht']),'ht',r['ht'][h%len(r['ht'])]); print(' hf1',hf(1,bs),'stored0',e[0][1])
print('maybe test funcs', [ (i,e[i][0],e[i][2]) for i in range(5)])