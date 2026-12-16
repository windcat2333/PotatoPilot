import struct
p=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
data=open(p,'rb').read(300)
print([hex(x) for x in struct.unpack('<20I', data[:80])])
print('offset 80-160:', data[80:160].hex())
print('u32 at 80..100', struct.unpack('<5I',data[80:100]))
print('text', data[80:260])