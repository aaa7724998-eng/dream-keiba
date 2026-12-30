"""用播報員自己的錄音訓練單音素模型，重新標出每一拍的邊界"""
import sys,pickle,numpy as np,librosa
from pick import V
from syn import CON,ctx
SR=24000;HOP=120
def phones(ms):      # [(音素, 屬於第幾拍, 'c'/'v')]
    o=[];p='a'
    for i,m in enumerate(ms):
        m=m.replace('ヲ','オ')
        if m=='ー': o.append((p,i,'v')); continue
        if m=='ン': o.append(('N',i,'v')); continue
        if m=='ッ': o.append(('Q',i,'v')); continue
        c=CON.get(m[0]); p=V[m[-1]]
        if m[0] in 'ファフィフェフォ' and m[0]=='フ': c='f'
        if m[0]=='ウ' and len(m)>1: c='w'
        if c and ((m[-1] in 'ャュョ') or (m[0] in 'キギニヒビピミリ' and len(m)==1)): c+='y'
        if m[0]=='ツ': c='ts'
        if m[0]=='ジ': c='j'
        if c: o.append((c,i,'c'))
        o.append((p,i,'v'))
    return o
def feats(u):
    x=u['x']; p=np.concatenate([np.zeros(1200),x,np.zeros(1200)])+3e-4*np.random.RandomState(0).randn(len(x)+2400)
    m=librosa.feature.mfcc(y=p.astype('f4'),sr=SR,n_mfcc=14,n_fft=480,hop_length=HOP,n_mels=40,fmax=9000); d=librosa.feature.delta(m,width=5)
    f=np.vstack([m,d*2]).T; f[:,0]-=np.percentile(f[:,0],95); f[:,1:14]-=f[10:-10,1:14].mean(0)*.7; return f
NS={'v':3,'c':2}
def states(u):
    ph=phones(u['m']); o=[('sil',0,-1)]
    # 同一母音連續（長音、オオ）無法分辨邊界：合成一個，之後平分
    k=0;G=[]
    for q in ph:
        if G and q[2]=='v' and G[-1][2]=='v' and q[0]==G[-1][0] and q[0] not in 'NQ': G[-1][1].append(q[1])
        else: G.append([q[0],[q[1]],q[2]])
    for g,(p,_,t) in enumerate(G): o+= [(p,s,g) for s in range(NS[t])]
    return o+[('sil',0,-2)],G
def vit(x,st,M,gm):
    L=np.stack([-.5*(((x-M.get(s[:2],gm)[0])**2/M.get(s[:2],gm)[1]).sum(1)+np.log(M.get(s[:2],gm)[1]).sum()) for s in st],1); T,K=L.shape
    d=np.full(K,-1e18); d[0]=L[0,0]; bk=np.zeros((T,K),bool)
    for t in range(1,T):
        mv=np.concatenate([[-1e18],d[:-1]]); bk[t]=mv>d; d=np.maximum(mv,d)+L[t]
    a=np.zeros(T,int); k=K-1
    for t in range(T-1,-1,-1):
        a[t]=k
        if bk[t,k]: k-=1
    return a,L,d[-1]
def main(f,out):
    U=pickle.load(open(f,'rb')); X=[feats(u) for u in U]; S=[states(u) for u in U]; A=[]
    for u,x,(st,G) in zip(U,X,S):      # 由粗略對齊起步
        a=np.zeros(len(x),int); s=lambda p:int((p+1200)/HOP); a[s(u['seg'][-1][2]):]=len(st)-1; k=1
        for g,(p,ms,t) in enumerate(G):
            b=u['seg'][ms[0]][0 if t=='c' else 1]; e=u['seg'][ms[0]][1] if t=='c' else u['seg'][ms[-1]][2]
            if t=='v' and p in 'NQ': b=u['seg'][ms[0]][0]
            z=np.linspace(s(b),max(s(b)+1,s(e)),NS[t]+1).astype(int)
            for q in range(NS[t]): a[z[q]:z[q+1]]=k+q
            k+=NS[t]
        A.append(np.maximum.accumulate(a))
    for it in range(14):
        B={}
        for x,(st,_),a in zip(X,S,A):
            for k in np.unique(a): B.setdefault(st[k][:2],[]).append(x[a==k])
        al=np.vstack([q for v in B.values() for q in v]); gv=al.var(0); M={}
        for k,v in B.items():
            v=np.vstack(v); n=len(v); M[k]=(v.mean(0),(v.var(0)*n+gv*15)/(n+15)+gv*.01)
        gm=(al.mean(0),gv); tot=0;nf=0
        for n,(x,(st,_)) in enumerate(zip(X,S)):
            a,L,sco=vit(x,st,M,gm); T=len(x); d=[sco]
            A[n]=a; tot+=d[-1]; nf+=T; U[n]['ll']=L[np.arange(T),a]
        if it==6:      # トウ、テイ 是念成長音還是兩個音，選比較像的
            ch=0
            for n,u in enumerate(U):
                for i in range(1,len(u['m'])):
                    v=V.get(u['m'][i-1][-1])
                    if (u['m'][i],v) in (('ウ','o'),('イ','e')):
                        keep=u['m'][i]; s0=vit(X[n],S[n][0],M,gm)[2]; u['m'][i]='ー'; st2=states(u); a2,_,s1=vit(X[n],st2[0],M,gm)
                        if s1+15>s0: S[n]=st2; A[n]=a2; ch+=1
                        else: u['m'][i]=keep
            print('長音',ch)
        if it%4==0 or it==13: print(f,it,round(tot/nf,3),flush=True)
    allz=[]
    for u,(st,G),a in zip(U,S,A):
        P=lambda k: int(np.searchsorted(a,k))*HOP-1200; seg=[[None]*3 for _ in u['m']]; k=1; sc=[0]*len(u['m'])
        for g,(p,ms,t) in enumerate(G):
            b,e=P(k),P(k+NS[t]); fr=u['ll'][np.searchsorted(a,k):np.searchsorted(a,k+NS[t])].mean()
            if t=='c': seg[ms[0]][0]=b; seg[ms[0]][1]=e; sc[ms[0]]=min(sc[ms[0]],fr)
            else:
                z=np.linspace(b,e,len(ms)+1).astype(int)
                for q,m in enumerate(ms):
                    if seg[m][0] is None: seg[m][0]=int(z[q])
                    seg[m][1]=int(z[q]); seg[m][2]=int(z[q+1]); sc[m]=min(sc[m],fr)
            k+=NS[t]
        u['old']=u['seg']; u['seg']=[tuple(int(np.clip(q,0,len(u['x']))) for q in s) for s in seg]; u['sc']=sc; allz+=sc
    m,s=np.median(allz),np.percentile(allz,84)-np.median(allz)
    for u in U: u['z']=[float((m-q)/s) for q in u['sc']]; u['cost']=4+max(0,np.mean(u['z']))
    df=[abs(a[0]-b[0])/24 for u in U for a,b in zip(u['seg'],u['old'])]; print('和粗略對齊的差距 ms 中位',np.median(df),'九成',np.percentile(df,90)); W=sorted(((z,u['name'],mm) for u in U for z,mm in zip(u['z'],u['m'])),reverse=True)[:8]; print(W)
    pickle.dump(U,open(out,'wb'))
main(sys.argv[1],sys.argv[2])
