# Launch every built example and confirm it puts a real, visible top-level window on screen.
#
# WHY THIS EXISTS
# ---------------
# `lazbuild` proves an example COMPILES. It proves nothing about whether its .lfm
# STREAMS, because a .lfm is a resource: a property that no longer exists -- or whose
# TYPE or MEANING changed -- is not a compile error, it is an EReadError inside
# CreateForm at startup. That is how 46/46 examples built green for several rounds
# while one of them could not open its main form.
#
# scripts/check-lfm-props.py catches the renamed and un-published case by NAME.
# It cannot see a value whose meaning changed (a mask written in an older dialect,
# an enum value that moved, a default that flipped). Only running the thing catches
# those, and this is the cheapest way to run all of them.
#
# It also catches the failure mode that looks exactly like "the app is just slow":
# a process that is alive with no window is usually sitting behind a MODAL error box
# it opened before Show. An empty .po entry (msgid and msgstr both blank) does that.
#
# For a release it runs on the UNPACKED archive (pack-examples.py of TyControls/build-ci): that is the
# layout users get, so a run-time file the packer left out shows up here -- as far as the
# program fails without it. Most programs fall back quietly when an optional file is
# missing (no translation -> English, no sample -> an empty view); those still pass.
#
# WHAT IT DOES NOT CATCH
# ----------------------
# Anything past the first paint. A window that opens and is wrong is a pass here.
#
# USAGE
#   powershell -File scripts/smoke-launch-examples.ps1
#   powershell -File scripts/smoke-launch-examples.ps1 -TimeoutSec 30   # slow machine
#   powershell -File scripts/smoke-launch-examples.ps1 -Dirs examples,tools\themebuilder
#     (-Dirs: the folders to search for executables, relative to the repo or absolute;
#      default examples)
#   powershell -File scripts/smoke-launch-examples.ps1 -HiddenDesktop -Dirs E:\x\TyControls-3.99.0-examples-win64
#     (-HiddenDesktop: run every program on a separate, never-shown Win32 desktop, so
#      nothing appears on the screen and nothing takes the focus; the check is the same)
#
# Exit code 1 and one line per suspect if anything failed to show a window.
#
# NOTE: only processes this script started are ever ended, by their own PID / process
# handle, never by image name. `taskkill /im` is machine-wide and will kill other
# people's (and other agents') runs.
param([int]$TimeoutSec = 20, [string[]]$Dirs = @('examples'), [switch]$HiddenDesktop)

Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class TySmokeWin {
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
}

