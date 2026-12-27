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
Stage 1 (src/stone_check.goose, native/pc.c). Each takes about a minute; `newer`, `swift` and `checked` work here, too:
  run.py numbers      the endless places, the waves of the ground, strokes and the kosmos file (tests/deep_test.cpp), without a graphics chip
  run.py stone [N]    the stone from six heights, 0.1 mm to 1500 km, against a picture in which every pixel has its own rays
  run.py play [N ...] a made-up hand walks, zooms, carves ...: is it clean, and would it be in time on the phone? N: 1000 x the scene + seconds. With `large` in the size of the phone
  run.py game         the game itself: carves, zooms in and out, closes, opens again. Is everything still there?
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


PLAYS = (1, 1002, 2002, 3002, 4004, 5004, 6004, 7003, 8003, 9002, 10003, 12001, 13006)        # standing, looking around, jogging, sprinting, zooming in, out, in and out, carving, adding, very deep, home, the sun, a hole


def numbers(out):
    program = out / 'numbers'
    build.run(['c++', '-std=c++17', '-O2', '-fno-exceptions', '-fno-rtti', '-I', build.ROOT / 'native', '-o', program, build.ROOT / 'native/deep.cpp', build.ROOT / 'tests/deep_test.cpp'], 'the test of the numbers')
    return subprocess.run([program]).returncode


def play_game(program, out, env):
    """The owner's test of Stage 1, as far as a computer can do it."""
    for old in (out / 'kosmos').glob('test*'):
        old.unlink()
    first = ['wait 4', 'carve 0.35 0.6 0.6 0.55 1', 'add 0.3 0.75 0.7 0.8 1', 'wait 1', 'shot game-1-made.rgba', 'stick 0 0 4', 'until -6 30', 'stick 0 0 0', 'wait 1', 'carve 0.3 0.6 0.7 0.6 1', 'wait 1',
             'shot game-2-deep.rgba', 'say']
    then = ['wait 4', 'say', 'shot game-3-again.rgba', 'home', 'wait 6', 'shot game-4-home.rgba', 'stick 0 0 8', 'until 33.5 20', 'stick 0 0 0', 'wait 2', 'shot game-5-planet.rgba', 'say', 'report']
    said, code = '', 0
    for hands in (first, then):
        done = subprocess.run([program, 'kosmos', 'test', *hands], cwd=out, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        said, code = said + done.stdout, code or done.returncode
    size = (out / 'kosmos/test.kosmos').stat().st_size
    states = [line for line in said.splitlines() if line.startswith('clear 2^')]            # the end of the first game, the start of the second, and more
    first_end, second_start = states[1], states[2]
    if size > 1000 or not all(' 3 strokes,' in line for line in states) or first_end.split(',')[0] != second_start.split(',')[0]:
        said += 'WRONG: the kosmos is not the same after it was opened again\n'
    return code, f'{said}the file: {size} bytes'


def main():
    out = build.BUILD / 'test'
    out.mkdir(parents=True, exist_ok=True)
    args = sys.argv[1:]
    large = 'large' in args
    replay = 'replay' in args
    stone, play, game = ('stone' in args), ('play' in args), ('game' in args)
    if 'numbers' in args:
        sys.exit(numbers(out))
    only = [int(a) for a in args if a.isdigit()]
    clock = next((a for a in args if '.' in a), '0')                                       # with a point: 0.45 or 1.0
    large = large or replay
    cores = os.cpu_count() or 2
    jobs, together = only or ([120, 210, 315] if replay else list(range(4 if large else 8))), cores if replay else 2 if large else cores
    if stone:
        jobs, together = [10000 + n for n in only or range(6)], 3
    if play:
        jobs, together = [20000 + n for n in only or PLAYS], 1 if large else cores
    if game:
        jobs, together = [0], 1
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
        if game:
            return play_game(program, out, env)
        done = subprocess.run([program, 'large' if large else 'small', str(job), *([clock] if replay or play else [])], cwd=out, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        return done.returncode, done.stdout
    if play:
        clock = clock if clock != '0' else '1'
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(together) as pool:
        for code, said in pool.map(one, jobs):
            print(said)
            bad += code != 0 or 'Validation' in said or 'VUID' in said or 'WRONG' in said
    for raw in sorted(out.glob('*.rgba')):
        data = raw.read_bytes()
        if raw.name.startswith('replay'):                                                   # only a part of the memory is drawn on; the name says how wide it is
            if raw.stem.endswith('_new'):
                width, right = int(raw.stem.split('_')[1]), raw.with_name(raw.name.replace('_new', '_right')).read_bytes()
                height = -(-width * 1112 // 512 // 8) * 8
                both = b''.join(part[y * 2048:y * 2048 + width * 4] for y in range(height) for part in (data, right))
                png(raw.with_name(raw.stem.split('_')[0] + '.png'), 2 * width, height, both)
            continue
        width = {128 * 280 * 4: 128, 512 * 1112 * 4: 512, 240 * 520 * 4: 240}[len(data)]
        png(raw.with_suffix('.png'), width, len(data) // 4 // width, data)
    print(f'{len(jobs) - bad} of {len(jobs)} right')
    sys.exit(bad != 0)


if __name__ == '__main__':
    main()
