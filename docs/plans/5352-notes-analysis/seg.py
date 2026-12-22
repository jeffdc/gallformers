import csv,re,json
ABBR=r'(?<!\bal\.)(?<!\be\.g\.)(?<!\bi\.e\.)(?<!\bcf\.)(?<!\bCf\.)(?<!\bpg\.)(?<!\bp\.)(?<!\bsp\.)(?<!\bspp\.)(?<!\bvar\.)(?<!\bca\.)(?<!\bvs\.)(?<!\bfig\.)(?<!\bFig\.)(?<!\bno\.)(?<!\bSt\.)(?<!\bDr\.)(?<!\bMt\.)(?<!\bnr\.)(?<!\bssp\.)(?<!\bsubsp\.)'
SPLIT=re.compile(r'(?<=[.!?])'+ABBR+r'(?<!\b[A-Z]\.)(?<!\b[a-z]\.)\s+(?=["\'(\[*_<]?[A-Z0-9])')
def strip_links(t):
    t=re.sub(r'<a [^>]*>(.*?)</a>',r'\1',t,flags=re.S)
    t=re.sub(r'\[([^\]]*)\]\(\s*[^)]*\)',r'\1',t)
    return t
def paragraphs(desc):
    return [p.strip() for p in re.split(r'\n\s*\n',desc.strip()) if p.strip()]
def sentences(par):
    # split on single newlines too when line looks like a list/heading
    out=[]
    for line in re.split(r'\n',par):
        line=line.strip()
        if not line: continue
        out+= [s.strip() for s in SPLIT.split(line) if s.strip()]
    return out
def load():
    rows=list(csv.DictReader(open('notes.csv')))
    for r in rows:
        r['paras']=[]
        for i,p in enumerate(paragraphs(r['description'])):
            r['paras'].append(sentences(p))
    return rows
if __name__=='__main__':
    rows=load()
    n=sum(len(s) for r in rows for s in r['paras'])
    print('sentences',n)