// Programs on a separate Win32 desktop: CreateDesktop, then CreateProcess with
// STARTUPINFO.lpDesktop naming it. The desktop is never switched to, so nothing shows.
public static class TySmokeDesk {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  struct STARTUPINFO { public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
    public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
    public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError; }
  [StructLayout(LayoutKind.Sequential)]
  struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
  [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
  delegate bool EnumProc(IntPtr hwnd, IntPtr l);

  [DllImport("user32", CharSet=CharSet.Unicode, SetLastError=true)]
  static extern IntPtr CreateDesktopW(string name, IntPtr dev, IntPtr mode, int flags, uint access, IntPtr sa);
  [DllImport("user32", SetLastError=true)] static extern bool CloseDesktop(IntPtr h);
  [DllImport("user32")] static extern bool EnumDesktopWindows(IntPtr h, EnumProc cb, IntPtr l);
  [DllImport("user32")] static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
  [DllImport("user32")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32")] static extern IntPtr GetWindow(IntPtr h, uint cmd);
  [DllImport("user32")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32", CharSet=CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32", CharSet=CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("kernel32", CharSet=CharSet.Unicode, SetLastError=true)]
  static extern bool CreateProcessW(string app, string cmd, IntPtr pa, IntPtr ta, bool inherit, int flags,
    IntPtr env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
  [DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
  [DllImport("kernel32")] static extern bool GetExitCodeProcess(IntPtr h, out uint code);
  [DllImport("kernel32")] static extern bool TerminateProcess(IntPtr h, uint code);
  [DllImport("kernel32")] static extern bool CloseHandle(IntPtr h);

  public class Proc { public IntPtr Handle; public int Pid; }

  public static IntPtr Create(string name) {
    // GENERIC_ALL: create windows on it, enumerate them
    IntPtr d = CreateDesktopW(name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000u, IntPtr.Zero);
    if (d == IntPtr.Zero) throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
    return d;
  }

  public static bool Close(IntPtr desk) {
    // fails while a process still has a window on it; the processes were ended just before
    for (int i = 0; i < 40; i++) { if (CloseDesktop(desk)) return true; System.Threading.Thread.Sleep(250); }
    return false;
  }

  public static Proc Start(string deskName, string exe, string dir) {
    STARTUPINFO si = new STARTUPINFO(); si.cb = Marshal.SizeOf(si); si.lpDesktop = deskName;
    PROCESS_INFORMATION pi;
    if (!CreateProcessW(exe, "\"" + exe + "\"", IntPtr.Zero, IntPtr.Zero, false, 0, IntPtr.Zero, dir, ref si, out pi))
      throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
    CloseHandle(pi.hThread);
    Proc p = new Proc(); p.Handle = pi.hProcess; p.Pid = pi.dwProcessId;
    return p;
  }

  // -1 while the process runs, else its exit code
  public static long ExitCode(Proc p) {
    if (WaitForSingleObject(p.Handle, 0) != 0) return -1;
    uint c; GetExitCodeProcess(p.Handle, out c); return c;
  }

  // Ends a process this script started, through the handle CreateProcess gave for it.
  public static void End(Proc p) {
    if (p.Handle == IntPtr.Zero) return;
    if (WaitForSingleObject(p.Handle, 0) != 0) { TerminateProcess(p.Handle, 1); WaitForSingleObject(p.Handle, 10000); }
    CloseHandle(p.Handle); p.Handle = IntPtr.Zero;
  }

  static string Describe(IntPtr h) {
    StringBuilder c = new StringBuilder(256); GetClassNameW(h, c, 256);
    StringBuilder t = new StringBuilder(256); GetWindowTextW(h, t, 256);
    RECT r; GetWindowRect(h, out r);
    return String.Format("[{0}] \"{1}\" {2}x{3}{4}{5}", c, t, r.R - r.L, r.B - r.T,
      IsWindowVisible(h) ? "" : " hidden", GetWindow(h, 4) != IntPtr.Zero ? " owned" : "");
  }

  // A real window of the program: visible, top-level, of a usable size, and of the class the
  // LCL gives its forms. Asking for that class, not leaving out the ones known to be wrong,
  // keeps out a modal error box (#32770) and what Windows itself adds to a program on a
  // separate desktop, such as a visible 50x50 input indicator (#674).
  // Owned windows count: the LCL makes most main forms owned by its zero-sized application
  // window. Null when there is none yet.
  public static string MainWindow(IntPtr desk, int pid) {
    string found = null;
    EnumDesktopWindows(desk, delegate(IntPtr h, IntPtr l) {
      int p; GetWindowThreadProcessId(h, out p);
      if (p != pid || !IsWindowVisible(h)) return true;
      StringBuilder c = new StringBuilder(256); GetClassNameW(h, c, 256);
      RECT r; GetWindowRect(h, out r);
      if (c.ToString() != "Window" || r.R - r.L < 50 || r.B - r.T < 30) return true;
      found = Describe(h); return false;
    }, IntPtr.Zero);
    return found;
  }

  // Every top-level window of the process, for the report when there is no main window.
  public static string AllWindows(IntPtr desk, int pid) {
    List<string> all = new List<string>();
    EnumDesktopWindows(desk, delegate(IntPtr h, IntPtr l) {
      int p; GetWindowThreadProcessId(h, out p);
      if (p == pid) all.Add(Describe(h));
      return true;
    }, IntPtr.Zero);
    return all.Count == 0 ? "no windows" : String.Join("; ", all.ToArray());
  }
}
"@

$root = Split-Path -Parent $PSScriptRoot
$exes = @($Dirs | ForEach-Object {
          $d = if ([IO.Path]::IsPathRooted($_)) { $_ } else { Join-Path $root $_ }
          Get-ChildItem -Path $d -Recurse -Filter *.exe
        } | Sort-Object FullName)

if ($exes.Count -eq 0) {
  Write-Output "No example executables found. Build them first:"
  Write-Output '  python <build-ci>/scripts/build-examples.py --tree . --pcp <private config dir> --cpu x86_64 --os win64'
  Write-Output '  (build-ci: https://github.com/TyControls/build-ci)'
  exit 1
}

$bad = @()
$ok  = 0

$desk = [IntPtr]::Zero
$deskName = $null
if ($HiddenDesktop) {
  $deskName = "tysmoke-$PID-$([Environment]::TickCount)"
  $desk = [TySmokeDesk]::Create($deskName)
  Write-Output "smoke: running on hidden desktop $deskName"
}

try {
  foreach ($e in $exes) {
    if ($HiddenDesktop) {
      $p = $null
      try {
        $p = [TySmokeDesk]::Start($deskName, $e.FullName, $e.DirectoryName)
      } catch {
        $bad += "$($e.Name): could not start -- $($_.Exception.Message)"
        continue
      }
      try {
        $shown = $false
        foreach ($s in 1..$TimeoutSec) {
          Start-Sleep -Milliseconds 1000
          $code = [TySmokeDesk]::ExitCode($p)
          if ($code -ne -1) {
            $bad += "$($e.Name): exited on its own after ${s}s with code $code"
            $shown = $true
            break
          }
          $w = [TySmokeDesk]::MainWindow($desk, $p.Pid)
          if ($w) {
            $ok++
            $shown = $true
            Write-Output ("  ok  {0,-28} {1,3}s  {2}" -f $e.Name, $s, $w)
            break
          }
        }
        if (-not $shown) {
          $bad += "$($e.Name): alive but no main window after ${TimeoutSec}s (its windows: $([TySmokeDesk]::AllWindows($desk, $p.Pid))) -- a modal error box opened before Show looks exactly like this"
        }
      } finally {
        [TySmokeDesk]::End($p)
      }
      continue
    }

    $p = $null
    try {
      $p = Start-Process -FilePath $e.FullName -WorkingDirectory $e.DirectoryName -PassThru
    } catch {
      $bad += "$($e.Name): could not start -- $($_.Exception.Message)"
      continue
    }

    # Poll rather than sleep a fixed amount: the heaviest examples (demo, grid) take
    # about five seconds to first paint on a warm machine, and a fixed wait
    # tuned to them would make the whole sweep several minutes longer for no gain.
    $shown = $false
    foreach ($s in 1..$TimeoutSec) {
      Start-Sleep -Milliseconds 1000
      $p.Refresh()
      if ($p.HasExited) {
        $bad += "$($e.Name): exited on its own after ${s}s with code $($p.ExitCode)"
        $shown = $true
        break
      }
      $h = $p.MainWindowHandle
      if ($h -ne [IntPtr]::Zero -and [TySmokeWin]::IsWindowVisible($h)) {
        $ok++
        $shown = $true
        break
      }
    }
    if (-not $shown) {
      $bad += "$($e.Name): alive but no visible window after ${TimeoutSec}s -- take a screenshot before assuming it is slow; a modal error box opened before Show looks exactly like this"
    }
    try { Stop-Process -Id $p.Id -Force -ErrorAction Stop } catch {}
  }
} finally {
  if ($desk -ne [IntPtr]::Zero) {
    if (-not [TySmokeDesk]::Close($desk)) { Write-Output "smoke: could not close desktop $deskName" }
  }
}

Write-Output "smoke: $ok of $($exes.Count) examples opened a visible window"
if ($bad.Count -gt 0) {
  foreach ($b in $bad) { Write-Output "  $b" }
  Write-Output ""
  Write-Output "$($bad.Count) suspect(s). Each one is an example a user cannot open."
  exit 1
}
exit 0
