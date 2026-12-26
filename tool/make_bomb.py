"""Draws the bomb sprite. Usage: python tool/make_bomb.py"""
from PIL import Image, ImageDraw

im = Image.new('RGBA', (32, 32))
d = ImageDraw.Draw(im)
OUTLINE = (26, 14, 20, 255)

# Body with three shades and a glint.
d.ellipse((3, 8, 26, 31), fill=OUTLINE)
d.ellipse((4, 9, 25, 30), fill=(52, 46, 66, 255))
d.ellipse((5, 10, 21, 26), fill=(78, 70, 98, 255))
d.ellipse((8, 12, 16, 20), fill=(112, 104, 140, 255))
d.rectangle((9, 13, 11, 15), fill=(235, 232, 250, 255))

# Cap and fuse.
d.polygon([(17, 7), (22, 4), (27, 10), (23, 13)], fill=OUTLINE)
d.polygon([(19, 8), (22, 6), (25, 10), (23, 11)], fill=(150, 140, 160, 255))
d.line([(23, 6), (24, 3), (27, 3)], fill=(214, 170, 100, 255), width=2)

# Spark.
for x, y, colour in [(28, 3, (255, 244, 180)), (29, 3, (255, 244, 180)),
                     (28, 2, (255, 244, 180)), (29, 2, (255, 190, 40)),
                     (28, 0, (255, 120, 20)), (31, 2, (255, 120, 20)),
                     (30, 5, (255, 190, 40)), (26, 1, (255, 190, 40)),
                     (31, 0, (255, 190, 40)), (31, 5, (255, 120, 20))]:
    im.putpixel((x, y), colour + (255,))

im.save('assets/images/bomb.png')
