import math,torch,torch.nn as nn,torch.nn.functional as F
from torch.nn.utils import weight_norm as wn
class LN(nn.Module):
    def __init__(s,c): super().__init__(); s.gamma=nn.Parameter(torch.ones(c)); s.beta=nn.Parameter(torch.zeros(c))
    def forward(s,x): return F.layer_norm(x.transpose(1,-1),(len(s.gamma),),s.gamma,s.beta,1e-5).transpose(1,-1)
class MHA(nn.Module):
    def __init__(s,c=192,h=2,w=4,p=.1):
        super().__init__(); s.h,s.w,s.d=h,w,c//h
        for n in('q','k','v','o'): setattr(s,'conv_'+n,nn.Conv1d(c,c,1))
        s.emb_rel_k=nn.Parameter(torch.zeros(1,2*w+1,s.d)); s.emb_rel_v=nn.Parameter(torch.zeros(1,2*w+1,s.d)); s.drop=nn.Dropout(p)
    def forward(s,x,m):
        B,C,T=x.shape; f=lambda y:y.view(B,s.h,s.d,T).transpose(2,3); q,k,v=f(s.conv_q(x)),f(s.conv_k(x)),f(s.conv_v(x)); q=q/math.sqrt(s.d)
        r=torch.arange(T); r=(r[None]-r[:,None]); ok=(r.abs()<=s.w)[...,None]; r=r.clamp(-s.w,s.w)+s.w
        ek,ev=s.emb_rel_k[0][r]*ok,s.emb_rel_v[0][r]*ok
        a=q@k.transpose(-1,-2)+torch.einsum('bhtd,tsd->bhts',q,ek); a=a.masked_fill((m.unsqueeze(2)*m.unsqueeze(-1))==0,-1e4); a=s.drop(a.softmax(-1))
        o=a@v+torch.einsum('bhts,tsd->bhtd',a,ev); return s.conv_o(o.transpose(2,3).reshape(B,C,T))
class FFN(nn.Module):
    def __init__(s): super().__init__(); s.conv_1=nn.Conv1d(192,768,3,padding=1); s.conv_2=nn.Conv1d(768,192,3,padding=1); s.drop=nn.Dropout(.1)
    def forward(s,x,m): return s.conv_2(s.drop(F.relu(s.conv_1(x*m)))*m)*m
class Enc(nn.Module):
    def __init__(s):
        super().__init__(); L=nn.ModuleList; s.attn_layers=L(MHA() for _ in range(6)); s.norm_layers_1=L(LN(192) for _ in range(6)); s.ffn_layers=L(FFN() for _ in range(6)); s.norm_layers_2=L(LN(192) for _ in range(6)); s.drop=nn.Dropout(.1)
    def forward(s,x,m):
        x=x*m
        for a,n,f,k in zip(s.attn_layers,s.norm_layers_1,s.ffn_layers,s.norm_layers_2): x=n(x+s.drop(a(x,m))); x=k(x+s.drop(f(x,m)))
        return x*m
class EncP(nn.Module):
    def __init__(s): super().__init__(); s.emb=nn.Embedding(173,192); s.encoder=Enc(); s.proj=nn.Conv1d(192,384,1); s.cond_layer=nn.Conv1d(512,192,1)
    def forward(s,t,m,g): 
        x=s.encoder((s.emb(t)*math.sqrt(192)).transpose(1,2),m); x=x+s.cond_layer(g); return x,*(s.proj(x)*m).chunk(2,1)
class WN_(nn.Module):
    def __init__(s,n,dil=lambda i:2**i):
        super().__init__(); s.n=n; s.cond_layer=wn(nn.Conv1d(512,384*n,1)); s.in_layers=nn.ModuleList(wn(nn.Conv1d(192,384,5,padding=2*dil(i),dilation=dil(i))) for i in range(n)); s.res_skip_layers=nn.ModuleList(wn(nn.Conv1d(192,384 if i<n-1 else 192,1)) for i in range(n))
    def forward(s,x,m,g):
        o=0; G=s.cond_layer(g).chunk(s.n,1)
        for i in range(s.n):
            a,b=(s.in_layers[i](x)+G[i]).chunk(2,1); y=s.res_skip_layers[i](torch.tanh(a)*torch.sigmoid(b))
            if i<s.n-1: r,k=y.chunk(2,1); x=(x+r)*m; o=o+k
            else: o=o+y
        return o*m
class Cpl(nn.Module):
    def __init__(s): super().__init__(); s.pre=nn.Conv1d(96,192,1); s.enc=WN_(4); s.post=nn.Conv1d(192,96,1)
    def forward(s,x,m,g,rev=False):
        a,b=x.chunk(2,1); k=s.post(s.enc(s.pre(a)*m,m,g))*m; return torch.cat([a,(b-k if rev else b+k)*m],1)
