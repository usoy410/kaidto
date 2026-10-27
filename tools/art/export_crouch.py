#!/usr/bin/env python3
"""Export individual crouch sheets and append native animations, preserving standing art."""
from pathlib import Path
import re
import tempfile
from export_playmates import magick, ROOT, DIRECTIONS

NAMES = ('kaidto', 'junjun', 'carlo', 'maya', 'carla')

def main():
    outputs = {}
    for name in NAMES:
        source = f'assets/raw/crayon/characters/crouch/{name}_v001.png'
        output = Path('assets/sprites/characters') / ('player/crayon/crouch_motion' if name == 'kaidto' else f'playmates/crayon/{name}/crouch')
        (ROOT/output).mkdir(parents=True, exist_ok=True)
        outputs[name] = output
        resources, animations = [], []
        with tempfile.TemporaryDirectory() as temp:
            magick(source, '-crop', '3x4@', '+repage', f'{temp}/cell_%02d.png')
            for row, direction in enumerate(DIRECTIONS):
                ids = []
                for column in range(3):
                    cell = f'{temp}/cell_{row*3+column:02d}.png'
                    bounds = magick(cell, '-alpha', 'extract', '-threshold', '5%', '-trim', '-format', '%wx%h%O', 'info:')
                    target = output/f'{direction}_{column}_v001.png'
                    magick(cell, '-crop', bounds, '+repage', '-filter', 'Lanczos', '-resize', 'x68', '-background', 'none', '-gravity', 'south', '-extent', '128x116', '-gravity', 'north', '-extent', '128x128', target)
                    index = f'crouch_{row*3+column}'
                    ids.append(index)
                    resources.append(f'[ext_resource type="Texture2D" path="res://{target}" id="{index}"]')
                for suffix, sequence, speed in [('crouch', [ids[0]], 1), ('crouch_walk', [ids[0],ids[1],ids[0],ids[2]], 5)]:
                    frames = ', '.join('{"duration": 1.0, "texture": ExtResource("%s")}' % index for index in sequence)
                    animations.append('{"frames": [%s], "loop": true, "name": &"%s_%s", "speed": %s.0}' % (frames,direction,suffix,speed))
        path = ROOT/f'scenes/characters/common/{name}_crayon_sprite_frames.tres'
        text = '\n'.join(line for line in path.read_text().splitlines() if not ('id="crouch_' in line or re.search(r'"name": &"\w+_crouch(?:_walk)?"', line)))+'\n'
        text = text.replace('[resource]', '\n'.join(resources)+'\n\n[resource]')
        start = text.index('animations = [')
        end = text.index('\n]', start)
        text = text[:end].rstrip().rstrip(',')+',\n'+',\n'.join(animations)+text[end:]
        path.write_text(text)
    gallery = ROOT/'docs/art/crayon'
    magick('montage', *[outputs[n]/'south_0_v001.png' for n in NAMES], '-background','#f4ead6','-geometry','256x256+8+8','-tile','5x1',gallery/'crouch_lineup.png')
    with tempfile.TemporaryDirectory() as temp:
        for direction in DIRECTIONS:
            for frame, column in enumerate((0,1,0,2)):
                magick(*[outputs[n]/f'{direction}_{column}_v001.png' for n in NAMES],'+append','-background','#f4ead6','-alpha','remove','-alpha','off','-resize','200%',f'{temp}/{frame}.png')
            magick('-delay','20',*[f'{temp}/{f}.png' for f in range(4)],'-loop','0',gallery/f'crouch_walk_{direction}.gif')

if __name__ == '__main__':
    main()
