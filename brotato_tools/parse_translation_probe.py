import struct, json
p=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
e=next(x for x in json.load(open(r'D:\game\brotato_tools\pck_entries.json',encoding='utf-8')) if x[0]=='res://resources/translations/translations.zh.translation')
f=open(p,'rb'); f.seek(e[1]); b=f.read(e[2]); f.close()
pos=4
def U(fmt):
    global pos
    z=struct.unpack_from('<'+fmt,b,pos)[0]; pos+=struct.calcsize('<'+fmt); return z
def us():
    global pos
    n=U('I'); s=b[pos:pos+n].decode('utf-8','replace'); pos+=n; return s
be=U('I'); r64=U('I'); vmaj=U('I'); vmin=U('I'); vfmt=U('I'); typ=us(); imp=U('Q'); res=[U('I') for _ in range(14)]; n=U('I'); print('hdr',be,r64,vmaj,vmin,vfmt,typ,imp,res,n,'pos',pos)
ss=[us() for _ in range(n)]; print('strings',list(enumerate(ss)))
ne=U('I'); print('ext',ne); print([ (us(),us()) for _ in range(ne)])
ni=U('I'); print('int',ni); print([(us(),U('Q')) for _ in range(ni)])
print('after header pos',pos,'next bytes',b[pos:pos+128].hex(' '))