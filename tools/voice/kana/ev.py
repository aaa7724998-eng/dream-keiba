"""留一法：把該名字從素材拿掉再拼出來，和原錄音用同一套辨識比較"""
import sys,os,syn,soundfile as sf,json,glob
t=sys.argv[1]; out=sys.argv[2]; os.makedirs(out,exist_ok=True); db=syn.DB(sys.argv[3]+'%s.pkl'%t)
real=[u for u in db.U if u['name'] not in set(json.load(open('names.json')))][::4][:20]; miss=0
for u in real:
    n=u['name']; sf.write('%s/%s_%s_R.wav'%(out,t,n),u['x'],24000)
    try: sf.write('%s/%s_%s_S.wav'%(out,t,n),syn.say(db,n.replace('ノウタ','ノ・ウタ'),ban=(n,),info='-v' in sys.argv),24000)
    except KeyError as e: miss+=1; print('缺',n,e)
print(t,len(db.U),'缺',miss)
