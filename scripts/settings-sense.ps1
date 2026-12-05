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
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($w in $kids) { try { if ($w.Current.Name -eq 'Settings') { return $w } } catch {} }
  foreach ($w in $kids) { try { if ($w.Current.ClassName -eq 'ApplicationFrameWindow') { return $w } } catch {} }
  return $null
}
function Find-El($like, $ctName, $sec = 12) {
  $ct = [System.Windows.Automation.ControlType]::$ctName
  $deadline = (Get-Date).AddSeconds($sec)
  while ((Get-Date) -lt $deadline) {
    $win = Settings-Window
    if ($win) {
      $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
        (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, $ct)))
      foreach ($e in $all) { try { if ($e.Current.Name -like $like) { return $e } } catch {} }
    }
    Start-Sleep -Milliseconds 700
  }
  return $null
}
function Find-All($like, $ctName) {
  $res = @()
  $win = Settings-Window
  if (-not $win) { return $res }
  $ct = [System.Windows.Automation.ControlType]::$ctName
  $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
    (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, $ct)))
  foreach ($e in $all) { try { if ($e.Current.Name -like $like) { $res += $e } } catch {} }
  return $res
}
function Click-El($e) {
  try { $p = $e.GetClickablePoint(); [Mouse]::Click([int]$p.X, [int]$p.Y); return $true }
  catch { return $false }
}
function Invoke-El($e) {
  try { $e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); return 'invoked' } catch {}
  if (Click-El $e) { return 'clicked' }
  return 'failed'
}
function Get-ToggleState($e) {
  try { return [int]$e.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Current.ToggleState } catch { return -1 }
}
function Do-Toggle($e) {
  try { $e.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Toggle(); return 'toggled' } catch {}
  if (Click-El $e) { return 'clicked' }
  return 'failed'
}
function Dump-Tree($tag) {
  $win = Settings-Window
  if (-not $win) { Log "dump ${tag}: no settings window"; return }
  $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree, [System.Windows.Automation.Condition]::TrueCondition)
  $i = 0
  foreach ($e in $all) {
    $i++
    try { "$($e.Current.ControlType.ProgrammaticName) | $($e.Current.Name)" | Out-File "C:\rec\elements-$tag.txt" -Append -Encoding utf8 } catch {}
    if ($i -gt 800) { break }
  }
  Log "dumped $i elements for $tag"
}
$reg = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'
if (-not (Test-Path $reg)) { New-Item -Path $reg -Force | Out-Null }

Log 'open Settings (cold start lands on System home)'
Start-Process 'ms-settings:storage'
$homeRow = Find-El 'Storage' 'ListItem' 30
if ($homeRow) { Log "home Storage row: $(Invoke-El $homeRow)" } else { Log 'home Storage row NOT found' }
$marker = Find-El 'Storage management' 'Text' 20
if (-not $marker) {
  Log 'retry navigation to Storage'
  $homeRow = Find-El 'Storage' 'ListItem' 8
  if ($homeRow) { Log "retry: $(Invoke-El $homeRow)" }
  $marker = Find-El 'Storage management' 'Text' 15
}
if ($marker) { Log 'Storage page reached' } else { Log 'STILL not on Storage page' }
Start-Sleep -Seconds 3
Shot 'w9-01-storage-page.png'
Dump-Tree 'storage'

Log 'open Storage Sense config via row label'
$label = Find-El 'Storage Sense' 'Text' 8
if ($label) { Log "row label: $(Invoke-El $label)" } else { Log 'row label not found' }
$runBtn = Find-El '*Storage Sense now*' 'Button' 25
if ($runBtn) { Log 'config page reached' } else { Log 'config page NOT detected' }
Start-Sleep -Seconds 2
Shot 'w9-02-storagesense-page.png'
Dump-Tree 'sense'

$toggles = @(Find-All '*' 'Button' | Where-Object { (Get-ToggleState $_) -ge 0 })
Log "toggle-pattern buttons on page: $($toggles.Count)"
$t = $null
foreach ($e in $toggles) { try { if ($e.Current.Name -like '*Storage Sense*' -or $e.Current.Name -like '*cleanup*') { $t = $e; break } } catch {} }
if (-not $t -and $toggles.Count -gt 0) { $t = $toggles[0]; Log "fallback toggle: $($t.Current.Name)" }
if ($t) {
  $st = Get-ToggleState $t
  if ($st -eq 1) { Do-Toggle $t | Out-Null; Start-Sleep -Seconds 2; Log "cycled off for visibility: $(Do-Toggle $t)" }
  else { Log "toggled ON: $(Do-Toggle $t)" }
} else {
  Set-ItemProperty -Path $reg -Name '01' -Value 1 -Type DWord
  Log 'no toggle found; registry 01=1'
}
Start-Sleep -Seconds 2

$cb = Find-El '*temporary*' 'CheckBox' 5
if (-not $cb) { $cb = Find-El '*temporary*' 'Button' 4 }
if ($cb) {
  $st = Get-ToggleState $cb
  if ($st -ne 1) { Log "temp files: $(Do-Toggle $cb)" } else { Log 'temp files already ON' }
} else { Log 'temp files checkbox not found' }
Start-Sleep -Seconds 1

function Set-Combo($comboLike, $itemLike) {
  $combo = Find-El $comboLike 'ComboBox' 10
  if (-not $combo) { Log "combo not found: $comboLike"; return $false }
  if (-not (Click-El $combo)) { Log "combo click failed: $comboLike"; return $false }
  Start-Sleep -Milliseconds 1300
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
$combos = Find-All '*' 'ComboBox'
foreach ($c in $combos) { try { Log "combo present: $($c.Current.Name)" } catch {} }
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
$back = Find-El 'Back' 'Button' 5
if ($back) { Log "back: $(Invoke-El $back)" } else { Start-Process 'ms-settings:storage' }
$null = Find-El 'Storage management' 'Text' 20
Start-Sleep -Seconds 2
Shot 'w9-05-storage-after.png'
Log 'settings demo DONE'
