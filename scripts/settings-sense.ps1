$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Drawing
function Log($m) { "$(Get-Date -Format HH:mm:ss) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Shot($name) {
  try {
    $b = New-Object System.Drawing.Bitmap 1920,1080
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen(0,0,0,0,$b.Size)
    $b.Save("C:\rec\$name", [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
  } catch { "shot $name failed: $($_.Exception.Message)" | Out-File C:\rec\progress.txt -Append }
}
$AE = [System.Windows.Automation.AutomationElement]
function Find-El($like, $ctName, $sec = 15) {
  $ct = [System.Windows.Automation.ControlType]::$ctName
  $deadline = (Get-Date).AddSeconds($sec)
  while ((Get-Date) -lt $deadline) {
    $win = $AE::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Subtree,
      (New-Object System.Windows.Automation.PropertyCondition($AE::ClassNameProperty, 'ApplicationFrameWindow')))
    if ($win) {
      $all = $win.FindAll([System.Windows.Automation.TreeScope]::Subtree,
        (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, $ct)))
      foreach ($e in $all) { if ($e.Current.Name -like $like) { return $e } }
    }
    Start-Sleep -Milliseconds 600
  }
  return $null
}
function Set-Combo($comboLike, $itemName) {
  $combo = Find-El $comboLike 'ComboBox' 10
  if (-not $combo) { Log "combo not found: $comboLike"; return $false }
  try { $combo.GetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern).Expand() } catch { Log "expand failed: $($_.Exception.Message)" }
  Start-Sleep -Milliseconds 900
  $item = Find-El $itemName 'ListItem' 6
  if (-not $item) { Log "combo item not found: $itemName"; return $false }
  try { $item.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select(); Log "combo $comboLike set to $itemName"; return $true }
  catch { Log "select failed: $($_.Exception.Message)"; return $false }
}
Log 'open Storage page'
Start-Process 'ms-settings:storage'
Start-Sleep -Seconds 6
Shot 'w9-01-storage-page.png'
Log 'open Storage Sense page'
$senseLink = Find-El '*Storage Sense*' 'Text' 6
Start-Process 'ms-settings:storagesense'
Start-Sleep -Seconds 6
Shot 'w9-02-storagesense-page.png'
$reg = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'
if (-not (Test-Path $reg)) { New-Item -Path $reg -Force | Out-Null }
$t = Find-El 'Storage Sense' 'ToggleButton' 10
if (-not $t) { $t = Find-El '*Storage Sense*' 'ToggleButton' 5 }
if ($t) {
  $tp = $t.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
  if ($tp.Current.ToggleState -ne 1) { $tp.Toggle(); Log 'toggled Storage Sense ON via UIA' } else { Log 'Storage Sense already ON' }
} else {
  Set-ItemProperty -Path $reg -Name '01' -Value 1 -Type DWord
  Log 'toggle not found; set registry 01=1'
}
Start-Sleep -Seconds 2
$cb = Find-El '*temporary*' 'CheckBox' 6
if ($cb) {
  $cp = $cb.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
  if ($cp.Current.ToggleState -ne 1) { $cp.Toggle(); Log 'temp files checkbox ON' } else { Log 'temp files already ON' }
} else { Log 'temp files checkbox not found' }
Start-Sleep -Seconds 1
Set-Combo '*Run Storage Sense*' '*Every week*' | Out-Null
Start-Sleep -Seconds 1
Set-Combo '*recycle bin*' '*30 days*' | Out-Null
Start-Sleep -Seconds 1
Set-ItemProperty -Path $reg -Name '04' -Value 7 -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty -Path $reg -Name '32' -Value 30 -Type DWord -ErrorAction SilentlyContinue
Shot 'w9-03-configured.png'
Log 'run Storage Sense now'
$btn = Find-El 'Run Storage Sense now' 'Button' 10
if (-not $btn) { $btn = Find-El '*Storage Sense now*' 'Button' 6 }
if ($btn) { try { $btn.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Log 'clicked Run Storage Sense now' } catch { Log "invoke failed: $($_.Exception.Message)" } }
else { Log 'run-now button not found' }
Start-Sleep -Seconds 14
Shot 'w9-04-after-run.png'
Log 'back to Storage page'
Start-Process 'ms-settings:storage'
Start-Sleep -Seconds 7
Shot 'w9-05-storage-after.png'
Log 'settings demo DONE'
