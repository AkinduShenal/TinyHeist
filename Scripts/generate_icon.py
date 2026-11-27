#!/usr/bin/env python3
"""Original procedural opaque icon; Python standard library only."""
from pathlib import Path
import json, math, struct, zlib
root=Path(__file__).resolve().parent.parent/'App/Assets.xcassets'
icon=root/'AppIcon.appiconset'; icon.mkdir(parents=True,exist_ok=True)
size=1024
rows=[]
for y in range(size):
 row=bytearray()
 for x in range(size):
  dx=(x-512)/512; dy=(y-512)/512
  glow=max(0,1-math.hypot(dx*1.2,dy*1.2))**2
  c=(int(12+glow*10), int(20+glow*31), int(30+glow*30))
  # Exhibition frame with gold cut corners.
  edge=max(abs(x-512),abs(y-512))
  if 375<edge<380: c=(57,76,80)
  # A dark hood, teal shoulders and a luminous fictional relic.
  if ((x-512)/215)**2+((y-652)/150)**2<1: c=(35,103,104)
  if ((x-512)/175)**2+((y-545)/186)**2<1: c=(15,40,49)
  if ((x-512)/139)**2+((y-542)/131)**2<1: c=(9,23,32)
  if 430<x<594 and 519<y<540: c=(102,219,195)
  diamond=abs(x-512)/114+abs(y-300)/137
  if diamond<1: c=(245,197,107) if x<512 else (205,151,70)
  if diamond<0.72 and x<512: c=(255,218,141)
  row.extend(c)
 rows.append(b'\0'+row)
def chunk(t,data): return struct.pack('!I',len(data))+t+data+struct.pack('!I',zlib.crc32(t+data)&0xffffffff)
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('!2I5B',size,size,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(rows),9))+chunk(b'IEND',b'')
(icon/'AppIcon.png').write_bytes(png)
(icon/'Contents.json').write_text(json.dumps({'images':[{'filename':'AppIcon.png','idiom':'universal','platform':'ios','size':'1024x1024'}],'info':{'author':'xcode','version':1}},indent=2))
(root/'Contents.json').write_text('{"info":{"author":"xcode","version":1}}\n')
color=root/'LaunchBackground.colorset'; color.mkdir(exist_ok=True)
(color/'Contents.json').write_text(json.dumps({'colors':[{'color':{'color-space':'srgb','components':{'alpha':'1.000','red':'0.040','green':'0.065','blue':'0.096'}},'idiom':'universal'}],'info':{'author':'xcode','version':1}},indent=2))
print('Generated original app icon and launch background.')
