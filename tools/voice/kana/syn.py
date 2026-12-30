"""選音＋接音。先找拍數與重音最像的真名字借語調，再挑音，最後依語調接起來"""
import sys,pickle,numpy as np,soundfile as sf
from collections import defaultdict
from pick import mora,V
SR=24000;HOP=120
def ctx(ms):
    o=[];p='#'
    for m in ms:
        o.append(p); p=p if m=='ー' else {'ン':'N','ッ':'Q'}.get(m) or V[m[-1]]
    return o
CON={}
for k,s in dict(k='カキクケコ',s='サスセソ',S='シ',t='タテト',c='チツ',n='ナニヌネノ',h='ハヒフヘホ',m='マミムメモ',y='ヤユヨ',r='ラリルレロ',w='ワ',g='ガギグゲゴ',z='ザジズゼゾ',d='ダデド',b='バビブベボ',p='パピプペポ',v='ヴ').items():
    for c in s: CON[c]=k
con=lambda m: CON.get(m[0],'-') if m not in('$',) else '$'
class DB:
    def __init__(s,f,limit=None):
        U=pickle.load(open(f,'rb')); c=np.array([u['cost'] for u in U]); lim=np.percentile(c,93)
        s.U=[u for u in U if u['cost']<=lim]; s.by=defaultdict(list); D=defaultdict(list)
        import librosa
        for i,u in enumerate(s.U):
            u['ctx']=ctx(u['m']); f0=u['f0']; g=np.log2(np.where(f0>0,f0,1)); ok=np.where(f0>0)[0]
            u['lf']=np.interp(np.arange(len(f0)),ok,g[ok])
            # 去掉偶發的倍頻
            med=np.median(u['lf'][ok]); u['lf']=np.clip(u['lf'],med-.8,med+.9)
            k=np.ones(5)/5; u['lf']=np.convolve(np.pad(u['lf'],2,'edge'),k,'valid')
            mf=librosa.feature.mfcc(y=u['x'],sr=SR,n_mfcc=14,n_fft=600,hop_length=HOP,n_mels=40)[1:]; u['mf']=(mf/ (mf.std(1,keepdims=True)*0+np.array([40,25,20,15,14,12,11,10,9,9,8,8,8])[:,None])).T
            u['rms']=librosa.feature.rms(y=u['x'],frame_length=480,hop_length=HOP)[0]
            u['mid']=[(a+b*1)//2 if True else 0 for _,a,b in u['seg']]
            u['pt']=[[float(u['lf'][min(len(f0)-1,int((v+(e-v)*q)/HOP))]) for q in(.15,.5,.85)] for _,v,e in u['seg']]
            for j,m in enumerate(u['m']):
                s.by[m].append((i,j)); D[(m,j==len(u['m'])-1)].append(u['seg'][j][2]-u['seg'][j][0])
        s.D={k:np.median(v) for k,v in D.items()}
        allm=np.median([x for v in D.values() for x in v]); s.dur=lambda m,l: s.D.get((m,l),s.D.get((m,not l),allm))
        for u in s.U:
            p=[q[1] for q in u['pt']]; n=len(p); fall=[p[i]-p[i+1] for i in range(n-1)]+[0]
            u['acc']=int(np.argmax(fall))+1 if max(fall)>.18 else 0
    def template(s,ms,acc):
        n=len(ms); best=None
        for u in s.U:
            d=abs(len(u['m'])-n)
            if d: continue
            a=0 if acc is None else (0 if u['acc']==acc else 1+.3*abs(u['acc']-acc))
            same=sum(x==y for x,y in zip(u['m'],ms)); kind=sum((x in 'ーンッ')==(y in 'ーンッ') for x,y in zip(u['m'],ms))
            c=a*4-same-.6*kind+u['cost']
            if best is None or c<best[0]: best=(c,u)
        return best[1]
def choose(db,ms,T,ban=()):
    cx=ctx(ms); n=len(ms); lay=[]
    for i,m in enumerate(ms):
        C=[]; nx=ms[i+1] if i+1<n else '$'
        for a,j in db.by.get(m,[]):
            u=db.U[a]
            if u['name'] in ban: continue
            c=0; un=u['m'][j+1] if j+1<len(u['m']) else '$'
            if u['ctx'][j]!=cx[i]:
                c+=3.0 if m in 'ーンッ' else (2.2 if '#' in (u['ctx'][j],cx[i]) else 1.2)
            if con(un)!=con(nx): c+= .9 if '$' in(un,nx) else (.5 if m not in 'ーンッ' else .8)
            c+=1.6*abs(np.mean(u['pt'][j])-np.mean(T['pt'][i])); c+=.5*abs(np.log(max(1,u['seg'][j][2]-u['seg'][j][0])/T['dur'][i])); c+=.25*(u['cost']-4)+.6*max(0,u['z'][j]-1)
            C.append((c,a,j))
        if not C: raise KeyError(m)
        C.sort(); lay.append(C[:60])
    cost=[c[0] for c in lay[0]]; back=[]
    for i in range(1,n):
        nc=[];bk=[]
        for c,a,j in lay[i]:
            u=db.U[a]; best=(9e9,0)
            for k,(pc,b,q) in enumerate(lay[i-1]):
                if a==b and j==q+1: t=0
                else:
                    v=db.U[b]; fa=min(len(v['mf'])-1,v['mid'][q]//HOP)
                    fb=min(len(u['mf'])-1,(u['mid'][j-1] if j else u['seg'][j][0])//HOP)
                    t=1.0+.45*float(np.linalg.norm(v['mf'][fa]-u['mf'][fb]))+1.2*abs(v['lf'][fa]-u['lf'][fb])+.04*abs(20*np.log10((v['rms'][fa]+1e-3)/(u['rms'][fb]+1e-3)))
                if cost[k]+t<best[0]: best=(cost[k]+t,k)
            nc.append(best[0]+c); bk.append(best[1])
        cost=nc; back.append(bk)
    k=int(np.argmin(cost)); total=cost[k]; o=[k]
    for bk in back[::-1]: k=bk[k]; o.append(k)
    o=o[::-1]; return [(lay[i][k][1],lay[i][k][2]) for i,k in enumerate(o)],total
def target(db,ms,t):
    n=len(ms); r=[(t['seg'][i][2]-t['seg'][i][0])/db.dur(t['m'][i],i==n-1) for i in range(n)]
    g=np.exp(np.mean(np.log(np.clip(r,.4,2.5))))
    return dict(pt=t['pt'],dur=[db.dur(m,i==n-1)*g*np.clip(r[i]/g,.8,1.25) for i,m in enumerate(ms)])
def render(db,ms,sel,T,blend=.5):
    n=len(ms); pieces=[]      # 連續的來源合成一段
    i=0
    while i<n:
        j=i
        while j+1<n and sel[j+1]==(sel[j][0],sel[j][1]+1): j+=1
        pieces.append((i,j)); i=j+1
    # 每拍長度：來源的自然長度與目標折衷
    dur=[]
    for i,(a,j) in enumerate(sel):
        s=db.U[a]['seg'][j]; d=max(240,s[2]-s[0]); dur.append(np.clip(d**(1-blend)*T['dur'][i]**blend,d*.7,d*1.45))
    st=np.concatenate([[0],np.cumsum(dur)])+240; N=int(st[-1])+3000
    # 目標語調
    tx=[];ty=[]
    for i in range(n):
        a,j=sel[i]; s=db.U[a]['seg'][j]; c=(s[1]-s[0])/max(1,s[2]-s[0]); v=st[i]+dur[i]*c; e=st[i+1]
        for q,p in zip((.15,.5,.85),T['pt'][i]): tx.append(v+(e-v)*q); ty.append(p)
    F=lambda x: 2**float(np.interp(x,tx,ty))
    # 時間對應：輸出位置 → (來源, 位置)
    segs=[]
    for a0,b0 in pieces:
        u=db.U[sel[a0][0]]; k0,k1=sel[a0][1],sel[b0][1]; sx=[];tt=[]
        if a0>0:
            m=u['mid'][k0-1] if k0>0 else u['seg'][0][0]; w=(u['seg'][k0][0]-m)
            pm=pieces[pieces.index((a0,b0))-1]; pa,pj=sel[a0-1]; ps=db.U[pa]['seg'][pj]; pmid=db.U[pa]['mid'][pj]
            out=st[a0-1]+dur[a0-1]*(pmid-ps[0])/max(1,ps[2]-ps[0]); sx.append(m); tt.append(out)
        else: sx.append(max(0,u['seg'][k0][0]-240)); tt.append(0)
        for i in range(a0,b0+1):
            s=u['seg'][k0+i-a0]
            if i==b0 and b0<n-1:
                sx+= [s[0],u['mid'][k1]]; tt+=[st[i],st[i]+dur[i]*(u['mid'][k1]-s[0])/max(1,s[2]-s[0])]
            else: sx.append(s[0]); tt.append(st[i])
        if b0==n-1: 
            s=u['seg'][k1]; rest=min(len(u['x'])-s[2],1200) if k1==len(u['m'])-1 else 0; sx+=[s[2],s[2]+rest]; tt+=[st[-1],st[-1]+rest+1]
        keep=[0]+[q for q in range(1,len(sx)) if sx[q]>sx[q-1]+1 and tt[q]>tt[q-1]+1]; segs.append((u,np.array(sx)[keep],np.array(tt)[keep]))
    # 音量：接點兩側拉平
    g=[]
    rm=lambda u,p: float(np.mean(u['rms'][max(0,int(p)//HOP-2):int(p)//HOP+3]))+1e-3
    L=[(rm(u,sx[0]),rm(u,sx[-1])) for u,sx,_ in segs]; gs=[]
    for k in range(len(segs)):
        a=1. if k==0 else np.sqrt(L[k-1][1]/L[k][0]); b=1. if k==len(segs)-1 else np.sqrt(L[k+1][0]/L[k][1]); gs.append((np.clip(a,.6,1.6),np.clip(b,.6,1.6)))
    y=np.zeros(N);w=np.zeros(N)
    for k,(u,sx,tt) in enumerate(segs):
        x=u['x'];pm,pv=u['pm'],u['pv']; t=tt[0]
        while t<tt[-1]:
            s=np.interp(t,tt,sx); q=int(np.argmin(abs(pm-s))); p=pm[q]
            if pv[q]:
                P=SR/2**u['lf'][min(len(u['lf'])-1,p//HOP)]; Q=SR/F(t); h=int(min(P,Q*1.0) if Q<P else P); step=Q
            else: P=Q=HOP; h=HOP; step=HOP; p=int(s)
            a,b=p-h,p+h; W=np.hanning(2*h+1)[:2*h]; o=int(round(t))-h
            if a>=0 and b<=len(x) and o>=0 and o+2*h<N:
                gg=gs[k][0]+(gs[k][1]-gs[k][0])*(t-tt[0])/(tt[-1]-tt[0])
                y[o:o+2*h]+=x[a:b]*W*gg; w[o:o+2*h]+=W
            t+=step
    y/=np.maximum(w,.5) if True else 1
    y=y[:int(st[-1])+1300]; e=360; y[-e:]*=np.linspace(1,0,e); return y,len(pieces)
def read(name):
    ms=[]
    for w in name.replace('ヲ','オ').split('・'):
        q=mora(w)
        for i in range(1,len(q)):
            if (q[i],V.get(q[i-1][-1])) in (('ウ','o'),('イ','e')): q[i]='ー'
        ms+=q
    return ms
def say(db,name,acc=None,ban=(),info=False):
    ms=read(name); t=db.template(ms,acc) if not ban else DBt(db,ms,acc,ban); T=target(db,ms,t); sel,c=choose(db,ms,T,ban); y,k=render(db,ms,sel,T)
    if info: print(name,'語調借自',t['name'],'重音',t['acc'],'接點',k-1,'分數',round(c/len(ms),2),' '.join(db.U[a]['m'][j]+'<'+db.U[a]['name'] for a,j in sel))
    return y
def DBt(db,ms,acc,ban):
    U=db.U; db.U=[u for u in U if u['name'] not in ban]; t=db.template(ms,acc); db.U=U; return t
