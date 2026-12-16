import re, json, ast, os
ROOT=r'D:\game\brotato_tools'; P=r'D:\steam\steamapps\common\Brotato\Brotato.pck'
E=json.load(open(os.path.join(ROOT,'pck_entries.json'),encoding='utf-8'))
_entries={e[0]:e for e in E}
def read(p,entries=None):
    e=(entries or _entries)[p]; f=open(P,'rb'); f.seek(e[1]); b=f.read(e[2]); f.close(); return b.decode('utf-8','replace')
def split_top(s):
    out=[]; st=0; dep=0; q=False; esc=False
    for i,ch in enumerate(s):
        if q:
            if esc: esc=False
            elif ch=='\\': esc=True
            elif ch=='"': q=False
        else:
            if ch=='"': q=True
            elif ch in '[(': dep+=1
            elif ch in '])': dep-=1
            elif ch==',' and dep==0: out.append(s[st:i].strip()); st=i+1
    if s[st:].strip(): out.append(s[st:].strip())
    return out
def parse_val(s):
    s=s.strip()
    if s=='true': return True
    if s=='false': return False
    if s=='null': return None
    if s.startswith('"'):
        try: return ast.literal_eval(s)
        except Exception: return s[1:-1]
    if s.startswith('ExtResource'):
        m=re.search(r'\(\s*(\d+)\s*\)',s); return ('Ext',int(m.group(1))) if m else s
    if s.startswith('['):
        return [parse_val(x) for x in split_top(s[1:-1])]
    try:
        if '.' in s or 'e' in s.lower(): return float(s)
        return int(s)
    except Exception: return s
def parse_tres(path):
    txt=read(path); lines=txt.splitlines(); ext={}; props={}; head={}
    for ln in lines:
        m=re.match(r'\[ext_resource path="(.*?)" type="(.*?)" id=(\d+)\]',ln)
        if m: ext[int(m.group(3))]={'path':m.group(1),'type':m.group(2)}
    inres=False
    for ln in lines:
        if ln=='[resource]': inres=True; continue
        if inres and ' = ' in ln:
            k,v=ln.split(' = ',1); props[k]=parse_val(v)
    return {'path':path,'ext':ext,'props':props}