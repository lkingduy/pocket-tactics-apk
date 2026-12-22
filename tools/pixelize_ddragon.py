#!/usr/bin/env python3
"""Fetch champion art from Riot Data Dragon and convert it to pixel art.

Usage: pixelize_ddragon.py preview Jinx Ahri ...   -> preview sheet
Fan project only; art (c) Riot Games. Requires: pillow, rembg, onnxruntime.
"""
import io
import sys
import urllib.request

from PIL import Image

DD = 'https://ddragon.leagueoflegends.com/cdn/img/champion'
_sess = None


def get(url):
    return Image.open(io.BytesIO(urllib.request.urlopen(url).read())).convert('RGB')


def _quant(img, colors):
    a = img.getchannel('A').point(lambda v: 255 if v > 110 else 0) if img.mode == 'RGBA' else None
    q = img.convert('RGB').quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.NONE).convert('RGBA')
    if a is not None:
        q.putalpha(a)
    return q


def outline(img, color=(20, 14, 28, 255)):
    a = img.getchannel('A')
    w, h = img.size
    out = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    px, op, ip = a.load(), out.load(), img.load()
    for y in range(h):
        for x in range(w):
            if px[x, y] > 0:
                op[x, y] = ip[x, y]
            else:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w and 0 <= yy < h and px[xx, yy] > 0:
                        op[x, y] = color
                        break
    return out


def portrait(key, size=64, colors=24):
    t = get(f'{DD}/tiles/{key}_0.jpg').crop((20, 10, 360, 350))
    return _quant(t.resize((size, size), Image.BOX), colors)


def sprite(key, canvas=96, body=84, colors=22):
    global _sess
    from rembg import new_session, remove
    if _sess is None:
        _sess = new_session('u2net')
    cut = remove(get(f'{DD}/loading/{key}_0.jpg'), session=_sess)
    bbox = cut.getchannel('A').point(lambda v: 255 if v > 128 else 0).getbbox()
    cut = cut.crop(bbox)
    s = body / max(cut.size)
    cut = cut.resize((max(1, int(cut.width * s)), max(1, int(cut.height * s))), Image.BOX)
    cut = _quant(cut, colors)
    c = Image.new('RGBA', (canvas, canvas), (0, 0, 0, 0))
    c.alpha_composite(cut, ((canvas - cut.width) // 2, canvas - 2 - cut.height))
    return outline(c)


if __name__ == '__main__':
    cmd, keys = sys.argv[1], sys.argv[2:]
    if cmd == 'preview':
        out = sheet = Image.new('RGBA', (len(keys) * 202, 400), (60, 60, 70, 255))
        for i, k in enumerate(keys):
            sheet.alpha_composite(portrait(k).resize((192, 192), Image.NEAREST), (i * 202, 0))
            sheet.alpha_composite(sprite(k).resize((192, 192), Image.NEAREST), (i * 202, 200))
        sheet.save('/tmp/dd_preview.png')
