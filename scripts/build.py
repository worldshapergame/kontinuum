#!/usr/bin/env python3
"""Builds Kontinuum: the endless stone (Stage 1), and the walk mode and the check of the phone from Stage 0. Everything it needs is fetched in fixed versions (tools/pins.json).

  build.py              the app for the phone: build/kontinuum-check.apk
  build.py emulator     the same app for the virtual phone of a PC (x86-64): build/kontinuum-check-emulator.apk
  build.py pc           the tests without a phone, for Linux: build/pc/check. tests/run.py starts them

Needs Linux on x86-64 with Python 3 and 3 GB in the temporary folder. Nothing else has to be installed.
"""
import concurrent.futures
import hashlib
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fetch_toolchain
import key

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / 'build'
PACKAGE, LEAST, TARGET = 'com.brainiac.kontinuum', 29, 36
CPU = {'arm64-v8a': 'aarch64', 'x86_64': 'x86_64'}
CPP, CPP_NEEDS = ('deep', 'kosmos'), ('deep.h', 'deep_seen.inc', 'places.h', 'gpu.h')            # native/*.cpp, and what they include
SHADERS = {                                    # name in the app: file and switches
    'trace_zero': ('trace.comp', 'WAY=1'), 'trace_zero_ask': ('trace.comp', 'WAY=1', 'ASKS'), 'trace_zero_tell': ('trace.comp', 'WAY=1', 'TELL'), 'trace_right': ('trace.comp', 'WAY=1', 'EDITS'),
    'first': ('grow.comp', 'FIRST'), 'trace_last': ('trace.comp', 'WAY=2'), 'trace_last_tell': ('trace.comp', 'WAY=2', 'TELL'),
    'ray': ('ray.comp', 'ASKS'), 'ray_tell': ('ray.comp', 'ASKS', 'TELL'), 'ray_edits': ('ray.comp', 'ASKS', 'EDITS'), 'ray_edits_tell': ('ray.comp', 'ASKS', 'EDITS', 'TELL'), 'thick': ('thick.comp',), 'thick_tell': ('thick.comp', 'TELL'), 'sun': ('sun.comp', 'ASKS'), 'sun_tell': ('sun.comp', 'ASKS', 'TELL'), 'scout': ('scout.comp', 'ASKS'), 'scout_tell': ('scout.comp', 'ASKS', 'TELL'),
    **{n: (f'{n}.comp',) for n in ('carry', 'make', 'chain', 'cut', 'grow', 'glow', 'bounce', 'plan', 'move', 'settle', 'fill', 'shade', 'compare')},
    **{f'speed_{k}': ('speed.comp', f'KIND={k}') for k in range(5)},
    **{n: (n,) for n in ('full.vert', 'final.frag', 'pattern.frag')},
}


class Failed(Exception):
    """A step did not work. The text is for people."""


def run(command, what='', **options):
    done = subprocess.run([str(c) for c in command], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace', **options)
    if done.returncode:
        raise Failed(f'{what or Path(str(command[0])).name}: exit code {done.returncode}\n{done.stdout}')
    return done.stdout


def files_in(folder):
    return sorted(f for f in folder.rglob('*') if f.is_file() and '__pycache__' not in f.parts)


def part(name):
    return fetch_toolchain.path(name)


def many(jobs):
    """Runs functions at the same time and hands on the first problem."""
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 2) as pool:
        return [job.result() for job in [pool.submit(*j) for j in jobs]]


# ── Shaders and Goose ───────────────────────────────────────────────────────────────────

