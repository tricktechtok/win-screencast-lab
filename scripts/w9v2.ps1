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
    System.Threading.Thread.Sleep(200);
    mouse_event(0x0002, 0, 0, 0, 0);
    mouse_event(0x0004, 0, 0, 0, 0);
  }
}
public class WF {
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
function FreeGB { return [math]::Round((Get-PSDrive C).Free / 1GB, 2) }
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
    Start-Sleep -Milliseconds 600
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
    if ($i -gt 900) { break }
  }
  Log "dumped $i elements for $tag"
}
function Set-Combo($comboLike, $itemLike) {
  $combo = Find-El $comboLike 'ComboBox' 10
  if (-not $combo) { Log "combo not found: $comboLike"; return $false }
  if (-not (Click-El $combo)) { Log "combo click failed: $comboLike"; return $false }
  Start-Sleep -Milliseconds 1400
  $item = $null
  $deadline2 = (Get-Date).AddSeconds(6)
  while ((Get-Date) -lt $deadline2) {
    $li = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Subtree,
      (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::ListItem)))
    foreach ($e in $li) { try { if ($e.Current.Name -like $itemLike) { $item = $e; break } } catch {} }
    if ($item) { break }
    Start-Sleep -Milliseconds 400
  }
  if (-not $item) { Log "combo item not found: $itemLike"; return $false }
  if (Click-El $item) { Log "set $comboLike -> $itemLike"; return $true }
  Log "combo item click failed: $itemLike"; return $false
}

$reg = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'
if (-not (Test-Path $reg)) { New-Item -Path $reg -Force | Out-Null }

# ---- get to the Storage page and maximize before recording ----
Log "free space at start: $(FreeGB) GB"
Start-Process 'ms-settings:storage'
$homeRow = Find-El 'Storage' 'ListItem' 40
if ($homeRow) { Log "home Storage row: $(Invoke-El $homeRow)" } else { Log 'home Storage row NOT found' }
$marker = Find-El 'Storage management' 'Text' 25
if (-not $marker) {
  Log 'retry navigation to Storage'
  $homeRow = Find-El 'Storage' 'ListItem' 10
  if ($homeRow) { Log "retry: $(Invoke-El $homeRow)" }
  $marker = Find-El 'Storage management' 'Text' 20
}
if ($marker) { Log 'Storage page reached' } else { Log 'STILL not on Storage page' }
$win = Settings-Window
if ($win) {
  $hwnd = [IntPtr]$win.Current.NativeWindowHandle
  [WF]::ShowWindow($hwnd, 3) | Out-Null
  [WF]::SetForegroundWindow($hwnd) | Out-Null
  Start-Sleep -Seconds 2
  $r = $win.Current.BoundingRectangle
  Log "settings window rect after maximize: $([int]$r.Width)x$([int]$r.Height) at $([int]$r.X),$([int]$r.Y)"
}
Start-Sleep -Seconds 2
Shot 'w9v2-a-storage-page.png'
Dump-Tree 'a'
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii

$deadline = (Get-Date).AddSeconds(180)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go received'

# ---- beat a: storage page with free space ----
Beat 'a-storage-before'
Start-Sleep -Seconds 5

# ---- beat b: open Storage Sense ----
Beat 'b-open-storagesense'
$label = Find-El 'Storage Sense' 'Text' 10
if ($label) { Log "row label: $(Invoke-El $label)" } else { Log 'row label not found' }
$runBtn = Find-El 'Run Storage Sense now' 'Button' 30
if ($runBtn) { Log 'config page reached' } else { Log 'config page NOT detected' }
Start-Sleep -Seconds 3
Shot 'w9v2-b-sense-page.png'
Dump-Tree 'b'

# ---- beat c: toggle off then on ----
Beat 'c-toggle-off-on'
$toggles = @(Find-All '*' 'Button' | Where-Object { (Get-ToggleState $_) -ge 0 })
Log "toggle-pattern buttons: $($toggles.Count)"
$t = $null
foreach ($e in $toggles) { try { if ($e.Current.Name -like '*Storage Sense*') { $t = $e; break } } catch {} }
if (-not $t -and $toggles.Count -gt 0) { $t = $toggles[0]; Log "fallback toggle: $($t.Current.Name)" }
if ($t) {
  Log "master toggle name='$($t.Current.Name)' state=$(Get-ToggleState $t)"
  if ((Get-ToggleState $t) -eq 1) { Log "turn OFF: $(Do-Toggle $t)" }
  Start-Sleep -Seconds 4
  Log "state now (off): $(Get-ToggleState $t)"
  Shot 'w9v2-c1-off.png'
  Start-Sleep -Seconds 1
  Log "turn ON: $(Do-Toggle $t)"
  Start-Sleep -Seconds 4
  Log "state now (on): $(Get-ToggleState $t)"
  Shot 'w9v2-c2-on.png'
} else {
  Set-ItemProperty -Path $reg -Name '01' -Value 1 -Type DWord
  Log 'no toggle found; registry 01=1'
}
Start-Sleep -Seconds 2

# ---- beat d: dropdowns and temp files ----
Beat 'd-dropdowns'
$cb = Find-El '*temporary*' 'CheckBox' 6
if (-not $cb) { $cb = Find-El '*temporary*' 'Button' 4 }
if ($cb) {
  if ((Get-ToggleState $cb) -ne 1) { Log "temp files: $(Do-Toggle $cb)" } else { Log 'temp files already ON' }
} else { Log 'temp files checkbox not found' }
Start-Sleep -Seconds 2
$combos = Find-All '*' 'ComboBox'
foreach ($c in $combos) { try { Log "combo: $($c.Current.Name)" } catch {} }
Set-Combo '*Run Storage Sense*' '*Every week*' | Out-Null
Start-Sleep -Seconds 2
Set-Combo '*recycle bin*' '*30 days*' | Out-Null
Start-Sleep -Seconds 2
Set-ItemProperty -Path $reg -Name '04' -Value 7 -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty -Path $reg -Name '32' -Value 30 -Type DWord -ErrorAction SilentlyContinue
Shot 'w9v2-d-configured.png'
Dump-Tree 'd'
Start-Sleep -Seconds 3

# ---- beat e: run Storage Sense now, watch the numbers ----
Beat 'e-run-now'
$freeBefore = FreeGB
Log "free before run: $freeBefore GB"
$btn = Find-El 'Run Storage Sense now' 'Button' 10
if (-not $btn) { $btn = Find-El '*Storage Sense now*' 'Button' 4 }
if ($btn) { Log "run-now: $(Invoke-El $btn)" } else { Log 'run-now button not found' }
$deadline3 = (Get-Date).AddSeconds(150)
$changed = $false
while ((Get-Date) -lt $deadline3) {
  Start-Sleep -Seconds 3
  $f = FreeGB
  if (($f - $freeBefore) -ge 1.0) { Log "free space changed: $freeBefore -> $f GB"; $changed = $true; break }
}
Log "run result: changed=$changed free now $(FreeGB) GB"
Shot 'w9v2-e-after-run.png'
Dump-Tree 'e'
Start-Sleep -Seconds 4

# ---- beat f: back to Storage page, free space after ----
Beat 'f-storage-after'
$back = Find-El 'Back' 'Button' 6
if ($back) { Log "back: $(Invoke-El $back)" } else { Start-Process 'ms-settings:storage' }
$null = Find-El 'Storage management' 'Text' 25
Start-Sleep -Seconds 5
Shot 'w9v2-f-storage-after.png'
Dump-Tree 'f'
Log "free after: $(FreeGB) GB"
Start-Sleep -Seconds 3
Beat 'end'
Log 'w9v2 DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
