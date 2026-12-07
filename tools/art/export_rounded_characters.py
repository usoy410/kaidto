#!/usr/bin/env python3
"""Render the live character textures at their existing Godot frame sizes.

Run with Pillow and librsvg's rsvg-convert on PATH.
"""
import argparse
from io import BytesIO
from pathlib import Path
import re
import subprocess

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets"
SPRITES = ASSETS / "sprites/characters"
RESOURCES = ROOT / "scenes/characters/common"
DIRECTIONS = ("south", "west", "east", "north")
DIRECTION = dict(zip(("down", "left", "right", "up"), DIRECTIONS))

# Hair, skin, body/eyes, hair silhouette, width, standing height.
CAST = {
    "kaidto": ("412639", "f2d0a6", "211e32", "sweep", 50, 84),
    "junjun": ("663a30", "eec09a", "9d6125", "tuft", 54, 84),
    "carlo": ("342734", "e3ae87", "335676", "fringe", 50, 84),
    "maya": ("4b3039", "ecc29f", "80485c", "bun", 56, 84),
    "carla": ("593a38", "f4d3ae", "42685f", "bob", 53, 84),
    "lino": ("413430", "dfa87c", "527344", "band", 52, 84),
    "aling_nena": ("594249", "ebbf98", "955743", "bun", 48, 98),
    "mang_bert": ("514343", "d8a47e", "46544d", "part", 51, 104),
    "tanod": ("343344", "d9a583", "4a537e", "cap", 56, 103),
}

HEAD = "M -24 25 C -23 12 -13 4 0 4 C 13 3 24 11 24 26 C 25 39 15 48 2 49 C -11 49 -25 41 -24 25Z"
BODY = "M -9 45 C -7 40 7 40 9 45 C 9 56 22 64 22 75 C 22 82 13 84 0 84 C -13 84 -22 82 -22 75 C -22 65 -10 56 -9 45Z"
HAIR = {
    "sweep": "M -23 34 C -28 31 -25 23 -23 19 C -22 10 -16 5 -10 4 C -6 -2 5 -1 11 3 C 18 3 20 10 23 13 C 29 18 27 28 24 32 C 20 21 14 17 8 17 C 1 17 -1 11 -7 13 C -15 14 -12 24 -19 27 C -21 29 -21 32 -23 34Z",
    "tuft": "M -24 28 C -27 16 -20 6 -11 4 C -8 0 -3 -1 0 1 L -1 5 C 3 1 8 0 11 2 L 8 6 C 20 7 26 16 24 28 C 21 23 20 18 15 16 C 13 21 9 22 7 21 L 5 17 C 1 22 -5 22 -6 19 L -8 16 C -14 21 -20 20 -24 28Z",
    "fringe": "M -24 33 C -29 28 -26 16 -22 12 C -16 0 4 -4 16 4 C 28 11 29 24 23 32 L 18 25 Q 12 29 8 24 Q 2 28 -3 24 Q -10 30 -15 25 Q -19 32 -24 33Z",
    "bun": "M -25 31 C -28 22 -24 12 -18 7 C -23 3 -20 -4 -13 -4 C -9 -4 -6 -1 -5 1 C 7 -3 20 2 24 13 C 28 19 27 27 23 33 Q 20 21 12 18 Q 4 16 -1 11 Q -10 21 -18 21Z",
    "bob": "M -24 40 C -28 35 -28 25 -26 18 C -25 5 -14 -1 1 0 C 14 -1 25 7 26 19 C 28 28 28 36 24 42 Q 19 45 16 41 Q 21 29 17 20 Q 7 20 1 13 Q -5 23 -18 24 Q -22 34 -17 41 Q -22 44 -24 40Z",
    "band": "M -24 26 C -27 14 -20 6 -12 4 Q -8 -1 -3 0 L -4 4 C 8 0 20 4 24 15 Q 27 21 24 27 Q 15 20 5 19 Q -10 19 -24 26Z",
    "part": "M -24 30 C -28 21 -24 11 -17 6 C -11 0 -4 1 0 5 C 6 0 18 4 22 11 Q 30 21 23 31 Q 17 24 15 18 Q 7 17 0 11 Q -8 20 -18 19Z",
    "cap": "M -25 22 C -27 12 -21 4 -9 2 C 6 -3 22 2 24 12 Q 25 17 25 21 C 34 25 28 27 21 27 Q -2 20 -22 25Z",
}
BACK = "M -24 19 C -24 8 -15 1 -3 0 C 11 -2 24 6 26 19 C 28 31 23 46 9 48 C -7 50 -21 44 -24 34 Q -26 27 -24 19Z"
SIDE = {
    "head": "M -21 25 C -21 9 -9 4 1 4 C 15 3 22 13 23 25 Q 27 31 24 35 Q 20 48 4 49 C -10 49 -23 40 -21 25Z",
    "hair": "M -22 34 C -26 27 -24 18 -21 13 Q -16 1 -3 1 C 2 -2 7 1 11 2 C 20 5 25 12 25 23 Q 20 19 12 17 Q 4 16 1 14 C -4 16 -8 21 -10 26 C -13 28 -14 36 -17 38 Q -20 39 -22 34Z",
}
BAND = "M -24 20 Q 0 9 24 17 L 25 22 Q 1 16 -23 26Z"