def shaders(plain=False):
    """build/gen/shaders.inc: every shader, compiled, as numbers for native/gpu.c. plain: nothing is made faster, in build/gen-plain."""
    gen, glslc = BUILD / ('gen-plain' if plain else 'gen'), part('ndk') / 'shader-tools/linux-x86_64/glslc'
    gen.mkdir(parents=True, exist_ok=True)

    def one(name, file, *switches):
        run([glslc, '--target-env=vulkan1.1', '-O0' if plain else '-O', '-Werror', '-I', ROOT / 'shaders', *(f'-D{s}' for s in switches), ROOT / 'shaders' / file, '-o', gen / f'{name}.spv'], f'shader {name}')
    many([(one, name, *how) for name, how in SHADERS.items()])
    text = ''
    for i, name in enumerate(SHADERS):
        data = (gen / f'{name}.spv').read_bytes()
        words = [int.from_bytes(data[k:k + 4], 'little') for k in range(0, len(data), 4)]
        text += f'static const uint32_t shader_{i}[] = {{{",".join(f"0x{w:x}" for w in words)}}};\n'
    text += 'static const Shader SHADERS[] = {' + ', '.join(f'{{ "{n}", shader_{i}, sizeof shader_{i} }}' for i, n in enumerate(SHADERS)) + '};\n'
    (gen / 'shaders.inc').write_text(text)


def goose(root, name):
    """build/gen/<name>.c and .h from a Goose program."""
    gen = BUILD / 'gen'
    gen.mkdir(parents=True, exist_ok=True)
    said = run([fetch_toolchain.goose(), '--standalone', '--stack-reserve', '256M', '--color', 'never', '--header', gen / f'{name}.h', '-o', gen / f'{name}.c', root], 'Goose')
    if said.strip():
        print(said)
    return gen / f'{name}.c'


# ── Without a phone ─────────────────────────────────────────────────────────────────────

def pc(watched=False, plain=False):
    """watched: the program stops at the first read or write beside its memory. Slower, for tests. plain: with shaders as they are written, for Vulkan's checker of their reads and writes. It puts
    code of its own into them, and in shaders that were made faster that broke a loop of cut.comp: its counter never grew, and the test never ended."""
    shaders(plain)
    code = goose(ROOT / 'src/pc.goose', 'check_pc')
    out = BUILD / ('pc-watched' if watched else 'pc-plain' if plain else 'pc')
    how = ['-O1', '-g', '-fsanitize=address,undefined', '-fno-sanitize=alignment'] if watched else ['-O2']
    out.mkdir(parents=True, exist_ok=True)
    include = [*(['-I', BUILD / 'gen-plain'] if plain else []), '-I', BUILD / 'gen', '-I', part('vulkan-headers') / 'include', '-I', ROOT / 'native']
    cpp = [compiled(out / f'{name}.o', ['c++', '-std=c++17', *how, '-fno-exceptions', '-fno-rtti', '-Wall', '-Wextra', '-Werror', '-I', ROOT / 'native', '-c', ROOT / f'native/{name}.cpp'],
                    [ROOT / f'native/{f}' for f in (f'{name}.cpp', *CPP_NEEDS)]) for name in CPP]
    run(['cc', '-std=gnu11', *how, '-w', *include, '-o', out / 'check', ROOT / 'native/pc.c', ROOT / 'native/gpu.c', ROOT / 'native/play.c', code, *cpp, *(['-lstdc++'] if watched else []), '-ldl', '-lm', '-lpthread'], 'the tests')
    return out / 'check'


# ── The libraries of the app ────────────────────────────────────────────────────────────

def compiled(target, command, inputs):
    """Runs a compiler only when its command or one of the files changed since the last time."""
    text = '\n'.join(map(str, command)) + ''.join(f'{f} {hashlib.sha256(Path(f).read_bytes()).hexdigest()}\n' for f in inputs)
    mark, now = target.with_name(target.name + '.made'), hashlib.sha256(text.encode()).hexdigest()
    if not (target.exists() and mark.exists() and mark.read_text() == now):
        target.parent.mkdir(parents=True, exist_ok=True)
        run([*command, '-o', target], f'building {target.name}')
        mark.write_text(now)
    return target


