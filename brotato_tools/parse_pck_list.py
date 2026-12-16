import struct, json
p=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
f=open(p,'rb'); data=f.read(100); f.seek(0)
magic=data[:4]; packver,maj,minr,patch=struct.unpack('<4I',data[4:20]); f.seek(84); count=struct.unpack('<I',f.read(4))[0]; print('count',count)
entries=[]
for i in range(count):
    n=struct.unpack('<I',f.read(4))[0]; raw=f.read(n); path=raw.rstrip(b'\x00').decode('utf-8','replace')
    off,size=struct.unpack('<QQ',f.read(16)); md5=f.read(16); flags=struct.unpack('<I',f.read(4))[0] if packver>=2 else 0
    entries.append((path,off,size))
print('parsed',len(entries)); print('first5',entries[:5]); print('last5',entries[-5:])
for e in entries:
    pth=e[0].lower()
    if any(x in pth for x in ['local','translat','lang','item','character','weapon']): print(e[0],e[1],e[2])
json.dump(entries,open(r'D:\game\brotato_tools\pck_entries.json','w',encoding='utf-8'))
f.close()