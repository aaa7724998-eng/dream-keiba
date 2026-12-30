"""把 NAIST 日語辭典濃縮成手機用的小表：寫法 → 讀音、重音、常見程度"""
import struct,re,sys,collections
d=open(sys.argv[1],'rb').read(); h=struct.unpack('<10I',d[:40]); ds,ts,fs=h[6:9]; tk=d[72+ds:72+ds+ts]; F=d[72+ds+ts:72+ds+ts+fs]
KA=re.compile('[ァ-ヴー]+$'); SM='ァィゥェォャュョヮ'; mora=lambda s:sum(c not in SM for c in s)
read={}; surf={}
for i in range(0,ts,16):
    l,r,p,c,f,_=struct.unpack('<HHHhII',tk[i:i+16]); q=F[f:F.index(b'\0',f)].decode().split(',')
    if len(q)<11 or q[0] not in('名詞','形容詞','動詞','副詞','感動詞','接頭詞') or ':' in q[8]: continue
    if q[0] in('動詞','形容詞') and q[5] not in('基本形','連用形'): continue
    o,y,ac=q[6],q[8].replace('ヲ','オ'),q[9].split('/')[0]
    if not KA.match(y) or not ac.isdigit() or not 1<mora(y)<10: 
        if not(KA.match(y or '') and ac.isdigit() and mora(y)==1): continue
    a=min(int(ac),mora(y)); c+= {'人名':3000,'組織':3000,'地域':1500}.get(q[2],0)+(1500 if q[1] in('数','接尾','非自立','代名詞') else 0)
    ry=q[7]
    for k in {ry,y}:
        if c<read.get(k,(1<<30,))[0]: read[k]=(c,y,a)
    if q[0]=='名詞' and re.match('[一-龠々]+$',o) and c<surf.get(o,(1<<30,))[0]: surf[o]=(c,y,a)
R={k:v for k,v in read.items() if v[0]<(4500 if mora(k)<3 else 9000)}; Q={k:v for k,v in surf.items() if len(k)<=4 and v[0]<(12000 if len(k)==1 else 8000)}
print(len(read),len(R),len(surf),len(Q))
o=[]
for T in(R,Q):
    for k,(c,y,a) in sorted(T.items()): o.append('%s%s%d%s'%(k,'' if k==y else ':'+y,a,chr(65+max(0,min(25,(c+2000)//700)))))
o.sort(key=lambda q: re.match('[^:0-9]+',q)[0]); s='\n'.join(o); import gzip,zlib; open(sys.argv[2],'w').write(s); open(sys.argv[3],'wb').write(gzip.compress(s.encode(),9,mtime=0)); print(len(s.encode())/1e6,'MB 壓縮後',len(zlib.compress(s.encode(),9))/1e6)
