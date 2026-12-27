"""Builds the Google Play pictures from the game's art. Usage:
python tool/make_store.py"""
from PIL import Image, ImageDraw, ImageFont

FONT = 'assets/fonts/' + __import__('os').listdir('assets/fonts')[0]
for name in __import__('os').listdir('assets/fonts'):
    if name.endswith('.ttf'):
        FONT = 'assets/fonts/' + name

# 512x512 icon.
icon = Image.open('assets/images/app_icon.png').convert('RGBA')
icon.resize((512, 512), Image.NEAREST).save('store/icon-512.png')

# 1024x500 feature graphic: menu art, emblem and title.
back = Image.open('assets/images/bg_menu.png').convert('RGBA')
scale = 1024 / back.width
back = back.resize((1024, round(back.height * scale)), Image.NEAREST)
top = max(0, (back.height - 500) // 2)
banner = back.crop((0, top, 1024, top + 500))
emblem = Image.open('assets/images/emblem.png').convert('RGBA')
emblem = emblem.resize((330, 330), Image.NEAREST)
banner.alpha_composite(emblem, (80, 85))
draw = ImageDraw.Draw(banner)


def title(text, size, y, fill):
    font = ImageFont.truetype(FONT, size)
    draw.text((700, y), text, font=font, fill=fill, anchor='mm',
              stroke_width=size // 16, stroke_fill=(42, 22, 16))


title('DUNE DROP', 130, 140, (255, 215, 106))
title('PUZZLE', 130, 265, (255, 215, 106))
title('Kum tanesi fizikli bulmaca', 46, 370, (255, 255, 255))
banner.convert('RGB').save('store/feature-1024x500.png')
