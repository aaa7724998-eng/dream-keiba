import re,sys,os,glob,json,hashlib,numpy as np,onnxruntime as ort,soundfile as sf,soxr,kaldi_native_fbank as knf,pyopenjtalk
from piper_plus.phonemize.japanese import _phonemize_sentence_core
from piper_plus.phonemize.token_mapper import map_sequence
R=re.compile(r"-([^+]+)\+"); A=re.compile(r"/A:([-\d]+)\+(\d+)\+(\d+)")
IDM=json.load(open('zs/config.json'))['phoneme_id_map']
def toks(t):
    pr=[]; 
    for l in pyopenjtalk.extract_fullcontext(t):
        p=R.search(l)[1]
        if p in('sil',): continue
        m=A.search(l); pr.append(tuple(map(int,m.groups())) if m and p!='pau' else (0,0,0))
    T=_phonemize_sentence_core(t,True); o=[];k=0
    for q in T:
        if q in '[]#': o.append((q,(0,0,0)))
        else: o.append((q,pr[k]));k+=1
    return o
def ids(t,pad=True,pv=True,end='$'):
    I=[1];P=[(0,0,0)]
    for q,p in toks(t):
        if q not in IDM: print('缺',repr(q)); continue
        I+=IDM[q];P.append(p if pv else (0,0,0)); I.append(0);P.append((0,0,0))
    return I+[2],P+[(0,0,0)]
so=ort.SessionOptions(); so.intra_op_num_threads=2
cam=ort.InferenceSession('zs/campplus.onnx',so)
def emb(fs):
    E=[]
    x=np.concatenate([soxr.resample(sf.read(f,dtype='f4')[0],sf.info(f).samplerate,16000) for f in fs]); 
    o=knf.FbankOptions(); o.frame_opts.dither=0; o.frame_opts.samp_freq=16000; o.mel_opts.num_bins=80; f=knf.OnlineFbank(o); f.accept_waveform(16000,(x*32768).tolist()); f.input_finished()
    F=np.stack([f.get_frame(i) for i in range(f.num_frames_ready)]).astype('f4'); F-=F.mean(0); e=cam.run(None,{'input':F[None]})[0].reshape(-1); return (e/np.linalg.norm(e)).astype('f4')
class M:
    def __init__(s,f): s.s=ort.InferenceSession(f,so)
    def say(s,t,e=None,ns=.4,ls=1.,nw=.5,pv=True):
        I,P=ids(t,pv=pv); d=dict(input=np.array([I]),input_lengths=np.array([len(I)]),scales=np.array([ns,ls,nw],'f4'),lid=np.array([0]),prosody_features=np.array([P])); 
        if e is not None: d['speaker_embedding']=e[None]
        d={k:v for k,v in d.items() if k in {i.name for i in s.s.get_inputs()}}
        return s.s.run(None,d)[0].reshape(-1)
def takes(c,n=12):
    L=[i for i in json.load(open('../rec/list.json')) if i[:2]==c]; L=sorted(L,key=len)[-60:]; o=[]
    for i in L:
        g=glob.glob('../rec/takes/%s_*.wav'%hashlib.md5(i.encode()).hexdigest())
        if g: o.append(g[0])
    return o[:n]
if __name__=='__main__':
    import time
    m=M('zs/base.onnx'); E={t:emb(takes(t)) for t in('00','02')}; print('相似 平穩/激昂',round(float(E['00']@E['02']),2)); os.makedirs('z1',exist_ok=True)
    for t in E: np.save('e%s.npy'%t,E[t])
    for n in ['モチモチダイフク','タイワンブラック','スーパーミルクティー','ヨルノコンビニ','タピオカプリンス','ヒカリノツバサ','カミナリオコシ','ニンジンダイスキ']:
        for t in E:
            for v,pv in(('P',True),('O',False)):
                a=time.time(); y=m.say(n,E[t],pv=pv); 
                sf.write('z1/%s_%s_%s.wav'%(t,n,v),y,22050,subtype='PCM_16')
        sf.write('z1/tmp.wav',y,22050) if 0 else None
    print('秒',round(time.time()-a,3),len(y)/22050)
    for t in E:
        q=[m.say(n,E[t]) for n in ['モチモチダイフク','タイワンブラック','カミナリオコシ']]; 
        for i,y in enumerate(q): sf.write('x.wav',soxr.resample(y,22050,24000),24000); print(t,'與播報員相似度',round(float(emb(['x.wav'])@E[t]),2))
    print('真錄音自比',[round(float(emb([f])@E[t]),2) for t in E for f in takes(t,16)[12:]])
