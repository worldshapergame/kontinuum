#!/usr/bin/env python3
"""Tries the app on a virtual phone with Android 16. Taken from Agon and made smaller.

  phone.py on                 starts the phone (needs Linux with /dev/kvm, 3 GB of memory, 3 GB in the temporary folder). It ends by itself 20 minutes after its last use
  phone.py check [folder]     installs build/kontinuum-check-emulator.apk, runs the whole check, takes pictures on the way and saves the report
  phone.py kosmos [folder]    plays with real fingers: a new kosmos, zooms in, carves, adds, zooms on with the plus key, out to space, home, closes it, opens it again. Is all of it there?
  phone.py walk [folder]      walk mode of Stage 0: walks, runs until it is fast, turns, lets go, goes back. Does it move, and does it stop? The speed stands in the pictures
  phone.py leave              starts the check, goes to the home screen in the middle, comes back, and starts it again
  phone.py off                ends the phone and deletes everything about it

Its graphics chip is made of software, so the speeds say nothing about a real phone.
"""
import html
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

    def words(self):
        """What stands on the screen: a list of texts, and where each one is."""
        self.shell('uiautomator dump /sdcard/ui.xml')
        tree = self.shell('cat /sdcard/ui.xml')
        return [(html.unescape(t), ((int(a) + int(c)) // 2, (int(b) + int(d)) // 2)) for t, a, b, c, d in
                re.findall(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tree) if t]

    def place(self, words):
        found = [(t, at) for t, at in self.words() if t.lower() == words.lower()]
        if not found:
            raise RuntimeError(f'no button {words!r}: {[t for t, _ in self.words()][:20]}')
        return found[0][1]

    def tap(self, words):
        """Taps a button by its words."""
        x, y = self.place(words)
        self.shell(f'input tap {x} {y}')

    # Several fingers at once: only the console of the virtual phone can do that.
    def fingers(self, *steps):
        """Each step says where the fingers are, in 1/1000 of the screen. A finger that is missing in a step has left."""
        down, number = {}, 0
        for places in (*steps, ()):
            words = []
            for i in [i for i in down if i >= len(places)]:
                words += [f'EV_ABS:ABS_MT_SLOT:{i}', 'EV_ABS:ABS_MT_TRACKING_ID:-1']
                del down[i]
            for i, (x, y) in enumerate(places):
                words.append(f'EV_ABS:ABS_MT_SLOT:{i}')
                if i not in down:
                    number += 1
                    down[i] = number
                    words += [f'EV_ABS:ABS_MT_TRACKING_ID:{number}', 'EV_ABS:ABS_MT_PRESSURE:500']
                words += [f'EV_ABS:ABS_MT_POSITION_X:{int(x * 32.767)}', f'EV_ABS:ABS_MT_POSITION_Y:{int(y * 32.767)}']
            self.adb('emu', 'event', 'send', *words, 'EV_SYN:0:0')

    def pinch(self, x, y, near, far, steps=12):
        """Two fingers above each other, first `near` away from the middle, then `far`."""
        self.fingers(*[((x, y - d), (x, y + d)) for d in (near * (far / near) ** (i / steps) for i in range(steps + 1))])

    def keep(self, words, seconds):
        """Holds a button for so long."""
        x, y = self.place(words)
        self.shell(f'input swipe {x} {y} {x} {y} {int(seconds * 1000)}')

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


KEYS = {'look': (475, 954), 'add': (614, 954), 'carve': (753, 954), 'small': (475, 889), 'middle': (614, 889), 'large': (753, 889), 'plus': (903, 739), 'minus': (903, 804)}     # drawn, without words


def pixels(phone):
    """The picture between the words at the top and the controls at the bottom, without the edges."""
    raw = phone.adb('exec-out', 'screencap', raw=True)
    width, height = struct.unpack('<II', raw[:8])
    raw = raw[-4 * width * height:]
    return b''.join(raw[4 * y * width:4 * (y + 1) * width:4] for y in range(height // 5, height * 7 // 10, 3))


def kosmos(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    number = 0

    def seen(name, seconds=6):                                                  # the picture gets fine first: this chip is slow
        nonlocal number
        time.sleep(seconds)
        phone.shot(folder / f'kosmos-{number}-{name}.png')
        number += 1
        said = [t for t, _ in phone.words() if 'wide' in t or 'pictures' in t]
        print(f'{name}: {", ".join(said)}', flush=True)
        if re.search(r'Fatal signal.*kontinuum\)|FATAL EXCEPTION[\s\S]{0,300}kontinuum', phone.log()):
            raise RuntimeError(phone.log()[-6000:])

    def starts(name):
        begun = time.time()
        while not any('pictures' in t for t, _ in phone.words()) and time.time() - begun < 60:
            time.sleep(0.3)
        print(f'{name}: the first numbers after {time.time() - begun:.0f} s', flush=True)

    def key(name, seconds=0.0):
        x, y = KEYS[name]
        phone.shell(f'input swipe {x * 720 // 1000} {y * 1600 // 1000} {x * 720 // 1000} {y * 1600 // 1000} {int(1000 * seconds) + 60}')

    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.shell(f'pm clear {APP}; logcat -c; am start -W -n {APP}/.StartActivity')
    time.sleep(2)
    phone.tap('New kosmos')
    starts('new')
    seen('home')
    for _ in range(3):
        phone.pinch(500, 600, 40, 160)
    seen('zoomed-in')
    key('carve')
    phone.fingers(*[((250 + 40 * i, 480 + 5 * abs(6 - i)),) for i in range(13)])
    key('add')
    phone.fingers(*[((300 + 35 * i, 640 - 3 * i),) for i in range(13)])
    key('look')
    seen('carved-and-added')
    key('plus', 6)
    seen('plus-key')
    key('carve')
    phone.fingers(*[((400 + 20 * i, 420 + 20 * i),) for i in range(11)])
    key('look')
    seen('carved-there')
    before = pixels(phone)
    phone.tap('Back')
    time.sleep(3)
    phone.shot(folder / 'kosmos-list.png')
    entry = next(t for t, _ in phone.words() if t.startswith('Kosmos 1'))
    print('the list says:', ' '.join(entry.split()))
    if not any(t == 'Copy report' for t, _ in phone.words()):
        sys.exit('WRONG: there is no report to copy')
    phone.tap(entry)
    starts('again')
    seen('opened-again', 12)
    after = pixels(phone)
    other = 100 * sum(abs(a - b) > 24 for a, b in zip(before, after)) / len(before)
    print(f'{other:.1f} % of the pixels are not as before')
    key('minus', 12)
    seen('out')
    key('minus', 25)
    seen('space')
    phone.tap('Home')
    seen('home-again', 10)
    phone.tap('Back')
    time.sleep(3)
    print(re.sub(r'^I/kontinuum: ', '', phone.log()[phone.log().rfind('KONTINUUM'):], flags=re.M))
    if other > 5:
        sys.exit('WRONG: the kosmos does not look as before')


def walk(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)

    def seen(name):
        phone.shot(folder / f'walk-{name}.png')
        if re.search(r'Fatal signal.*kontinuum\)|FATAL EXCEPTION[\s\S]{0,300}kontinuum', phone.log()):
            raise RuntimeError(phone.log()[-6000:])
        return pixels(phone)

    def hold(x, y, seconds, name):                                              # the stick stays where it is while the picture is taken
        a, b = 172, 923                                                         # the middle of the stick
        send = lambda *words: phone.adb('emu', 'event', 'send', *words, 'EV_SYN:0:0')
        at = lambda x, y: (f'EV_ABS:ABS_MT_POSITION_X:{int(x * 32.767)}', f'EV_ABS:ABS_MT_POSITION_Y:{int(y * 32.767)}')
        send('EV_ABS:ABS_MT_SLOT:0', 'EV_ABS:ABS_MT_TRACKING_ID:77', 'EV_ABS:ABS_MT_PRESSURE:500', *at(a, b))
        send('EV_ABS:ABS_MT_SLOT:0', *at(x, y))
        time.sleep(seconds)
        said = seen(name)
        send('EV_ABS:ABS_MT_SLOT:0', 'EV_ABS:ABS_MT_TRACKING_ID:-1')
        return said
    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.shell(f'pm clear {APP}; logcat -c; am start -W -n {APP}/.StartActivity')
    time.sleep(2)
    phone.tap('Walk around')
    time.sleep(12)
    first = seen('begin')
    hold(172, 900, 4, 'half-way')
    hold(172, 870, 9, 'beyond-the-ring')
    phone.fingers(*[((400 + 25 * i, 500),) for i in range(13)])
    time.sleep(5)
    still = seen('turned-and-stopped')
    time.sleep(3)
    later = seen('later')
    other = lambda one, two: 100 * sum(abs(a - b) > 24 for a, b in zip(one, two)) / len(one)
    print(f'{other(first, still):.1f} % of the pixels are new after the walk, {other(still, later):.1f} % change while it stands')
    phone.tap('Back')
    time.sleep(2)
    if not any(t == 'New kosmos' for t, _ in phone.words()) or other(first, still) < 5 or other(still, later) > 5:
        sys.exit('WRONG: it does not walk, does not stop, or does not go back')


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
    elif args[:1] == ['kosmos']:
        kosmos(Path(args[1] if len(args) > 1 else build.BUILD / 'phone'))
    elif args[:1] == ['walk']:
        walk(Path(args[1] if len(args) > 1 else build.BUILD / 'phone'))
    elif args == ['leave']:
        leave()
    else:
        sys.exit(__doc__)
