#!/usr/bin/env python3
"""Tries the app on a virtual phone with Android 16. Taken from Agon and made smaller.

  phone.py on                 starts the phone (needs Linux with /dev/kvm, 3 GB of memory, 3 GB in the temporary folder). It ends by itself 20 minutes after its last use
  phone.py check [folder]     installs build/kontinuum-check-emulator.apk, runs the whole check, takes pictures on the way and saves the report
  phone.py play [folder]      plays: zooms in, carves, adds, closes the app, opens it again, zooms out to space. Takes pictures and looks at the kosmos file
  phone.py fingers [folder]   two fingers in the game: zooming, turning, tilting, and that they do not draw while Carve is chosen
  phone.py leave              starts the check, goes to the home screen in the middle, comes back, and starts it again
  phone.py off                ends the phone and deletes everything about it

Its graphics chip is made of software, so the speeds say nothing about a real phone.
"""
import json
import math
import os
import re
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'scripts'))
import build
import fetch_toolchain

HOME = Path(tempfile.gettempdir()) / f'kontinuum-phone-{os.getuid()}'
STATE, USED, LOG = HOME / 'state.json', HOME / 'used', HOME.with_name(HOME.name + '.log')
APP = 'com.brainiac.kontinuum'
ALONE = 20 * 60                        # seconds without use, then it ends
MEMORY = 1792                          # MB for the virtual phone. With the graphics chip made of software beside it, it takes about 3 GB of this computer
CONFIG = """AvdId=kontinuum
PlayStore.enabled=false
abi.type=x86_64
avd.ini.encoding=UTF-8
fastboot.forceColdBoot=yes
hw.accelerometer=yes
hw.gyroscope=yes
hw.audioInput=no
hw.battery=yes
hw.camera.back=none
hw.camera.front=none
hw.cpu.arch=x86_64
hw.cpu.ncore=CORES
hw.gps=no
hw.gpu.enabled=yes
hw.gpu.mode=lavapipe
hw.keyboard=yes
hw.lcd.density=280
hw.lcd.height=1600
hw.lcd.width=720
hw.mainKeys=no
hw.ramSize=2048
hw.sdCard=no
hw.sensors.orientation=yes
image.sysdir.1=system-images/image/default/x86_64/
tag.id=default
"""


def state():
    try:
        now = json.loads(STATE.read_text())
        os.kill(now['pid'], 0)
        return now
    except (OSError, ValueError):
        return None


def environment(port=None):
    env = dict(os.environ, HOME=str(HOME / 'home'), ANDROID_SDK_ROOT=str(HOME / 'sdk'), ANDROID_HOME=str(HOME / 'sdk'), ANDROID_AVD_HOME=str(HOME / 'avd'),
               ANDROID_USER_HOME=str(HOME / 'home/.android'), LD_LIBRARY_PATH=str(HOME / 'lib'))
    if port:
        env['ANDROID_ADB_SERVER_PORT'] = str(port)
    return env


# ── The virtual phone ───────────────────────────────────────────────────────────────────

def free_ports():
    """The number of the phone (even) and the port of our own adb."""
    def free(port):
        with socket.socket() as s:
            return s.connect_ex(('127.0.0.1', port)) != 0
    phone = next(p for p in range(5554, 5680, 2) if free(p) and free(p + 1))
    return phone, next(p for p in range(5137, 5400) if free(p))


