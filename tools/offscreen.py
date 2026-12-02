"""在一个看不见的 Windows 桌面上跑 Godot：真的渲染（能截图），但用户的屏幕上什么都不出现。

用法（在项目根目录）：
    python -I tools/offscreen.py <GODOT> [--timeout 秒] -- <给 Godot 的参数...>
例：
    python -I tools/offscreen.py <GODOT> -- --path . res://mockups/neon_studio.tscn -- --shot shots/neon.png

做法：CreateDesktop 新建一个桌面（不切过去），CreateProcess 时把 lpDesktop 指到它，Godot 的窗口就开在那个桌面上：
不在用户的桌面上显示、不进任务栏、不抢焦点、不动鼠标键盘。声音用 Dummy 驱动（不出声）。
进程放进一个 Job（脚本退出时一起结束），超时就结束它，不会留下看不见的 Godot。
Godot 的输出写到临时日志文件，跑完打印出来；退出码照 Godot 的（超时是 124）。
"""
import ctypes
import os
import subprocess
import sys
import tempfile
import time
from ctypes import wintypes as wt

user32 = ctypes.WinDLL("user32", use_last_error=True)
kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)

GENERIC_ALL = 0x10000000
CREATE_NO_WINDOW = 0x08000000
CREATE_SUSPENDED = 0x00000004
WAIT_TIMEOUT = 0x102
JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x2000
JobObjectExtendedLimitInformation = 9


class STARTUPINFOW(ctypes.Structure):
    _fields_ = [
        ("cb", wt.DWORD), ("lpReserved", wt.LPWSTR), ("lpDesktop", wt.LPWSTR), ("lpTitle", wt.LPWSTR),
        ("dwX", wt.DWORD), ("dwY", wt.DWORD), ("dwXSize", wt.DWORD), ("dwYSize", wt.DWORD),
        ("dwXCountChars", wt.DWORD), ("dwYCountChars", wt.DWORD), ("dwFillAttribute", wt.DWORD),
        ("dwFlags", wt.DWORD), ("wShowWindow", wt.WORD), ("cbReserved2", wt.WORD),
        ("lpReserved2", ctypes.c_void_p), ("hStdInput", wt.HANDLE), ("hStdOutput", wt.HANDLE), ("hStdError", wt.HANDLE),
    ]


class PROCESS_INFORMATION(ctypes.Structure):
    _fields_ = [("hProcess", wt.HANDLE), ("hThread", wt.HANDLE), ("dwProcessId", wt.DWORD), ("dwThreadId", wt.DWORD)]


class IO_COUNTERS(ctypes.Structure):
    _fields_ = [(n, ctypes.c_ulonglong) for n in (
        "ReadOperationCount", "WriteOperationCount", "OtherOperationCount",
        "ReadTransferCount", "WriteTransferCount", "OtherTransferCount")]


class JOBOBJECT_BASIC_LIMIT_INFORMATION(ctypes.Structure):
    _fields_ = [
        ("PerProcessUserTimeLimit", ctypes.c_longlong), ("PerJobUserTimeLimit", ctypes.c_longlong),
        ("LimitFlags", wt.DWORD), ("MinimumWorkingSetSize", ctypes.c_size_t), ("MaximumWorkingSetSize", ctypes.c_size_t),
        ("ActiveProcessLimit", wt.DWORD), ("Affinity", ctypes.c_size_t), ("PriorityClass", wt.DWORD), ("SchedulingClass", wt.DWORD),
    ]


class JOBOBJECT_EXTENDED_LIMIT_INFORMATION(ctypes.Structure):
    _fields_ = [
        ("BasicLimitInformation", JOBOBJECT_BASIC_LIMIT_INFORMATION), ("IoInfo", IO_COUNTERS),
        ("ProcessMemoryLimit", ctypes.c_size_t), ("JobMemoryLimit", ctypes.c_size_t),
        ("PeakProcessMemoryUsed", ctypes.c_size_t), ("PeakJobMemoryUsed", ctypes.c_size_t),
    ]


user32.CreateDesktopW.restype = wt.HANDLE
user32.CreateDesktopW.argtypes = [wt.LPCWSTR, wt.LPCWSTR, ctypes.c_void_p, wt.DWORD, wt.DWORD, ctypes.c_void_p]
user32.CloseDesktop.argtypes = [wt.HANDLE]
kernel32.CreateProcessW.argtypes = [
    wt.LPCWSTR, wt.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, wt.BOOL, wt.DWORD,
    ctypes.c_void_p, wt.LPCWSTR, ctypes.POINTER(STARTUPINFOW), ctypes.POINTER(PROCESS_INFORMATION)]
