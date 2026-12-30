import sys,glob,zs,numpy as np
for t in('00','02'):
    r=zs.emb(zs.takes(t)); print(t,'聲音相似度',round(float(np.mean([zs.emb([f])@r for f in glob.glob(sys.argv[1]+'/%s_*.wav'%t)])),3))
