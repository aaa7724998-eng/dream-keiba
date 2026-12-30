import zs,json,re
SM='ァィゥェォャュョヮ'; J=lambda t:[q for q,_ in zs.toks(t) if q not in '[]#']
K='アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポヴ'
M=[k for k in K]+[a+b for a in 'キシチニヒミリギジビピ' for b in 'ャュョ']+['ファ','フィ','フェ','フォ','フュ','ティ','ディ','トゥ','ドゥ','テュ','デュ','シェ','ジェ','チェ','ウィ','ウェ','ウォ','ヴァ','ヴィ','ヴェ','ヴォ','ツァ','ツィ','ツェ','ツォ','イェ','クァ','クィ','クェ','クォ','グァ','スィ','ズィ','ヴュ','ニェ','ヒェ','ミェ','リェ','キェ','ギェ','ビェ','ピェ']
o={}; ID=zs.IDM
for m in M:
    t=J('ラ'+m+'ラ'); r=t[2:-2]; o[m]=r
for m,r in list(o.items()):
    if any(q not in ID for q in r): print('缺',m,ascii(r)); r=o[m]=[{'\ue065':'v'}.get(q,q) for q in r]
    if any(q not in ID for q in r): del o[m]
bad={m:r for m,r in o.items() if len(r)>2 or len(r)==0}; print('異常',bad)
for a in ['ンマ','ンパ','ンタ','ンナ','ンカ','ンガ','ンア','ンサ','ンラ','ンワ','ンヤ','ンハ','ンチャ','ンリャ','ンフ','ンザ','ンキャ','ンニャ']: print(a,J('ラ'+a)[2:-1] ,end=' ')
print(J('ラン'),J('ラッカ'),J('ラー'),J('ラーラ'),J('スカイ'),J('ムテキ'),J('コウテイ'),J('オオカミ'),J('トウカイ'),J('ススキ'),J('アシカ'))
json.dump({m:[ID[q][0] for q in r] for m,r in o.items()},open('kana.json','w'),ensure_ascii=False,separators=(',',':')); print({k:v for k,v in ID.items() if not re.match('[a-z]{1,2}$',k)} )
