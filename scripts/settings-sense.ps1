$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class Mouse {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, int dwExtraInfo);
  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    System.Threading.Thread.Sleep(250);
    mouse_event(0x0002, 0, 0, 0, 0);
    mouse_event(0x0004, 0, 0, 0, 0);
  }
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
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
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children,
    [System.Windows.Automation.Condition]::TrueCondition)
  $firstAfw = $null
  foreach ($w in $kids) {
    try {
      $n = $w.Current.Name; $c = $w.Current.ClassName
      if ($n -eq 'Settings') { return $w }
      if ($c -eq 'ApplicationFrameWindow' -and -not $firstAfw) { $firstAfw = $w }
    } catch {}
  }
  return $firstAfw
}
function Dump-TopWindows {
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children,
    [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($w in $kids) {
    try { "$($w.Current.Name) | $($w.Current.ClassName) | pid=$($w.Current.ProcessId)" | Out-File C:\rec\topwindows.txt -Append -Encoding utf8 } catch {}
  }
}
function Dump-Tree($tag) {
  $win = Settings-Window
  if (-not $win) { Log "dump ${tag}: no settings window"; return }
  $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
    [System.Windows.Automation.Condition]::TrueCondition)
  $i = 0
  foreach ($e in $all) {
    $i++
    try { "$($e.Current.ControlType.ProgrammaticName) | $($e.Current.Name)" | Out-File "C:\rec\elements-$tag.txt" -Append -Encoding utf8 } catch {}
    if ($i -gt 600) { break }
  }
  Log "dumped $i elements for $tag"
}
function Find-El($like, $ctName, $sec = 12) {
  $ct = [System.Windows.Automation.ControlType]::$ctName
  $deadline = (Get-Date).AddSeconds($sec)
  while ((Get-Date) -lt $deadline) {
    $win = Settings-Window
    if ($win) {
      $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
        (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, $ct)))
      foreach ($e in $all) {
        try { if ($e.Current.Name -like $like) { return $e } } catch {}
      }
    }
    Start-Sleep -Milliseconds 700
  }
  return $null
}
function Invoke-El($e) {
  try { $e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); return 'invoked' } catch {}
  try { $p = $e.GetClickablePoint(); [Mouse]::Click([int]$p.X, [int]$p.Y); return 'clicked' } catch {}
  return 'failed'
}
function Click-El($e) {
  try { $p = $e.GetClickablePoint(); [Mouse]::Click([int]$p.X, [int]$p.Y); return $true } catch { return $false }
}
$reg = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'
if (-not (Test-Path $reg)) { New-Item -Path $reg -Force | Out-Null }

Log 'open Settings (cold start lands on System home)'
Dump-TopWindows
Start-Process 'ms-settings:storage'
$homeRow = Find-El 'Storage' 'ListItem' 30
if ($homeRow) { Log "home Storage row: $(Invoke-El $homeRow)" } else { Log 'home Storage row NOT found' }
$senseText = Find-El '*Storage Sense*' 'Text' 20
if (-not $senseText) {
  Log 'not on Storage page yet, clicking Storage row again'
  $homeRow = Find-El 'Storage' 'ListItem' 8
  if ($homeRow) { Log "retry: $(Invoke-El $homeRow)" }
  $senseText = Find-El '*Storage Sense*' 'Text' 15
}
if ($senseText) { Log 'Storage page reached' } else { Log 'STILL not on Storage page' }
Start-Sleep -Seconds 2
Shot 'w9-01-storage-page.png'
Dump-Tree 'storage'

Log 'open Storage Sense config'
$row = Find-El 'Storage Sense' 'ListItem' 8
if (-not $row) { $row = Find-El '*Storage Sense*' 'Button' 5 }
if (-not $row) { $row = Find-El 'Storage Sense' 'Hyperlink' 4 }
if (-not $row) { $row = Find-El '*Storage Sense*' 'Group' 4 }
if ($row) { Log "storage sense row: $(Invoke-El $row)" }
else { Log 'row not found, coordinate click'; [Mouse]::Click(826, 434) }
$comboProbe = Find-El '*Run Storage Sense*' 'ComboBox' 25
if ($comboProbe) { Log 'config page reached' } else { Log 'config page NOT detected' }
Start-Sleep -Seconds 2
Shot 'w9-02-storagesense-page.png'
Dump-Tree 'sense'

