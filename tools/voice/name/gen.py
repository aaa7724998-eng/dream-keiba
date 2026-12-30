"""用目前的權重合成測試名字"""
import sys,json,torch,numpy as np,os,wave,train
torch.set_num_threads(1); c=torch.load(os.environ.get('CK','tr/last.pt'),weights_only=True); E=torch.zeros(4,192).numpy(); S=train.Sys(E); S.load_state_dict(c['ema' if '-r' not in sys.argv else 's']); S.eval(); torch.manual_seed(0); print('步',c['st'])
NS=float(os.environ.get('NS',.4))
def say(I,t,ns=NS,ls=1.):
    with torch.no_grad():
        g=S.tone[t:t+1][...,None]; I=torch.tensor(I)[None]; m=torch.ones(1,1,I.shape[1]); x,mu,lg=S.g.enc_p(I,m,g); d=(S.dp(x,m,g)[0,0].exp()*ls).round().clamp(1).long(); M=torch.repeat_interleave(mu,d,2); L=torch.repeat_interleave(lg,d,2); z=M+torch.randn_like(M)*L.exp()*ns; mm=torch.ones(1,1,z.shape[2]); return S.g.dec(S.g.flow(z,mm,g,True),g)[0,0].numpy()
if __name__=='__main__':
    out=sys.argv[1]; os.makedirs(out,exist_ok=True)
    for n,I in json.load(open('names.json')).items():
        for t in(0,2):
            y=say(I,t); w=wave.open('%s/0%d_%s_A.wav'%(out,t,n),'wb'); w.setnchannels(1);w.setsampwidth(2);w.setframerate(22050);w.writeframes((np.clip(y,-1,1)*32767).astype('<i2').tobytes())