def maker_parts():
    """What the build files of Goose and TinyCC would write: build/gen/maker/."""
    source, gen = part('goose-source'), BUILD / 'gen/maker'
    tcc = source / 'third_party/tinycc'
    gen.mkdir(parents=True, exist_ok=True)
    never = re.compile(r'gs_(os_\w+|exit|raise_main_stack|stack_stats|dl_bind|hardware_threads|thread_\w+|free_msg|q\w+|trim_memory)')
    names = [m.group(1) for name in ('runtime.h', 'runtime_ext.h') for row in (source / 'src/runtime' / name).read_text().splitlines()
             if row.startswith('GS_API ') and (m := re.search(r'(gs_\w+)\(', row))]
    (gen / 'jit_symbols.inc').write_text(''.join(f'GS_JIT_SYMBOL({n})\n' for n in names if not never.fullmatch(n)))
    (gen / 'config.h').write_text(f'#define TCC_VERSION "{(tcc / "VERSION").read_text().strip()}"\n#define CONFIG_TCC_PREDEFS 1\n#define CONFIG_TCC_BACKTRACE 0\n'
                                  '#define CONFIG_TCC_BCHECK 0\n#define CONFIG_TCC_SYSINCLUDEPATHS ""\n#define CONFIG_TCC_CRTPREFIX ""\n#define CONFIG_TCC_LIBPATHS ""\n')
    run(['cc', '-w', '-DC2STR', tcc / 'conftest.c', '-o', gen / 'c2str'], 'c2str')
    run([gen / 'c2str', tcc / 'include/tccdefs.h', gen / 'tccdefs_.h'], 'c2str')
    return gen


def libraries(abi):
    """{name: file} for lib/<abi>/ in the APK."""
    tools, out = part('ndk') / 'toolchains/llvm/prebuilt/linux-x86_64/bin', BUILD / abi
    source, headers, native, gen = part('goose-source'), part('vulkan-headers') / 'include', ROOT / 'native', BUILD / 'gen'
    tcc, maker = source / 'third_party/tinycc', maker_parts()
    aim = [f'--target={CPU[abi]}-linux-android{LEAST}', '-fPIC', '-O2']
    pages = ['-Wl,-z,max-page-size=16384', '-Wl,--no-undefined', '-Wl,--build-id=none', '-s']
    code = [native / f for f in ('phone.c', 'walk.c', 'play.c', 'hurry.c', 'gpu.c', 'make.c')]
    cpp = [compiled(out / f'{name}.o', [tools / 'clang++', *aim, '-std=c++17', '-ffp-contract=off', '-fvisibility=hidden', '-fno-exceptions', '-fno-rtti', '-Wall', '-Wextra', '-Werror', '-I', native,
                                        '-c', native / f'{name}.cpp'], [native / f for f in (f'{name}.cpp', *CPP_NEEDS)]) for name in CPP]
    of_goose = [f for f in files_in(source / 'src') if f.suffix in ('.h', '.c')]
    return dict(zip(('libkontinuum.so', 'libmaker.so', 'libgoosec.so'), many([
        (compiled, out / 'libkontinuum.so', [tools / 'clang', *aim, '-std=gnu11', '-ffp-contract=off', '-fvisibility=hidden', '-w', '-shared', '-Wl,-soname,libkontinuum.so', *pages,
                                             '-I', gen, '-I', headers, *code, gen / 'check.c', *cpp, '-landroid', '-llog', '-lm', '-ldl'],
         [*code, *cpp, native / 'gpu.h', native / 'gpu_shaders.inc', native / 'make.h', gen / 'check.c', gen / 'check.h', gen / 'shaders.inc']),
        (compiled, out / 'libmaker.so', [tools / 'clang', *aim, '-std=gnu11', '-fvisibility=hidden', '-w', '-shared', '-Wl,-soname,libmaker.so', *pages, '-D_GNU_SOURCE', '-DONE_SOURCE=1',
                                         f'-DTCC_TARGET_{"ARM64" if abi == "arm64-v8a" else "X86_64"}', '-I', maker, '-I', source / 'src', '-I', tcc, native / 'maker.c', tcc / 'libtcc.c', '-lm', '-ldl'],
         [native / 'maker.c', native / 'make.h', maker / 'config.h', maker / 'jit_symbols.inc']),
        (compiled, out / 'libgoosec.so', [tools / 'clang++', *aim[:2], '-std=c++20', '-O1', '-w', '-static-libstdc++', '-pie', *pages, '-ffunction-sections', '-fdata-sections', '-Wl,--gc-sections',
                                          '-I', source / 'src', native / 'goosec.cpp'],
         [native / 'goosec.cpp', *of_goose]),
    ])))