def switch_on():
    if state():
        return print('the virtual phone is on already')
    if sys.platform != 'linux' or not os.access('/dev/kvm', os.W_OK):
        sys.exit('The virtual phone needs Linux with /dev/kvm that you may use. Put a real phone on the cable instead.')
    shutil.rmtree(HOME, ignore_errors=True)
    emulator, image = fetch_toolchain.path('emulator'), fetch_toolchain.path('android-16')
    avd = HOME / 'avd/kontinuum.avd'
    for folder in (avd, HOME / 'home/.android', HOME / 'lib', HOME / 'sdk/platforms', HOME / 'sdk/system-images/image/default'):
        folder.mkdir(parents=True)
    (HOME / 'sdk/system-images/image/default/x86_64').symlink_to(image)
    (HOME / 'sdk/emulator').symlink_to(emulator)
    (HOME / 'sdk/platform-tools').symlink_to(fetch_toolchain.path('adb'))
    x11 = fetch_toolchain.path('lavapipe') / 'usr/lib/x86_64-linux-gnu'
    for name in ('libX11.so.6', 'libX11-xcb.so.1', 'libxcb.so.1', 'libXau.so.6', 'libXdmcp.so.6', 'libbsd.so.0', 'libmd.so.0', 'libXext.so.6'):
        (HOME / 'lib' / name).symlink_to(x11 / name)
    (HOME / 'avd/kontinuum.ini').write_text(f'avd.ini.encoding=UTF-8\npath={avd}\ntarget=android-36\n')
    (avd / 'config.ini').write_text(CONFIG.replace('CORES', '2') + f'target=android-36\n')
    with open(avd / 'userdata-qemu.img', 'wb') as f:      # by itself the emulator insists on 7 GB of free space
        f.truncate(2500 << 20)
    subprocess.run(['mke2fs', '-q', '-t', 'ext4', '-F', '-L', 'data', avd / 'userdata-qemu.img'], check=True, env=dict(os.environ, PATH=os.environ['PATH'] + ':/usr/sbin:/sbin'))
    USED.touch()
    number, port = free_ports()
    command = [emulator / 'emulator', '-avd', 'kontinuum', '-no-window', '-no-audio', '-no-boot-anim', '-no-snapshot', '-no-metrics', '-gpu', 'lavapipe', '-accel', 'on',
               '-port', str(number), '-camera-back', 'none', '-camera-front', 'none',
               '-qemu', '-m', str(MEMORY)]                 # the emulator itself never gives less than 2560
    guard = subprocess.Popen([sys.executable, __file__, '--guard', json.dumps([str(c) for c in command]), str(port)], start_new_session=True,
                             stdin=subprocess.DEVNULL, stdout=open(LOG, 'w'), stderr=subprocess.STDOUT, env=environment(port))
    STATE.write_text(json.dumps({'pid': guard.pid, 'serial': f'emulator-{number}', 'port': port}))
    phone = Device(f'emulator-{number}', port)
    print('starting Android 16 …', flush=True)
    begun = time.time()
    while time.time() - begun < 1200:                     # 40 s on a quick computer; where each step out of a virtual machine is dear, many minutes
        time.sleep(0.5)
        if guard.poll() is not None:
            sys.exit('the virtual phone does not start:\n' + LOG.read_text()[-3000:])
        if phone.shell('getprop sys.boot_completed', check=False).strip() == '1':
            print(f'started in {time.time() - begun:.0f} s', flush=True)
            break
    else:
        switch_off()
        sys.exit('the virtual phone did not start within 20 minutes')
    # Nothing that covers the game or slows it down. Bluetooth does not work in here, and Android would complain about it again and again.
    phone.shell('settings put global hide_error_dialogs 1; settings put secure immersive_mode_confirmations confirmed; settings put system accelerometer_rotation 0; '
                'settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0; '
                'cmd bluetooth_manager disable; cmd bluetooth_manager wait-for-state:STATE_OFF || true')         # a slow computer may take longer than Android waits


def guard(command, port):
    """Runs beside the virtual phone and ends it when nobody uses it any more."""
    Path('/proc/self/oom_score_adj').write_text('1000')   # when memory runs out, this one goes and nothing else on this computer
    phone = subprocess.Popen(json.loads(command))
    signal.signal(signal.SIGTERM, lambda *_: phone.terminate())
    while phone.poll() is None:
        time.sleep(1)
        if time.time() - (USED.stat().st_mtime if USED.exists() else 0) > ALONE:
            phone.terminate()
    print('the virtual phone ended with', phone.returncode, flush=True)
    subprocess.run([fetch_toolchain.path('adb') / 'adb', 'kill-server'], env=environment(port))
    shutil.rmtree(HOME, ignore_errors=True)


def switch_off():
    now = state()
    if now:
        os.kill(now['pid'], signal.SIGTERM)
        for _ in range(150):
            if not HOME.exists():
                break
            time.sleep(0.1)


