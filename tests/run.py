#!/usr/bin/env python3
"""Runs the tests of the stone on this computer, on a graphics chip made of software (lavapipe). It shows whether the pictures are right and how much work they are,
not how fast they are. The pictures are saved in build/test/small/ and so on: view0.png is the last moving picture of the first view.

  run.py              small pictures: the four views, and four pretend phones that show if 120 pictures a second would hold
  run.py large [N]    the views as large as on the phone; slower. N: only this one, 0 to 3
  run.py checked      small, while Vulkan's own checker looks for mistakes in how it is used
  run.py newer        small, with the newer lavapipe that the virtual phone brings along
  run.py large 8 9 10 the memory: the three moving parts of the check for 12 seconds each. Does the new stone fit?
  run.py replay [N] [clock]   the moving parts in the size of the phone, with the times that the phone reported in run 3 (docs/11): is it clean, and is there time for it?
                      N: 100 looking around, 200 turning fast, 300 walking fast, plus tenths of a second: 210 is the fast turn after 1 second. clock: 1.0 is the best speed of
                      the chip, 0.45 as slow as in run 3. Without it: it starts at its best and slows down when it has time to spare. Saves the picture, and beside it the right one, as .png
  run.py zoom         Stage 1: the zoom, from the ground down to 10^-1177 m and out to 10^27 m. On the way, each picture is compared with one that is worked out from zero (3 minutes)
  run.py hand         Stage 1: carving and adding, at three sizes. The stone after it must be the same as stone that is made anew
  run.py felt         Stage 1: four strokes at each of four sizes. The processor works out from the rule and the strokes alone, without a tree, what each pixel must see: while the
                      hand moves, half a second later, and with a new tree
  run.py play         Stage 1: a person plays: walks, zooms, carves, adds, goes to space and home, closes the kosmos and opens it again
  run.py minutes [N] [cool|hot] [large]   Stage 1: N minutes of play (10), each picture with what it would cost on the phone. The chip gets hot and loses a third of its speed on
                      the way. cool: it does not. hot: it is hot from the start. Does 120 hold? One minute of play takes about half a minute, in the size of the phone (large) about ten
  run.py again        Stage 1: the same program shows a kosmos, then the bare stone of the check, then the kosmos again: is anything left over? "Home" in the middle of a stroke. And 400
                      strokes in one place
  run.py watched      Stage 1: play and hand again, in a program that stops at the first read or write beside its memory
  run.py bounds [zoom|hand|felt|play|again]   Vulkan's checker looks at each read and write of the programs for the graphics chip: is it inside the memory? Alone: a part of everything
  run.py exact        Stage 1: the parts in C++ alone: the long numbers of the zoom against a slow and exact way, the kosmos file with damaged files and a full disk
  run.py swift        small, with SwiftShader, which has a compiler of its own. In 0.1.2 one loop was right here and wrong on lavapipe: so all three have to agree
"""
import concurrent.futures
import os
import shutil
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


def exact(out):
    """The tests in C++: they need no graphics chip."""
    root = Path(__file__).resolve().parent.parent
    folder = out / 'exact'
    shutil.rmtree(folder, ignore_errors=True)
    (folder / 'files').mkdir(parents=True)
    build_line = ['c++', '-std=c++17', '-I', root / 'native']
    checks = ['-O1', '-g', '-fsanitize=address,undefined']                                       # these look for reads and writes beside the memory
    subprocess.run([*build_line, '-O2', root / 'tests/deep.cpp', '-o', folder / 'deep', '-lpthread'], check=True)
    subprocess.run([*build_line, *checks, root / 'native/deep.cpp', root / 'native/kosmos.cpp', root / 'tests/file.cpp', '-o', folder / 'file', '-lpthread'], check=True)
    subprocess.run([*build_line, '-O2', root / 'native/deep.cpp', root / 'tests/many.cpp', '-o', folder / 'many', '-lpthread'], check=True)
    jobs = [['many'], ['deep', '700', '0'], ['deep', '300', '50'], ['deep', '100', '9'], ['deep', '400', '20', '5'], ['deep', '900', '100', '3'], ['deep', '1500', '200', '2'], ['file', folder / 'files']]
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 2) as pool:
        done = list(pool.map(lambda job: subprocess.run([folder / job[0], *job[1:]], capture_output=True, text=True), jobs))
    for one in done:
        print(one.stdout[-1500:] + one.stderr[-3000:])
    print(f'{sum(one.returncode == 0 for one in done)} of {len(done)} right')
    sys.exit(any(one.returncode for one in done))


