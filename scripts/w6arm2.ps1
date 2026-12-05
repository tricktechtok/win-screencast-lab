$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class M6 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, int e);
  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    System.Threading.Thread.Sleep(300);
    mouse_event(0x0002, 0, 0, 0, 0);
    mouse_event(0x0004, 0, 0, 0, 0);
  }
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\arm-probe.txt -Append -Encoding ascii }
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

Log "=== OS ==="
(Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber, OSArchitecture | Format-List | Out-String) | Out-File C:\rec\arm-probe.txt -Append -Encoding utf8
Log "=== adapters ==="
(Get-NetAdapter | Select-Object Name, InterfaceDescription, Status, LinkSpeed | Format-Table -AutoSize | Out-String) | Out-File C:\rec\arm-probe.txt -Append -Encoding utf8
Log "=== wifi-ish services ==="
foreach ($s in @('wlansvc','icssvc','WwanSvc','SharedAccess')) {
  $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
  if ($svc) { "service $s : $($svc.Status) / $($svc.StartType)" | Out-File C:\rec\arm-probe.txt -Append -Encoding ascii }
  else { "service $s : ABSENT" | Out-File C:\rec\arm-probe.txt -Append -Encoding ascii }
}
Log "=== netsh wlan ==="
(try { netsh wlan show interfaces 2>&1 | Out-String } catch { "netsh wlan failed: $($_.Exception.Message)" }) | Out-File C:\rec\arm-probe.txt -Append -Encoding utf8
(try { netsh wlan show drivers 2>&1 | Out-String } catch { "netsh wlan drivers failed" }) | Out-File C:\rec\arm-probe.txt -Append -Encoding utf8
Log "=== wireless devices ==="
(Get-PnpDevice -Class Net -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status | Format-Table -AutoSize | Out-String) | Out-File C:\rec\arm-probe.txt -Append -Encoding utf8

$bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
Log "primary screen: $($bounds.Width)x$($bounds.Height) at $($bounds.X),$($bounds.Y)"
Shot 'arm-0-boot.png'
$AE2 = [System.Windows.Automation.AutomationElement]
function Invoke-NextButton {
  try {
    $kids = $AE2::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($w in $kids) {
      try {
        $btns = $w.FindAll([System.Windows.Automation.TreeScope]::Descendants,
          (New-Object System.Windows.Automation.PropertyCondition($AE2::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))
        foreach ($b in $btns) {
          try {
            if ($b.Current.Name -eq 'Next' -or $b.Current.Name -eq 'Accept') {
              $b.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
              Log "invoked '$($b.Current.Name)' button"
              return $true
            }
          } catch {}
        }
      } catch {}
    }
  } catch { Log "next button scan failed" }
  return $false
}
Log '=== OOBE dismiss attempts ==='
for ($i = 0; $i -lt 8; $i++) {
  $hit = Invoke-NextButton
  if (-not $hit) {
    $g = [System.Windows.Forms.Cursor]::Position
    [M6]::Click([int]($bounds.Width * 0.45), [int]($bounds.Height * 0.61))
    Log "no Next button found, clicked relative position (pass $i)"
  }
  Start-Sleep -Seconds 5
  Shot "arm-oobe-$i.png"
  if (-not $hit) { break }
}
Shot 'arm-1-desktop.png'

(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 2

function Page-Title {
  try {
    $root = [System.Windows.Automation.AutomationElement]::RootElement
    $kids = $root.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($w in $kids) {
      try {
        $n = $w.Current.Name
        if ($n -and $n.Length -gt 0) { "window: $n" | Out-File C:\rec\arm-probe.txt -Append -Encoding utf8 }
        if ($n -eq 'Settings') {
          $texts = $w.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text)))
          $k = 0
          foreach ($t in $texts) {
            try { if ($t.Current.Name) { "  settings text: $($t.Current.Name)" | Out-File C:\rec\arm-probe.txt -Append -Encoding utf8; $k++ } } catch {}
            if ($k -gt 40) { break }
          }
        }
      } catch {}
    }
  } catch { Log "page title enumeration failed" }
}

foreach ($uri in @('ms-settings:network-mobilehotspot', 'ms-settings:network-wifi')) {
  $tag = ($uri -replace '.*:', '')
  Log "opening $uri"
  Start-Process $uri
  Start-Sleep -Seconds 10
  Shot "arm-$tag.png"
  "=== $uri ===" | Out-File C:\rec\arm-probe.txt -Append -Encoding utf8
  Page-Title
  Start-Sleep -Seconds 2
}
Log 'w6arm probe DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
