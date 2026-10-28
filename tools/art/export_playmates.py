#!/usr/bin/env python3
"""Mechanical ImageMagick exports: four-row/three-column sheets, 84px bodies."""
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
NAMES = ('junjun', 'carlo', 'maya', 'carla')
DIRECTIONS = ('south', 'west', 'east', 'north')

def magick(*args):
    return subprocess.check_output(['magick', *map(str, args)], cwd=ROOT, text=True).strip()

def pose_bounds(source):
    """Find complete silhouettes before slicing; generated sheets are not exact grids.

    Require all twelve poses rather than silently exporting partial characters.
    Alpha threshold ignores invisible RGB and near-transparent generation specks.
    ImageMagick keeps this compatible with the existing exporter dependencies.
    """
    report = magick(source, '-alpha', 'extract', '-threshold', '5%',
                    '-colorspace', 'sRGB', '-define', 'connected-components:verbose=true',
                    '-connected-components', '8', 'null:')
    poses = []
    for line in report.splitlines():
        match = re.match(r'\s*\d+: (\d+)x(\d+)\+(\d+)\+(\d+) \S+ (\d+) srgb\(255,255,255\)', line)
        if match:
            width, height, x, y, area = map(int, match.groups())
            if area > 1000:
                poses.append((x, y, width, height))
    if len(poses) != 12:
        raise ValueError(f'{source}: expected 12 complete silhouettes, found {len(poses)}')
    poses.sort(key=lambda box: box[1] + box[3] / 2)
    ordered = []
    for row in range(4):
        ordered.extend(sorted(poses[row*3:row*3+3], key=lambda box: box[0]))
    return [f'{width}x{height}+{x}+{y}' for x, y, width, height in ordered]


def main():
    for name in NAMES:
        source = f'assets/raw/crayon/characters/playmates/{name}_v001.png'
        output = Path(f'assets/sprites/characters/playmates/crayon/{name}')
        (ROOT / output).mkdir(parents=True, exist_ok=True)
        resources, animations = [], []
        bounds_by_pose = pose_bounds(source)
        for row, direction in enumerate(DIRECTIONS):
            ids = []
            for column in range(3):
                bounds = bounds_by_pose[row*3+column]
                target = output / f'{direction}_{column}_v001.png'
                magick(source, '-crop', bounds, '+repage', '-filter', 'Lanczos', '-resize', 'x84', '-background', 'none', '-gravity', 'south', '-extent', '128x116', '-gravity', 'north', '-extent', '128x128', target)
                index = row*3+column+1
                ids.append(index)
                resources.append(f'[ext_resource type="Texture2D" path="res://{target}" id="{index}"]')
            for suffix, sequence, speed in [('idle', [ids[0]], 1), ('walk', [ids[0],ids[1],ids[0],ids[2]], 7)]:
                frames = ', '.join('{"duration": 1.0, "texture": ExtResource("%s")}' % index for index in sequence)
                animations.append('{"frames": [%s], "loop": true, "name": &"%s_%s", "speed": %s.0}' % (frames,direction,suffix,speed))
        (ROOT / f'scenes/characters/common/{name}_crayon_sprite_frames.tres').write_text('[gd_resource type="SpriteFrames" format=3]\n\n'+'\n'.join(resources)+'\n\n[resource]\nanimations = [\n'+',\n'.join(animations)+'\n]\n')
    gallery = ROOT / 'docs/art/crayon'
    idle = [f'assets/sprites/characters/playmates/crayon/{n}/south_0_v001.png' for n in NAMES]
    magick('montage', 'assets/sprites/characters/player/crayon/idle/kaidto_idle_down_v001.png', *idle, '-background', '#f4ead6', '-geometry', '256x256+8+8', '-tile', '5x1', gallery/'playmates_lineup.png')
    with tempfile.TemporaryDirectory() as temp:
        for direction in DIRECTIONS:
            for frame, column in enumerate((0,1,0,2)):
                paths = [f'assets/sprites/characters/playmates/crayon/{n}/{direction}_{column}_v001.png' for n in NAMES]
                magick(*paths, '+append', '-background', '#f4ead6', '-alpha', 'remove', '-alpha', 'off', '-resize', '200%', f'{temp}/{direction}_{frame}.png')
            magick('-delay', '14', *[f'{temp}/{direction}_{f}.png' for f in range(4)], '-loop', '0', gallery/f'playmates_walk_{direction}.gif')

if __name__ == '__main__':
    main()
    if (ROOT/'assets/raw/crayon/characters/crouch/kaidto_v001.png').exists():
        from export_crouch import main as export_crouch
        export_crouch()
