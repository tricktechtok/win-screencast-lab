param([string]$TitleLike = 'Settings', [string]$ClassLike = '')
# Maximize a top-level window matched by title/class substring.
$ErrorActionPreference = 'Continue'
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class WinFind {
  public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  public static IntPtr Find(string titleLike, string classLike) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => {
      if (!IsWindowVisible(h)) return true;
      var t = new StringBuilder(512); GetWindowTextW(h, t, 512);
      var c = new StringBuilder(256); GetClassNameW(h, c, 256);
      string title = t.ToString(); string cls = c.ToString();
      if (title.Length == 0) return true;
      bool okTitle = titleLike.Length == 0 || title.IndexOf(titleLike, StringComparison.OrdinalIgnoreCase) >= 0;
      bool okClass = classLike.Length == 0 || cls.IndexOf(classLike, StringComparison.OrdinalIgnoreCase) >= 0;
      if (okTitle && okClass) { found = h; return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static string Maximize(IntPtr h) {
    if (h == IntPtr.Zero) return "not found";
    ShowWindow(h, 3);
    SetForegroundWindow(h);
    return "maximized";
  }
}
'@
$h = [WinFind]::Find($TitleLike, $ClassLike)
$r = [WinFind]::Maximize($h)
"maximize($TitleLike): $r" | Out-File C:\rec\notes.txt -Append -Encoding ascii
