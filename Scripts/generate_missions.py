#!/usr/bin/env python3
"""Rebuild three original authored arenas; no runtime map generation/dependencies."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / 'GameData'

def save(folder, name, value):
    (ROOT / folder / (name + '.json')).write_text(json.dumps(value, indent=2) + '\n')

def cell(x, y): return {'x': x, 'y': y}

def build(name, title, width, height, vertical, horizontal, props, rooms, tasks, relics, passage, exit_cell, patrols, quota, bonus, seed):
    grid = [['#' if x in (0, width-1) or y in (0, height-1) else '.' for x in range(width)] for y in range(height)]
    for x, doors in vertical:
        for y in range(1, height-1):
            if y not in doors: grid[y][x] = '#'
    for y, doors in horizontal:
        for x in range(1, width-1):
            if x not in doors: grid[y][x] = '#'
    fixtures=[]
    for kind, x, y in props:
        assert grid[y][x] == '.', (name, kind, x, y)
        grid[y][x]='#'; fixtures.append({'kind':kind,'x':x,'y':y})
    task_defs=[{'id':f'{name}_task_{i}', 'title':label, 'kind':kind, 'cell':cell(x,y), 'solution':solution} for i,(label,kind,x,y,solution) in enumerate(tasks)]
    m={'id':name,'name':title,'width':width,'height':height,'tiles':[''.join(r) for r in grid],
       'spawn':cell(2,2),'exit':cell(*exit_cell),
       'relics':[{'id':f'{name}_relic_{i}','x':x,'y':y,'value':v} for i,(x,y,v) in enumerate(relics)],
       'sentinels':[{'id':f'{name}_sentinel_{i}','patrol':[cell(*p) for p in route]} for i,route in enumerate(patrols)],
       'rooms':[{'x':x,'y':y,'width':w,'height':h,'name':label,'style':style} for x,y,w,h,label,style in rooms], 'fixtures':fixtures,
       'mechanics':{'tasks':task_defs,'tasksRequired':True,
                    'passages':[{'id':name+'_passage','name':{'clockwork_gallery':'Gear tunnel','verdant_conservatory':'Root passage','lunar_depot':'Cargo chute'}[name], 'a':cell(*passage[0]),'b':cell(*passage[1])}],
                    'sabotages':[{'kind':'blackout','atSecond':6,'duration':18,'console':cell(6,2)}, {'kind':'exitSeal','atSecond':40,'duration':20,'console':cell(6,2)}]}}
    # Cross-check every gameplay marker against the authored physical floor.
    for p in [m['spawn'],m['exit']]+[cell(r['x'],r['y']) for r in m['relics']]+[t['cell'] for t in task_defs]+[cell(*p) for p in passage]+[cell(6,2)]+[p for s in m['sentinels'] for p in s['patrol']]:
        assert grid[p['y']][p['x']]=='.',(name,p)
    save('maps',name,m)
    mission={'id':{'clockwork_gallery':'clockwork_03','verdant_conservatory':'verdant_04','lunar_depot':'lunar_05'}[name], 'mapId':name,'timeLimitSeconds':180,'lootQuota':quota,'bonusQuota':bonus,'maxCaptureStrikes':2,'seed':seed}
    save('missions',mission['id'],mission)

build('clockwork_gallery','Clockwork Gallery',26,20,
      [(8,{5,10,15}),(17,{5,10,15})],[(7,{4,12,21}),(13,{4,12,21})],
      [('display',3,3),('display',6,3),('shelf',10,3),('shelf',15,3),('display',20,3),('display',23,3),('bench',3,9),('plant',6,11),('bench',10,9),('shelf',15,11),('plant',20,9),('display',23,11),('bench',6,16),('plant',14,16)],
      [(1,1,7,6,'THE ESCAPEMENT','wood'),(9,1,8,6,'BRASS HALL','marble'),(18,1,7,6,'CHRONOMETERS','wood'),(1,8,7,5,'GEARWORKS','wood'),(9,8,8,5,'THE REGULATOR','marble'),(18,8,7,5,'WATCHMAKERS','wood'),(1,14,24,5,'PENDULUM WALK','marble')],
      [('Align the sigils','sequence',4,2,[2,0,3]),('Power the regulator','switches',12,10,[1,0,1,0]),('Tune the pendulum','dial',21,16,[3])],
      [(2,5,100),(6,9,250),(12,3,250),(12,11,500),(21,5,500),(22,16,250)],((3,11),(20,15)),(23,17),
      [[(10,2),(15,2),(15,4),(10,4)],[(20,2),(23,2),(23,4),(20,4)]],750,1250,303)

build('verdant_conservatory','Verdant Conservatory',28,21,
      [(10,{4,10,16}),(19,{6,10,17})],[(8,{5,14,23}),(14,{5,14,23})],
      [('plant',3,4),('plant',4,4),('plant',7,5),('plant',8,5),('plant',12,3),('plant',13,3),('plant',16,4),('plant',17,4),('plant',22,4),('plant',25,5),('bench',3,10),('plant',7,12),('plant',12,11),('plant',17,12),('plant',21,11),('plant',25,12),('bench',7,17),('plant',16,17),('plant',21,18)],
      [(1,1,9,7,'SEED LIBRARY','wood'),(11,1,8,7,'FERN ATRIUM','marble'),(20,1,7,7,'ORCHID VAULT','wood'),(1,9,9,5,'ROOT GARDEN','wood'),(11,9,8,5,'THE GLASSHOUSE','marble'),(20,9,7,5,'MOON BLOOMS','wood'),(1,15,26,5,'GARDEN WALK','marble')],
      [('Catalogue the seeds','sequence',4,2,[1,3,0]),('Restore the grow lights','switches',14,11,[0,1,1,0]),('Tune the sun lens','dial',23,17,[2])],
      [(2,5,250),(6,11,250),(15,12,500),(24,17,250),(23,3,500),(14,3,500)],((3,12),(22,16)),(25,18),
      [[(12,2),(17,2),(17,5),(12,5)],[(21,2),(25,2),(25,6),(21,6)]],1000,1750,404)

build('lunar_depot','Lunar Depot',30,19,
      [(9,{6,9,15}),(20,{6,9,15})],[(7,{5,14,25}),(12,{4,14,25})],
      [('shelf',3,3),('shelf',6,3),('shelf',12,3),('shelf',16,3),('shelf',23,3),('shelf',26,3),('shelf',3,14),('shelf',12,15),('shelf',22,15),('display',6,15),('bench',17,16),('plant',27,14)],
      [(1,1,8,6,'DOCK CONTROL','marble'),(10,1,10,6,'ION STORAGE','wood'),(21,1,8,6,'RELIC CARGO','marble'),(1,8,28,4,'TRANSFER SPINE','marble'),(1,13,8,5,'HABITAT BAY','wood'),(10,13,10,5,'THE ARRAY','marble'),(21,13,8,5,'LAUNCH GALLERY','wood')],
      [('Decode the cargo seals','sequence',4,2,[3,1,2]),('Balance the power grid','switches',14,9,[1,1,0,1]),('Align the launch dish','dial',25,15,[1])],
      [(2,5,250),(6,10,250),(15,10,500),(26,16,500),(14,5,500),(25,5,500)],((3,10),(24,14)),(27,16),
      [[(11,2),(18,2),(18,5),(11,5)],[(22,2),(27,2),(27,5),(22,5)]],1000,2000,505)

print('Generated Clockwork Gallery, Verdant Conservatory and Lunar Depot.')
