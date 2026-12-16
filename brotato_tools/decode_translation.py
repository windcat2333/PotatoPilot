import struct, json
p=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
e=next(x for x in json.load(open(r'D:\game\brotato_tools\pck_entries.json',encoding='utf-8')) if x[0]=='res://resources/translations/translations.zh.translation')
f=open(p,'rb'); f.seek(e[1]); b=f.read(e[2])
pos=4
def u32():
    global pos
    v=struct.unpack_from('<I',b,pos)[0]; pos+=4; return v
def u64():
    global pos
    v=struct.unpack_from('<Q',b,pos)[0]; pos+=8; return v
def us():
    global pos
    n=u32(); s=b[pos:pos+n].decode('utf-8'); pos+=n; return s
def sname():
    global pos
    i=u32()
    if i & 0x80000000:
        n=i&0x7fffffff; s=b[pos:pos+n].decode('utf-8'); pos+=n; return s
    return ss[i].rstrip('\0')
def variant():
    global pos
    t=u32(); t0=t
    if t==5: return ('str', us())
    if t in (2,3): v=u32(); return (t0,v)
    if t==1: v=u32(); return ('nil?',v)
    if t==32:
        n=u32(); arr=struct.unpack_from('<%di'%n,b,pos); pos+=4*n; return ('intarr', [x & 0xffffffff for x in arr])
    if t==31:
        n=u32(); dat=b[pos:pos+n]; pos+=n; pos=(pos+3)//4*4; return ('rawarr', dat)
    if t==26:
        n=u32(); print('dict',n); return ('dict',{})
    raise Exception('unknown type %d at %d'%(t0,pos-4))
be=u32(); u32(); vmaj=u32(); vmin=u32(); vfmt=u32(); typ=us(); imp=u64(); [u32() for _ in range(14)]; ns=u32(); ss=[us() for _ in range(ns)]; ne=u32(); ex=[(us(),us()) for _ in range(ne)]; ni=u32(); ins=[(us(),u64()) for _ in range(ni)]
print('header done at',pos,repr(typ),vmaj,vmin,vfmt,'strings',ns,'ints',ni)
for i in range(ni):
    pos=ins[i][1]; tt=us(); pc=u32(); print('RES int',i,'type',repr(tt),'pc',pc,'at',pos)
    for j in range(pc):
        nm=sname(); vt=u32(); print(' prop',j,repr(nm),'typename',vt,'at',pos-4)
        if vt==5:
            ln=u32(); s=b[pos:pos+ln].decode('utf-8','replace'); pos+=ln; print('  strval',repr(s))
        elif vt==32:
            nn=u32(); print('  intarr len',nn,'first',struct.unpack_from('<10i',b,pos)[:10]); vals=struct.unpack_from('<%di'%nn,b,pos); pos+=4*nn
            if nm=='hash_table': HT=list(vals)
            if nm=='bucket_table': BT=list(vals)
        elif vt==31:
            nn=u32(); print('  rawarr len',nn); dat=b[pos:pos+nn]; pos+=nn; pos=(pos+3)//4*4
            if nm=='strings': STR=dat
        else: raise Exception('unknown prop type')
    print(' end pos',pos,'filelen',len(b))
print('HT count',len(HT),'non-1',sum(1 for x in HT if x&0xffffffff!=0xffffffff),'max',max(HT))
print('BT size',len(BT),'first40',BT[:40])
print('STR first100',STR[:100])