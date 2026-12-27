#!/usr/bin/env python3
"""Tries the app on a virtual phone with Android 16. Taken from Agon and made smaller.

  phone.py on                 starts the phone (needs Linux with /dev/kvm, 3 GB of memory, 3 GB in the temporary folder). It ends by itself 20 minutes after its last use
  phone.py check [folder]     installs build/kontinuum-check-emulator.apk, runs the whole check, takes pictures on the way and saves the report
  phone.py leave              starts the check, goes to the home screen in the middle, comes back, and starts it again
  phone.py kosmos [minutes]   plays the endless stone: zooms with two fingers, carves, adds, kills the app, opens it again and compares, goes out to space and home, walks. Then so many
                              minutes of play. Pictures in build/phone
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
        self.shell('uiautomator dump /data/local/tmp/ui.xml')
        tree = self.shell('cat /data/local/tmp/ui.xml')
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


    # Two fingers. Android's own `input` knows only one, so these are raw events, written into the touch screen as its driver would.
    def touch_screen(self):
        self.adb('root', check=False)
        time.sleep(2)
        self.adb('wait-for-device')
        for block in re.split(r'add device \d+: ', self.shell('getevent -pl', check=False))[1:]:
            if 'multi_touch_1"' in block:
                self.touch = block.split('\n')[0].strip(), *(int(re.search(rf'ABS_MT_POSITION_{a}.*?max (\d+)', block).group(1)) for a in 'XY')
                return
        raise RuntimeError('no touch screen found')

    def pinch(self, start, end, times=1, middle=(0.5, 0.55), move=(0, 0), seconds=0.5):
        """start, end: how far the fingers are apart, as parts of the width. move: so far they go together."""
        name, wide, high = self.touch
        event = lambda kind, code, value: struct.pack('<qqHHi', 0, 0, kind, code, value)
        for _ in range(times):
            steps, line = max(int(seconds / 0.04), 2), ''
            for i in range(steps + 2):
                t, data = min(i / steps, 1), b''
                for finger in range(2):
                    data += event(3, 0x2f, finger)
                    if i == 0:
                        data += event(3, 0x39, int(time.time() * 10) % 60000 + finger)
                    if i > steps:
                        data += event(3, 0x39, -1)
                    else:
                        x, y = middle[0] + move[0] * t + (finger - 0.5) * (start + (end - start) * t), middle[1] + move[1] * t
                        data += event(3, 0x35, int(x * wide)) + event(3, 0x36, int(y * high)) + event(3, 0x3a, 50)
                if i == 0 or i > steps:
                    data += event(1, 0x14a, int(i == 0))
                line += "printf '%s' > %s; sleep 0.03; " % (''.join('\\%03o' % b for b in data + event(0, 0, 0)), name)
            self.shell(line)

    def pixels(self):
        """(width, height, bytes): four bytes for each pixel."""
        raw = self.adb('exec-out', 'screencap', raw=True)
        wide, high = struct.unpack('<II', raw[:8])
        return wide, high, raw[-wide * high * 4:]

    def words(self):
        self.shell('uiautomator dump /data/local/tmp/ui.xml')
        return [w.replace('&#10;', '\n') for w in re.findall(r'text="([^"]+)"', self.shell('cat /data/local/tmp/ui.xml'))]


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
        phone.shell('uiautomator dump /data/local/tmp/ui.xml')
        kept = phone.shell('cat /data/local/tmp/ui.xml')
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


def kosmos(minutes, folder):
    phone, wrong = device(), []
    folder.mkdir(parents=True, exist_ok=True)
    files = f'/data/data/{APP}/files'

    def right(is_so, what):
        print('  right:' if is_so else '  WRONG:', what, flush=True)
        if not is_so:
            wrong.append(what)

    def open_it():
        phone.shell(f'logcat -c; am start -W -n {APP}/.CheckActivity')
        time.sleep(1.5)
        for _ in range(5):                                                      # just after its start Android is so busy that a touch may get lost
            if any(w.lower() == 'open the kosmos' for w in phone.words()):
                phone.tap('Open the kosmos')
                time.sleep(3)
        time.sleep(6)

    def said():
        """What stands at the top right: (how wide the picture is, strokes, bytes), and all of it."""
        for _ in range(5):
            text = next((w for w in phone.words() if 'picture is' in w), '')
            m = re.search(r'picture is (.+) wide[\s\S]*?(\d+) strokes?, the file has ([\d.]+) (bytes|KB)', text)
            if m:
                return (m.group(1), int(m.group(2)), round(float(m.group(3)) * (1000 if m.group(4) == 'KB' else 1))), text
            time.sleep(1)
        raise RuntimeError('no words on the screen: ' + phone.log()[-2000:])

    def differs(a, b):
        """How many of 100 points of the ground, between the buttons, are another brightness now?"""
        wide, high = a[:2]
        at = [(y * wide + x) * 4 + 1 for y in range(high * 35 // 100, high * 60 // 100, 3) for x in range(wide // 20, wide * 3 // 4, 3)]
        return 100 * sum(abs(a[2][i] - b[2][i]) > 40 for i in at) / len(at)

    phone.adb('install', '-r', build.BUILD / 'kontinuum-check-emulator.apk')
    phone.touch_screen()
    phone.shell(f'pm clear {APP}')
    open_it()
    begin, text = said()
    phone.shot(folder / 'kosmos-0-start.png')
    right(begin[1] == 0 and begin[2] < 200 and begin[0].endswith(' m'), f'a new kosmos: {begin}')

    phone.pinch(0.2, 0.8, 3)
    time.sleep(3)
    near, text = said()
    phone.shot(folder / 'kosmos-1-near.png')
    phone.pinch(0.2, 0.8, 9)
    time.sleep(4)
    nearer, text = said()
    phone.shot(folder / 'kosmos-2-nearer.png')
    right(len({begin[0], near[0], nearer[0]}) == 3, f'two fingers come closer: {begin[0]}, {near[0]}, {nearer[0]}')
    phone.tap('Home')
    time.sleep(9)
    home, text = said()
    right(home[0] == begin[0], f'and the way home: {home[0]}')

    phone.tap('Carve')
    phone.shell('input swipe 200 900 500 1000 700')
    phone.tap('Add')
    phone.shell('input swipe 200 1200 480 1250 700')
    time.sleep(8)
    two, text = said()
    phone.shot(folder / 'kosmos-3-carved.png')
    size = int(phone.shell(f'stat -c %s {files}/my.kosmos'))
    right(two[1] == 2 and size == two[2] and size < 400, f'carved once, added once: {two[1]} strokes, {size} bytes on the disk')
    phone.shell('input swipe 380 760 560 800 500')
    before = phone.pixels()
    phone.shell(f'kill -9 $(pidof {APP})')
    print('   killed. On the disk:', ' '.join(phone.shell(f'cd {files}; stat -c "%n %s" *').split()))
    time.sleep(1)
    open_it()
    time.sleep(6)
    after = phone.pixels()
    three, text = said()
    phone.shot(folder / 'kosmos-4-opened-again.png')
    right(three[1] == 3, f'killed at once after the third stroke and opened again: {three[1]} strokes, {three[2]} bytes')
    off = differs(before, after)
    right(off < 8, f'the same picture as before: {off:.1f} % of the points differ')

    phone.pinch(0.8, 0.2, 9)
    time.sleep(3)
    far, text = said()
    phone.shot(folder / 'kosmos-5-from-above.png')
    phone.pinch(0.8, 0.2, 8)
    time.sleep(3)
    farther, text = said()
    phone.shot(folder / 'kosmos-6-space.png')
    right(len({home[0], far[0], farther[0]}) == 3, f'and out: {far[0]}, {farther[0]}')
    phone.tap('Home')
    time.sleep(9)
    home, text = said()
    right(home[0] == begin[0], f'home again: {home[0]}')
    phone.tap('Look')
    phone.shell('input swipe 500 900 250 850 600')
    time.sleep(3)
    phone.shot(folder / 'kosmos-7-home.png')

    pid, begun, k, most = phone.shell(f'pidof {APP}').strip(), time.time(), 0, 0
    while time.time() - begun < minutes * 60:
        way = k % 10
        if way in (0, 5): phone.shell('input swipe 500 800 200 850 900')
        elif way in (1, 6): phone.shell('input swipe 124 1476 124 1420 2500')                     # the stick
        elif way == 2: phone.pinch(0.2, 0.8, 4)
        elif way == 3: phone.tap('Carve'); phone.shell('input swipe 200 900 500 1000 700')
        elif way == 4: phone.pinch(0.5, 0.5, 1, move=(0.2, 0.05))                                  # around the place between them
        elif way == 7: phone.tap('Add'); phone.shell('input swipe 200 1000 420 800 700')
        elif way == 8: phone.pinch(0.8, 0.2, 9); phone.tap('Look')
        else: phone.tap('Home'); time.sleep(4)
        k += 1
        if k % 10 == 0:
            memory = int((re.search(r'TOTAL PSS:\s+(\d+)', phone.shell(f'dumpsys meminfo {APP}', check=False)) or re.search(r'(0)', '0')).group(1)) // 1024
            most = max(most, memory)
            now, text = said()
            print(f'   {(time.time() - begun) / 60:.1f} min: {memory} MB, ' + text.replace('\n', ' | '), flush=True)
    if minutes:
        log = phone.log()
        right(phone.shell(f'pidof {APP}').strip() == pid and 'Fatal signal' not in log, f'{minutes} minutes of play, {k} gestures, without a stop. At most {most} MB')
        phone.shot(folder / 'kosmos-8-played.png')
        now, text = said()
        phone.shell(f'am force-stop {APP}')
        time.sleep(1)
        open_it()
        again, text = said()
        right(again[1] == now[1], f'closed and opened: {again[1]} strokes, {again[2]} bytes')
    phone.tap('Back')
    time.sleep(3)
    phone.tap('Walk around')
    time.sleep(6)
    phone.shot(folder / 'kosmos-9-walk.png')
    right(any('m/s' in w for w in phone.words()), 'walk mode still opens after it')
    phone.shell(f'am force-stop {APP}')
    print(f'{len(wrong)} wrong' if wrong else 'all right')
    return 1 if wrong else 0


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
    elif args[:1] == ['kosmos']:
        sys.exit(kosmos(float(args[1]) if len(args) > 1 else 0, build.BUILD / 'phone'))
    else:
        sys.exit(__doc__)
