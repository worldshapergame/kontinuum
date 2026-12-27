#!/usr/bin/env python3
"""Runs the ray tests on this computer, on a graphics chip made of software (lavapipe). It shows whether the pictures are right and how much work they are,
not how fast they are. The last moving picture of each view is saved as build/test/small/view0.png and so on.

  run.py              small pictures: the four views, and four pretend phones that show if 120 pictures a second would hold
  run.py large [N]    the views as large as on the phone; slower. N: only this one, 0 to 3
  run.py checked      small, while Vulkan's own checker looks for mistakes in how it is used
  run.py newer        small, with the newer lavapipe that the virtual phone brings along
  run.py large 8 9 10 the memory: the three moving parts of the check for 12 seconds each. Does the new stone fit?
  run.py replay [N] [clock]   the moving parts in the size of the phone, with the times that the phone reported in run 3 (docs/11): is it clean, and is there time for it?
                      N: 100 looking around, 200 turning fast, 300 walking fast, plus tenths of a second: 210 is the fast turn after 1 second. clock: 1.0 is the best speed of
                      the chip, 0.45 as slow as in run 3. Without it: it starts at its best and slows down when it has time to spare. Saves the picture, and beside it the right one, as .png
  run.py kosmos       Stage 1, the endless stone, small: the file and the exact places (tests/kosmos.cpp), pictures from the ground to space and down to the smallest things, zooming in and out,
                      carving. Every picture is compared with an exact ray of the processor. `newer`, `swift` and `checked` work here, too
  run.py kosmos replay [N] [clock]   the endless stone as on the phone: `hold` decides, and the prices of the phone say how long that takes. 1200 looking around, 1300 turning fast, 1400 walking
                      5 m/s, 1500 0.9 m/s, 1600 two fingers zoom in, 1700 out, 1800 carving, 1900 standing still from nothing, plus tenths of a second. clock: 0.65 is a hot chip. Pictures as above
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


KOSMOS = [1001, 1004, 1003, 1002, 1009, 1007, 1010, 1012, 1015, 1022, 1025, 1028, 1035, 1050]          # the long ones first
KOSMOS_REPLAY = [1205, 1305, 1405, 1505, 1605, 1707, 1815, 1905]


def exact(out):
    """The part without a graphics chip (tests/kosmos.cpp)."""
    folder = out / 'exact'
    folder.mkdir(exist_ok=True)
    native = build.ROOT / 'native'
    subprocess.run(['c++', '-std=c++20', '-O2', '-ffp-contract=off', '-Wall', '-Wextra', '-Werror', '-o', folder / 'exact', build.ROOT / 'tests/kosmos.cpp', native / 'kosmos.cpp', native / 'file.cpp', '-lpthread'], check=True)
    done = subprocess.run([folder / 'exact'], cwd=folder, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
    return done.returncode, done.stdout


def main():
    out = build.BUILD / 'test'
    out.mkdir(parents=True, exist_ok=True)
    args = sys.argv[1:]
    large = 'large' in args
    replay = 'replay' in args
    only = [int(a) for a in args if a.isdigit()]
    clock = next((a for a in args if '.' in a), '0')                                       # with a point: 0.45 or 1.0
    large = large or replay
    cores = os.cpu_count() or 2
    kosmos = 'kosmos' in args or any(j >= 1000 for j in only)
    jobs, together = only or (KOSMOS_REPLAY if replay else [0] + KOSMOS) if kosmos else only or ([120, 210, 315] if replay else list(range(4 if large else 8))), cores if replay or kosmos else 2 if large else cores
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
        if kosmos and job < 1000:
            return exact(out)
        speed = float(clock) if replay and 0 < float(clock) < 1 else 0
        fine = [clock] if replay and not kosmos else [str((2 if replay or job == 1003 else 1) + speed)] if kosmos else []
        done = subprocess.run([program, 'large' if large else 'small', str(job), *fine], cwd=out, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        return done.returncode, done.stdout
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(together) as pool:
        for code, said in pool.map(one, jobs):
            print(said, flush=True)
            bad += code != 0 or 'Validation' in said or 'VUID' in said
    for raw in sorted(out.glob('*.rgba')):
        data = raw.read_bytes()
        if raw.name.startswith('replay'):                                                   # only a part of the memory is drawn on; the name says how wide it is
            row = {256 * 560 * 4: 256}.get(len(data), 512)
            if raw.stem.endswith('_new'):
                width, right = int(raw.stem.split('_')[1]), raw.with_name(raw.name.replace('_new', '_right')).read_bytes()
                height = -(-width * (len(data) // 4 // row) // row // 8) * 8
                both = b''.join(part[y * row * 4:y * row * 4 + width * 4] for y in range(height) for part in (data, right))
                png(raw.with_name(raw.stem.split('_')[0] + '.png'), 2 * width, height, both)
            continue
        width = {128 * 280 * 4: 128, 256 * 560 * 4: 256, 512 * 1112 * 4: 512}[len(data)]
        png(raw.with_suffix('.png'), width, len(data) // 4 // width, data)
    print(f'{len(jobs) - bad} of {len(jobs)} right')
    sys.exit(bad != 0)


if __name__ == '__main__':
    main()
