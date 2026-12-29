#!/usr/bin/env python3
"""Runs the ray tests of Stage 0 on this computer, on a graphics chip made of software (lavapipe). It shows whether the pictures are right and how much work they are,
not how fast they are. The last moving picture of each view is saved as build/test/small/view0.png and so on.

  run.py              small pictures: the four views, and four pretend phones that show if 120 pictures a second would hold
  run.py large [N]    the views as large as on the phone; slower. N: only this one, 0 to 3
  run.py checked      small, while Vulkan's own checker looks for mistakes in how it is used
  run.py newer        small, with the newer lavapipe that the virtual phone brings along
  run.py large 8 9 10 the memory: the three moving parts of the check for 12 seconds each. Does the new stone fit?
  run.py replay [N] [clock]   the moving parts in the size of the phone, with the times that the phone reported in run 3 (docs/11): is it clean, and is there time for it?
                      N: 100 looking around, 200 turning fast, 300 walking fast, plus tenths of a second: 210 is the fast turn after 1 second. clock: 1.0 is the best speed of
                      the chip, 0.45 as slow as in run 3. Without it: it starts at its best and slows down when it has time to spare. Saves the picture, and beside it the right one, as .png
  run.py swift        small, with SwiftShader, which has a compiler of its own. In 0.1.2 one loop was right here and wrong on lavapipe: so all three have to agree

Stage 1, the endless stone. `newer`, `swift` and `checked` go with `kosmos`, too:

  run.py places       the long numbers and the rule of the ground without a graphics chip, down to 10^-900 m: about 10 seconds
  run.py kosmos [N ...]   small pictures. 0 to 11: views from standing to space, to the end of the way out, and into the deep, each against the exact rule. 50 to 57: carve, add, save, load, a damaged file, undo,
                      at eight sizes from 10^-300 m to 3000 km. 59: sunlight in grooves and which way they lean, before and after the file was opened again, and close up. 60 to 67: a new kosmos with other numbers, on a slow chip. 71 to 79: so many minutes of play with the costs of the phone, 70: ten
                      (about 25 minutes, in one thread). 80 to 96: is stone where the sky should be, or sky where stone should be? Fast swipes, runs and zooms at many sizes,
                      with the costs of the phone; a clock after them (0.45) makes the chip slow. 20 to 46: the same for walk mode, with its real code and a pretend finger: walk, jog,
                      sprint, swipes, flicks, lost pictures, three pictures on their way at once (43 to 46). 2000 to 2015: a place with 133 strokes: is it black, smeared or late while you zoom (2001 to 2005),
                      carve and add (2006 to 2009)? 2010 and 2011: carve and zoom on bare ground. 2012 and 2013: one groove: are there dark specks on its sunny side? 2014 and 2015: zoom 256 times nearer and farther where the sun stands low. 0.45 for a hot chip.
                      2100 to 2129: is stone in the sky, or black in the stone, WHILE you zoom? In and out, slow and fast, on bare ground, between strokes, among ridges, and with a turn (src/zoom_pc.goose).
                      2130: does the check on the phone itself (src/witness.goose) look at each kind of zoom? 2131: does zooming out ever bring the eye nearer to the stone?
                      3000 to 3003: does a kosmos start? The real code of the app opens a file with 131 strokes. 3000: as the app does it, two times. 3001: the chip hangs. 3002: the chip is far too slow.
                      3003: when does a start count as stuck (src/start_pc.goose, docs/17-THE-START.md)? 3004: the chip is lost while you play, 3005: again and again. 3006 and 3007: the same in the first view, once and again and again (docs/19-THE-CORNER.md). Does the app go on by itself?
                      3100 to 3109: zooming far in on corners, and while turning. Does one ray, or one picture, take the chip so long that the phone takes it for stuck (src/corner_pc.goose, docs/18-FAR-ZOOM.md)?
                      3110 to 3113: a kosmos that is opened deep in a corner, at five sizes: how long is the longest piece of work of the first view, and what do the first pictures cost? 3110 the usual way,
                      3111 the careful way; 3112 and 3113 the same, and then it zooms on (docs/19-THE-CORNER.md)
                      3120 to 3125: a finger zooms into an edge (3122 and 3123: a crease) of something that was placed, at the prices of the phone. Do dark blotches grow, is the stone where it should be, is it
                      late (src/blotch_pc.goose, tests/dark.py)? 3121 and 3123: the careful way. 3124 and 3125: the head turns while you zoom
                      Without N: a choice of them that takes about twelve minutes
  run.py kosmos replay [N ...]    as `replay` above, for the endless stone. N: 100 looking around, 200 turning fast, 300 zooming in from standing, 400 zooming out, 500 zooming in at 10^-60 m,
                      600 walking, 700 zooming in from space, 800 zooming in and turning, 900 carving while turning, 1000 and 1100 zooming in and out as fast as the keys
                      go, 1200 as fast as fingers can, 1300 a sprint, 1400 a jog, 1500 a slow walk, plus tenths of a second
"""
import concurrent.futures
import contextlib
import io
import os
import struct
import subprocess
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'scripts'))
import build
import dark


def png(file, width, height, rgba):
    rows = b''.join(b'\0' + b''.join(rgba[(y * width + x) * 4:(y * width + x) * 4 + 3] for x in range(width)) for y in range(height))

    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
    file.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(rows)) + chunk(b'IEND', b''))


