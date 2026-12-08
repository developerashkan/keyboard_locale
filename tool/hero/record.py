"""Records the README hero GIF from the real example app on Windows.

The keystrokes are real: they go through whatever keyboard layout the plugin
switched to, so the Persian field gets Persian letters from the same keys.
Needs a Persian (fa-IR) keyboard enabled and an interactive desktop.

    flutter build windows --release            (in example/)
    python tool/hero/record.py shot            screenshot to find coordinates
    python tool/hero/record.py record build/hero
    python tool/hero/make_gif.py build/hero doc/hero.gif
"""
import ctypes
import ctypes.wintypes as wt
import subprocess
import sys
import threading
import time
from pathlib import Path

from PIL import ImageGrab

ROOT = Path(__file__).resolve().parents[2]
EXE = ROOT / "example/build/windows/x64/runner/Release/keyboard_language_example.exe"
W, H = 720, 720

user32 = ctypes.WinDLL("user32", use_last_error=True)
user32.SetProcessDPIAware()


class KEYBDINPUT(ctypes.Structure):
    _fields_ = [("wVk", wt.WORD), ("wScan", wt.WORD), ("dwFlags", wt.DWORD), ("time", wt.DWORD),
                ("dwExtraInfo", ctypes.c_size_t)]


class MOUSEINPUT(ctypes.Structure):
    _fields_ = [("dx", wt.LONG), ("dy", wt.LONG), ("mouseData", wt.DWORD), ("dwFlags", wt.DWORD),
                ("time", wt.DWORD), ("dwExtraInfo", ctypes.c_size_t)]


class _U(ctypes.Union):
    _fields_ = [("ki", KEYBDINPUT), ("mi", MOUSEINPUT), ("pad", ctypes.c_byte * 32)]


class INPUT(ctypes.Structure):
    _fields_ = [("type", wt.DWORD), ("u", _U)]


def send(*inputs):
    arr = (INPUT * len(inputs))(*inputs)
    user32.SendInput(len(inputs), arr, ctypes.sizeof(INPUT))


def key(ch):
    """Presses the physical key that types `ch` on a US layout (by scan code),
    so the active layout decides the character."""
    vk = user32.VkKeyScanExW(ord(ch), user32.LoadKeyboardLayoutW("00000409", 0))
    shift = bool(vk & 0x100)
    scan = user32.MapVirtualKeyW(vk & 0xFF, 0)
    seq = []
    if shift:
        seq.append(INPUT(1, _U(ki=KEYBDINPUT(0, 0x2A, 0x0008, 0, 0))))
    seq.append(INPUT(1, _U(ki=KEYBDINPUT(0, scan, 0x0008, 0, 0))))
    seq.append(INPUT(1, _U(ki=KEYBDINPUT(0, scan, 0x0008 | 0x0002, 0, 0))))
    if shift:
        seq.append(INPUT(1, _U(ki=KEYBDINPUT(0, 0x2A, 0x0008 | 0x0002, 0, 0))))
    send(*seq)


def type_keys(text, delay=0.11):
    for ch in text:
        key(ch)
        time.sleep(delay)


def click(x, y):
    user32.SetCursorPos(x, y)
    time.sleep(0.05)
    send(INPUT(0, _U(mi=MOUSEINPUT(0, 0, 0, 0x0002, 0, 0))), INPUT(0, _U(mi=MOUSEINPUT(0, 0, 0, 0x0004, 0, 0))))


def find_window():
    for _ in range(100):
        hwnd = user32.FindWindowW(None, "keyboard_language_example")
        if hwnd:
            return hwnd
        time.sleep(0.2)
    raise SystemExit("window not found")


def client_rect(hwnd):
    r = wt.RECT()
    user32.GetClientRect(hwnd, ctypes.byref(r))
    pt = wt.POINT(0, 0)
    user32.ClientToScreen(hwnd, ctypes.byref(pt))
    return pt.x, pt.y, pt.x + r.right, pt.y + r.bottom


def launch():
    proc = subprocess.Popen([str(EXE)])
    hwnd = find_window()
    user32.ShowWindow(hwnd, 9)
    user32.MoveWindow(hwnd, 40, 40, W, H, True)
    user32.SetForegroundWindow(hwnd)
    time.sleep(2.5)
    return proc, hwnd


def main():
    mode = sys.argv[1]
    proc, hwnd = launch()
    box = client_rect(hwnd)
    try:
        if mode == "shot":
            ImageGrab.grab(box).save(ROOT / "build/hero-shot.png")
            print("client box", box)
            return
        out = Path(sys.argv[2])
        out.mkdir(parents=True, exist_ok=True)
        for f in out.glob("f*.png"):
            f.unlink()
        stop = threading.Event()

        def grab():
            i = 0
            while not stop.is_set():
                t = time.time()
                ImageGrab.grab(box).save(out / f"f{i:04d}.png")
                i += 1
                time.sleep(max(0, 1 / 12 - (time.time() - t)))

        x0, y0 = box[0], box[1]

        # Coordinates of the fields inside the client area, from the shot.
        fa = (x0 + 300, y0 + int(sys.argv[3]))
        en = (x0 + 300, y0 + int(sys.argv[4]))
        empty = (x0 + 660, y0 + 60)
        t = threading.Thread(target=grab)
        t.start()
        time.sleep(1.2)
        click(*fa)
        time.sleep(0.9)
        type_keys("shvh hplnd")  # سارا احمدی through the Persian layout
        time.sleep(0.8)
        click(*en)
        time.sleep(0.9)
        type_keys("Sara Ahmadi")
        time.sleep(0.8)
        click(*empty)
        time.sleep(1.6)
        stop.set()
        t.join()
    finally:
        proc.terminate()


if __name__ == "__main__":
    main()
