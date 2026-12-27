#!/usr/bin/env python3
"""Tries the app on a virtual phone with Android 16. Taken from Agon and made smaller.

  phone.py on                 starts the phone (needs Linux with /dev/kvm, 3 GB of memory, 3 GB in the temporary folder). It ends by itself 20 minutes after its last use
  phone.py check [folder]     installs build/kontinuum-check-emulator.apk, runs the whole check, takes pictures on the way and saves the report
  phone.py leave              starts the check, goes to the home screen in the middle, comes back, and starts it again
  phone.py play [folder]      the endless stone: goes in and out, carves, adds, leaves, opens it again. Takes pictures on the way, and looks at the file and at the report
  phone.py walk [folder]      walk mode: the stick, looking around, going up. Takes pictures on the way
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

    def begin(self, *buttons):
        """The app as on the first day, and the way to one of its parts."""
        self.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
        self.shell(f'pm clear {APP}; logcat -c; am start -W -n {APP}/.CheckActivity')
        time.sleep(1)
        for words in buttons:
            self.tap(words)

    # Places on the screen as Pad.java and KosmosPad.java have them: in 360ths of its width, from the left or the right, and from below.
    def at(self, x, below):
        return round((x if x >= 0 else 360 + x) * 2), round(1600 - below * 2)

    def swipe(self, x0, y0, x1, y1, ms):
        """0 to 1, from the upper left."""
        self.shell(f'input swipe {x0 * 720:.0f} {y0 * 1600:.0f} {x1 * 720:.0f} {y1 * 1600:.0f} {ms}')

    def hold(self, x, below, ms):
        a, b = self.at(x, below)
        self.shell(f'input swipe {a} {b} {a + 2} {b} {ms}')

    def press(self, x, below):
        a, b = self.at(x, below)
        self.shell(f'input tap {a} {b}')

    def stuck(self):
        """Where the app stood when Android said "is not responding". On a busy computer it only waits for the drawing of the virtual phone."""
        if f'ANR in {APP}' not in self.adb('logcat', '-d', '-v', 'tag', '-s', 'ActivityManager:E', check=False):
            return ''
        self.adb('root', check=False)                                               # only the virtual phone allows that
        self.adb('wait-for-device')
        told = self.shell(f'cat $(grep -l "Cmd line: {APP}" $(ls -t /data/anr/anr_*) | head -1)', check=False)
        parts = [part[:1800] for part in told.split('\n\n') if part.startswith(('"main"', '"RenderThread"'))]
        return 'NOT RESPONDING. It stood here:\n' + ('\n\n'.join(parts[:2]) or '(it could not even say that)')

    def words(self):
        self.shell('uiautomator dump /sdcard/ui.xml')
        return [w for w in re.findall(r'text="([^"]*)"', self.shell('cat /sdcard/ui.xml')) if w]


def device():
    now = state()
    if not now:
        sys.exit('start the phone first: phone.py on')
    return Device(now['serial'], now['port'])


def wait(phone, words, seconds, times=1):
    end = time.time() + seconds
    while time.time() < end:
        said = phone.log()
        if said.count(words) >= times:
            return said
        if re.search(r'Fatal signal.*kontinuum\)|FATAL EXCEPTION[\s\S]{0,300}kontinuum', said):        # not when only the Bluetooth of the virtual phone crashes
            raise RuntimeError(said[-6000:])
        if stuck := phone.stuck():
            raise RuntimeError(stuck)
        time.sleep(1)
    raise RuntimeError(f'{words!r} did not come within {seconds} s\n{phone.log()[-3000:]}')


def check(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.begin('Check this phone', 'Start the check')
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
    phone.begin('Check this phone', 'Start the check')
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


PLUS, MINUS, CARVE, ADD = (-87, 89), (-87, 37), (-87, 153), (-35, 153)            # where Pad.java and KosmosPad.java have the middle of them


def play(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.begin()
    phone.shot(folder / '0-first-page.png')
    phone.tap('Begin')
    wait(phone, 'test Kosmos', 90, 2)          # once when it begins to open, once when the stone is there
    time.sleep(6)
    phone.shot(folder / '1-ground.png')
    phone.hold(*PLUS, 6000)
    time.sleep(3)
    phone.shot(folder / '2-closer.png')
    phone.press(*CARVE)
    phone.swipe(0.25, 0.45, 0.7, 0.55, 3000)
    phone.press(*ADD)
    phone.swipe(0.3, 0.65, 0.6, 0.72, 3000)
    phone.press(*ADD)                                                           # puts it away
    time.sleep(4)
    phone.shot(folder / '3-carved.png')
    phone.tap('Back')
    said = wait(phone, 'finished with 2', 60)
    time.sleep(1)
    phone.shot(folder / '4-first-page.png')
    size = next((w for w in phone.words() if w.startswith('Kosmos 1')), 'NO KOSMOS IS THERE')
    print('the button of the first page:', size)
    phone.shell(f'am force-stop {APP}; logcat -c; am start -W -n {APP}/.CheckActivity')       # as if it had been closed for a day
    time.sleep(1)
    phone.tap(size)
    wait(phone, 'test Kosmos', 90, 2)
    time.sleep(6)
    phone.shot(folder / '5-opened-again.png')
    phone.hold(*MINUS, 12000)
    time.sleep(3)
    phone.shot(folder / '6-far-out.png')
    phone.shell('input keyevent HOME')                                          # a call, or the person looks at something else
    wait(phone, 'finished with 2', 60)
    phone.shell(f'logcat -c; am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n {APP}/.CheckActivity')          # a tap on its icon
    wait(phone, 'test Kosmos', 90, 2)
    time.sleep(6)
    phone.press(-42, 745)                                                       # the numbers
    time.sleep(3)
    phone.shot(folder / '7-numbers.png')
    phone.shell('input keyevent BACK')
    wait(phone, 'finished with 2', 60)
    time.sleep(1)
    print('\n'.join(re.findall(r'(?:FATAL|VUID|Fatal).*', phone.log())) or phone.stuck() or 'no crash, and it always answered')
    phone.shell(f'am force-stop {APP}')


def walk(folder):
    phone = device()
    folder.mkdir(parents=True, exist_ok=True)
    phone.begin('Walk around')
    wait(phone, 'test Walk', 60)
    time.sleep(15)
    phone.shot(folder / 'walk-1.png')
    a, b = phone.at(62, 62)
    phone.shell(f'input swipe {a} {b} {a} {b - 60} 5000')
    phone.swipe(0.3, 0.3, 0.7, 0.35, 1500)
    phone.shot(folder / 'walk-2.png')
    phone.hold(-35, 89, 4000)
    time.sleep(2)
    phone.shot(folder / 'walk-3.png')
    phone.tap('Back')
    wait(phone, 'finished with 2', 60)
    print('walk mode came and went')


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
    elif args[:1] == ['walk']:
        walk(Path(args[1] if len(args) > 1 else build.BUILD / 'phone'))
    else:
        sys.exit(__doc__)
