param([int]$Seconds = 900)
# Hides installer windows that winget spawns so the recording shows only the terminal.
$ErrorActionPreference = 'Continue'
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class WinHide {
  public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  public static List<string> Hide(string[] needles, string[] keepClasses) {
    var hidden = new List<string>();
    EnumWindows((h, l) => {
      if (!IsWindowVisible(h)) return true;
      var t = new StringBuilder(512); GetWindowTextW(h, t, 512);
      var c = new StringBuilder(256); GetClassNameW(h, c, 256);
      string title = t.ToString(); string cls = c.ToString();
      if (title.Length == 0) return true;
      foreach (var k in keepClasses) if (string.Equals(cls, k, StringComparison.OrdinalIgnoreCase)) return true;
      foreach (var n in needles) {
        if (title.IndexOf(n, StringComparison.OrdinalIgnoreCase) >= 0) { ShowWindow(h, 0); hidden.Add(title); break; }
      }
      return true;
    }, IntPtr.Zero);
    return hidden;
  }
}
'@
$needles = @('Chrome', '7-Zip', 'VLC', 'Setup', 'Installer', 'Please wait', 'Media Player', 'WinRAR', 'Notepad++')
$keep = @('CASCADIA_HOSTING_WINDOW_CLASS', 'ConsoleWindowClass', 'ApplicationFrameWindow', 'Shell_TrayWnd', 'Progman', 'WorkerW')
$deadline = (Get-Date).AddSeconds($Seconds)
while ((Get-Date) -lt $deadline) {
  try {
    $h = [WinHide]::Hide($needles, $keep)
    foreach ($n in $h) { "$(Get-Date -Format HH:mm:ss.fff) hid window: $n" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
  } catch {}
  Start-Sleep -Milliseconds 250
}
"$(Get-Date -Format HH:mm:ss.fff) watcher exit" | Out-File C:\rec\progress.txt -Append -Encoding ascii
