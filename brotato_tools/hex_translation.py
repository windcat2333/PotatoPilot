import struct
p=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
e=next(x for x in __import__('json').load(open(r'D:\game\brotato_tools\pck_entries.json',encoding='utf-8')) if x[0].endswith('translations.zh.translation'))
print(e[0],e[1],e[2])
f=open(p,'rb'); f.seek(e[1]); b=f.read(e[2]); f.close()
for i in range(0,512,16): print('%04x'%i, b[i:i+16].hex(' '), repr(b[i:i+16]))