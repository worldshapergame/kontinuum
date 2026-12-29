#!/usr/bin/env python3
"""Tries the app on a virtual phone with Android 16. Taken from Agon and made smaller.

  phone.py on                 starts the phone (needs Linux with /dev/kvm, 3 GB of memory, 3 GB in the temporary folder). It ends by itself 20 minutes after its last use
  phone.py check [folder]     installs build/kontinuum-check-emulator.apk, runs the whole check, takes pictures on the way and saves the report
  phone.py kosmos [folder]    Stage 1: opens a new kosmos, zooms in and out with + and - and with two fingers, carves, adds, takes back, leaves the app, comes back, and looks if the file
                              holds everything. Saves pictures on the way
  phone.py start [folder]     does a kosmos with 131 strokes start? Two times, then the graphics chip is lost while the kosmos runs, and once more in the first view: does the app go on by itself? Then a start that hangs on purpose:
                              does the app start itself again, in the careful way? It needs the file from
                              `tests/run.py kosmos 3000`
  phone.py corner [folder]    adds and carves a few strokes, and zooms into an edge between them with two fingers, six times; then once more while the picture turns. Saves a picture in the middle of each zoom
                              and one three seconds later: do dark blotches grow (docs/19-THE-CORNER.md)?
  phone.py walk [folder]      walk mode: stands, swipes fast in all directions, walks and sprints with the stick, turns while it walks, goes up and down, leaves the app and comes back
  phone.py leave              starts the check, goes to the home screen in the middle, comes back, and starts it again
  phone.py off                ends the phone and deletes everything about it

Its graphics chip is made of software, so the speeds say nothing about a real phone.
"""
import json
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
        self.shell('uiautomator dump /sdcard/ui.xml')
        tree = self.shell('cat /sdcard/ui.xml')
        found = re.search(r'text="' + re.escape(words) + r'"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tree, re.I)
        if not found:
            raise RuntimeError(f'no button {words!r}: {re.findall(r"text=.([^" + chr(34) + "]+)", tree)[:20]}')
        a, b, c, d = map(int, found.groups())
        self.shell(f'input tap {(a + c) // 2} {(b + d) // 2}')

    def begin(self):
        self.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
        self.shell(f'pm clear {APP}; logcat -c; am start -W -n {APP}/.CheckActivity')
        time.sleep(2)
        self.tap('Start the check')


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


class Fingers:
    """Two fingers at once: `input` of Android only knows one. Writes to the touch screen itself, as its driver would."""

    def __init__(self, phone):
        self.phone = phone
        phone.adb('root', check=False)
        time.sleep(2)
        phone.adb('wait-for-device')
        said, self.device = phone.shell('getevent -pl'), None
        for part in said.split('add device')[1:]:
            if 'ABS_MT_POSITION_X' in part and 'ABS_MT_SLOT' in part:
                self.device = re.search(r'(/dev/input/event\d+)', part).group(1)
                self.wide, self.high = (int(re.search(name + r'.*?max (\d+)', part).group(1)) for name in ('ABS_MT_POSITION_X', 'ABS_MT_POSITION_Y'))
                break
        size = re.search(r'(\d+)x(\d+)', phone.shell('wm size'))
        self.screen = int(size.group(1)), int(size.group(2))

    def play(self, *ways, steps=12, wait=0.02, lift=True):
        """Each way is a list of places (x, y) on the screen, 0 to 1. All fingers go along theirs at the same time. Without `lift` they stay down until `lift` is called."""
        def at(way, u):
            k = min(int(u * (len(way) - 1)), len(way) - 2) if len(way) > 1 else 0
            v = u * (len(way) - 1) - k
            a, b = way[k], way[min(k + 1, len(way) - 1)]
            return int((a[0] + (b[0] - a[0]) * v) * self.wide), int((a[1] + (b[1] - a[1]) * v) * self.high)
        lines, d = [], self.device
        for i in range(steps + 1):
            for slot, way in enumerate(ways):
                x, y = at(way, i / steps)
                lines.append(f'sendevent {d} 3 47 {slot}')
                if i == 0:
                    lines.append(f'sendevent {d} 3 57 {100 + slot}')
                lines += [f'sendevent {d} 3 53 {x}', f'sendevent {d} 3 54 {y}', f'sendevent {d} 3 58 50']
            if i == 0:
                lines.append(f'sendevent {d} 1 330 1')
            lines += [f'sendevent {d} 0 0 0', f'sleep {wait}']
        self.phone.shell('; '.join(lines))
        if lift:
            self.lift(len(ways))

    def lift(self, many):
        d, lines = self.device, []
        for slot in range(many):
            lines += [f'sendevent {d} 3 47 {slot}', f'sendevent {d} 3 57 4294967295']
        self.phone.shell('; '.join([*lines, f'sendevent {d} 1 330 0', f'sendevent {d} 0 0 0']))


# Where the keys of KosmosActivity are, in 360ths of the width, from the right and from below
KEYS = {'-': 14, '+': 66, 'Undo': 132, 'Add': 184, 'Carve': 236, 'Look': 288}


def kosmos(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.shell(f'pm clear {APP}; logcat -c')
    fingers = Fingers(phone)
    wide, high = fingers.screen

    def key(name, hold=0.15):
        x, y = wide - (12 + 23) * wide / 360, high - (KEYS[name] + 23) * wide / 360
        phone.shell(f'input swipe {x:.0f} {y:.0f} {x:.0f} {y:.0f} {hold * 1000:.0f}')

    def words():
        phone.shell('uiautomator dump /sdcard/ui.xml')
        found = re.search(r'text="((?:This view is|The kosmos could not)[^"]*)"', phone.shell('cat /sdcard/ui.xml'))
        return found.group(1).replace('&#10;', ', ') if found else 'no words'

    def picture(name):
        phone.shot(folder / f'{name}.png')
        print(f'{name}: {words()}', flush=True)
        said = phone.log()
        if 'FATAL' in said or 'Fatal signal' in said:
            raise RuntimeError(said[-6000:])

    def start():
        phone.shell(f'am start -W -n {APP}/.CheckActivity')
        time.sleep(1)
        phone.tap('Open your kosmos')
        time.sleep(6)

    def stroke(*places, steps=14):
        fingers.play([(x, y) for x, y in places], steps=steps, wait=0.05)
        time.sleep(3)

    def file():
        return phone.shell(f'cd /data/data/{APP}/files/kosmos && ls -l *.kosmos && md5sum *.kosmos', check=False).strip()

    start()
    picture('01-new')
    print(file())
    key('Carve')
    stroke((0.15, 0.55), (0.45, 0.62), (0.7, 0.52))
    picture('02-carved')
    key('Add')
    stroke((0.2, 0.75), (0.5, 0.68), (0.7, 0.72))
    picture('03-added')
    stroke((0.3, 0.45), (0.6, 0.45))
    key('Undo')
    time.sleep(3)
    picture('04-one-taken-back')
    print(file())
    fingers.play([(0.25, 0.6), (0.75, 0.55)], wait=0.05, lift=False)                     # the app leaves the screen while the finger still draws: a third stroke
    phone.shell('input keyevent HOME')
    fingers.lift(1)
    time.sleep(2)
    before = file()
    phone.shell(f'am force-stop {APP}')
    start()
    picture('05-opened-again')
    # A full storage and a file that cannot be read, both as far as the app can tell. No stroke may get lost.
    folder_there = f'/data/data/{APP}/files/kosmos'
    phone.shell(f'chmod 500 {folder_there}')
    key('Carve')
    stroke((0.35, 0.8), (0.6, 0.8))
    picture('05a-not-stored')
    phone.shell(f'chmod 700 {folder_there}')
    time.sleep(6)
    picture('05b-stored-later')
    stored = file()
    phone.shell(f'input keyevent HOME; am force-stop {APP}; chmod 000 {folder_there}/*.kosmos')
    start()
    picture('05c-cannot-be-read')
    phone.shell(f'am force-stop {APP}; chmod 600 {folder_there}/*.kosmos')
    print('the file is', 'the same' if file().split('\n')[-1] == stored.split('\n')[-1] else f'NOT THE SAME: {stored} and {file()}')
    start()
    time.sleep(12)
    picture('05d-opened-again')
    key('Look')
    fingers.play([(0.45, 0.6), (0.25, 0.7)], [(0.55, 0.55), (0.75, 0.45)])
    time.sleep(3)
    picture('06-pinched-in')
    key('+', 6)
    time.sleep(3)
    picture('07-deep')
    key('Carve')
    stroke((0.2, 0.5), (0.5, 0.6), (0.7, 0.5))
    picture('08-carved-deep')
    key('Look')
    for i in range(3):
        key('-', 9)
        time.sleep(2)
        picture(f'09-out-{i}')
    stroke((0.3, 0.5), (0.7, 0.5))
    picture('10-turned-in-space')
    key('-', 12)
    time.sleep(2)
    picture('11-far-out')
    print(before)
    print(file())
    phone.shell('input keyevent HOME')
    time.sleep(1)
    print(phone.log()[-1500:])
    phone.shell(f'am force-stop {APP}')


def corner(folder):
    """What the owner did with 0.2.6 (docs/19-THE-CORNER.md)."""
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.shell(f'pm clear {APP}; logcat -c')
    fingers = Fingers(phone)
    wide, high = fingers.screen

    def key(name):
        x, y = wide - (12 + 23) * wide / 360, high - (KEYS[name] + 23) * wide / 360
        phone.shell(f'input swipe {x:.0f} {y:.0f} {x:.0f} {y:.0f} 150')

    def edge(x, y, far):
        """The place near x, y where light and dark lie side by side: an edge or a crease."""
        raw = phone.adb('exec-out', 'screencap', raw=True)
        w, h = struct.unpack_from('<II', raw)
        first, r = len(raw) - w * h * 4, 14

        def light(a, b):
            return sum(raw[first + ((b + v) * w + a + u) * 4 + 1] for v in (-6, 0, 6) for u in (-6, 0, 6)) / 9
        best = 0, x, y
        for i in range(-8, 9):
            for j in range(-8, 9):
                a, b = int(min(max(x + i / 8 * far, 0.25), 0.62) * w), int(min(max(y + j / 8 * far * w / h, 0.3), 0.55) * h)        # not on the keys
                much = max(abs(light(a - r, b) - light(a + r, b)), abs(light(a, b - r) - light(a, b + r))) * (1 - 0.3 * (abs(i) + abs(j)) / 16)
                best = max(best, (much, a / w, b / h))
        return best[1:]

    def picture(name):
        phone.shot(folder / f'{name}.png')
        said = phone.log()
        if re.search(r'Fatal signal.*kontinuum\)|FATAL EXCEPTION[\s\S]{0,300}kontinuum', said):        # not when only the Bluetooth of the virtual phone crashes
            raise RuntimeError(said[-6000:])

    def words():
        phone.shell('uiautomator dump /sdcard/ui.xml')
        found = re.search(r'text="((?:This view is|The kosmos could not)[^"]*)"', phone.shell('cat /sdcard/ui.xml'))
        return found.group(1).replace('&#10;', ', ') if found else 'no words'

    phone.shell(f'am start -W -n {APP}/.CheckActivity')
    time.sleep(1)
    phone.tap('Open your kosmos')
    time.sleep(6)
    for name, *way in (('Add', (0.2, 0.42), (0.5, 0.5), (0.8, 0.44)), ('Add', (0.3, 0.56), (0.55, 0.48), (0.75, 0.38)), ('Carve', (0.25, 0.47), (0.5, 0.52), (0.8, 0.5))):
        key(name)
        fingers.play(way, steps=14, wait=0.05)
        time.sleep(3)
    key('Look')
    time.sleep(3)
    picture('00-strokes')
    x, y = edge(0.5, 0.48, 0.25)
    for turn in (0.0, 0.16):
        for i in range(6 if not turn else 4):
            x, y = edge(x, y, 0.08)
            side = turn * (1 if i % 2 else -1)
            ways = [[(x - 0.02, y - 0.02), (x + side - 0.2, y - 0.13)], [(x + 0.02, y + 0.02), (x + side + 0.2, y + 0.13)]]
            fingers.play(*ways, steps=14, wait=0.03, lift=False)
            picture(f'{"turn" if turn else "zoom"}-{i}-a')
            fingers.lift(2)
            x += side
            time.sleep(3)
            picture(f'{"turn" if turn else "zoom"}-{i}-b')
        print(words(), flush=True)
    time.sleep(15)                                                              # the check in the app works through its pictures
    phone.tap('Menu')
    time.sleep(1)
    phone.tap('Copy report')
    time.sleep(3)
    print('\n'.join(x.split('report: ', 1)[1] for x in phone.log().splitlines() if 'report: ' in x))
    phone.shell(f'am force-stop {APP}')


def begin(folder):
    """The start itself (docs/17-THE-START.md)."""
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    made = sorted((build.BUILD / 'test').rglob('start.kosmos'), key=lambda f: f.stat().st_mtime)
    if not made:
        sys.exit('no file with many strokes yet: tests/run.py kosmos 3000 makes one')
    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.adb('root', check=False)                                                          # to put a file into the folder of the app
    phone.adb('wait-for-device')
    phone.shell(f'pm clear {APP}; logcat -c; setprop debug.kontinuum.stop ""; setprop debug.kontinuum.lost ""')
    home = f'/data/data/{APP}/files'
    phone.adb('push', made[-1], '/data/local/tmp/start.kosmos')
    phone.shell(f'mkdir -p {home}/kosmos && cp /data/local/tmp/start.kosmos "{home}/kosmos/Kosmos 1.kosmos" && chown -R $(stat -c %u:%g /data/data/{APP}) {home} && restorecon -R {home}')

    def ended(time_of_it):                                                                  # a message about an end in the middle, as the app leaves it
        phone.shell(f'(printf "shader pattern.frag"; head -c 4000 /dev/zero) > {home}/last.txt; touch {time_of_it} {home}/last.txt; chown $(stat -c %u:%g /data/data/{APP}) {home}/last.txt; restorecon {home}/last.txt')

    ended('-d 2026-01-01T00:00:00')                                                         # from an older version: nobody wants to read that after an update
    bad = 0

    def texts():
        phone.shell('uiautomator dump /sdcard/ui.xml', check=False)
        return [t.replace('&#10;', ', ') for t in re.findall(r'text="([^"]+)"', phone.shell('cat /sdcard/ui.xml', check=False))]

    def start(name, most, careful):
        """Opens the app, taps on the button, and waits for a picture."""
        nonlocal bad
        phone.shell(f'am start -W -n {APP}/.CheckActivity')
        time.sleep(1)
        first = texts()
        if any('ENDED IN THE MIDDLE' in t for t in first):
            print(f'{name}: WRONG, the app shows a crash page: {first}')
            bad += 1
        phone.tap('Open your kosmos')
        begun, said, seen = time.time(), '', []
        while time.time() - begun < most:
            said = next((t for t in texts() if re.match('This view is|The kosmos could not|One moment|The start got stuck|It ', t)), '')
            if said and said not in seen and not said.startswith('This'):
                seen.append(said)
            if said.startswith(('This view is', 'The kosmos could not')):
                break
            time.sleep(0.5)
        time.sleep(3)
        phone.shot(folder / f'{name}.png')
        right = said.startswith('This view is') and '131 strokes' in said and ('Careful way' in said) == careful
        bad += not right
        print(f'{name}: {"right" if right else "WRONG"}, after {time.time() - begun - 3:.0f} s: {said}; before that: {seen}; start.txt: {phone.shell(f"cat {home}/start.txt", check=False).strip(chr(0)).splitlines()[:4]}', flush=True)
        problem = phone.log()
        if 'FATAL' in problem or 'Fatal signal' in problem:
            raise RuntimeError(problem[-6000:])

    start('start-1', 100, False)
    phone.shell(f'am force-stop {APP}')                                                     # as when somebody swipes the app away while all is well
    start('start-2', 60, False)
    phone.shell(f'am force-stop {APP}; setprop debug.kontinuum.lost 40')                    # docs/18-FAR-ZOOM.md: after 40 pictures the graphics chip says that it was started anew. The app has to go on by itself
    start('lost-1', 60, False)
    begun, said = time.time(), []
    while time.time() - begun < 60 and not any('graphics chip stopped' in t for t in said):
        said = texts()
    phone.shot(folder / 'lost-2-says-so.png')
    time.sleep(16)                                                                          # the line stays for 15 seconds
    after = texts()
    right = any('graphics chip stopped' in t for t in said) and any(t.startswith('This view is') and '131 strokes' in t for t in after) and not any('could not' in t or 'graphics chip stopped' in t for t in after)
    bad += not right
    phone.shot(folder / 'lost-3-goes-on.png')
    print(f'the graphics chip is lost: {"right, the app goes on by itself" if right else "WRONG"}: {said}; then: {after}', flush=True)
    phone.shell(f'am force-stop {APP}; setprop debug.kontinuum.lost -12')                    # docs/19-THE-CORNER.md: the same, but already in the first view, at the 12th piece of work
    start('lost-4-in-the-first-view', 100, False)
    phone.shell('setprop debug.kontinuum.lost ""')
    phone.shell(f'am force-stop {APP}; setprop debug.kontinuum.stop "first view"')
    start('start-3-hangs', 170, True)                                                        # 60 seconds of silence, because this chip is made of software. On a real phone it is 12
    phone.shell(f'am force-stop {APP}; setprop debug.kontinuum.stop ""')
    start('start-4-after-that', 60, True)
    phone.shell(f'am force-stop {APP}')
    ended('')                                                                               # a new one has to be shown
    phone.shell(f'am start -W -n {APP}/.CheckActivity')
    time.sleep(1)
    shown = any('ENDED IN THE MIDDLE' in t for t in texts())
    bad += not shown
    print('a new end in the middle is', 'shown' if shown else 'NOT shown: WRONG')
    phone.shell(f'am force-stop {APP}')
    print('the start is right' if not bad else f'{bad} WRONG')
    sys.exit(bad != 0)


def walk(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.shell(f'logcat -c; am force-stop {APP}')
    fingers = Fingers(phone)
    unit = fingers.screen[0] / 360
    stick = 62 / 360, 1 - 62 * unit / fingers.screen[1]                          # the middle of the stick: WalkActivity.java

    def picture(name):
        phone.shot(folder / f'{name}.png')
        phone.shell('uiautomator dump /sdcard/ui.xml')
        print(f'{name}: {re.findall(r"text=.([^" + chr(34) + "]+)", phone.shell("cat /sdcard/ui.xml"))}', flush=True)
        said = phone.log()
        if 'FATAL' in said or 'Fatal signal' in said:
            raise RuntimeError(said[-6000:])

    def start():
        phone.shell(f'am start -W -n {APP}/.CheckActivity')
        time.sleep(1)
        phone.tap('Walk around')
        time.sleep(8)

    def swipe(name, *way):                                                      # the picture is taken while the finger is still down, right after a fast move
        fingers.play(list(way), steps=5, wait=0.01, lift=False)
        phone.shot(folder / f'{name}.png')
        fingers.lift(1)
        time.sleep(1)

    start()
    time.sleep(8)                                                                # the first time, this chip needs long to prepare itself
    picture('01-standing')
    for i in range(3):
        swipe(f'02-swipe-right-{i}', (0.2, 0.4), (0.9, 0.4))
    swipe('03-swipe-left', (0.9, 0.4), (0.2, 0.4))
    swipe('04-swipe-down', (0.5, 0.3), (0.55, 0.45))                           # the skyline leaves the picture at the top, and comes back
    swipe('05-swipe-up', (0.55, 0.45), (0.5, 0.28))
    time.sleep(3)
    picture('06-after-the-swipes')
    for name, far in (('07-walk', 0.25), ('08-jog', 0.5), ('09-sprint', 0.78), ('10-ring', 1.2)):
        there = stick[0], stick[1] - far * 40 * unit / fingers.screen[1]
        fingers.play([stick, there], steps=3, wait=0.02, lift=False)
        time.sleep(3)
        phone.shot(folder / f'{name}.png')
        fingers.lift(1)
    there = stick[0], stick[1] - 0.78 * 40 * unit / fingers.screen[1]
    fingers.play([stick, there], [(0.8, 0.4), (0.3, 0.4)], steps=8, wait=0.02, lift=False)
    phone.shot(folder / '11-sprint-and-swipe.png')
    fingers.lift(2)
    time.sleep(3)
    picture('12-after-walking')
    phone.shell('input keyevent HOME')
    time.sleep(2)
    phone.shell(f'am force-stop {APP}')
    start()
    picture('13-again')
    phone.shell('input keyevent HOME')
    time.sleep(1)
    print(phone.log()[-1500:])
    phone.shell(f'am force-stop {APP}')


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
    elif args[:1] == ['walk']:
        walk(Path(args[1]) if len(args) > 1 else build.BUILD / 'test/walk')
    elif args == ['off']:
        switch_off()
    elif args[:1] == ['check']:
        check(Path(args[1] if len(args) > 1 else build.BUILD / 'phone'))
    elif args[:1] == ['kosmos']:
        kosmos(Path(args[1] if len(args) > 1 else build.BUILD / 'phone'))
    elif args[:1] == ['corner']:
        corner(Path(args[1] if len(args) > 1 else build.BUILD / 'corner'))
    elif args[:1] == ['start']:
        begin(Path(args[1] if len(args) > 1 else build.BUILD / 'phone'))
    elif args == ['leave']:
        leave()
    else:
        sys.exit(__doc__)
