"""Edits the store video from what video_test.dart recorded. See README.md."""
import json
import subprocess
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'build/store/video'
OUT = ROOT / 'build/store/kottab-store-video.mp4'
FPS, FADE = 30, 12  # frames of a change of scene
X, Y, W, H = 273, 51, 474, 978  # the screen inside the phone frame
INTRO, OUTRO = 75, 100

layer = lambda name: Image.open(SRC / f'{name}.png').convert('RGBA')
bg = layer('bg').convert('RGB')
phone = layer('phone')
mask = Image.new('L', (W * 2, H * 2))
ImageDraw.Draw(mask).rounded_rectangle((0, 0, W * 2 - 1, H * 2 - 1), 86, fill=255)
mask = mask.resize((W, H), Image.LANCZOS)


def fade(image, alpha):
    if alpha >= 1:
        return image
    image = image.copy()
    image.putalpha(image.getchannel('A').point(lambda a: int(a * alpha)))
    return image


def ease(t):
    t = min(max(t, 0), 1)
    return 1 - (1 - t) ** 3


@lru_cache(maxsize=4)
def shot(scene, number):
    return Image.open(SRC / scene / f'{number:04d}.png').convert('RGB').resize((W, H), Image.LANCZOS)


def screen(scene, step):
    image = shot(scene, step['shot'])
    if 'touch' in step:
        dot = Image.new('RGBA', (120, 120))
        ImageDraw.Draw(dot).ellipse((8, 8, 111, 111), fill=(227, 182, 91, 150), outline=(255, 255, 255, 230), width=5)
        dot = dot.resize((60, 60), Image.LANCZOS)
        image = image.copy()
        x, y = (c * W / 360 for c in step['touch'])
        image.paste(dot, (int(x) - 30, int(y) - 30), dot)
    return image


def frames():
    intro, outro = layer('intro'), layer('outro')
    for i in range(INTRO):
        frame = bg.copy()
        card = fade(intro, ease(i / 15) * ease((INTRO - i) / 12))
        frame.paste(card, (0, int(24 * (1 - ease(i / 20)))), card)
        yield frame
    scenes = json.loads((SRC / 'scenes.json').read_text())
    last = None
    for k, scene in enumerate(scenes):
        steps, title = json.loads((SRC / scene / 'timeline.json').read_text()), layer(f'text-{scene}')
        for i, step in enumerate(steps):
            now = screen(scene, step)
            if last and i < FADE:
                now = Image.blend(last, now, ease((i + 1) / FADE))
            frame = bg.copy()
            come = ease((i + 1) / 18) if k == 0 else 1
            go = ease((len(steps) - i) / FADE) if k == len(scenes) - 1 else 1
            slide = int(120 * (1 - come))
            frame.paste(now, (X, Y + slide), mask.point(lambda a, o=come * go: int(a * o)))
            shell = fade(phone, come * go)
            frame.paste(shell, (0, slide), shell)
            words = fade(title, ease((i - 4) / 14) * ease((len(steps) - i) / 8))
            frame.paste(words, (int(-40 * (1 - ease((i - 4) / 18))), 0), words)
            yield frame
        last = screen(scene, {'shot': steps[-1]['shot']})
    for i in range(OUTRO):
        frame = bg.copy()
        card = fade(outro, ease(i / 15))
        frame.paste(card, (0, int(24 * (1 - ease(i / 20)))), card)
        yield frame


encoder = subprocess.Popen(
    ['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '1920x1080', '-r', str(FPS), '-i', '-',
     '-vf', 'scale=out_color_matrix=bt709', '-c:v', 'libx264', '-preset', 'medium', '-crf', '16', '-pix_fmt', 'yuv420p',
     '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-movflags', '+faststart', str(OUT)],
    stdin=subprocess.PIPE)
count = 0
for frame in frames():
    encoder.stdin.write(frame.tobytes())
    count += 1
encoder.stdin.close()
if encoder.wait():
    raise SystemExit('ffmpeg failed')
print(f'{OUT}: {count / FPS:.1f} s')
