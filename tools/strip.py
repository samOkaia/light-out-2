"""Contact sheet: /opt/bl/bin/python tools/strip.py out.png columns width [x0,y0,x1,y1 as fractions] pictures..."""
import sys
from PIL import Image, ImageDraw
out, cols, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); a = sys.argv[4:]; box = (0, 0, 1, 1)
if ',' in a[0]: box = tuple(map(float, a.pop(0).split(',')))
I = []
for f in a:
    i = Image.open(f).convert('RGB'); W, H = i.size; i = i.crop((int(box[0]*W), int(box[1]*H), int(box[2]*W), int(box[3]*H)))
    i = i.resize((w, round(i.height*w/i.width)), Image.LANCZOS); ImageDraw.Draw(i).text((5, 5), f.rsplit('_', 1)[-1][:-4], fill=(255, 255, 0)); I.append(i)
h = I[0].height; s = Image.new('RGB', (cols*w, -(-len(I)//cols)*h))
for k, i in enumerate(I): s.paste(i, (k % cols*w, k//cols*h))
s.save(out)
