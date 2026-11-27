#!/usr/bin/env python3
"""Original offline PCM sound design. Standard library only; never accesses a microphone/network."""
from pathlib import Path
import math, random, struct, wave
ROOT=Path(__file__).resolve().parent.parent/'GameData/audio'
ROOT.mkdir(parents=True,exist_ok=True)
RATE=22050
rng=random.Random(42)
def write(name,duration,sample):
 frames=[]
 for i in range(int(RATE*duration)):
  t=i/RATE
  value=max(-0.8,min(0.8,sample(t,i)))
  frames.append(struct.pack('<h',int(value*32767)))
 with wave.open(str(ROOT/(name+'.wav')),'wb') as w:
  w.setnchannels(1);w.setsampwidth(2);w.setframerate(RATE);w.writeframes(b''.join(frames))
def tone(t,f):return math.sin(2*math.pi*f*t)
def pulse(t,f,decay):return tone(t,f)*math.exp(-t*decay)*min(1,t*200)
write('step',.13,lambda t,i:.22*(rng.uniform(-1,1)*.55+tone(t,105)*.45)*math.exp(-t*38)*min(1,t*500))
write('quiet_step',.13,lambda t,i:.10*(rng.uniform(-1,1)*.4+tone(t,125)*.6)*math.exp(-t*42)*min(1,t*500))
write('guard_step',.16,lambda t,i:.22*(tone(t,77)*.65+rng.uniform(-1,1)*.35)*math.exp(-t*30)*min(1,t*400))
write('dash',.38,lambda t,i:.16*(rng.uniform(-1,1)*.7+tone(t,220-300*t)*.3)*math.sin(math.pi*t/.38)**2)
write('loot',.65,lambda t,i:.15*(pulse(t,880,7)+pulse(max(0,t-.08),1320,9)*(.0 if t<.08 else .7)+pulse(max(0,t-.16),1760,10)*(.0 if t<.16 else .4)))
write('alert',.45,lambda t,i:.13*(tone(t,440+180*t)+tone(t,660+120*t)*.25)*min(1,t*80)*max(0,1-t/.45)**2)
write('investigate',.25,lambda t,i:.12*pulse(t,360,14))
write('capture',.6,lambda t,i:.16*(tone(t,230-220*t)+tone(t,115-100*t)*.4)*math.exp(-t*5)*min(1,t*90))
notes=[523.25,659.25,783.99,1046.5]
def win(t,i):
 return sum(.10*pulse(max(0,t-k*.14),f,6) for k,f in enumerate(notes) if t>=k*.14)
write('escape',1.2,win)
write('failure',.8,lambda t,i:.12*(pulse(t,293.66,5)+(.7*pulse(t-.18,220,6) if t>=.18 else 0)))
write('ambience',6,lambda t,i:.028*(tone(t,55)+.3*tone(t,110)+.25*tone(t,165))*(.85+.15*tone(t,1/6)))
print('Generated 11 original mono 22.05 kHz 16-bit PCM WAV files.')
write('takedown',.22,lambda t,i:.16*(tone(t,155-200*t)*.65+rng.uniform(-1,1)*.35)*math.exp(-t*22)*min(1,t*400))
write('hologram',.55,lambda t,i:.12*(tone(t,720+420*t)+.3*tone(t,1440+840*t))*math.sin(math.pi*t/.55)**2)
print('Added original non-graphic takedown and hologram cues (13 WAV files total).')
