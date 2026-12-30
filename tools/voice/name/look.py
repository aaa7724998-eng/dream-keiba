import re,json,sys
SM='ァィゥェォャュョヮ'; D={}
for l in open('ac.txt'):
    m=re.match(r'([^:0-9]+)(?::([^0-9]+))?(\d)([A-Z])',l); 
    if m: D[m[1]]=(m[2] or m[1],int(m[3]),(ord(m[4])-65)*700-2000)
def mo(s): return re.findall('.[%s]?'%SM,s)
WC=float(6000)
def seg(t):
    n=len(t); B=[(0,None)]+[(1e18,None)]*n
    for i in range(n):
        for j in range(i+1,min(n,i+10)+1):
            w=t[i:j]
            if j<n and t[j] in SM+'ー': continue
            if w in D: c=D[w][2]+WC; 
            elif re.fullmatch('[ァ-ヴー]+',w): c=WC+9000+2500*(j-i)
            else: continue
            if len(w)==1 and w in D and re.fullmatch('[ァ-ヴー]',w): c+=6000
            if B[i][0]+c<B[j][0]: B[j]=(B[i][0]+c,i)
    o=[];j=n
    if B[n][1] is None: return None
    while j: i=B[j][1]; o.append(t[i:j]); j=i
    return o[::-1]
def fall(m): # 外來語原則：倒數第三拍
    n=len(m); a=max(1,n-2); 
    while a>1 and m[a-1] in 'ンーッ': a-=1
    return a
def acc(t):
    s=seg(t); tot=[]; a=0
    for k,w in enumerate(s):
        y,x,_=D.get(w,(w,None,0)); m=mo(y); 
        if x is None: x=fall(m)
        p=len(tot)
        if k==0: a=x
        elif len(m)>=3: a=p+(1 if x in(0,len(m)) and len(m)<5 else x) if not(x==0 and len(m)>=5) else 0
        else: 
            a=p
            while a>1 and tot[a-1] in 'ンーッ': a-=1
        tot+=m
    return s,''.join(tot),a
