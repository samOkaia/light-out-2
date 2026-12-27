"""before_after.py before.png after.png out.png: stacked, labelled."""
import sys
from PIL import Image, ImageDraw, ImageFont
a, b = (Image.open(p).convert('RGB') for p in sys.argv[1:3]); w, h = b.size; a = a.resize((w, h)); H = 54
o = Image.new('RGB', (w, 2*(h+H)), (12, 14, 22)); d = ImageDraw.Draw(o); f = ImageFont.load_default(32)
for i, (im, t) in enumerate(((a, 'BEFORE'), (b, 'AFTER'))): d.text((20, i*(h+H)+8), t, font=f, fill=(235, 238, 250)); o.paste(im, (0, i*(h+H)+H))
o.save(sys.argv[3])