kernel32.CreateJobObjectW.restype = wt.HANDLE
kernel32.CreateJobObjectW.argtypes = [ctypes.c_void_p, wt.LPCWSTR]
kernel32.SetInformationJobObject.argtypes = [wt.HANDLE, ctypes.c_int, ctypes.c_void_p, wt.DWORD]
kernel32.AssignProcessToJobObject.argtypes = [wt.HANDLE, wt.HANDLE]
kernel32.ResumeThread.argtypes = [wt.HANDLE]
kernel32.WaitForSingleObject.argtypes = [wt.HANDLE, wt.DWORD]
kernel32.TerminateProcess.argtypes = [wt.HANDLE, wt.UINT]
kernel32.GetExitCodeProcess.argtypes = [wt.HANDLE, ctypes.POINTER(wt.DWORD)]
kernel32.CloseHandle.argtypes = [wt.HANDLE]


def fail(what: str) -> None:
    print("[offscreen] %s 失败：%s" % (what, ctypes.WinError(ctypes.get_last_error())), file=sys.stderr)
    sys.exit(125)


def main() -> int:
    args = sys.argv[1:]
    if not args or "--" not in args:
        print(__doc__)
        return 2
    godot = args[0]
    split = args.index("--")
    own, godot_args = args[1:split], args[split + 1:]
    timeout = 120.0
    if "--timeout" in own:
        timeout = float(own[own.index("--timeout") + 1])
    if not os.path.isfile(godot):
        print("[offscreen] 找不到 Godot：%s" % godot, file=sys.stderr)
        return 2

    log_fd, log_path = tempfile.mkstemp(prefix="godot_offscreen_", suffix=".log")
    os.close(log_fd)
    # 自己的参数放在项目参数前面：不出声、不等垂直同步、日志写文件。用户参数（第二个 -- 以后的）原样留着。
    cmd = [godot, "--audio-driver", "Dummy", "--disable-vsync", "--windowed", "--resolution", "1280x720",
           "--log-file", log_path] + godot_args
    cmdline = subprocess.list2cmdline(cmd)

    name = "claude_offscreen_%d" % os.getpid()
    desk = user32.CreateDesktopW(name, None, None, 0, GENERIC_ALL, None)
    if not desk:
        fail("CreateDesktop")
    job = kernel32.CreateJobObjectW(None, None)
    if not job:
        fail("CreateJobObject")
    limits = JOBOBJECT_EXTENDED_LIMIT_INFORMATION()
    limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
    if not kernel32.SetInformationJobObject(job, JobObjectExtendedLimitInformation, ctypes.byref(limits), ctypes.sizeof(limits)):
        fail("SetInformationJobObject")

    si = STARTUPINFOW()
    si.cb = ctypes.sizeof(si)
    si.lpDesktop = name
    pi = PROCESS_INFORMATION()
    buf = ctypes.create_unicode_buffer(cmdline)
    if not kernel32.CreateProcessW(None, buf, None, None, False, CREATE_NO_WINDOW | CREATE_SUSPENDED,
                                   None, os.getcwd(), ctypes.byref(si), ctypes.byref(pi)):
        fail("CreateProcess")
    kernel32.AssignProcessToJobObject(job, pi.hProcess)
    kernel32.ResumeThread(pi.hThread)

    started = time.time()
    code = wt.DWORD(0)
    if kernel32.WaitForSingleObject(pi.hProcess, int(timeout * 1000)) == WAIT_TIMEOUT:
        kernel32.TerminateProcess(pi.hProcess, 124)
        kernel32.WaitForSingleObject(pi.hProcess, 5000)
        print("[offscreen] 超过 %d 秒，已结束 Godot" % timeout, file=sys.stderr)
        result = 124
    else:
        kernel32.GetExitCodeProcess(pi.hProcess, ctypes.byref(code))
        result = code.value
    kernel32.CloseHandle(pi.hThread)
    kernel32.CloseHandle(pi.hProcess)
    kernel32.CloseHandle(job)
    user32.CloseDesktop(desk)

    try:
        with open(log_path, encoding="utf-8", errors="replace") as f:
            sys.stdout.write(f.read())
        os.remove(log_path)
    except OSError:
        pass
    print("[offscreen] 退出码 %d，用了 %.1f 秒" % (result, time.time() - started))
    return result


if __name__ == "__main__":
    sys.exit(main())
