import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from horse_model import *; from horse_anim import clips; from horse_actions import Actions; from glb import write
M = build(); print('馬：頂點', len(M['V']), '三角面', len(M['F']), '骨骼', len(J))
write(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../horse/horse.glb'), 'Horse', JOINTS, M, clips() | Actions(M).clips())
