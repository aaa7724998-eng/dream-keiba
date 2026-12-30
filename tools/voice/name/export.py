"""把權重攤平成手機用的檔案：每級語氣的條件先算好，只留需要的部分"""
import sys,struct,numpy as np,torch,train
c=torch.load(sys.argv[1],weights_only=True); S=train.Sys(torch.zeros(4,192).numpy()); S.load_state_dict(c['ema']); S.eval(); g=S.g; T=S.tone.detach()[...,None]; W={}
def cv(n,m): W[n+'.weight']=m.weight; W[n+'.bias']=m.bias
with torch.no_grad():
    for m in S.modules():
        if hasattr(m,'weight_g'): torch.nn.utils.remove_weight_norm(m)
    W['emb']=g.enc_p.emb.weight
    for l in range(6):
        e=g.enc_p.encoder; a=e.attn_layers[l]; p='enc%d'%l
        for q in 'qkvo': cv(p+'.a.conv_'+q,getattr(a,'conv_'+q))
        W[p+'.a.emb_rel_k']=a.emb_rel_k[0]; W[p+'.a.emb_rel_v']=a.emb_rel_v[0]; cv(p+'.f1',e.ffn_layers[l].conv_1); cv(p+'.f2',e.ffn_layers[l].conv_2)
        for k,N in((1,e.norm_layers_1),(2,e.norm_layers_2)): W[p+'.n%d.gamma'%k]=N[l].gamma; W[p+'.n%d.beta'%k]=N[l].beta
    W['enc.g']=g.enc_p.cond_layer(T)[...,0]; cv('enc.proj',g.enc_p.proj); W['dp.g']=S.dp.cond(T)[...,0]
    for k in(1,2,3): cv('dp.c%d'%k,getattr(S.dp,'c%d'%k)); n=getattr(S.dp,'n%d'%k); W['dp.n%d.gamma'%k]=n.gamma; W['dp.n%d.beta'%k]=n.beta
    cv('dp.o',S.dp.o)
    for f in(0,2,4,6):
        q=g.flow.flows[f]; p='flow%d'%f; cv(p+'.pre',q.pre); cv(p+'.post',q.post); W[p+'.g']=q.enc.cond_layer(T)[...,0]
        for i in range(4): cv(p+'.in%d'%i,q.enc.in_layers[i]); cv(p+'.rs%d'%i,q.enc.res_skip_layers[i])
    d=g.dec; cv('dec.pre',d.conv_pre); W['dec.g']=d.cond(T)[...,0]; W['dec.g0']=d.cond_layers[0](T)[...,0]; W['dec.g1']=d.cond_layers[1](T)[...,0]
    for i in(0,1): cv('dec.up%d'%i,d.ups[i])
    for r in range(6):
        for j in(0,1): cv('dec.rb%d.%d'%(r,j),d.resblocks[r].convs[j])
    cv('dec.post',d.subband_conv_post); W['dec.ib']=d.ib; W['dec.sf']=d.sf
o=b'NV01'+struct.pack('<I',len(W))
for n,v in W.items(): v=v.detach().numpy(); s=(list(v.shape)+[1,1,1])[:3]; o+=struct.pack('<Iiii',len(n),*s)+n.encode()+v.astype('<f2').tobytes()
open(sys.argv[2],'wb').write(o); print(len(o)/1e6,'MB')
