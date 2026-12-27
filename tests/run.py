#!/usr/bin/env python3
"""Runs the tests on this computer, on a graphics chip made of software (lavapipe). It shows whether the pictures are right and how much work they are,
not how fast they are. The last moving picture of each view is saved as build/test/small/view0.png and so on.

  run.py              small pictures: the four views, four pretend phones that show if 120 pictures a second would hold, and all of `zoom` and `far`
  run.py zoom         only the endless zoom, down to 10^-1100 m and out to 10^30 m, and carving, adding, closing and opening again: is it the same picture?
  run.py far          only the numbers of native/far.cpp and the file, without a graphics chip
  run.py large [N]    the views as large as on the phone; slower. N: only this one, 0 to 3
  run.py checked      small, while Vulkan's own checker looks for mistakes in how it is used
  run.py newer        small, with the newer lavapipe that the virtual phone brings along
  run.py large 8 9 10 the memory: the three moving parts of the check for 12 seconds each. Does the new stone fit?
  run.py replay [N] [clock]   the moving parts in the size of the phone, with the times that the phone reported in run 3 (docs/11): is it clean, and is there time for it?
                      N: 100 looking around, 200 turning fast, 300 walking fast, 400 on foot, 500 jogging, 600 in a sprint, 700 standing still, 800 carving,
                      plus tenths of a second: 210 is the fast turn after 1 second. clock: 1.0 is the best speed of
                      the chip, 0.45 as slow as in run 3. Without it: it starts at its best and slows down when it has time to spare. Saves the picture, and beside it the right one, as .png
  run.py swift        small, with SwiftShader (add `zoom` for the zoom), which has a compiler of its own. In 0.1.2 one loop was right here and wrong on lavapipe: so all three have to agree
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


# The zoom at single places, so that they can run side by side: the job of src/pc.goose and the logarithm (2) of the place in metres
IN = [-0.5, -32.5, -48.5, -128.5, -400.5, -1200.5, -1900.5, -2496.5, -3664.5]
OUT = [-3600, -1000, -5, 11, 27, 59, 1000]                                                # 1000: from the very deepest place up to space in one go
HAND = [1, -60, -1200]                                                                    # 1: where one stands at first
DIVE = [-60, -500, -1245, -3600]                                                          # deep down in what a hand has carved, with new strokes on the way
ZOOM = [(11, p) for p in IN] + [(12, p) for p in OUT] + [(13, p) for p in HAND] + [(15, p) for p in DIVE]


def far():
    program = build.BUILD / 'test/far.program'
    build.run(['g++', '-std=c++17', '-O2', '-Wall', '-fno-exceptions', '-fno-rtti', '-ffp-contract=off', '-o', program, build.ROOT / 'tests/far.cpp'], 'tests/far.cpp')
    return program


def main():
    out = build.BUILD / 'test'
    out.mkdir(parents=True, exist_ok=True)
    args = sys.argv[1:]
    large = 'large' in args
    replay = 'replay' in args
    only = [(int(a),) for a in args if a.isdigit()]
    clock = next((a for a in args if '.' in a), '0')                                       # with a point: 0.45 or 1.0
    large = large or replay
    cores = os.cpu_count() or 2
    jobs = only or ([(n,) for n in (120, 210, 315, 410, 510, 610, 830)] if replay else ZOOM if 'zoom' in args else [('far',)] if 'far' in args else [(n,) for n in range(4 if large else 8)])
    if not args:
        jobs += [('far',), *ZOOM]
    together = 2 if large and not replay else cores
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
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        numbers = pool.submit(far) if ('far',) in jobs else None
        program = build.pc() if jobs != [('far',)] else None
        numbers = numbers and numbers.result()
    out = out / ('-'.join(a for a in args if a.isalpha()) or 'small')                 # so that several can run side by side
    out.mkdir(exist_ok=True)

    def one(job):
        command = [numbers] if job == ('far',) else [program, 'large' if large else 'small', *map(str, job), *([clock] if replay else [])]
        done = subprocess.run(command, cwd=out, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        return done.returncode, done.stdout
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(together) as pool:
        for code, said in pool.map(one, jobs):
            print(said)
            bad += code != 0 or 'Validation' in said or 'VUID' in said
    for raw in sorted(out.glob('*.rgba')):
        data = raw.read_bytes()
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
