import collections,json,hashlib,glob,re,os,sys,pickle,numpy as np,soundfile as sf,soxr,types,zs
src=open('/home/user/dream-keiba/tools/voice/record.py').read().split('def trim')[0].replace('import numpy as np, soundfile as sf, torch\n',''); R=types.ModuleType('r'); R.__file__='x'; exec(src,R.__dict__)
LV={'00':-21.5,'01':-20,'02':-20,'03':-20}
HOLD=['ディープインパクト','サイレンススズカ','ゴールドシップ','サクラフブキ','ギンガトラベラー','ルビークイーン','カムイコメット','トウカイテイオー','ヒスイノモリ','クリスタルハート']
memo={}
for f in glob.glob('../rec/scores*.json'): memo.update(json.load(open(f)))
O=[];V=[]
def wav(f,t):
    x,sr=sf.read(f,dtype='f4'); x=soxr.resample(x,sr,22050); l=x[abs(x)>.02]; x=x*10**(LV[t]/20)/np.sqrt((l**2).mean()); x=np.tanh(x) if abs(x).max()>.98 else x
    return np.concatenate([np.zeros(1100,'f4'),x.astype('f4'),np.zeros(1100,'f4')])+1e-5*np.random.randn(len(x)+2200).astype('f4')
def retone(name,acc):      # 用實際音高的重音改寫標記
    T=[q for q,_ in zs.toks(name) if q not in '[]#']; pr=[p for q,p in zs.toks(name) if q not in '[]#']; o=[]
    for i,(q,p) in enumerate(zip(T,pr)):
        o.append(q); last=i+1==len(T) or pr[i+1]!=p
        if last: K.append(p)
    n=0;o=[];mor=0
    for i,(q,p) in enumerate(zip(T,pr)):
        o.append(q); last=i+1==len(T) or pr[i+1]!=p
        if last:
            mor+=1
            if mor==acc and i+1<len(T): o.append(']')
            elif mor==1: o.append('[')
    return o
K=[]
def ids(T,end): 
    I=[1]
    for q in T: 
        if q in zs.IDM: I+=zs.IDM[q]+[0]
        else: return None
    return I+[2]
hu={}
hu={(k[:2],k[2:]):v for k,v in json.load(open('../nm/acc.json')).items()}
sys.path.insert(0,'../dic'); os.chdir('../dic'); import io,contextlib
with contextlib.redirect_stdout(io.StringIO()): import cmp
os.chdir('../pp'); ch=collections.Counter()
for v in hu.values():
    j,_=cmp.oj(v['name']); a=v['acc']; b=j if (not a) or a-j in(0,1) else a-1; ch['字典' if b==j else '實唸']+=1; v['acc']=b
print(ch)
nm=set(json.load(open('../nm/names.json')))
for cid in json.load(open('../rec/list.json')):
    t=cid[:2]
    if t=='10': continue
    best=max(((memo.get('%s|%d|2'%(cid,k),{'score':-1})['score'],k) for k in range(12)),default=None)
    if not best or best[0]<.8: continue
    txt=R.spoken(cid).rstrip('、。！'); body=cid[3:]
    if re.fullmatch('[ァ-ヴー]+',body) and (t,body) in hu: I=ids(retone(body,hu[(t,body)]['acc'] or 99),0)
    else: I=ids([q for q,_ in zs.toks(txt)],0)
    if I is None or len(I)>390: continue
    x=wav(R.path('../rec',cid,best[1]),t); (V if body in HOLD else O).append((int(t),I,x,cid))
k=0
for t,c in(('00','000%s、'),('02','021%s')):
    for n in nm:
        u=hu.get((t,n))
        if not u or u['cost']>4.75 or max(u['z'])>5: k+=1; continue
        I=ids(retone(n,u['acc'] or 99),0)
        f='../nm/takes/%s_0.wav'%hashlib.md5((c%n).encode()).hexdigest()
        if I: O.append((int(t),I,wav(f,t),c%n))
print(len(O),len(V),'略過名字',k,'分鐘',sum(len(x) for _,_,x,_ in O)/22050/60, np.percentile([len(i[1]) for i in O],[5,50,95]))
import collections; print(collections.Counter(o[0] for o in O))
Eb=np.stack([zs.emb(zs.takes(t)) for t in('00','01','02','03')]); pickle.dump((O,V,Eb),open('data.pkl','wb')); print(zs.toks('サクラフブキ'),retone('サクラフブキ',4))