# ── The APK ─────────────────────────────────────────────────────────────────────────────

def java_env():
    java = part('java')
    return dict(os.environ, JAVA_HOME=str(java), PATH=f'{java / "bin"}{os.pathsep}{os.environ["PATH"]}')


def shell(version):
    """The APK without libraries, papers and signature. Returns (resources, classes.dex)."""
    tools, android, folder = part('android-build-tools'), part('android-platform') / 'android.jar', BUILD / 'shell'
    shutil.rmtree(folder, ignore_errors=True)
    for f in ('classes', 'dex'):
        (folder / f).mkdir(parents=True)
    a, b, c = (int(n) for n in version.split('.'))
    run([tools / 'aapt2', 'compile', '--dir', ROOT / 'android/res', '-o', folder / 'res.zip'], 'aapt2 compile')
    run([tools / 'aapt2', 'link', '-I', android, '--manifest', ROOT / 'android/AndroidManifest.xml', '--min-sdk-version', LEAST, '--target-sdk-version', TARGET,
         '--version-code', a * 1000000 + b * 1000 + c, '--version-name', version, '-o', folder / 'base.apk', folder / 'res.zip'], 'aapt2 link')
    run([part('java') / 'bin/javac', '-nowarn', '-Xlint:-options', '--release', '8', '-classpath', android, '-d', folder / 'classes', *files_in(ROOT / 'android/java')], 'javac', env=java_env())
    run([tools / 'd8', '--release', '--min-api', LEAST, '--lib', android, '--output', folder / 'dex', *files_in(folder / 'classes')], 'd8', env=java_env())
    return folder / 'base.apk', folder / 'dex/classes.dex'


def papers():
    """{name in assets/: bytes}: the plan and all other pages, the whole source, the licences, and the source of TinyCC, as its licence asks for."""
    out = {f'docs/{f.relative_to(ROOT).as_posix()}': f.read_bytes() for f in [ROOT / 'README.md', ROOT / 'LICENSE', ROOT / 'THIRD_PARTY.md', ROOT / 'version.txt', *files_in(ROOT / 'docs')]}
    for folder in ('src', 'native', 'shaders', 'android', 'scripts', 'tools', 'tests', 'evidence'):
        out.update({f'source/{f.relative_to(ROOT).as_posix()}': f.read_bytes() for f in files_in(ROOT / folder)})
    goose = part('goose-source')
    out['licences/Goose.txt'] = (goose / 'LICENSE').read_bytes()
    out['licences/TinyCC.txt'] = (goose / 'third_party/tinycc/COPYING').read_bytes()
    out.update({f'source/tinycc/{f.relative_to(goose / "third_party/tinycc").as_posix()}': f.read_bytes() for f in files_in(goose / 'third_party/tinycc')})
    return out