def path(d, color):
    return f'<path d="{d}" fill="#{color}"/>'


def rect(x, y, width, height, radius, color):
    return f'<rect x="{x}" y="{y}" width="{width}" height="{height}" rx="{radius}" fill="#{color}"/>'


def render(size, drawing):
    width, height = size
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}">{drawing}</svg>'
    png = subprocess.run(["rsvg-convert"], input=svg.encode(), capture_output=True, check=True)
    return Image.open(BytesIO(png.stdout)).convert("RGBA")


def character(name, direction="south", motion=0, crouch=False, palette=None):
    hair, skin, ink, style, width, height = CAST[name]
    if palette:
        hair, skin, ink = palette
    # Compress from the ground up so the actor's world-space contact never drifts.
    squash = 0.81 if crouch else 1.0
    squash += 0.034 * motion
    width_scale = width / 52 * (1.06 if crouch else 1.0) * (1 - 0.028 * motion)
    lean = (1.5 if direction in ("east", "west") else 0) + 2.2 * motion
    body = path(BODY, ink)
    if direction == "north":
        head = path(BACK, hair)
        if style == "bun":
            head += path("M -8 12 C -26 14 -29 -3 -16 -4 C -8 -6 -3 1 -5 9Z", hair)
        if style == "cap":
            head += path("M -25 22 Q -22 16 26 18 L 26 24 Q -7 21 -25 27Z", ink)
        if style == "band":
            head += path(BAND, ink)
    elif direction == "south":
        head = path(HEAD, skin) + path(HAIR[style], hair)
        if style == "band":
            head += path(BAND, ink)
        head += rect(-12, 27, 7, 3, 1.5, ink) + rect(5, 27, 7, 3, 1.5, ink)
    else:
        hairline = HAIR[style] if style in ("cap", "bob", "fringe", "part") else SIDE["hair"]
        head = path(SIDE["head"], skin) + path(hairline, hair)
        if style == "bun":
            head += path("M -10 12 C -25 17 -30 4 -21 -2 C -12 -8 -3 2 -10 12Z", hair)
        if style == "band":
            head += path(BAND, ink)
        head += rect(12, 27, 6, 3, 1.5, ink)
    mirror = -1 if direction == "west" else 1
    head = f'<g transform="translate({lean} 0)">{head}</g>'
    return (f'<g transform="scale({mirror * width_scale} {height / 84 * squash}) translate(0 -84)">'
            f'{body}{head}</g>')


def frame(name, direction, motion=0, crouch=False):
    adult = name in {"aling_nena", "mang_bert", "tanod"}
    size = (96, 128) if adult or name == "lino" else (128, 128)
    baseline = 124 if adult else 116
    drawing = character(name, direction, motion, crouch)
    return render(size, f'<g transform="translate({size[0] / 2} {baseline})">{drawing}</g>')


