$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class Mouse2 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, int dwExtraInfo);
  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    System.Threading.Thread.Sleep(200);
    mouse_event(0x0002, 0, 0, 0, 0);
    mouse_event(0x0004, 0, 0, 0, 0);
  }
}
public class WF2 {
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Beat($n) { "$(Get-Date -Format HH:mm:ss.fff)|$n" | Out-File C:\rec\beats.txt -Append -Encoding ascii }
function Shot($name) {
  try {
    $b = New-Object System.Drawing.Bitmap 1920,1080
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen(0,0,0,0,$b.Size)
    $b.Save("C:\rec\$name", [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
  } catch { Log "shot $name failed" }
}
$AE = [System.Windows.Automation.AutomationElement]
function Settings-Window {
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($w in $kids) { try { if ($w.Current.Name -eq 'Settings') { return $w } } catch {} }
  foreach ($w in $kids) { try { if ($w.Current.ClassName -eq 'ApplicationFrameWindow') { return $w } } catch {} }
  return $null
}
function Find-El($like, $ctName, $sec = 20) {
  $ct = [System.Windows.Automation.ControlType]::$ctName
  $deadline = (Get-Date).AddSeconds($sec)
  while ((Get-Date) -lt $deadline) {
    $win = Settings-Window
    if ($win) {
      $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
        (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, $ct)))
      foreach ($e in $all) { try { if ($e.Current.Name -like $like) { return $e } } catch {} }
    }
    Start-Sleep -Milliseconds 600
  }
  return $null
}
function Click-El($e) {
  try { $p = $e.GetClickablePoint(); [Mouse2]::Click([int]$p.X, [int]$p.Y); return $true } catch { return $false }
}
function Dump-Tree($tag) {
  $win = Settings-Window
  if (-not $win) { Log "dump ${tag}: no settings window"; return }
  $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree, [System.Windows.Automation.Condition]::TrueCondition)
  $i = 0
  foreach ($e in $all) {
    $i++
    try { "$($e.Current.ControlType.ProgrammaticName) | $($e.Current.Name)" | Out-File "C:\rec\elements-$tag.txt" -Append -Encoding utf8 } catch {}
    if ($i -gt 1200) { break }
  }
  Log "dumped $i elements for $tag"
}

Log 'open Settings apps page'
Start-Process 'ms-settings:appsfeatures'
$marker = Find-El 'Installed apps' 'Text' 40
if (-not $marker) { Log 'Installed apps header not found yet' }
Start-Sleep -Seconds 3
$win = Settings-Window
if ($win) {
  $hwnd = [IntPtr]$win.Current.NativeWindowHandle
  [WF2]::ShowWindow($hwnd, 3) | Out-Null
  [WF2]::SetForegroundWindow($hwnd) | Out-Null
  Start-Sleep -Seconds 2
  $r = $win.Current.BoundingRectangle
  Log "window rect after maximize: $([int]$r.Width)x$([int]$r.Height)"
}
Start-Sleep -Seconds 3
Shot 'apps-0-list.png'
Dump-Tree 'list'
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii

$deadline = (Get-Date).AddSeconds(180)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go received'
Start-Sleep -Seconds 1

$ws = New-Object -ComObject WScript.Shell
$box = Find-El 'Search apps' 'Edit' 12
if (-not $box) { $box = Find-El '*Search apps*' 'Edit' 6 }
if (-not $box) { $box = Find-El '*' 'Edit' 6 }
if ($box) {
  if (Click-El $box) { Log 'search box clicked' } else { Log 'search box click failed' }
} else { Log 'search box NOT found' }
Start-Sleep -Milliseconds 700

Beat 'a-list'
Start-Sleep -Seconds 4

$i = 0
foreach ($q in @('7-zip', 'chrome', 'vlc')) {
  $i++
  Beat "b-$q"
  try { $ws.SendKeys('^a'); Start-Sleep -Milliseconds 200; $ws.SendKeys('{BACKSPACE}') } catch { Log "clear failed: $($_.Exception.Message)" }
  Start-Sleep -Milliseconds 400
  try { $ws.SendKeys($q) } catch { Log "type failed for $q : $($_.Exception.Message)" }
  Start-Sleep -Milliseconds 2200
  Shot "apps-$i-$q.png"
  Dump-Tree "q-$q"
  Start-Sleep -Milliseconds 1200
}
Beat 'end'
Log 'w6apps DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
