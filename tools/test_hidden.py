"""Run a Godot self-test or screenshot on a separate Windows desktop."""
import ctypes
from ctypes import wintypes as win
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import uuid


class StartupInfo(ctypes.Structure):
    _fields_ = [
        ("cb", win.DWORD), ("lpReserved", win.LPWSTR), ("lpDesktop", win.LPWSTR),
        ("lpTitle", win.LPWSTR), ("dwX", win.DWORD), ("dwY", win.DWORD),
        ("dwXSize", win.DWORD), ("dwYSize", win.DWORD), ("dwXCountChars", win.DWORD),
        ("dwYCountChars", win.DWORD), ("dwFillAttribute", win.DWORD), ("dwFlags", win.DWORD),
        ("wShowWindow", win.WORD), ("cbReserved2", win.WORD), ("lpReserved2", win.LPVOID),
        ("hStdInput", win.HANDLE), ("hStdOutput", win.HANDLE), ("hStdError", win.HANDLE),
    ]


class ProcessInfo(ctypes.Structure):
    _fields_ = [("process", win.HANDLE), ("thread", win.HANDLE),
                ("pid", win.DWORD), ("tid", win.DWORD)]


def run():
    args = sys.argv[1:]
    if not any(arg in ("--selftest", "--demo-check") or arg.startswith("--shot=") for arg in args):
        raise SystemExit("Expected --selftest, --demo-check or --shot=<path>")
    root = Path(__file__).resolve().parents[1]
    package = "GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
    godot = Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages" / package / "Godot_v4.7.2-stable_win64.exe"
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    user = ctypes.WinDLL("user32", use_last_error=True)
    user.CreateDesktopW.restype = win.HANDLE
    desktop_name = "ManseonTest_" + uuid.uuid4().hex
    desktop = user.CreateDesktopW(desktop_name, None, None, 0, 0x01FF, None)
    if not desktop:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / "game.log"
            command = [str(godot), "--path", str(root), "--log-file", str(log),
                       "--audio-driver", "Dummy", "--fixed-fps", "60", *args]
            startup = StartupInfo(cb=ctypes.sizeof(StartupInfo), lpDesktop=desktop_name)
            proc = ProcessInfo()
            if not kernel.CreateProcessW(str(godot), ctypes.create_unicode_buffer(subprocess.list2cmdline(command)),
                                         None, None, False, 0, None, str(root),
                                         ctypes.byref(startup), ctypes.byref(proc)):
                raise ctypes.WinError(ctypes.get_last_error())
            handle = win.HANDLE(proc.process)
            kernel.CloseHandle(win.HANDLE(proc.thread))
            try:
                if kernel.WaitForSingleObject(handle, 180_000) != 0:
                    kernel.TerminateProcess(handle, 1)
                    kernel.WaitForSingleObject(handle, 5000)
                    raise RuntimeError("Godot test did not finish within three minutes")
                code = win.DWORD()
                if not kernel.GetExitCodeProcess(handle, ctypes.byref(code)):
                    raise ctypes.WinError(ctypes.get_last_error())
                if log.exists():
                    print(log.read_text(encoding="utf-8", errors="replace"))
                return code.value
            finally:
                kernel.CloseHandle(handle)
    finally:
        user.CloseDesktop(win.HANDLE(desktop))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(run())
