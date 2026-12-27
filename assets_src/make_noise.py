"""Tiling paint texture: R big blotches, G brush strokes, B fine grain."""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter
R = np.random.default_rng(7); N = 1024
def f(sx, sy, seed_scale=1.0):
    a = gaussian_filter(R.standard_normal((N, N)).astype('f4'), (sy, sx), mode='wrap'); a -= a.min(); return a/a.max()
blot = .55*f(60,60)+.3*f(24,24)+.15*f(9,9)
brush = .6*f(26,2.2)+.4*f(12,1.2)
grain = .5*f(1.2,1.2)+.5*f(3,3)
def st(a):
    lo, hi = np.percentile(a, [1, 99]); return np.clip((a-lo)/(hi-lo), 0, 1)
im = (np.dstack([st(blot), st(brush), st(grain)])*255).astype('u1')
Image.fromarray(im).save(os.path.join(os.path.dirname(__file__), '..', 'game', 'assets', 'paint.png'))
print('paint.png')
