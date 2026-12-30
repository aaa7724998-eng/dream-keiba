import re,random,json,sys
random.seed(3)
W=open('words.txt').read().split()
def mora(s): return re.findall(r'.[ァィゥェォャュョヮ]?',s)
V={}
for v,ks in {'a':'アカサタナハマヤラワガザダバパァャヮ','i':'イキシチニヒミリギジヂビピィ','u':'ウクスツヌフムユルグズヅブプヴゥュ','e':'エケセテネヘメレゲゼデベペェ','o':'オコソトノホモヨロヲゴゾドボポォョ'}.items():
    for k in ks: V[k]=v
def pairs(s):
    o=[];p='#'
    for m in mora(s):
        o.append((p,m)); p= p if m=='ー' else {'ン':'N','ッ':'Q'}.get(m) or V[m[-1]]
    o.append((p,'$')); return o
if __name__=='__main__':
    cand=[a+b for a in W for b in W if a!=b and 5<=len(mora(a+b))<=9]
    cand=[c for c in cand if 'ーッ' not in c]
    have=set(); o=[]
    P={c:set(pairs(c)) for c in cand}
    while len(o)<230:
        b=max(random.sample(cand,12000),key=lambda c:len(P[c]-have)/ (len(mora(c))+1.5))
        o.append(b); have|=P[b]
    allp=set().union(*P.values()); print(len(cand),len(allp),len(have),file=sys.stderr)
    json.dump(o,open('names.json','w'),ensure_ascii=False)
    json.dump(['000'+n+'、' for n in o]+['021'+n for n in o],open('list.json','w'),ensure_ascii=False)
    print(' '.join(o[:12]),o[-5:])
