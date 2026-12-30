import sys,os,time,pickle,random,math,numpy as np,torch,torch.nn as nn,torch.nn.functional as F,vits
from torch.nn.utils import weight_norm as wn
from vits import G,LN
torch.set_num_threads(int(os.environ.get('TH',4))); torch.manual_seed(1); random.seed(1); torch.set_flush_denormal(True)
def melfb(n=80,sr=22050,nf=1024):      # slaney
    f=lambda m: np.where(m<15,m*200/3,1000*np.exp((m-15)*np.log(6.4)/27)); mx=15+27*np.log(sr/2/1000)/np.log(6.4); p=f(np.linspace(0,mx,n+2)); b=np.linspace(0,sr/2,nf//2+1)
    return torch.tensor(np.stack([np.maximum(0,np.minimum((b-p[i])/(p[i+1]-p[i]),(p[i+2]-b)/(p[i+2]-p[i+1])))*2/(p[i+2]-p[i]) for i in range(n)]),dtype=torch.float32)
MB=melfb(); mel=lambda s: torch.log((MB@s).clamp_min(1e-5))
class DP(nn.Module):
    def __init__(s,c=256): super().__init__(); s.cond=nn.Conv1d(512,192,1); s.c1=nn.Conv1d(192,c,5,padding=2); s.n1=LN(c); s.c2=nn.Conv1d(c,c,5,padding=2); s.n2=LN(c); s.c3=nn.Conv1d(c,c,3,padding=1); s.n3=LN(c); s.o=nn.Conv1d(c,1,1); s.d=nn.Dropout(.2)
    def forward(s,x,m,g): 
        x=(x+s.cond(g))*m; x=s.d(s.n1(F.relu(s.c1(x))))*m; x=s.d(s.n2(F.relu(s.c2(x))))*m; x=s.d(s.n3(F.relu(s.c3(x))))*m; return s.o(x)*m
class DS(nn.Module):
    def __init__(s):
        super().__init__(); C=[(1,16,15,1,1),(16,64,41,4,4),(64,256,41,4,16),(256,1024,41,4,64),(1024,1024,41,4,256),(1024,1024,5,1,1)]
        s.convs=nn.ModuleList(wn(nn.Conv1d(a,b,k,t,padding=k//2,groups=g)) for a,b,k,t,g in C); s.conv_post=wn(nn.Conv1d(1024,1,3,padding=1))
    def forward(s,x):
        o=[]
        for c in s.convs: x=F.leaky_relu(c(x),.1); o.append(x)
        x=s.conv_post(x); return x.flatten(1),o+[x]
class Dp(nn.Module):
    def __init__(s,p):
        super().__init__(); s.p=p; C=[(1,32,3),(32,128,3),(128,512,3),(512,1024,3),(1024,1024,1)]; s.convs=nn.ModuleList(wn(nn.Conv2d(a,b,(5,1),(t,1),padding=(2,0))) for a,b,t in C); s.conv_post=wn(nn.Conv2d(1024,1,(3,1),padding=(1,0)))
    def forward(s,x):
        o=[]; q=(-x.shape[2])%s.p; x=F.pad(x,(0,q),mode='reflect').view(x.shape[0],1,-1,s.p)
        for c in s.convs: x=F.leaky_relu(c(x),.1); o.append(x)
        x=s.conv_post(x); return x.flatten(1),o+[x]
class D(nn.Module):
    def __init__(s): super().__init__(); s.discriminators=nn.ModuleList([DS()]+[Dp(p) for p in(2,3,5,7,11)])
    def forward(s,x,w=None): return [d(x) for i,d in enumerate(s.discriminators) if w is None or i in w]
def mas(L):      # L: 文字×時間
    N,T=L.shape; v=np.full(N,-1e9); v[0]=L[0,0]; bk=np.zeros((T,N),bool)
    for t in range(1,T): p=np.concatenate([[-1e9],v[:-1]]); bk[t]=p>v; v=np.maximum(v,p)+L[:,t]
    d=np.zeros(N,int); n=N-1
    for t in range(T-1,-1,-1):
        d[n]+=1
        if n and (bk[t,n] or n==t): n-=1
    return d
class Sys(nn.Module):
    def __init__(s,emb): super().__init__(); s.g,_,_,c=vits.load(); s.dp=DP(); s.tone=nn.Parameter((s.g.spk_proj(torch.tensor(emb))+s.g.emb_lang.weight[:1]).detach().clone()); s.ck=c
def batch(q):
    q=sorted(q,key=lambda o:-len(o[2])); I=[torch.tensor(o[1]) for o in q]; tl=torch.tensor([len(i) for i in I]); yl=torch.tensor([len(o[2])//256 for o in q])
    y=torch.zeros(len(q),int(yl.max())*256); 
    for k,o in enumerate(q): y[k,:yl[k]*256]=torch.tensor(o[2][:yl[k]*256])
    mk=lambda l:(torch.arange(int(l.max()))[None]<l[:,None]).float()[:,None]
    return torch.tensor([o[0] for o in q]),nn.utils.rnn.pad_sequence(I,True),mk(tl),tl,y,mk(yl),yl
def fwd(S,b,SEG):
    t,I,xm,tl,y,ym,yl=b; g=S.tone[t][...,None]; m=S.g; sp=vits.spec(y); x,mu,lg=m.enc_p(I,xm,g); z,mq,lq=m.enc_q(sp,ym,g); zp=m.flow(z,ym,g)
    with torch.no_grad():
        r=torch.exp(-2*lg); L=((-.5*math.log(2*math.pi)-lg).sum(1)[...,None]-.5*(mu**2*r).sum(1)[...,None]-.5*(r.transpose(1,2)@(zp**2))+(mu*r).transpose(1,2)@zp).numpy(); ds=[mas(L[i,:tl[i],:yl[i]]) for i in range(len(tl))]
    M=torch.zeros_like(zp);LG=torch.zeros_like(zp); dt=torch.zeros(xm.shape[0],xm.shape[2])
    M=torch.stack([F.pad(torch.repeat_interleave(mu[i,:,:tl[i]],torch.tensor(d),1),(0,zp.shape[2]-int(yl[i]))) for i,d in enumerate(ds)]); LG=torch.stack([F.pad(torch.repeat_interleave(lg[i,:,:tl[i]],torch.tensor(d),1),(0,zp.shape[2]-int(yl[i]))) for i,d in enumerate(ds)])
    for i,d in enumerate(ds): dt[i,:tl[i]]=torch.tensor(d)
    kl=((LG-lq-.5+.5*(zp-M)**2*torch.exp(-2*LG))*ym).sum()/ym.sum(); ld=S.dp(x.detach(),xm,g.detach())[:,0]; dl=((ld-torch.log(dt.clamp_min(1)))**2*xm[:,0]).sum()/xm.sum()
    st=[random.randint(0,max(0,int(l)-SEG)) for l in yl]; zs=torch.stack([F.pad(z[i],(0,SEG))[:,s:s+SEG] for i,s in enumerate(st)]); ys=torch.stack([F.pad(y[i],(0,SEG*256))[s*256:(s+SEG)*256] for i,s in enumerate(st)])
    return m.dec(zs,g),ys[:,None],kl,dl
def mr(a,b):
    l=0
    for n,h in((512,128),(1024,256),(256,64)):
        w=torch.hann_window(n); A,B=(torch.stft(q[:,0],n,h,n,w,return_complex=True).abs().clamp_min(1e-4) for q in(a,b)); l=l+(A.log()-B.log()).abs().mean()+torch.norm(A-B)/torch.norm(B)
    return l/3
if __name__=='__main__':
    out=sys.argv[1]; mins=float(sys.argv[2]); BS=int(os.environ.get('BS',8)); SEG=int(os.environ.get('SEG',24)); ADV=int(os.environ.get('ADV',1)); LR=float(os.environ.get('LR',1e-4)); os.makedirs(out,exist_ok=True)
    O,V,E=pickle.load(open('data.pkl','rb')); S=Sys(E); d=D(); d.load_state_dict({k[8:]:v for k,v in S.ck['state_dict'].items() if k.startswith('model_d.')}); del S.ck
    og=torch.optim.AdamW([{'params':[p for n,p in S.named_parameters() if not n.startswith('dp.')],'lr':LR},{'params':S.dp.parameters(),'lr':5e-4}],betas=(.8,.99),eps=1e-9); od=torch.optim.AdamW(d.parameters(),LR,betas=(.8,.99),eps=1e-9); st=0
    ema={k:v.detach().clone() for k,v in S.state_dict().items()}
    if os.path.exists(out+'/last.pt'): c=torch.load(out+'/last.pt',weights_only=True); S.load_state_dict(c['s']); d.load_state_dict(c['d']); og.load_state_dict(c['og']); od.load_state_dict(c['od']); st=c['st']; ema=c['ema']; print('續',st)
    t0=time.time(); acc=np.zeros(7); n=0; S.train()
    def save(): torch.save(dict(s=S.state_dict(),d=d.state_dict(),og=og.state_dict(),od=od.state_dict(),st=st,ema=ema),out+'/last.tmp'); os.replace(out+'/last.tmp',out+'/last.pt')
    while time.time()-t0<mins*60:
        W=[1.6 if len(o[1])<44 else .8 for o in O]; b=batch(random.choices(O,W,k=BS)); yh,ys,kl,dl=fwd(S,b,SEG); w=[0,1+st%5] if ADV else []
        gl=fm=ld=torch.zeros(())
        if ADV:
            r=d(ys,w); f=d(yh.detach(),w); ld=sum(((1-a[0])**2).mean()+(b_[0]**2).mean() for a,b_ in zip(r,f)); od.zero_grad(); ld.backward(); nn.utils.clip_grad_norm_(d.parameters(),50); od.step()
            for p in d.parameters(): p.requires_grad_(False)
            with torch.no_grad(): r=d(ys,w)
            f=d(yh,w); gl=sum(((1-a[0])**2).mean() for a in f)*3; fm=sum((p-q).abs().mean() for a,b_ in zip(r,f) for p,q in zip(a[1],b_[1]))*2*3
        ml=(mel(vits.spec(yh[:,0]))-mel(vits.spec(ys[:,0]))).abs().mean(); s=mr(yh,ys); L=45*ml+kl+dl+5*s+gl+fm; og.zero_grad(); L.backward(); gn=nn.utils.clip_grad_norm_(S.parameters(),200); og.step()
        for p in d.parameters(): p.requires_grad_(True)
        st+=1; k=min(.999,(1+st)/(10+st))
        with torch.no_grad():
            for a,v in S.state_dict().items(): ema[a].lerp_(v,1-k) if v.dtype.is_floating_point else None
        acc+=[float(q) for q in(ml,kl,dl,s,gl,fm,ld)]; n+=1
        if st%int(os.environ.get('LOG',100))==0: print(st,'分',round((time.time()-t0)/60,1),'mel %.3f kl %.3f dur %.3f stft %.3f g %.2f fm %.2f d %.2f'%tuple(acc/n),'秒/步',round((time.time()-t0)/n if n else 0,2) if 0 else '',flush=True); acc*=0;n=0
        if st%500==0: save()
    save(); print('完',st)