def apk(abi, target):
    version = (ROOT / 'version.txt').read_text().strip()
    if f'let VERSION = "{version}";' not in (ROOT / 'src/check.goose').read_text():
        raise Failed('version.txt and VERSION in src/check.goose differ')
    shaders()
    goose(ROOT / 'src/check.goose', 'check')
    (base, dex), libs = many([(shell, version), (libraries, abi)])
    tools, then = part('android-build-tools'), (2026, 1, 1, 0, 0, 0)                 # one time for every file: the same sources give the same APK
    loose, aligned = BUILD / f'loose-{abi}.apk', BUILD / f'aligned-{abi}.apk'
    with zipfile.ZipFile(base) as old, zipfile.ZipFile(loose, 'w') as new:
        def add(name, data, how=zipfile.ZIP_DEFLATED):
            entry = zipfile.ZipInfo(name, then)
            entry.compress_type, entry.external_attr = how, 0o644 << 16
            new.writestr(entry, data, compresslevel=9)
        for entry in old.infolist():
            add(entry.filename, old.read(entry), entry.compress_type)
        add('classes.dex', dex.read_bytes())
        for name, file in libs.items():
            add(f'lib/{abi}/{name}', file.read_bytes())
        for name, data in sorted(papers().items()):
            add(f'assets/{name}', data)
    run([tools / 'zipalign', '-f', '-P', '16', '4', loose, aligned], 'zipalign')
    private, public = BUILD / 'test.pk8', BUILD / 'test.x509.der'
    if not private.exists() or not public.exists():
        a, b = key.make()
        private.write_bytes(a)
        public.write_bytes(b)
    run([tools / 'apksigner', 'sign', '--key', private, '--cert', public, '--min-sdk-version', LEAST, '--v4-signing-enabled', 'false', '--out', target, aligned], 'apksigner', env=java_env())
    check(target, abi, version)
    return target


def check(file, abi, version):
    """What must be true of an APK before anybody gets it."""
    tools = part('android-build-tools')
    said = run([tools / 'apksigner', 'verify', '--verbose', '--min-sdk-version', LEAST, file], 'checking the signature', env=java_env())
    if 'Verified using v3 scheme (APK Signature Scheme v3): true' not in said:
        raise Failed(f'the signature is not right:\n{said}')
    run([tools / 'zipalign', '-c', '-P', '16', '4', file], 'checking the alignment')
    about = run([tools / 'aapt2', 'dump', 'badging', file], 'reading the manifest')
    for want in (f"name='{PACKAGE}'", f"versionName='{version}'", f"minSdkVersion:'{LEAST}'", f"targetSdkVersion:'{TARGET}'", f"launchable-activity: name='{PACKAGE}.StartActivity'", f"native-code: '{abi}'"):
        if want not in about:
            raise Failed(f'the manifest lacks {want}:\n{about}')
    if 'uses-permission' in about or 'application-isGame' in about:
        raise Failed('the app asks for a permission, or calls itself a game')
    with zipfile.ZipFile(file) as z:
        inside = set(z.namelist())
        for name, data in papers().items():
            if f'assets/{name}' not in inside or z.read(f'assets/{name}') != data:
                raise Failed(f'{name} is missing in the APK, or differs')
        read = part('ndk') / 'toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf'
        for name in (n for n in inside if n.startswith('lib/')):
            (BUILD / 'check.so').write_bytes(z.read(name))
            said = run([read, '-lW', BUILD / 'check.so'], 'reading a library')
            if any(int(a, 16) < 16384 for a in re.findall(r'^\s*LOAD\s.*?(0x[0-9a-f]+)$', said, re.M)):
                raise Failed(f'{name} does not fit phones with memory pages of 16 KB')


def main():
    what = sys.argv[1:] or ['phone']
    if what == ['pc']:
        print(pc())
    elif what in (['phone'], ['emulator']):
        abi, name = ('arm64-v8a', 'kontinuum-check.apk') if what == ['phone'] else ('x86_64', 'kontinuum-check-emulator.apk')
        made = apk(abi, BUILD / name)
        print(f'{made.relative_to(ROOT)}: {made.stat().st_size / 1e6:.2f} MB, sha256 {hashlib.sha256(made.read_bytes()).hexdigest()}')
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    try:
        main()
    except Failed as problem:
        sys.exit(f'FAILED\n{problem}')
