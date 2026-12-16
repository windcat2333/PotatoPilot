import struct, json, re, ast
ROOT=r'D:\game\brotato_tools'
p=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
entries=json.load(open(ROOT+r'\pck_entries.json',encoding='utf-8'))
def load(name):
    e=next(x for x in entries if x[0]=='res://resources/translations/translations.%s.translation'%name)
    f=open(p,'rb'); f.seek(e[1]); b=f.read(e[2]); f.close()
    pos=4
    def u32():
        nonlocal pos
        v=struct.unpack_from('<I',b,pos)[0]; pos+=4; return v
    def u64():
        nonlocal pos
        v=struct.unpack_from('<Q',b,pos)[0]; pos+=8; return v
    def us():
        nonlocal pos
        n=u32(); s=b[pos:pos+n].decode('utf-8','replace'); pos+=n; return s
    u32(); u32(); u32(); u32(); u32(); typ=us(); u64(); [u32() for _ in range(14)]
    ns=u32(); smap=[us().rstrip('\0') for _ in range(ns)]; ne=u32(); [ (us(),us()) for _ in range(ne)]; ni=u32(); ins=[(us(),u64()) for _ in range(ni)]
    out={}
    for path,off in ins:
        pos=off; t=us().rstrip('\0'); pc=u32()
        props={}
        for j in range(pc):
            ni4=struct.unpack_from('<I',b,pos)[0]; pos+=4
            nm=smap[ni4] if not (ni4 & 0x80000000) else None
            vt=struct.unpack_from('<I',b,pos)[0]; pos+=4
            if vt==5:
                ln=struct.unpack_from('<I',b,pos)[0]; pos+=4; props[nm]=b[pos:pos+ln].decode('utf-8','replace').rstrip('\0'); pos+=ln
            elif vt==32:
                nn=struct.unpack_from('<I',b,pos)[0]; pos+=4; vals=list(struct.unpack_from('<%di'%nn,b,pos)); pos+=4*nn; props[nm]=[v & 0xffffffff for v in vals]
            elif vt==31:
                nn=struct.unpack_from('<I',b,pos)[0]; pos+=4; props[nm]=b[pos:pos+nn]; pos+=nn; pos=(pos+3)//4*4
            else: raise Exception('unknown '+str(vt))
        out={'type':t,'locale':props.get('locale'),'ht':props['hash_table'],'bt':props['bucket_table'],'strings':props['strings']}
    return out
src=open(ROOT+r'\smaz.c',encoding='utf-8',errors='ignore').read()
m=re.search(r'Smaz_rcb\[254\]\s*=\s*\{(.*?)\};',src,re.S)
toks=re.findall(r'"((?:[^"\\]|\\.)*)"',m.group(1))
RCB=[ast.literal_eval('"'+x+'"') for x in toks]
print('rcb',len(RCB),[repr(x) for x in RCB[:20]])
def smaz_decomp(x):
    out=[]; i=0
    while i<len(x):
        c=x[i]
        if c==254: out.append(chr(x[i+1])); i+=2
        elif c==255:
            ln=x[i+1]+1; out.append(x[i+2:i+2+ln].decode('utf-8','replace')); i+=2+ln
        else: out.append(RCB[c]); i+=1
    return ''.join(out)
def entries_of(r):
    ht=r['ht']; bt=r['bt']; st=r['strings']; out=[]
    for i,h in enumerate(ht):
        if h==0xffffffff: continue
        p=h; size=bt[p]; func=bt[p+1]
        for j in range(size):
            k,off,cs,us=bt[p+2+j*4:p+6+j*4]
            raw=st[off:off+cs]
            s=raw.decode('utf-8','replace') if cs==us else smaz_decomp(raw)
            out.append((i,k,func,off,cs,us,s))
    return out
for nm in ['zh','en']:
    r=load(nm); es=entries_of(r); print(nm,'locale',r['locale'],'ht',len(r['ht']),'bt',len(r['bt']),'st',len(r['strings']),'entries',len(es),'compressed',sum(1 for e in es if e[4]!=e[5])); print('sample',es[:3])
json.dump({'zh':{'locale':load('zh')['locale']},'count':len(entries_of(load('zh')))},open(ROOT+r'\decode_probe.json','w',encoding='utf-8'),ensure_ascii=False)