def chicken(pose, index):
    flying = pose == "fly"
    size = (64, 64) if flying else (48, 40)
    ground = 49 if flying else 37
    lift = (12, 8, 4)[index] if flying else 0
    lean = (0, -8, 8, 17, 31, 5)[index] if not flying else (-8, 0, 8)[index]
    squash = 0.72 if pose == "rest" else (1.08, 0.98, 0.88)[index] if flying else 1.0
    body = path("M -15 -4 C -21 -9 -19 -16 -16 -20 Q -13 -22 -11 -16 C -6 -26 13 -23 16 -13 C 20 -2 14 0 2 0 Q -12 0 -15 -4Z", "f7dfb4")
    head = (
        path("M 0 -20 C -1 -27 3 -29 7 -29 C 9 -36 14 -34 14 -29 Q 18 -33 19 -28 Q 18 -24 13 -23Z", "b76c34")
        + path("M 2 -21 C 0 -31 18 -32 19 -22 Q 21 -12 11 -12 Q 2 -13 2 -21Z", "f7dfb4")
        + path("M 17 -24 Q 22 -23 23 -21 L 18 -19Z", "b76c34")
        + rect(12, -24, 2.5, 2.5, 1.25, "493135")
    )
    if pose == "rest":
        head = head.replace('width="2.5" height="2.5"', 'width="3.5" height="1.2"')
    return render(size, f'<g transform="translate({size[0] / 2 - 2} {ground - lift}) scale(0.82 {0.87 * squash})">{body}<g transform="rotate({lean} 1 -13)">{head}</g></g>')


def export_frames():
    for name in (*CAST, "yard_chicken"):
        resource = RESOURCES / f"{name}_crayon_sprite_frames.tres"
        if not resource.exists():
            resource = RESOURCES / f"{name}_animated_frames.tres"
        for stem in re.findall(r'path="res://([^"]+\.png)"', resource.read_text()):
            target = ROOT / stem
            parts = target.stem.removesuffix("_v001").split("_")
            if name == "lino":
                sheet = Image.new("RGBA", (288, 512))
                for row, direction in enumerate(DIRECTIONS):
                    for col, motion in enumerate((0, 1, -1)):
                        sheet.paste(frame(name, direction, motion), (col * 96, row * 128))
                sheet.save(target, optimize=True)
                continue
            if name == "yard_chicken":
                index = int(parts[-1])
                pose = "fly" if "fly" in parts else "rest" if index == 5 else "ground"
                chicken(pose, index).save(target, optimize=True)
                continue
            crouch = target.parent.name.startswith("crouch")
            if parts[0] == "kaidto":
                direction = DIRECTION[parts[2]]
                motion = (0, 1, 0, -1)[int(parts[3])] if len(parts) == 4 else 0
            else:
                direction, index = parts
                motion = (0, 1, -1)[int(index)]
            frame(name, direction, motion, crouch).save(target, optimize=True)