$t = Find-El 'Storage Sense' 'ToggleButton' 8
if (-not $t) { $t = Find-El '*content cleanup*' 'ToggleButton' 4 }
if (-not $t) { $t = Find-El '*Storage Sense*' 'ToggleButton' 4 }
if (-not $t) { $t = Find-El '*' 'ToggleButton' 5; if ($t) { Log "using first ToggleButton: $($t.Current.Name)" } }
if ($t) {
  $tp = $t.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
  if ($tp.Current.ToggleState -eq 1) { $tp.Toggle(); Start-Sleep -Seconds 2; $tp.Toggle(); Log 'toggle cycled off-on for visibility' }
  else { $tp.Toggle(); Log 'toggled ON' }
} else {
  Set-ItemProperty -Path $reg -Name '01' -Value 1 -Type DWord
  Log 'toggle not found; registry 01=1'
}
Start-Sleep -Seconds 2

$cb = Find-El '*temporary*' 'CheckBox' 5
if ($cb) {
  $cp = $cb.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
  if ($cp.Current.ToggleState -ne 1) { $cp.Toggle(); Log 'temp files checkbox ON' } else { Log 'temp files already ON' }
} else { Log 'temp files checkbox not found' }
Start-Sleep -Seconds 1

$combos = @()
$win = Settings-Window
if ($win) {
  $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
    (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::ComboBox)))
  foreach ($c in $all) { try { $combos += $c; Log "combo found: $($c.Current.Name)" } catch {} }
}
function Set-Combo($comboLike, $itemLike) {
  $win = Settings-Window
  if (-not $win) { return $false }
  $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
    (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::ComboBox)))
  $combo = $null
  foreach ($c in $all) { try { if ($c.Current.Name -like $comboLike) { $combo = $c; break } } catch {} }
  if (-not $combo) { Log "combo not found: $comboLike"; return $false }
  if (-not (Click-El $combo)) { Log "combo click failed: $comboLike"; return $false }
  Start-Sleep -Milliseconds 1200
  $item = $null
  $deadline2 = (Get-Date).AddSeconds(6)
  while ((Get-Date) -lt $deadline2) {
    $li = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Subtree,
      (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::ListItem)))
    foreach ($e in $li) { try { if ($e.Current.Name -like $itemLike) { $item = $e; break } } catch {} }
    if ($item) { break }
    Start-Sleep -Milliseconds 500
  }
  if (-not $item) { Log "combo item not found: $itemLike"; return $false }
  if (Click-El $item) { Log "set $comboLike to $itemLike"; return $true }
  Log "combo item click failed: $itemLike"; return $false
}
Set-Combo '*Run Storage Sense*' '*Every week*' | Out-Null
Start-Sleep -Seconds 1
Set-Combo '*recycle bin*' '*30 days*' | Out-Null
Start-Sleep -Seconds 1
Set-ItemProperty -Path $reg -Name '04' -Value 7 -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty -Path $reg -Name '32' -Value 30 -Type DWord -ErrorAction SilentlyContinue
Shot 'w9-03-configured.png'
Dump-Tree 'configured'

Log 'run Storage Sense now'
$btn = Find-El 'Run Storage Sense now' 'Button' 8
if (-not $btn) { $btn = Find-El '*Storage Sense now*' 'Button' 4 }
if ($btn) { Log "run-now: $(Invoke-El $btn)" } else { Log 'run-now button not found' }
Start-Sleep -Seconds 15
Shot 'w9-04-after-run.png'

Log 'back to Storage page'
Start-Process 'ms-settings:storage'
$null = Find-El '*Storage Sense*' 'Text' 25
Start-Sleep -Seconds 2
Shot 'w9-05-storage-after.png'
Log 'settings demo DONE'
