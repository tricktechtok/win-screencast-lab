param([switch]$ArmOnly)
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public class PW {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdcBlt, uint nFlags);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
  public static string Capture(IntPtr hwnd, string path) {
    RECT r;
    if (!GetWindowRect(hwnd, out r)) return "getwindowrect failed";
    int w = r.Right - r.Left, h = r.Bottom - r.Top;
    if (w <= 0 || h <= 0) return "bad rect " + w + "x" + h;
    try {
      using (Bitmap bmp = new Bitmap(w, h))
      using (Graphics g = Graphics.FromImage(bmp)) {
        IntPtr hdc = g.GetHdc();
        bool ok = PrintWindow(hwnd, hdc, 2);
        g.ReleaseHdc(hdc);
        if (!ok) return "printwindow false";
        bmp.Save(path, ImageFormat.Png);
      }
      return "ok " + w + "x" + h;
    } catch (Exception e) { return "exception " + e.Message; }
  }
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\proof.txt -Append -Encoding ascii }
function Shot($name) {
  try {
    $b = New-Object System.Drawing.Bitmap 1920,1080
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen(0,0,0,0,$b.Size)
    $b.Save("C:\rec\$name", [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
    Log "shot $name ok"
  } catch { Log "shot $name failed: $($_.Exception.Message)" }
}
$AE = [System.Windows.Automation.AutomationElement]
function Settings-Window {
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($w in $kids) { try { if ($w.Current.Name -eq 'Settings') { return $w } } catch {} }
  return $null
}
function Dump-Texts($tag) {
  $win = Settings-Window
  if (-not $win) { Log "dump $tag : no settings window"; return }
  $txt = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
    (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text)))
  $i = 0
  foreach ($t in $txt) {
    try { if ($t.Current.Name) { "  text: $($t.Current.Name)" | Out-File "C:\rec\proof-$tag.txt" -Append -Encoding utf8; $i++ } } catch {}
    if ($i -gt 60) { break }
  }
  Log "dumped $i texts for $tag"
}
function Capture-Window($tag) {
  $win = Settings-Window
  if (-not $win) { Log "capture $tag : no settings window"; return }
  $h = [IntPtr]$win.Current.NativeWindowHandle
  $res = [PW]::Capture($h, "C:\rec\window-$tag.png")
  Log "printwindow $tag : $res"
}

(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 2

$uri = 'ms-settings:network-mobilehotspot'
Log "opening $uri"
Start-Process $uri
Start-Sleep -Seconds 10
Shot 'uri-hotspot.png'
Dump-Texts 'hotspot'
Capture-Window 'hotspot'

$uri2 = 'ms-settings:network-wifi'
Log "opening $uri2"
Start-Process $uri2
Start-Sleep -Seconds 8
Shot 'uri-wifi.png'
Dump-Texts 'wifi'
Capture-Window 'wifi'

# search Settings for the hotspot setting
$win = Settings-Window
if ($win) {
  $edits = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
    (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Edit)))
  Log "edit count: $($edits.Count)"
  $i = 0
  foreach ($e in $edits) { try { $i++; Log "edit[$i] '$($e.Current.Name)'" } catch {} }
  if ($edits.Count -ge 1) {
    try {
      $vp = $edits[0].GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern)
      $vp.SetValue('mobile hotspot')
      Log 'typed mobile hotspot into settings search'
    } catch { Log "search setvalue failed: $($_.Exception.Message)" }
    Start-Sleep -Seconds 4
    Shot 'search-hotspot.png'
    Dump-Texts 'search'
    Capture-Window 'search'
  }
}
Log 'w6proof DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
