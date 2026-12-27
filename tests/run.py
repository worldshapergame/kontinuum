#!/usr/bin/env python3
"""Runs the tests of Stage 1 and Stage 0 on this computer, on a graphics chip made of software (lavapipe). It shows whether the pictures are right and how much work they are,
not how fast they are.

Stage 1, the endless stone:
  run.py numbers      the long numbers, the strokes and the kosmos file: without a graphics chip, in a few seconds
  run.py endless [N]  nine still views, from 10^-30 m above the stone to half a million km away. Each is compared with rays from zero and with the rule itself. Also with: large, checked,
                      newer, swift. N from 20: as many zeros below a metre, 45 is 10^-25 m
  run.py ways [N] [seconds]   fifteen journeys: look around, turn fast, walk, zoom in, zoom out, carve, fly, out into space and home, and (9 to 12) stand still, 0.9, 2.5 and 8 m/s straight ahead; 8 is the first moment after the start. The detail control decides as on the phone, with the times that the phone reported
                      ways 2 20.0 is a walk of 20 seconds: does the memory stay as it is?
                      14 is eleven seconds long: out into space until all stone is forgotten, and then home. Is the planet there again?
                      15 looks around where 62 strokes with 1,900 points are in view. Up to 27 December 2026 that took nine times as long to make
                      16 out into space and home to 400 strokes with 12,000 points. Up to 27 December 2026 the oldest of them were not there
                      ways 13 600.0 are ten minutes of play, in about an hour: walk, turn, zoom, carve, look, out into space, home, again and again. Each minute is counted for itself
  run.py home         "Back to my body" from 30 places, from 10^-200 m above the stone to 10^30 m away and behind the planet, in small and in large steps, and with a tiny stroke. No pictures, a few seconds

Stage 0. The last moving picture of each view is saved as build/test/small/view0.png and so on.

  run.py              small pictures: the four views, and four pretend phones that show if 120 pictures a second would hold
  run.py large [N]    the views as large as on the phone; slower. N: only this one, 0 to 3
  run.py checked      small, while Vulkan's own checker looks for mistakes in how it is used
  run.py newer        small, with the newer lavapipe that the virtual phone brings along
  run.py large 8 9 10 the memory: the three moving parts of the check for 12 seconds each. Does the new stone fit?
  run.py replay [N] [clock]   the moving parts in the size of the phone, with the times that the phone reported in run 3 (docs/11): is it clean, and is there time for it?
                      N: 100 looking around, 200 turning fast, 300 walking fast, plus tenths of a second: 210 is the fast turn after 1 second. clock: 1.0 is the best speed of
                      the chip, 0.45 as slow as in run 3. Without it: it starts at its best and slows down when it has time to spare. Saves the picture, and beside it the right one, as .png
  run.py swift        small, with SwiftShader, which has a compiler of its own. In 0.1.2 one loop was right here and wrong on lavapipe: so all three have to agree
"""
import concurrent.futures
import os
import struct
import subprocess
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'scripts'))
import build


def png(file, width, height, rgba):
    rows = b''.join(b'\0' + b''.join(rgba[(y * width + x) * 4:(y * width + x) * 4 + 3] for x in range(width)) for y in range(height))

    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
    file.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(rows)) + chunk(b'IEND', b''))


def numbers():
    """tests/kosmos_test.cpp, with the checks of the compiler for wrong memory and wrong arithmetic."""
    out = build.BUILD / 'test/numbers'
    out.mkdir(parents=True, exist_ok=True)
    root = Path(__file__).resolve().parent.parent
    subprocess.run(['g++', '-std=c++17', '-g', '-O1', '-fsanitize=address,undefined', '-Wall', '-Wextra', '-Wno-array-bounds', '-Wno-stringop-overflow', '-Wno-stringop-overread', '-I', root / 'native',
                    root / 'tests/kosmos_test.cpp', root / 'native/kosmos.cpp', root / 'native/deep.cpp', '-o', out / 'test'], check=True)
    sys.exit(subprocess.run([out / 'test'], cwd=out, env=dict(os.environ, ASAN_OPTIONS='detect_leaks=0')).returncode)


def main():
    out = build.BUILD / 'test'
    out.mkdir(parents=True, exist_ok=True)
    args = sys.argv[1:]
    if args == ['numbers']:
        numbers()
    endless, ways, home = 'endless' in args, 'ways' in args, 'home' in args
    large = 'large' in args
    replay = 'replay' in args
    only = [int(a) for a in args if a.isdigit()]
    clock = next((a for a in args if '.' in a), '0')                                       # with a point: 0.45 or 1.0
    large = large or replay
    cores = os.cpu_count() or 2
    if home:
        jobs, together = [0], 1
    elif endless or ways:
        jobs, together = only or (list(range(9)) if endless else [*range(8), *range(9, 13), 14, 15, 16]), 1 if large and ways or 'swift' in args else 2 if large else cores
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
        line = ['large' if large else 'small', str(job), *([clock] if replay else [])]
        if endless:
            line = ['endless', str(100 * large), str(job), '0']
        if home:
            line = ['endless', '1', '0', '0']
        if ways:
            line = ['endless', str(100 * large + 10 + job), clock if clock != '0' else '11' if job == 14 else '3', '0']
        done = subprocess.run([program, *line], cwd=out, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        return done.returncode, done.stdout
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(together) as pool:
        for code, said in pool.map(one, jobs):
            print(said)
            bad += code != 0 or 'Validation' in said or 'VUID' in said
    for raw in sorted(out.glob('*.rgba')):
        data = raw.read_bytes()
        if endless or ways or home:                                                         # as the replays below
            width, across = int(raw.stem.split('_')[-1]), {128 * 280 * 4: 128, 512 * 1112 * 4: 512}[len(data)]
            height = min(-(-width * 1112 // 512 // 8) * 8, len(data) // 4 // across)
            png(raw.with_suffix('.png'), width, height, b''.join(data[y * across * 4:(y * across + width) * 4] for y in range(height)))
            continue
        if raw.name.startswith('replay'):                                                   # only a part of the memory is drawn on; the name says how wide it is
            if raw.stem.endswith('_new'):
                width, right = int(raw.stem.split('_')[1]), raw.with_name(raw.name.replace('_new', '_right')).read_bytes()
                height = -(-width * 1112 // 512 // 8) * 8
                both = b''.join(part[y * 2048:y * 2048 + width * 4] for y in range(height) for part in (data, right))
                png(raw.with_name(raw.stem.split('_')[0] + '.png'), 2 * width, height, both)
            continue
        width = {128 * 280 * 4: 128, 512 * 1112 * 4: 512}[len(data)]
        png(raw.with_suffix('.png'), width, len(data) // 4 // width, data)
    print(f'{len(jobs) - bad} of {len(jobs)} right')
    sys.exit(bad != 0)


if __name__ == '__main__':
    main()
