"""錄音標音：用已知時間點的合成語音對齊播報員錄音，切出每一拍"""
import sys,io,os,json,hashlib,pickle,wave
import numpy as np, soundfile as sf, librosa, pyworld
from pick import mora,V
SR=24000; HOP=120
def feat(x):
    m=librosa.feature.mfcc(y=x.astype('f4'),sr=SR,n_mfcc=14,n_fft=600,hop_length=HOP,n_mels=40,fmax=8000)[1:]
    d=librosa.feature.delta(m,width=7); f=np.vstack([m,d*1.5]); return (f-f.mean(1,keepdims=True))/(f.std(1,keepdims=True)+1e-6)
def ref(name):
    from say import syn
    ms=mora(name)
    ms=[m.replace('ヲ','オ') for m in ms]
    for i,m in enumerate(ms):
        if m=='ー': ms[i]={'a':'ア','i':'イ','u':'ウ','e':'エ','o':'オ'}[V[ms[i-1][-1]]]
    a=max(1,len(ms)-2)
    while ms[a-1] in 'ーンッ' and a>1: a-=1
    q=syn.create_audio_query_from_kana(''.join(m+("'" if i==a-1 else '') for i,m in enumerate(ms)),STYLE)
    q.pre_phoneme_length=.05;q.post_phoneme_length=.05;q.speed_scale=1.1
    w,_=sf.read(io.BytesIO(syn.synthesis(q,STYLE))); t=.05*1.1; o=[]
    M=[m for p in q.accent_phrases for m in p.moras]
    for m in M:
        c=(m.consonant_length or 0); o.append((t/1.1,(t+c)/1.1,(t+c+m.vowel_length)/1.1)); t+=c+m.vowel_length
    return w,o
STYLE=int(os.environ.get('STYLE',3))
def marks(x,f0,t5):
    """音高週期的位置"""
    from scipy.signal import butter,sosfiltfilt
    y=sosfiltfilt(butter(2,[60,900],'band',fs=SR,output='sos'),x); F=lambda i:f0[min(len(f0)-1,int(i/HOP))]
    o=[];i=0;n=len(x)
    while i<n:
        f=F(i)
        if f<=0: o.append((i,0)); i+=HOP; continue
        T=SR/f
        if o and o[-1][1]: a,b=o[-1][0]+.8*T,o[-1][0]+1.2*T
        else: a,b=i,i+T
        a,b=int(a),int(min(n,b+1))
        if b-a<3: break
        k=a+int(np.argmin(y[a:b])); o.append((k,1)); i=k+int(.8*T)
        if F(k+int(T))<=0: i=k+int(T)
    return np.array([p for p,_ in o]),np.array([v for _,v in o])
def one(name,f):
    x,sr=sf.read(f)
    if x.ndim>1: x=x.mean(1)
    if sr!=SR: x=librosa.resample(x,orig_sr=sr,target_sr=SR)
    r,seg=ref(name); A,B=feat(r),feat(np.concatenate([np.zeros(600),x,np.zeros(600)])+1e-5*np.random.randn(len(x)+1200))
    D,wp=librosa.sequence.dtw(A,B,metric='euclidean',step_sizes_sigma=np.array([[1,1],[1,2],[2,1],[1,3],[3,1]]))
    wp=wp[::-1]; mp=lambda t: float(np.interp(t*SR/HOP,wp[:,0],wp[:,1]))*HOP-600
    cost=D[-1,-1]/len(wp)
    f0,t=pyworld.dio(x.astype('f8'),SR,f0_floor=70,f0_ceil=520,frame_period=5); f0=pyworld.stonemask(x.astype('f8'),f0,t,SR)
    pm,pv=marks(x,f0,t)
    return dict(name=name,x=x.astype('f4'),m=mora(name),seg=[tuple(max(0,min(len(x),int(mp(q)))) for q in s) for s in seg],cost=cost,f0=f0,pm=pm,pv=pv)
if __name__=='__main__':
    sys.path.insert(0,'../vv/src'); from say import model; 
    lst,out,vv=sys.argv[1:4]; o=[]; load=False
    for name,f in json.load(open(lst)):
        c='cache/'+os.path.basename(f)+'.pkl'
        if os.path.exists(c): o.append(pickle.load(open(c,'rb'))); continue
        if not os.path.exists(f) or os.environ.get('ONLY'): continue
        if not load: model(int(vv)); load=True
        try: r=one(name,f)
        except Exception as e: print(name,e); continue
        pickle.dump(r,open(c+'.t','wb')); os.replace(c+'.t',c); o.append(r)
    pickle.dump(o,open(out,'wb')); c=np.array([q['cost'] for q in o]); print(len(o),np.percentile(c,[5,50,90,99]).round(2),[q['name'] for q in sorted(o,key=lambda q:-q['cost'])[:8]])
