#!/usr/bin/env python3
"""Runs the ray tests of Stage 0 on this computer, on a graphics chip made of software (lavapipe). It shows whether the pictures are right, not how fast they are.
The pictures are saved as build/test/view0.png and so on.

  run.py              small pictures, all views
  run.py large [N]    as large as on the phone; slow. N: only this view, 0 to 3
  run.py checked      small, while Vulkan's own checker looks for mistakes in how it is used
"""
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


def main():
    out = build.BUILD / 'test'
    out.mkdir(parents=True, exist_ok=True)
    driver = build.part('lavapipe') / 'usr'
    env = dict(os.environ, LD_LIBRARY_PATH=f'{driver}/lib/x86_64-linux-gnu', VK_DRIVER_FILES=f'{driver}/share/vulkan/icd.d/lvp_icd.json', VK_LAYER_PATH=f'{driver}/share/vulkan/explicit_layer.d',
               XDG_RUNTIME_DIR=str(out), MESA_SHADER_CACHE_DIR=str(out / 'cache'))
    if 'checked' in sys.argv:
        env['VK_LOADER_LAYERS_ENABLE'] = env['VK_INSTANCE_LAYERS'] = 'VK_LAYER_KHRONOS_validation'
    done = subprocess.run([build.pc(), *(a for a in sys.argv[1:] if a != 'checked')], cwd=out, env=env)
    for raw in sorted(out.glob('*.rgba')):
        data = raw.read_bytes()
        width = {128 * 280 * 4: 128, 512 * 1112 * 4: 512}[len(data)]
        png(raw.with_suffix('.png'), width, len(data) // 4 // width, data)
    sys.exit(done.returncode)


if __name__ == '__main__':
    main()
