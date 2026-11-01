"""Split and align the original Tanod sheet without repainting any poses.
All four facings are authored in the cleaned source sheet.
"""
from pathlib import Path
from PIL import Image
root = Path(__file__).resolve().parents[2]
source = Image.open(root / 'assets/raw/crayon/characters/tanod/tanod_sheet_v002.png').convert('RGBA')
out = root / 'assets/sprites/characters/tanod/crayon'
out.mkdir(parents=True, exist_ok=True)
# Generated sheets may have slightly uneven gutters. Locate the four rows
# before cutting, so a north-facing cap cannot be clipped by an assumed grid.
mask = source.getchannel('A').point(lambda a: 255 if a >= 160 else 0)
active = [sum(1 for a in mask.crop((0,y,source.width,y+1)).get_flattened_data() if a) >= 12 for y in range(source.height)]
runs = []
start = None
for y, occupied in enumerate(active + [False]):
    if occupied and start is None: start = y
    if not occupied and start is not None:
        if y-start >= 20: runs.append((start,y))
        start = None
assert len(runs) == 4, f'Expected four separated pose rows, found {runs}'
ycuts = [0] + [(runs[i][1]+runs[i+1][0])//2 for i in range(3)] + [source.height]
frames = []
for row, facing in enumerate(('south', 'west', 'east', 'north')):
    for col in range(3):
        cell = source.crop((col*source.width//3, ycuts[row], (col+1)*source.width//3, ycuts[row+1]))
        # Ignore translucent source margins when measuring the drawing, but
        # retain original pixel alpha and all visible art inside the crop.
        box = cell.getchannel('A').point(lambda a: 255 if a >= 160 else 0).getbbox()
        assert box and box[0] > 0 and box[1] > 0 and box[2] < cell.width and box[3] < cell.height, 'Pose crosses its sheet cell'
        box = (max(0,box[0]-3),max(0,box[1]-3),min(cell.width,box[2]+3),min(cell.height,box[3]+3))
        frames.append((facing,col,cell.crop(box)))
scale = 112 / max(im.height for _,_,im in frames)
resources, animations = [], []
for index,(facing,col,im) in enumerate(frames,1):
    im = im.resize((round(im.width*scale),round(im.height*scale)),Image.Resampling.LANCZOS)
    canvas = Image.new('RGBA',(96,128))
    canvas.alpha_composite(im,((96-im.width)//2,124-im.height))
    name = f'{facing}_{col}_v001.png'
    canvas.save(out/name)
    resources.append(f'[ext_resource type="Texture2D" path="res://assets/sprites/characters/tanod/crayon/{name}" id="{index}"]')
for row,facing in enumerate(('south','west','east','north')):
    idle = row*3+1
    for suffix,ids in [('idle',[idle]),('walk',[idle+1,idle,idle+2,idle])]:
        refs = ', '.join('{"duration": 1.0, "texture": ExtResource("%d")}' % i for i in ids)
        animations.append('{"frames": [%s], "loop": true, "name": &"%s_%s", "speed": 6.0}' % (refs,facing,suffix))
(root/'scenes/characters/common/tanod_crayon_sprite_frames.tres').write_text('[gd_resource type="SpriteFrames" load_steps=13 format=3]\n\n'+'\n'.join(resources)+'\n\n[resource]\nanimations = ['+',\n'.join(animations)+']\nmetadata/four_facing = true\n')
print('Exported 12 complete Tanod frames at 96x128 with shared scale and foot baseline.')
