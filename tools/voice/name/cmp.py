import json,re,look,pyopenjtalk
A={k:v for k,v in json.load(open('../nm/acc.json')).items() if v['cost']<4.7}
def oj(t):
    L=[re.search(r'/A:([-\d]+)\+(\d+)\+(\d+)/.*?/F:(\d+)_(\d+)',l) for l in pyopenjtalk.extract_fullcontext(t)]; L=[tuple(map(int,m.groups())) for m in L if m]
    f=L[-1]; base=0; ph=[]; pm=None
    for l in L:
        if pm is None or l[1]<pm: ph.append([l[3],l[4]])
        pm=l[1]
    # 以最後一個短語的核為準
    b=sum(q[0] for q in ph[:-1]); return (b+ph[-1][1]) if ph[-1][1] and ph[-1][1]!=ph[-1][0] else 0, len(ph)
n=h=r=x=mult=0; bad=[]
for k,v in A.items():
    t=v['name']; s,y,a=look.acc(t); N=len(look.mo(t)); j,p=oj(t); mult+=p>1; n+=1; a=0 if a==N else a; h+=a==j; r+=a==v['acc']; x+=j==v['acc']
    if len(bad)<14 and a!=v['acc']: bad.append((t,s,'本表',a,'大辭典',j,'實唸',v['acc']))
print('數',n,'本表=大辭典 %.2f 本表=實唸 %.2f 大辭典=實唸 %.2f'%(h/n,r/n,x/n),'多短語',mult); [print(*b) for b in bad]
for t in ['モチモチダイフク','タイワンブラック','スーパーミルクティー','ヨルノコンビニ','サクラフブキ','ヒカリノツバサ','桜吹雪','夜桜','黒龍','夢幻疾風']: print(t,look.acc(t) if look.seg(t) else None)