class Flow(nn.Module):
    def __init__(s): super().__init__(); s.flows=nn.ModuleList([Cpl() if i%2==0 else nn.Identity() for i in range(8)])
    def forward(s,x,m,g,rev=False):
        if not rev:
            for i in range(0,8,2): x=torch.flip(s.flows[i](x,m,g),[1])
        else:
            for i in range(6,-1,-2): x=s.flows[i](torch.flip(x,[1]),m,g,True)
        return x
class EncQ(nn.Module):
    dil=lambda i:1
    def __init__(s): super().__init__(); s.pre=nn.Conv1d(513,192,1); s.enc=WN_(16,EncQ.dil); s.proj=nn.Conv1d(192,384,1)
    def forward(s,x,m,g): a,l=(s.proj(s.enc(s.pre(x)*m,m,g))*m).chunk(2,1); return (a+torch.randn_like(a)*l.exp())*m,a,l
class RB(nn.Module):
    def __init__(s,c,k,d): super().__init__(); s.convs=nn.ModuleList(wn(nn.Conv1d(c,c,k,dilation=q,padding=(k-1)*q//2)) for q in d)
    def forward(s,x):
        for c in s.convs: x=x+c(F.leaky_relu(x,.1))
        return x
class Dec(nn.Module):
    def __init__(s):
        super().__init__(); s.conv_pre=wn(nn.Conv1d(192,256,7,padding=3)); s.cond=nn.Conv1d(512,512,1); s.cond_layers=nn.ModuleList([nn.Conv1d(512,256,1),nn.Conv1d(512,128,1)])
        s.ups=nn.ModuleList([wn(nn.ConvTranspose1d(256,128,16,4,6)),wn(nn.ConvTranspose1d(128,64,16,4,6))])
        s.resblocks=nn.ModuleList(RB(c,k,d) for c in(128,64) for k,d in((3,(1,2)),(5,(2,6)),(7,(3,12)))); s.subband_conv_post=nn.Conv1d(64,72,7,padding=3)
        s.register_buffer('ib',torch.zeros(18,1,16)); s.register_buffer('sf',torch.zeros(4,1,63)); s.register_buffer('ud',torch.zeros(4,1,4))
    def forward(s,z,g,full=False):
        film=lambda x,c:(lambda a,b:x*(torch.sigmoid(a)+0.5)+b)(*c.chunk(2,1))
        x=film(s.conv_pre(z),s.cond(g))
        for i in(0,1):
            x=s.ups[i](F.leaky_relu(x,.1)); x=sum(r(x) for r in s.resblocks[i*3:i*3+3])/3
            x=film(x,s.cond_layers[i](g))
        x=s.subband_conv_post(F.leaky_relu(x,.1)); B,_,T=x.shape; x=x.view(B*4,18,T); mag,ph=x[:,:9].exp(),torch.sin(x[:,9:])*math.pi
        y=F.conv_transpose1d(torch.cat([mag*ph.cos(),mag*ph.sin()],1),s.ib,stride=4).view(B,4,-1)[...,:T*4]
        y=F.conv_transpose1d(y,s.ud,stride=4,groups=4); return F.conv1d(F.pad(y,(31,31)),s.sf.transpose(0,1))
class G(nn.Module):
    def __init__(s): super().__init__(); s.enc_p=EncP(); s.flow=Flow(); s.enc_q=EncQ(); s.dec=Dec(); s.spk_proj=nn.Sequential(nn.Linear(192,512),nn.LayerNorm(512),nn.GELU(),nn.Linear(512,512)); s.emb_lang=nn.Embedding(6,512)
def expand(x,d): return torch.repeat_interleave(x,d,dim=-1)

def load(base='zs/base.ckpt'):
    c=torch.load(base,map_location='cpu',weights_only=True); sd={k[8:]:v for k,v in c['state_dict'].items() if k.startswith('model_g.')}
    sd['dec.ib']=sd.pop('dec.istft.inverse_basis'); sd['dec.sf']=sd.pop('dec.pqmf.synthesis_filter'); sd['dec.ud']=torch.eye(4)[:,None]*4
    for k,v in c['ema_generator_state']['shadow_params'].items():
        if 'dec.'+k in sd: sd['dec.'+k]=v
    e=c['ema_spk_proj_state'].get('shadow_params',{})
    for k,v in e.items():
        if 'spk_proj.'+k in sd: sd['spk_proj.'+k]=v
    m=G(); miss,extra=m.load_state_dict(sd,strict=False); return m,miss,[e for e in extra if not e.startswith(('dp.','prosody'))],c

W=torch.hann_window(1024)
def spec(y): y=F.pad(y[:,None],(384,384),mode='reflect')[:,0]; return torch.sqrt(torch.stft(y,1024,256,1024,W,center=False,return_complex=True).abs()**2+1e-6)