def export_icons():
    ui = ASSETS / "ui/crayon"
    base = Image.open(ASSETS / "raw/crayon/ui/flashlight_button_v001.png").convert("RGBA")
    base = base.crop(base.getbbox())
    base.thumbnail((248, 248), Image.Resampling.LANCZOS)
    tile = Image.new("RGBA", (256, 256))
    tile.paste(base, ((256 - base.width) // 2, (256 - base.height) // 2))
    panel = (
        '<circle cx="128" cy="125" r="97" fill="#805136" stroke="#55341f" stroke-width="4"/>'
        '<path d="M45 119H211 M49 147H207 M65 174H191 M69 88H187" stroke="#9f6944" stroke-width="2"/>'
    )
    hud_palette = ("deb780", "ffecd0", "ffecd0")
    crouch = ('<g transform="translate(128 178) scale(1.9)">'
              + character("kaidto", "east", crouch=True, palette=hud_palette) + '</g>')
    dash = ('<path d="M68 119H97 M58 138H88 M76 157H93" stroke="#deb780" stroke-width="8" stroke-linecap="round"/>'
            '<g transform="translate(141 186) rotate(12) scale(1.55)">'
            + character("kaidto", "east", motion=1, palette=hud_palette) + '</g>')
    interact = (
        '<path d="M79 84 H177 Q191 84 191 99 V144 Q191 160 177 160 H129 L102 178 '
        'V160 H79 Q65 160 65 144 V99 Q65 84 79 84Z" fill="#ffecd0"/>'
        '<g fill="#805136"><circle cx="101" cy="122" r="5"/><circle cx="128" cy="122" r="5"/>'
        '<circle cx="155" cy="122" r="5"/></g>'
    )
    for target, drawing in ((ui / "crouch_button_v001.png", crouch),
                            (ASSETS / "ui/run_button.png", dash),
                            (ASSETS / "ui/interact_button.png", interact)):
        artwork = Image.alpha_composite(tile, render(tile.size, panel + drawing))
        artwork.save(target, optimize=True)

    bolt = (
        '<path d="M143 17 55 141 Q49 150 61 150 H115 L98 230 Q96 242 106 234 '
        'L199 108 Q205 99 194 99 H137 L154 23 Q156 9 143 17Z" '
        'fill="#fed591" stroke="#804326" stroke-width="10" stroke-linejoin="round"/>'
    )
    render((256, 256), bolt).save(ui / "stamina_arm_v001.png", optimize=True)
    cue = (
        '<g fill="none" stroke="#fff1db" stroke-linecap="round">'
        '<path d="M93 153 Q170 75 248 153 M51 102 Q170 -5 290 102" stroke-width="25"/>'
        '<path d="M130 207 Q170 168 211 207" stroke-width="25"/></g>'
        '<circle cx="170" cy="261" r="21" fill="#fff1db"/>'
    )
    render((341, 341), cue).save(ASSETS / "sprites/effects/footstep.png", optimize=True)


def export_maiba_tokens():
    for name, fill, ink, rotation in (
        ("hand_back", "82523d", "ffebc6", 180),
        ("palm", "f3cf94", "513327", 0),
    ):
        drawing = (
            f'<g transform="translate(350 350) scale(7)">'
            f'<circle r="42" fill="#{fill}" stroke="#513327" stroke-width="4"/>'
            f'<path d="M0 21V-21 M-15 -6 0 -21 15 -6" transform="rotate({rotation})" '
            f'fill="none" stroke="#{ink}" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
            '</g>'
        )
        render((700, 700), drawing).save(ASSETS / f"ui/maiba_taya/{name}.png", optimize=True)


def export_title(background):
    canvas = Image.open(background).convert("RGBA")
    cast = [
        ("carla", 1412, 700, 2.38, 0, 9),
        ("maya", 1227, 740, 2.61, 1, 19),
        ("carlo", 1051, 775, 2.66, -1, 7),
        ("junjun", 850, 812, 2.84, 1, 17),
        ("kaidto", 624, 864, 3.14, 0, 10),
    ]
    drawing = []
    for name, x, y, scale, motion, lift in cast:
        drawing.append(f'<g transform="translate({x} {y}) scale({scale})">')
        drawing.append('<ellipse cy="2" rx="24" ry="4" fill="#9f653a" opacity=".32"/>')
        drawing.append(f'<g transform="translate(0 {-lift / scale}) rotate(-8)">')
        drawing.append(character(name, "west", motion))
        drawing.append('</g></g>')
    canvas.alpha_composite(render(canvas.size, "".join(drawing)))
    canvas.convert("RGB").save(ASSETS / "ui/crayon/menu/running_barkada_v001.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--title-background", type=Path, help="Empty 1536×1024 barrio title illustration")
    args = parser.parse_args()
    export_frames()
    export_icons()
    export_maiba_tokens()
    if args.title_background:
        export_title(args.title_background)
