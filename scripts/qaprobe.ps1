$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\qa.txt -Append -Encoding ascii }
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
function Windows {
  try {
    $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($w in $kids) { try { if ($w.Current.Name) { Log "window: $($w.Current.Name)" } } catch {} }
  } catch { Log 'window enum failed' }
}
function Dump-QuickWindow($tag) {
  try {
    $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($w in $kids) {
      $n = ''
      try { $n = $w.Current.Name } catch {}
      if ($n -match 'Quick|Assist') {
        Log "dumping window '$n' for $tag"
        $txt = $w.FindAll([System.Windows.Automation.TreeScope]::Subtree, (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text)))
        $i = 0
        foreach ($t in $txt) { try { if ($t.Current.Name) { "  text: $($t.Current.Name)" | Out-File C:\rec\qa.txt -Append -Encoding utf8; $i++ } } catch {} ; if ($i -gt 40) { break } }
        $btns = $w.FindAll([System.Windows.Automation.TreeScope]::Subtree, (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))
        foreach ($b in $btns) { try { if ($b.Current.Name) { "  button: $($b.Current.Name)" | Out-File C:\rec\qa.txt -Append -Encoding utf8 } } catch {} }
      }
    }
  } catch { Log "dump failed for $tag" }
}
$os = Get-CimInstance Win32_OperatingSystem
Log "OS: $($os.Caption) $($os.Version) build $($os.BuildNumber)"
"=== appx QuickAssist ===" | Out-File C:\rec\qa.txt -Append -Encoding utf8
(Get-AppxPackage *QuickAssist* | Select-Object Name, PackageFullName, Version, InstallLocation | Format-List | Out-String) | Out-File C:\rec\qa.txt -Append -Encoding utf8
"=== files ===" | Out-File C:\rec\qa.txt -Append -Encoding utf8
(Get-ChildItem C:\Windows\System32 -Filter 'quickassist*' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) | Out-File C:\rec\qa.txt -Append -Encoding utf8
$c = Get-Command quickassist.exe -ErrorAction SilentlyContinue
Log "Get-Command quickassist.exe: $(if ($c) { $c.Source } else { 'none' })"
"=== winget sources ===" | Out-File C:\rec\qa.txt -Append -Encoding utf8
(winget source list 2>&1 | Out-String) | Out-File C:\rec\qa.txt -Append -Encoding utf8
"=== winget search msstore ===" | Out-File C:\rec\qa.txt -Append -Encoding utf8
$search = (winget search --query 'Quick Assist' --source msstore --accept-source-agreements 2>&1 | Out-String)
$search | Out-File C:\rec\qa.txt -Append -Encoding utf8
Log 'msstore search done'

(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 2
Log 'opening ms-quick-assist: protocol'
try { Start-Process 'ms-quick-assist:' } catch { Log "protocol launch failed: $($_.Exception.Message)" }
Start-Sleep -Seconds 8
Shot 'qa-1-protocol.png'
Windows
Dump-QuickWindow 'protocol'

$pkg = Get-AppxPackage *QuickAssist* | Select-Object -First 1
if (-not $pkg) {
  $m = [regex]::Matches($search, '(9[A-Z0-9]{11})')
  if ($m.Count -gt 0) {
    $id = $m[0].Value
    Log "installing store id $id via winget"
    (winget install --id $id --source msstore --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-String) | Out-File C:\rec\qa.txt -Append -Encoding utf8
    Start-Sleep -Seconds 5
    $pkg = Get-AppxPackage *QuickAssist* | Select-Object -First 1
    if ($pkg) { Log "installed: $($pkg.PackageFullName)" } else { Log 'still not installed after winget attempt' }
  } else { Log 'no store id found in search output' }
}
if ($pkg) {
  $af = "shell:AppsFolder\$($pkg.PackageFamilyName)!App"
  Log "launching $af"
  try { Start-Process $af } catch { Log "appx launch failed: $($_.Exception.Message)" }
  Start-Sleep -Seconds 10
  Shot 'qa-2-appx.png'
  Windows
  Dump-QuickWindow 'appx'
  $proc = Get-Process -Name 'QuickAssist' -ErrorAction SilentlyContinue
  if ($proc) { Log "QuickAssist process running, window title: $($proc.MainWindowTitle)" } else { Log 'no QuickAssist process' }
}
Shot 'qa-3-final.png'
Log 'qaprobe DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