def places(out):
    """tests/place.cpp, at several depths side by side."""
    program = out / 'place'
    build.run(['c++', *(f for f in build.PLACE if f != '-c'), '-o', program, build.ROOT / 'tests/place.cpp', '-lm'], 'the test of the long numbers')
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 2) as pool:
        all_done = list(pool.map(lambda low: subprocess.run([program, *low], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True), [[]] + [[str(n)] for n in (-8, -40, -100, -300, -700, -1000, -2500)]))
    for done in all_done:
        print(done.stdout.strip())
    bad = sum(done.returncode != 0 for done in all_done)
    print(f'{len(all_done) - bad} of {len(all_done)} right')
    sys.exit(bad != 0)


def main():
    out = build.BUILD / 'test'
    out.mkdir(parents=True, exist_ok=True)
    args = sys.argv[1:]
    if 'places' in args:
        places(out)
    large = 'large' in args
    replay = 'replay' in args
    only = [int(a) for a in args if a.isdigit()]
    clock = next((a for a in args if '.' in a), '0')                                       # with a point: 0.45 or 1.0
    large = large or replay
    cores = os.cpu_count() or 2
    kosmos = 'kosmos' in args
    if kosmos:
        jobs = [10000 + n for n in only or (103, 303, 903, 1003)] if replay else only or [1, 2, 4, 5, 7, 8, 11, 50, 52, 54, 55, 57, 59, 60, 62, 81, 84, 86, 96, 26, 31, 43, 46, 2001, 2006, 2012, 2111, 2123, 2129, 2130, 2131, 3000, 3001, 3002, 3003, 3004, 3005, 3006, 3007, 3101, 3102, 3104, 3105, 3107, 3108, 3109, 3110, 3111, 3112, 3113, 3120, 3121, 3122, 3123, 3124, 3125]
        together = 1 if replay else cores
    else:
        jobs, together = only or ([120, 210, 315] if replay else list(range(4 if large else 8))), cores if replay else 2 if large else cores
    driver = build.part('lavapipe') / 'usr'
    env = dict(os.environ, LD_LIBRARY_PATH=f'{driver}/lib/x86_64-linux-gnu', VK_DRIVER_FILES=f'{driver}/share/vulkan/icd.d/lvp_icd.json', VK_LAYER_PATH=f'{driver}/share/vulkan/explicit_layer.d',
               XDG_RUNTIME_DIR=str(out), MESA_SHADER_CACHE_DIR=str(out / 'cache'), LP_NUM_THREADS=str(max(cores // together, 1)))
    if 'newer' in args or 'swift' in args:
        folder = build.part('emulator') / 'lib64/vulkan'
        env['VK_DRIVER_FILES'] = str(folder / ('lvp_icd.json' if 'newer' in args else 'vk_swiftshader_icd.json'))
        env['LD_LIBRARY_PATH'] = f'{folder}:{env["LD_LIBRARY_PATH"]}'
        env['MESA_SHADER_CACHE_DIR'] = str(out / 'cache-newer')
    if 'checked' in args:
        env['VK_LOADER_LAYERS_ENABLE'] = env['VK_INSTANCE_LAYERS'] = 'VK_LAYER_KHRONOS_validation'
    program = build.pc()
    out = out / ('-'.join(a for a in args if a.isalpha()) or 'small')                 # so that several can run side by side
    out.mkdir(exist_ok=True)

    def one(job):
        how = ['kosmos', str(job), *([clock] if clock != '0' else [])] if kosmos else ['large' if large else 'small', str(job), *([clock] if replay else [])]
        place = out / str(job) if kosmos and (3000 <= job < 3100 or 3120 <= job < 3130) else out       # these leave files, and two at once must not take them from each other
        place.mkdir(exist_ok=True)
        done = subprocess.run([program, *how], cwd=place, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        if kosmos and 3120 <= job < 3130:
            said = io.StringIO()
            with contextlib.redirect_stdout(said):
                good = dark.right(place, (job & 2) != 0)
            return done.returncode or not good, done.stdout + said.getvalue()
        return done.returncode, done.stdout
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(together) as pool:
        for code, said in pool.map(one, jobs):
            print(said)
            bad += code != 0 or 'Validation' in said or 'VUID' in said
    for raw in sorted(out.rglob('*.rgba')):
        data = raw.read_bytes()
        if raw.name.startswith('replay'):                                                   # only a part of the memory is drawn on; the name says how wide it is
            if raw.stem.endswith('_new'):
                width, right = int(raw.stem.split('_')[1]), raw.with_name(raw.name.replace('_new', '_right')).read_bytes()
                height = -(-width * 1112 // 512 // 8) * 8
                both = b''.join(part[y * 2048:y * 2048 + width * 4] for y in range(height) for part in (data, right))
                png(raw.with_name(raw.stem.split('_')[0] + '.png'), 2 * width, height, both)
            continue
        width = {128 * 280 * 4: 128, 256 * 560 * 4: 256, 512 * 1112 * 4: 512, 512 * 1120 * 4: 512}[len(data)]
        png(raw.with_suffix('.png'), width, len(data) // 4 // width, data)
    print(f'{len(jobs) - bad} of {len(jobs)} right')
    sys.exit(bad != 0)


if __name__ == '__main__':
    main()
