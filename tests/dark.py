"""Dark blotches in the stone, while you zoom into a corner (docs/19-THE-CORNER.md). src/blotch_pc.goose keeps pictures on the way (shown*) and how the same places look when they are drawn in peace (right*).
This says how much of each one is far darker than anything beside it in the right one, and how large the largest dark blotch is. Too bright is only told: a zoom that is too fast for the light is smoother.

  dark.py FOLDER ...
"""
import glob
import os
import re
import sys

MOST, BLOTCH = 2.0, 1.5                 # per cent of a picture: too dark, and the largest blotch, both in the middle one of the pictures on the way. 0.2.6: 5.6 to 8.1, and 1.8 to 5.5. A single picture may have
                                        # more: when the zoom comes into a true shadow, the light that bounces into it is not there yet


def load(f):
    w = int(re.search(r'_w(\d+)', f)[1]); d = open(f, 'rb').read(); W = 256; H = len(d) // 4 // W; h = -(-w * H // W // 8) * 8
    return w, h, d, W


def grey(p):
    w, h, d, W = p; return [[d[(y * W + x) * 4 + 1] for x in range(w)] for y in range(h)]


def blob(mask, w, h):
    best = 0; seen = [[0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if mask[y][x] and not seen[y][x]:
                q = [(x, y)]; seen[y][x] = 1; n = 0
                while q:
                    a, b = q.pop(); n += 1
                    for u, v in ((a+1,b),(a-1,b),(a,b+1),(a,b-1)):
                        if 0 <= u < w and 0 <= v < h and mask[v][u] and not seen[v][u]: seen[v][u] = 1; q.append((u, v))
                best = max(best, n)
    return best


def judge(folder):
    out = []
    for f in sorted(glob.glob(str(folder) + '/shown*_w*.rgba')):
        r = f.replace('/shown', '/right')
        if not os.path.exists(r): continue
        a, b = load(f), load(r); w, h = a[0], a[1]; A, B = grey(a), grey(b)
        dark = [[0] * w for _ in range(h)]; light = 0
        for y in range(h):
            for x in range(w):
                near = [B[v][u] for v in range(max(y-1,0), min(y+2,h)) for u in range(max(x-1,0), min(x+2,w))]
                if A[y][x] < 0.62 * min(near) - 4: dark[y][x] = 1
                if A[y][x] > 1.6 * max(near) + 20: light += 1
        n = sum(map(sum, dark))
        out.append((100 * n / w / h, 100 * light / w / h, 100 * blob(dark, w, h) / w / h, sum(map(sum, A)) / w / h, sum(map(sum, B)) / w / h))
    return out


def right(folder, crease=False):
    """Prints the numbers. In a crease the right picture itself has places of very bright light, so there only the numbers count."""
    o = judge(folder)
    if len(o) < 3:
        print('WRONG: no pictures in', folder)
        return False
    dark, blotch = (sorted(x[k] for x in o[1:])[(len(o) - 1) // 2] for k in (0, 2))
    good = crease or dark <= MOST and blotch <= BLOTCH
    print('  too dark %:', ' '.join('%.1f' % x[0] for x in o), '| largest blotch', ' '.join('%.1f' % x[2] for x in o), '| too bright', ' '.join('%.1f' % x[1] for x in o), '' if good else '| WRONG: dark blotches')
    return good


if __name__ == '__main__':
    sys.exit(not all([right(f) for f in sys.argv[1:]]))
