import sys,glob,os,difflib; sys.path.insert(0,'/home/user/dream-keiba/tools/voice')
import judge,numpy as np
from faster_whisper import WhisperModel
m=WhisperModel('small',device='cpu',compute_type='int8',cpu_threads=2); R={}
for f in sorted(glob.glob(sys.argv[1]+'/*.wav')):
    t,n,k=os.path.basename(f)[:-4].split('_'); x,_=judge.read(f,16000)
    h=''.join(q.text for q in m.transcribe(np.concatenate([np.zeros(3200,'f4'),x,np.zeros(8000,'f4')]),language='ja',beam_size=3,condition_on_previous_text=False)[0])
    b=judge.yomi(h) if h else ''; r=difflib.SequenceMatcher(None,judge.yomi(n),b,autojunk=False).ratio(); R.setdefault((t,k),[]).append(r)
    if '-v' in sys.argv: print(t,k,n,h,round(r,2))
for k,v in sorted(R.items()): print(k,'平均',round(np.mean(v),2),'九成以上',sum(q>=.9 for q in v),'/',len(v))
