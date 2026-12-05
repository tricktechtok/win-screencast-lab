$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class WF3 {
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\probe.txt -Append -Encoding ascii }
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
function TopWindows {
  $res = @()
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($w in $kids) { try { if ($w.Current.Name) { $res += "$($w.Current.ClassName) :: $($w.Current.Name)" } } catch {} }
  return $res
}
function Maximize-Titled($like) {
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($w in $kids) {
    try {
      if ($w.Current.Name -like $like) {
        $h = [IntPtr]$w.Current.NativeWindowHandle
        [WF3]::ShowWindow($h, 3) | Out-Null
        [WF3]::SetForegroundWindow($h) | Out-Null
        return $true
      }
    } catch {}
  }
  return $false
}
function Dump-WindowText($like, $tag) {
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($w in $kids) {
    try {
      if ($w.Current.Name -like $like) {
        $all = $w.FindAll([System.Windows.Automation.TreeScope]::Subtree,
          (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text)))
        $n = 0
        foreach ($e in $all) { try { $n++; "TEXT[$tag] $($e.Current.Name)" | Out-File C:\rec\probe.txt -Append -Encoding ascii } catch {} ; if ($n -gt 80) { break } }
        return $n
      }
    } catch {}
  }
  return 0
}

Log '==== probe start ===='
(Get-CimInstance Win32_OperatingSystem).Caption | ForEach-Object { Log "os: $_" }
(Get-CimInstance Win32_OperatingSystem).Version | ForEach-Object { Log "version: $_" }
$adapters = Get-NetAdapter -ErrorAction SilentlyContinue
if ($adapters) { foreach ($a in $adapters) { Log "adapter: $($a.Name) | $($a.InterfaceDescription) | $($a.Status)" } } else { Log 'adapter: none' }
$wifi = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.PhysicalMediaType -match 'Native 802.11' }
if ($wifi) { foreach ($w in $wifi) { Log "wifi adapter: $($w.Name) $($w.Status)" } } else { Log 'wifi adapter: NONE' }
$netsh = & netsh wlan show interfaces 2>&1 | Out-String
Log "netsh wlan: $($netsh.Trim() -replace "`r`n", ' / ')"
$wsvc = Get-Service WlanSvc -ErrorAction SilentlyContinue
if ($wsvc) { Log "WlanSvc: $($wsvc.Status)" } else { Log 'WlanSvc: absent' }
$hotspot = Get-Service icssvc -ErrorAction SilentlyContinue
if ($hotspot) { Log "icssvc (hotspot): $($hotspot.Status)" } else { Log 'icssvc: absent' }

Log '--- mobile hotspot page ---'
Start-Process 'ms-settings:network-mobilehotspot'
Start-Sleep -Seconds 8
$ok = Maximize-Titled '*Settings*'
Log "maximize settings: $ok"
Start-Sleep -Seconds 3
Shot 'probe-hotspot.png'
$n = Dump-WindowText '*Settings*' 'hotspot'
Log "hotspot text elements: $n"

Log '--- wifi page ---'
Start-Process 'ms-settings:network-wifi'
Start-Sleep -Seconds 6
Shot 'probe-wifi.png'
$n = Dump-WindowText '*Settings*' 'wifi'
Log "wifi text elements: $n"

Log '--- GodMode ---'
$gm = Join-Path $env:USERPROFILE 'Desktop\GodMode.{ED7BA470-8E54-465E-825C-99712043E01C}'
try {
  New-Item -ItemType Directory -Force -Path $gm | Out-Null
  Log "godmode folder created: $(Test-Path $gm)"
} catch { Log "godmode folder failed: $($_.Exception.Message)" }
Start-Sleep -Seconds 2
Start-Process explorer.exe $gm
Start-Sleep -Seconds 6
Shot 'probe-godmode.png'
$wins = TopWindows
foreach ($w in $wins) { Log "window: $w" }
$ok = Maximize-Titled '*GodMode*'
Log "maximize godmode: $ok"
Start-Sleep -Seconds 2
Shot 'probe-godmode-max.png'
$kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
foreach ($w in $kids) {
  try {
    if ($w.Current.Name -like '*GodMode*') {
      $items = $w.FindAll([System.Windows.Automation.TreeScope]::Descendants,
        (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::ListItem)))
      Log "godmode list items: $($items.Count)"
      $k = 0
      foreach ($it in $items) { $k++; try { "ITEM $($it.Current.Name)" | Out-File C:\rec\probe.txt -Append -Encoding ascii } catch {}; if ($k -ge 12) { break } }
    }
  } catch {}
}
Log '==== probe done ===='
'done' | Out-File C:\rec\probe-done.marker -Encoding ascii
