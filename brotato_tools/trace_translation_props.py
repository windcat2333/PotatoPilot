exec(open(r'D:\game\brotato_tools\parse_translation_probe.py').read().split("print('after header pos'")[0])
print('AT',pos,'pcwill',struct.unpack_from('<I',b,pos)[0])
pos+=0
# skip type string
n=struct.unpack_from('<I',b,pos)[0]; print('type string len',n); pos+=4+n; pc=struct.unpack_from('<I',b,pos)[0]; pos+=4; print('pc',pc)
for i in range(pc):
    nameid=struct.unpack_from('<I',b,pos)[0]; pos+=4; print('nameid',nameid,ss[nameid].strip('\x00'))
    vt=struct.unpack_from('<I',b,pos)[0]; pos+=4; print(' vtype',vt,'pos',pos)
    if vt==4:
        ln=struct.unpack_from('<I',b,pos)[0]; pos+=4; print(' str',ln,b[pos:pos+ln]); pos+=ln
    elif vt in (0,1,2):
        print(' small',struct.unpack_from('<I',b,pos)[0]); pos+=4
    else:
        print(' other first data',b[pos:pos+64].hex(' ')); break