"""Normalize original resident poses into complete, foot-aligned game frames."""
from pathlib import Path
from PIL import Image
import sys

ROOT = Path(__file__).resolve().parents[2]
SPECS = {
    # Source row order is recorded from visual review, not assumed from the prompt.
    'aling_nena': ('aling_nena_walk_v001.png', ('south','east','west','north')),
    'mang_bert': ('mang_bert_walk_v001.png', ('south','west','east','north')),
    'yard_chicken': ('yard_chicken_actions_v001.png', ('east','east')),
}

def row_cuts(image, rows):
    mask = image.getchannel('A').point(lambda a: 255 if a >= 160 else 0)
    active = [sum(bool(a) for a in mask.crop((0,y,image.width,y+1)).get_flattened_data()) >= 12 for y in range(image.height)]
    runs, start = [], None
    for y, occupied in enumerate(active + [False]):
        if occupied and start is None: start = y
        if not occupied and start is not None:
            if y-start >= 20: runs.append((start,y))
            start = None
    assert len(runs) == rows, f'Unexpected pose gutters {runs}'
    return [0] + [(runs[i][1]+runs[i+1][0])//2 for i in range(len(runs)-1)] + [image.height]

def export_flight(out):
    source = Image.open(ROOT / 'assets/raw/crayon/characters/residents/animations/yard_chicken_flight_v001.png').convert('RGBA')
    # Reviewed gutters and head anchors keep the body steady while wings move.
    cuts = (0, 720, 1490, 2172)
    heads = (582, 1280, 2028)
    paths = []
    for index in range(3):
        cell = source.crop((cuts[index], 0, cuts[index+1], source.height))
        scale = 0.06
        cell = cell.resize((round(cell.width*scale), round(cell.height*scale)), Image.Resampling.LANCZOS)
        canvas = Image.new('RGBA', (64,64))
        canvas.alpha_composite(cell, (48-round((heads[index]-cuts[index])*scale), 27-round(270*scale)))
        box = canvas.getbbox()
        assert box and box[0] > 0 and box[1] > 0 and box[2] < 64 and box[3] < 64, 'Clipped wingtip'
        path = out / f'east_fly_{index}_v001.png'
        canvas.save(path)
        paths.append(path)
    return paths

def export(name):
    source_name, facings = SPECS[name]
    source = Image.open(ROOT / 'assets/raw/crayon/characters/residents/animations' / source_name).convert('RGBA')
    cuts = row_cuts(source, len(facings))
    poses = []
    for row, facing in enumerate(facings):
        for col in range(3):
            sheet, ys = source, cuts
            cell = sheet.crop((col*sheet.width//3,ys[row],(col+1)*sheet.width//3,ys[row+1]))
            box = cell.getchannel('A').point(lambda a: 255 if a >= 160 else 0).getbbox()
            assert box and box[0] > 0 and box[1] > 0 and box[2] < cell.width and box[3] < cell.height, f'{name}: clipped pose {row},{col}'
            box = (max(0,box[0]-3),max(0,box[1]-3),min(cell.width,box[2]+3),min(cell.height,box[3]+3))
            pose = cell.crop(box)
            # Bert's generated side rows both face east; mirror the west row.
            if name == 'mang_bert' and facing == 'west':
                pose = pose.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            poses.append((facing,col+row*3 if name=='yard_chicken' else col,pose))
    chicken = name == 'yard_chicken'
    size, baseline = ((48,40),37) if chicken else ((96,128),124)
    scale = min((33 if chicken else 112)/max(im.height for _,_,im in poses), (size[0]-8)/max(im.width for _,_,im in poses))
    out = ROOT / 'assets/sprites/characters/residents/crayon/animations' / name
    out.mkdir(parents=True,exist_ok=True)
    resources, animations, ids = [], [], {}
    for index,(facing,col,im) in enumerate(poses,1):
        im = im.resize((round(im.width*scale),round(im.height*scale)),Image.Resampling.LANCZOS)
        canvas = Image.new('RGBA',size)
        canvas.alpha_composite(im,((size[0]-im.width)//2,baseline-im.height))
        path = out/f'{facing}_{col}_v001.png'
        canvas.save(path)
        resources.append(f'[ext_resource type="Texture2D" path="res://{path.relative_to(ROOT)}" id="{index}"]')
        ids[(facing,col)] = index
    def animation(anim_name,indices,speed):
        refs = ', '.join('{"duration": 1.0, "texture": ExtResource("%d")}' % i for i in indices)
        animations.append('{"frames": [%s], "loop": true, "name": &"%s", "speed": %.1f}' % (refs,anim_name,speed))
    if chicken:
        animation('east_idle',[1],1)
        animation('east_walk',[2,1,3,1],8)
        animation('east_peck',[1,4,5,4,1,1],5)
        animation('east_rest',[6],1)
        for index,path in enumerate(export_flight(out),7):
            resources.append(f'[ext_resource type="Texture2D" path="res://{path.relative_to(ROOT)}" id="{index}"]')
        animation('east_fly',[7,8,9,8],12)
    else:
        for facing in facings:
            a,b,c = [ids[(facing,i)] for i in range(3)]
            animation(facing+'_idle',[a],1)
            animation(facing+'_walk',[b,a,c,a],6)
    target = ROOT/'scenes/characters/common'/f'{name}_animated_frames.tres'
    target.write_text(f'[gd_resource type="SpriteFrames" load_steps={len(resources)+1} format=3]\n\n'+'\n'.join(resources)+'\n\n[resource]\nanimations = ['+',\n'.join(animations)+']\nmetadata/four_facing = true\n')
    print(f'{name}: exported {len(poses)} complete {size} frames')

for character in sys.argv[1:] or SPECS:
    export(character)
