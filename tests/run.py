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
  run.py journey [N] [seconds.]   Stage 1: a made-up hand plays with the endless stone, on a made-up phone. 0 zooms in, 1 zooms out, 2 carves, adds, zooms, saves and opens again, 3 only stands,
                      4 looks at places far down, 5 at places far out, 6 opens a new kosmos as the app does (the seconds say which one), 7 plays for long: 600.0 is ten minutes, 71 to 79 play only one of them, 8 races close over the ground on a warm phone, 9 goes out on one that is far too slow (16.0). Its pictures are half as wide as those of the phone; `large`: as wide, `tiny`: a quarter, and seconds with a point: 20.0. Saves pictures as j0_000.png and so on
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


def patches(rgba, room, width, height):
    """How bright the picture is in each of 40 x 80 patches, 0 to 255, from nine places in each. Tiny pictures have 20 x 40: a patch of two pixels would only show the grain of the stone."""
    wide = 20 if room == 128 else 40
    high = 2 * wide
    def at(x, y):
        i = (y * room + x) * 4
        return (rgba[i] + rgba[i + 1] + rgba[i + 2]) / 3
    return [sum(at(int((a + (i + 0.5) / 3) * width / wide), int((b + (j + 0.5) / 3) * height / high)) for i in range(3) for j in range(3)) / 9 for b in range(high) for a in range(wide)]


FIRST = (('j2_05', 'j2_06'), ('j6_000', 'j6_002'))                                          # the very first picture of a kosmos, and the same view a moment later


def main():
    out = build.BUILD / 'test'
    out.mkdir(parents=True, exist_ok=True)
    args = sys.argv[1:]
    large = 'large' in args
    replay = 'replay' in args
    only = [int(a) for a in args if a.isdigit()]
    clock = next((a for a in args if '.' in a), '0')                                       # with a point: 0.45 or 1.0
    large = large or replay
    journey = 'journey' in args
    cores = os.cpu_count() or 2
    jobs, together = only or ([120, 210, 315] if replay else [0, 1, 2, 3] if journey else list(range(4 if large else 8))), cores if replay else 2 if large else cores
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
    program = build.BUILD / 'pc/check' if os.environ.get('READY') else build.pc()          # READY: it was built a moment ago, and several run at the same time
    out = out / (('-'.join(a for a in args if a.isalpha()) or 'small') + os.environ.get('TRIAL', ''))                 # so that several can run side by side
    out.mkdir(exist_ok=True)

    def one(job):
        kind = ('journey_large' if large else 'journey_tiny' if 'tiny' in args else 'journey') if journey else 'large' if large else 'small'
        done = subprocess.run([program, kind, str(job), *([clock] if replay or journey and clock != '0' else [])], cwd=out, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        return done.returncode, done.stdout
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(together) as pool:
        for code, said in pool.map(one, jobs):
            print(said)
            bad += code != 0 or 'Validation' in said or 'VUID' in said
    light = {}
    for raw in sorted(out.glob('*.rgba')):
        data = raw.read_bytes()
        if raw.name.startswith('replay'):                                                   # only a part of the memory is drawn on; the name says how wide it is
            if raw.stem.endswith('_new'):
                width, right = int(raw.stem.split('_')[1]), raw.with_name(raw.name.replace('_new', '_right')).read_bytes()
                height = -(-width * 1112 // 512 // 8) * 8
                both = b''.join(part[y * 2048:y * 2048 + width * 4] for y in range(height) for part in (data, right))
                png(raw.with_name(raw.stem.split('_')[0] + '.png'), 2 * width, height, both)
            continue
        if journey:                                                                         # drawn as wide as the picture was at that time
            width, room = int(raw.stem.split('_')[-1]), {512 * 1112: 512, 256 * 560: 256, 128 * 280: 128}[len(data) // 4]
            height = -(-width * {512: 1112, 256: 560, 128: 280}[room] // room // 8) * 8
            png(raw.with_name(raw.stem.rsplit('_', 1)[0] + '.png'), width, height, b''.join(data[y * room * 4:(y * room + width) * 4] for y in range(height)))
            if any(raw.stem.rsplit('_', 1)[0] in pair for pair in FIRST):
                light[raw.stem.rsplit('_', 1)[0]] = patches(data, room, width, height)
            raw.unlink()
            continue
        width = {128 * 280 * 4: 128, 512 * 1112 * 4: 512}[len(data)]
        png(raw.with_suffix('.png'), width, len(data) // 4 // width, data)
    for first, later in FIRST:
        if first in light and later in light:
            off = 100 * sum(abs(a - b) > 20 for a, b in zip(light[first], light[later])) / len(light[first])
            print(f'the light of the very first picture is wrong in {off:.1f} % of the patches', '' if off < 5 else '  WRONG: a person would see it')
            bad += off >= 5
    print(f'{len(jobs) - bad} of {len(jobs)} right')
    sys.exit(bad != 0)


if __name__ == '__main__':
    main()
