import json,hashlib,os,re,sys
sys.path.insert(0,'.')
ids=json.load(open('../rec/list.json')); o={'00':[],'02':[]}
ja=open('/home/user/dream-keiba/game/broadcast/talk_book.gd').read(); N=re.findall(r'"([ァ-ヴー]+)"',ja[ja.index('const NAMES'):ja.index('const COURSE_SAY')])
N+=re.findall(r'\["([ァ-ヴー]+)"',open('/home/user/dream-keiba/game/stable/legends.gd').read()); N=list(dict.fromkeys(N))
for n in N:
    for t,c in (('00','000'),('02','021')):
        for k in range(3):
            f='../rec/takes/%s_%d.wav'%(hashlib.md5((c+n).encode()).hexdigest(),k)
            if os.path.exists(f): o[t].append((n,f)); 
for t,c in (('00','000'),('02','021')):
    for n in json.load(open('names.json')): 
        f='takes/%s_0.wav'%hashlib.md5((c+n+('、' if t=='00' else '')).encode()).hexdigest(); o[t].append((n,f))
    json.dump(o[t],open('u%s.json'%t,'w'),ensure_ascii=False); print(t,len(o[t]))
