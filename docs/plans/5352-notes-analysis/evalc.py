import json,collections,sys,importlib
import seg,classify
rows={r['species_id']:r for r in seg.load()}
def load(ks):
  out=[]
  for k in ks:
    for l in open(f'labels_{k}.jsonl'): out.append(json.loads(l))
  return out
def run(ks,show=None,n=15):
  L=load(ks); gold={};
  for note in L:
    for s in note['sentences']: gold[s['sid']]=(s['kind'],s.get('also'))
  pred={}; text={}
  for note in L:
    r=rows[note['species_id']]
    for pi,p in enumerate(r['paras']):
      for si,s in enumerate(p):
        sid=f"{r['species_id']}.{pi}.{si}"; pred[sid]=classify.classify_sentence(s,r['name']); text[sid]=s
  tp=collections.Counter();fp=collections.Counter();fn=collections.Counter();lenient=0
  conf=collections.Counter()
  for sid,(g,a) in gold.items():
    p=pred.get(sid,'MISSING')
    if p==g or p==a: tp[g]+=1; lenient+=1
    else: fp[p]+=1; fn[g]+=1; conf[(g,p)]+=1
  tot=len(gold); print(f'accuracy (kind or also) {lenient}/{tot} = {lenient/tot:.0%}')
  for k in sorted(set(tp)|set(fn)|set(fp)):
    P=tp[k]/(tp[k]+fp[k]) if tp[k]+fp[k] else 0; R=tp[k]/(tp[k]+fn[k]) if tp[k]+fn[k] else 0
    print(f'{k:9} gold {tp[k]+fn[k]:4}  P {P:.0%}  R {R:.0%}')
  print(conf.most_common(15))
  if show:
    g0,p0=show
    for sid,(g,a) in gold.items():
      p=pred[sid]
      if (g0 in (None,g)) and (p0 in (None,p)) and p!=g and p!=a:
        print(f'  {g}->{p}: {text[sid][:150]}'); n-=1
        if n==0: break
  return gold,pred
if __name__=='__main__':
  ks=sys.argv[1].split(',')
  show=None
  if len(sys.argv)>2: g,p=sys.argv[2].split('>'); show=(g or None,p or None)
  run(ks,show)
