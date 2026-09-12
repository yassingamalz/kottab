"""Post-processing for design/stitch-reference (run from the repo root):
slices tall full-page captures into 1080x1920 parts and builds a labelled
contact sheet of every phone-sized shot. Requires Pillow."""
import glob
import math
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = 'design/stitch-reference'
H, OVERLAP = 1920, 160

os.makedirs(f'{ROOT}/full-page-slices', exist_ok=True)
for old in glob.glob(f'{ROOT}/full-page-slices/*.png'):
    os.remove(old)
for f in sorted(glob.glob(f'{ROOT}/*_full*.png')):
    im = Image.open(f)
    w, h = im.size
    if h <= H:
        continue
    base = os.path.splitext(os.path.basename(f))[0]
    y, i = 0, 1
    while True:
        im.crop((0, y, w, min(y + H, h))).save(f'{ROOT}/full-page-slices/{base}_part{i}.png', optimize=True)
        if y + H >= h:
            break
        y += H - OVERLAP
        i += 1
    print(f'{base}: {i} slices')

shots = [f for f in sorted(glob.glob(f'{ROOT}/*.png')) if Image.open(f).size == (1080, 1920)]
cols, tw, th, pad, lab = 7, 270, 480, 24, 44
rows = math.ceil(len(shots) / cols)
sheet = Image.new('RGB', (cols * (tw + pad) + pad, rows * (th + lab + pad) + pad), (245, 246, 248))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype('arial.ttf', 18)
except OSError:
    font = ImageFont.load_default()
for k, f in enumerate(shots):
    r, c = divmod(k, cols)
    x, y = pad + c * (tw + pad), pad + r * (th + lab + pad)
    sheet.paste(Image.open(f).resize((tw, th), Image.LANCZOS), (x, y))
    d.rectangle([x - 1, y - 1, x + tw, y + th], outline=(200, 204, 210))
    d.text((x, y + th + 8), os.path.basename(f)[:-4], fill=(40, 40, 40), font=font)
sheet.save(f'{ROOT}/_overview_contact_sheet.png', optimize=True)
print('contact sheet', sheet.size, len(shots), 'shots')