class Device:
    """The virtual phone, as adb sees it."""

    def __init__(self, serial, port=None):
        self.serial, self.env = serial, environment(port) if port else dict(os.environ)
        self.command = [str(fetch_toolchain.path('adb') / 'adb'), '-s', serial]

    def adb(self, *args, check=True, raw=False):
        if HOME.exists():
            USED.touch()
        run = subprocess.run([*self.command, *map(str, args)], capture_output=True, env=self.env, stdin=subprocess.DEVNULL)
        if check and run.returncode:
            raise RuntimeError(f'adb {" ".join(map(str, args))[:200]}: {(run.stdout + run.stderr).decode(errors="replace")[:2000]}')
        return run.stdout if raw else run.stdout.decode(errors='replace').replace('\r\n', '\n')

    def shell(self, line, **options):
        return self.adb('shell', line, **options)

    def shot(self, file):
        file.write_bytes(self.adb('exec-out', 'screencap', '-p', raw=True))

    def log(self):
        return self.adb('logcat', '-d', '-v', 'tag', '-s', 'kontinuum:V', 'AndroidRuntime:E', 'libc:F', 'DEBUG:F', check=False)

    def tap(self, words):
        """Taps a button by its words."""
        x, y = self.place(words)
        self.shell(f'input tap {x} {y}')

    def hold(self, words, seconds):
        x, y = self.place(words)
        self.shell(f'input swipe {x} {y} {x} {y} {int(seconds * 1000)}')

    def two(self, way, steps=30):
        """Two fingers at once, which `input` cannot do: raw touches. way: from 0 to 1, where both are then, in pixels of the screen."""
        def event(kind, code, value):
            return struct.pack('<qqHHi', 0, 0, kind, code, value)
        frames = []
        for k in range(steps + 1):
            frame = b''
            for n, (x, y) in enumerate(way(k / steps)):
                frame += event(3, 0x2f, n) + (event(3, 0x39, n + 1) if k == 0 else b'')
                frame += event(3, 0x35, int(x / 720 * 32767)) + event(3, 0x36, int(y / 1600 * 32767)) + event(3, 0x3a, 512) + event(3, 0x30, 100)
            frames.append(frame + event(0, 0, 0))
        frames.append(b''.join(event(3, 0x2f, n) + event(3, 0x39, -1) for n in (0, 1)) + event(0, 0, 0))
        with tempfile.NamedTemporaryFile() as all_of_them:
            all_of_them.write(b''.join(frames))
            all_of_them.flush()
            self.adb('push', all_of_them.name, '/data/local/tmp/touches')
        at, line = 0, ''
        for frame in frames:
            line += f'dd if=/data/local/tmp/touches of=/dev/input/event2 bs=24 skip={at} count={len(frame) // 24} 2>&1 | grep denied; sleep 0.02; '
            at += len(frame) // 24
        said = self.shell(line, check=False)
        if 'denied' in said:
            raise RuntimeError(said[:300])

    def place(self, words):
        """The middle of a button."""
        self.shell('uiautomator dump /sdcard/ui.xml')
        tree = self.shell('cat /sdcard/ui.xml')
        found = re.search(r'text="' + re.escape(words) + r'"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tree, re.I)
        if not found:
            raise RuntimeError(f'no button {words!r}: {re.findall(r"text=.([^" + chr(34) + "]+)", tree)[:20]}')
        a, b, c, d = map(int, found.groups())
        return (a + c) // 2, (b + d) // 2

    def begin(self):
        self.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
        self.shell(f'pm clear {APP}; logcat -c; am start -W -n {APP}/.CheckActivity')
        time.sleep(2)
        self.tap('Check this phone (3 minutes)')


def device():
    now = state()
    if not now:
        sys.exit('start the phone first: phone.py on')
    return Device(now['serial'], now['port'])


def wait(phone, words, seconds):
    end = time.time() + seconds
    while time.time() < end:
        said = phone.log()
        if words in said:
            return said
        if re.search(r'Fatal signal.*kontinuum\)|FATAL EXCEPTION[\s\S]{0,300}kontinuum', said):        # not when only the Bluetooth of the virtual phone crashes
            raise RuntimeError(said[-6000:])
        time.sleep(1)
    raise RuntimeError(f'{words!r} did not come within {seconds} s\n{phone.log()[-3000:]}')


def check(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.begin()
    for i, words in enumerate(('1 of 5', '3 of 5', '5 of 5')):
        wait(phone, words, 400)
        time.sleep(6)
        phone.shot(folder / f'during-{i}.png')
    wait(phone, 'finished with', 1200)                                          # since 0.1.8 there are three more ways to move
    time.sleep(2)
    phone.shot(folder / 'report.png')
    phone.tap('Copy report')
    time.sleep(1)
    phone.shot(folder / 'copied.png')
    kept = phone.shell(f'run-as {APP} cat shared_prefs/CheckActivity.xml', check=False)
    if 'not debuggable' in kept or not kept.strip():                            # the app is not open for this: read it from the screen instead
        phone.shell('uiautomator dump /sdcard/ui.xml')
        kept = phone.shell('cat /sdcard/ui.xml')
    found = re.search(r'KONTINUUM CHECK.*?(?="|</string>)', kept, re.S)
    text = found.group(0).replace('&#10;', '\n').replace('&quot;', '"').replace('&amp;', '&') if found else phone.log()
    (folder / 'report.txt').write_text(text)
    print(text)


def play(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.shell(f'pm clear {APP}; logcat -c')

    def start():
        phone.shell(f'am start -W -n {APP}/.CheckActivity')
        time.sleep(2)
        phone.tap('Play')
        time.sleep(8)

    def look(name):
        phone.shot(folder / f'{name}.png')
        phone.shell('uiautomator dump /sdcard/ui.xml')
        says = re.findall(r'text="([^"]+)"', phone.shell('cat /sdcard/ui.xml'))
        print(f'{name}:', ', '.join(s.replace('&#10;', ', ') for s in says if 'wide' in s or 'pictures' in s))
        return says

    def draw(tool, *way):
        phone.tap(tool)
        phone.shell('input swipe ' + ' '.join(map(str, way)) + ' 900')
        time.sleep(2)
    start()
    look('1-start')
    phone.hold('+', 4)
    look('2-nearer')
    draw('Carve', 200, 900, 500, 1000)
    draw('Add', 250, 700, 480, 800)
    phone.tap('Look')
    before = look('3-carved-and-added')
    time.sleep(1)
    phone.shell(f'am force-stop {APP}')
    start()
    after = look('4-opened-again')
    for hold, name in ((8, '5-farther'), (5, '6-from-space'), (15, '7-far-away')):
        phone.hold('\u2212', hold)
        look(name)
    phone.tap('Menu')
    time.sleep(1)
    phone.tap('Go home')
    time.sleep(4)
    look('8-home')
    said = phone.log()
    phone.shell(f'am force-stop {APP}')

    def size(says):
        return next(re.search(r'file ([\d,.]+ \w+)', s).group(1) for s in says if 'file' in s)
    if 'FATAL' in said or 'Fatal signal' in said or size(before) != size(after):
        sys.exit(f'WRONG: the file had {size(before)}, then {size(after)}\n{said[-3000:]}')
    print(f'closed and opened again: the file has {size(after)}. Look at the pictures in {folder}')


def fingers(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.adb('root', check=False)                                              # raw touches need it. It is a test phone
    time.sleep(2)
    phone.shell(f'pm clear {APP}; logcat -c; am start -W -n {APP}/.CheckActivity')
    time.sleep(2)
    phone.tap('Play')
    time.sleep(6)

    def says():
        phone.shell('uiautomator dump /sdcard/ui.xml')
        tree = phone.shell('cat /sdcard/ui.xml')
        wide = re.search(r'text="([\d.,]+) (mm|m|km) wide"', tree)
        return float(wide.group(1).replace(',', '')) * {'mm': 0.001, 'm': 1, 'km': 1000}[wide.group(2)], re.search(r'file ([\d,.]+ \w+)', tree).group(1)

    def around(turn):
        return (360 - 150 * math.cos(turn), 800 - 150 * math.sin(turn)), (360 + 150 * math.cos(turn), 800 + 150 * math.sin(turn))
    seen, wrong = [says()], []
    for name, tool, way in (('1-apart', None, lambda t: ((300 - 160 * t, 800), (420 + 160 * t, 800))), ('2-together', None, lambda t: ((140 + 160 * t, 800), (580 - 160 * t, 800))),
                            ('3-turned', None, lambda t: around(1.2 * t)), ('4-tilted', None, lambda t: ((260, 600 + 300 * t), (460, 600 + 300 * t))),
                            ('5-apart-with-carve', 'Carve', lambda t: ((300 - 160 * t, 900), (420 + 160 * t, 900)))):
        if tool:
            phone.tap(tool)
        phone.two(way)
        time.sleep(1)
        phone.shot(folder / f'{name}.png')
        seen.append(says())
        print(f'{name}: {seen[-1][0]:.3g} m wide, file {seen[-1][1]}')
    wide = [w for w, _ in seen]
    if not wide[1] < 0.7 * wide[0] or not wide[2] > 2 * wide[1] or not wide[5] < 0.7 * wide[4]:
        wrong.append('the zoom')
    if float(seen[-1][1].split()[0]) > 60:
        wrong.append('two fingers have drawn')
    if 'FATAL' in phone.log() or 'Fatal signal' in phone.log():
        wrong.append('it crashed')
    phone.shell(f'am force-stop {APP}')
    sys.exit(f'WRONG: {wrong}' if wrong else 0)


def leave():
    phone = device()
    phone.begin()
    wait(phone, '1 of 5', 100)
    time.sleep(3)
    phone.shell('input keyevent HOME')
    print(wait(phone, 'finished with 2', 60)[-120:])
    phone.shell(f'am start -W -n {APP}/.CheckActivity')
    time.sleep(1)
    phone.shell('logcat -c')
    phone.tap('Start again')
    wait(phone, '1 of 5', 100)
    print('interrupted, came back, and started again: fine')
    phone.shell(f'am force-stop {APP}')


if __name__ == '__main__':
    args = sys.argv[1:]
    if args[:1] == ['--guard']:
        guard(*args[1:])
    elif args == ['on']:
        switch_on()
    elif args == ['off']:
        switch_off()
    elif args[:1] == ['check']:
        check(Path(args[1] if len(args) > 1 else build.BUILD / 'phone'))
    elif args[:1] == ['fingers']:
        fingers(Path(args[1] if len(args) > 1 else build.BUILD / 'fingers'))
    elif args[:1] == ['play']:
        play(Path(args[1] if len(args) > 1 else build.BUILD / 'play'))
    elif args == ['leave']:
        leave()
    else:
        sys.exit(__doc__)