STAGE_1 = {'zoom': [1035, 1250, 3000, 5024, 6100, 6590, 6660, 7300, 8500, 9900], 'hand': [2002, 2014, 2060], 'felt': [30000, 30200, 30500, 30700], 'play': [4000], 'again': [40000, 40400], 'watched': [4000, 2002, 1035, 1], 'bounds': [5, 7, 2002, 1035, 4000, 40000]}
BOUNDS = """khronos_validation.validate_gpu_based = GPU_BASED_GPU_ASSISTED
khronos_validation.report_flags = error,warn
khronos_validation.debug_action = VK_DBG_LAYER_ACTION_LOG_MSG
khronos_validation.log_filename = stdout
khronos_validation.enable_message_limit = true
khronos_validation.duplicate_message_limit = 3
"""


def main():
    out = build.BUILD / 'test'
    out.mkdir(parents=True, exist_ok=True)
    args = sys.argv[1:]
    if 'exact' in args:
        exact(out)
    large = 'large' in args
    replay = 'replay' in args
    only = [int(a) for a in args if a.isdigit()]
    clock = next((a for a in args if '.' in a), '0')                                       # with a point: 0.45 or 1.0
    minutes = 'minutes' in args
    stage_1 = next((a for a in sorted(args, key=lambda a: a == 'bounds') if a in STAGE_1), None)
    large = large or replay
    cores = os.cpu_count() or 2
    jobs, together = only or STAGE_1.get(stage_1) or ([120, 210, 315] if replay else list(range(4 if large else 8))), cores if replay else 2 if large else cores
    if minutes:
        jobs, together = [(21000 if 'cool' in args else 22000 if 'hot' in args else 20000) + (only[0] if only else 10)], 1
    if 'bounds' in args:
        together = 1                                                                       # each picture takes many times as long
    driver = build.part('lavapipe') / 'usr'
    env = dict(os.environ, LD_LIBRARY_PATH=f'{driver}/lib/x86_64-linux-gnu', VK_DRIVER_FILES=f'{driver}/share/vulkan/icd.d/lvp_icd.json', VK_LAYER_PATH=f'{driver}/share/vulkan/explicit_layer.d',
               XDG_RUNTIME_DIR=str(out), MESA_SHADER_CACHE_DIR=str(out / 'cache'), LP_NUM_THREADS=str(max(cores // together, 1)))
    if 'newer' in args or 'swift' in args:
        folder = build.part('emulator') / 'lib64/vulkan'
        env['VK_DRIVER_FILES'] = str(folder / ('lvp_icd.json' if 'newer' in args else 'vk_swiftshader_icd.json'))
        env['LD_LIBRARY_PATH'] = f'{folder}:{env["LD_LIBRARY_PATH"]}'
        env['MESA_SHADER_CACHE_DIR'] = str(out / 'cache-newer')
    if 'bounds' in args:
        (out / 'bounds.txt').write_text(BOUNDS)
        env['VK_LAYER_SETTINGS_PATH'] = str(out / 'bounds.txt')
    if 'checked' in args or 'bounds' in args:
        env['VK_LOADER_LAYERS_ENABLE'] = env['VK_INSTANCE_LAYERS'] = 'VK_LAYER_KHRONOS_validation'
    if 'watched' in args:
        env['ASAN_OPTIONS'] = 'detect_leaks=0'
    program = build.pc('watched' in args, 'bounds' in args)
    out = out / ('-'.join(a for a in args if a.isalpha()) or 'small')                 # so that several can run side by side
    if stage_1 or minutes:
        shutil.rmtree(out, ignore_errors=True)                                              # a kosmos from the last time would be opened again
    out.mkdir(exist_ok=True)

    def one(job):
        place = out
        if stage_1:                                                                         # each one has pictures of the same names
            place = out / str(job)
            place.mkdir()
        done = subprocess.run([program, 'large' if large else 'small', str(job), *([clock] if replay else [])], cwd=place, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace')
        return done.returncode, done.stdout
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(together) as pool:
        for code, said in pool.map(one, jobs):
            print(said, flush=True)
            if code < 0:
                print(f'  WRONG: it was ended by signal {-code}', flush=True)
            bad += code != 0 or 'Validation' in said or 'VUID' in said or 'runtime error' in said
    for raw in sorted(out.glob('**/*.rgba')):
        data = raw.read_bytes()
        if raw.name.startswith('endure'):                                                   # like the replays, a part of the memory; the name says how wide it is
            width, (most, high) = int(raw.stem.split('_')[1]), {128 * 280 * 4: (128, 280), 512 * 1112 * 4: (512, 1112)}[len(data)]
            height = -(-width * high // most // 8) * 8
            png(raw.with_suffix('.png'), width, height, b''.join(data[y * most * 4:(y * most + width) * 4] for y in range(height)))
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
