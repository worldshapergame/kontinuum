#!/usr/bin/env python3
"""Tries the app on a virtual phone with Android 16. Taken from Agon and made smaller.

  phone.py on                 starts the phone (needs Linux with /dev/kvm, 3 GB of memory, 3 GB in the temporary folder). It ends by itself 20 minutes after its last use
  phone.py check [folder]     installs build/kontinuum-check-emulator.apk, runs the whole check, takes pictures on the way and saves the report
  phone.py leave              starts the check, goes to the home screen in the middle, comes back, and starts it again
  phone.py play [folder]      Stage 1: starts the endless stone, zooms in and out, carves, adds, goes back to the body, leaves, comes back, begins a new kosmos, and lets the test
                              play for some seconds. Takes a picture after each step
  phone.py off                ends the phone and deletes everything about it

Its graphics chip is made of software, so the speeds say nothing about a real phone.
"""
import json
import os
import re
import shutil
import signal
import socket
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
    # Android ends an app that does not answer a finger within 5 seconds. On a busy computer that says nothing about the app: 10 times as long here. Android's upper half starts once more for it.
    phone.adb('root')
    time.sleep(1)
    phone.shell('setprop ro.hw_timeout_multiplier 10; setprop sys.boot_completed 0; stop; start', check=False)
    while time.time() - begun < 1200 and phone.shell('getprop sys.boot_completed', check=False).strip() != '1':
        time.sleep(0.5)
    print(f'ready after {time.time() - begun:.0f} s', flush=True)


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
        return (a + c) // 2, (b + d) // 2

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


def play(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    wide, high = map(int, re.search(r'(\d+)x(\d+)', phone.shell('wm size')).groups())
    unit = wide / 360                                                           # as in KosmosActivity
    steps, spot = [], []

    def words():
        phone.shell('rm -f /sdcard/ui.xml; uiautomator dump /sdcard/ui.xml >/dev/null 2>&1', check=False)
        return re.findall(r'text="([^"]+)"', phone.shell('cat /sdcard/ui.xml', check=False))

    def hold(right, below, ms):                                                 # a place counted from the lower right corner
        x, y = wide - int(right * unit), high - int(below * unit)
        phone.shell(f'input swipe {x} {y} {x} {y} {ms}')

    def stone():                                                                # waits for the first picture
        for _ in range(60):
            said = words()
            if any('across' in w for w in said):
                return
            time.sleep(0.5)
        raise RuntimeError(f'the endless stone did not start: {said}')

    def step(name, moving=False):                                               # moving: the words change all the time, and Android cannot read them then
        time.sleep(1)
        phone.shot(folder / f'{len(steps)}-{name}.png')
        if re.search(r'Fatal signal|FATAL EXCEPTION', phone.log()):
            raise RuntimeError(phone.log()[-6000:])
        if moving:
            steps.append((name, '', 0))
            return print(f'{name}: see the picture', flush=True)
        said = words()
        across, line = next((w for w in said if 'across' in w), ''), next((w for w in said if 'bytes' in w), '')
        if not across:
            raise RuntimeError(f'after {name!r} the endless stone is gone: {said}')
        size = int(re.search(r'(\d+) bytes', line).group(1)) if line else -1
        steps.append((name, across, size))
        print(f'{name}: {across}, {line}', flush=True)
        return across, size

    def menu(*taps):
        phone.shell(f'input tap {int(322 * unit)} {int(55 * unit)}')            # Menu
        for words_there in taps:
            time.sleep(1)
            if words_there == 'End the test':                                   # it stands where the other words stood
                phone.shell(f'input tap {spot[0]} {spot[1]}')
            else:
                spot[:] = phone.tap(words_there)
        time.sleep(1)

    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.shell(f'pm clear {APP}; logcat -c; am start -W -n {APP}/.CheckActivity')
    time.sleep(1)
    phone.tap('The endless stone')
    stone()
    _, empty = step('start')
    hold(149, 32, 50)                                                           # Carve
    for i in range(3):
        phone.shell(f'input swipe {200 + i * 60} 700 {300 + i * 60} 900 500')
    _, carved = step('carved')
    hold(95, 32, 50)                                                            # Add
    phone.shell('input swipe 150 1000 450 950 700')
    _, added = step('added')
    hold(203, 32, 50)                                                           # Look
    hold(35, 213, 3000)                                                         # +
    near, _ = step('zoomed-in')
    hold(35, 161, 10000)                                                        # -
    far, _ = step('zoomed-out')
    menu('Back to my body')
    home, _ = step('body')
    phone.shell('input keyevent HOME')
    time.sleep(2)
    phone.shell(f'am start -W -n {APP}/.CheckActivity')
    time.sleep(1)
    phone.tap('The endless stone')
    stone()
    again, kept = step('came-back')
    menu('Copy the report')
    print(phone.log()[phone.log().rfind('KONTINUUM'):])
    menu('Test: ten minutes by itself')
    time.sleep(12)
    step('test', True)
    menu('End the test')
    after, _ = step('after-the-test')
    menu('A new kosmos', 'New kosmos')
    _, new = step('new-kosmos')
    right = empty < carved < added == kept and near != far != home == again == after and new < carved
    print('all of it: fine' if right else f'WRONG: {steps}')
    phone.shell(f'am force-stop {APP}')
    sys.exit(0 if right else 1)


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
    elif args == ['leave']:
        leave()
    elif args[:1] == ['play']:
        play(Path(args[1] if len(args) > 1 else build.BUILD / 'phone'))
    else:
        sys.exit(__doc__)
