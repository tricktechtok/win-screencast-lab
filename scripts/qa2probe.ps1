$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\qa2.txt -Append -Encoding ascii }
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
function All-Windows { return $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition) }
function Dump($tag) {
  foreach ($w in All-Windows) {
    $n = ''
    try { $n = $w.Current.Name } catch {}
    if (-not $n) { continue }
    "window: $n" | Out-File C:\rec\qa2.txt -Append -Encoding utf8
    if ($n -match 'Quick|Assist|Sign in|Microsoft') {
      try {
        $els = $w.FindAll([System.Windows.Automation.TreeScope]::Subtree, [System.Windows.Automation.Condition]::TrueCondition)
        $i = 0
        foreach ($e in $els) {
          try {
            $cn = $e.Current.ControlType.ProgrammaticName; $en = $e.Current.Name
            if ($en) { "  [$tag] $cn | $en" | Out-File C:\rec\qa2.txt -Append -Encoding utf8; $i++ }
          } catch {}
          if ($i -gt 60) { break }
        }
      } catch {}
    }
  }
}
function Invoke-Named($pattern, $regex) {
  foreach ($w in All-Windows) {
    try {
      $btns = $w.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)))
      foreach ($b in $btns) {
        try {
          if ($b.Current.Name -match $regex) {
            $b.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
            Log "invoked button '$($b.Current.Name)' in window '$($w.Current.Name)'"
            return $true
          }
        } catch {}
      }
    } catch {}
  }
  return $false
}
function Set-FirstEdit($value) {
  foreach ($w in All-Windows) {
    try {
      $edits = $w.FindAll([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Edit)))
      foreach ($e in $edits) {
        try {
          $vp = $e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern)
          $vp.SetValue($value)
          Log "set edit '$($e.Current.Name)' in '$($w.Current.Name)' to '$value'"
          return $true
        } catch {}
      }
    } catch {}
  }
  return $false
}
$os = Get-CimInstance Win32_OperatingSystem
Log "OS: $($os.Caption) $($os.BuildNumber)"
(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 2
Log 'installing Quick Assist from msstore'
(winget install --id 9P7BP5VNWKX5 --source msstore --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-String) | Out-File C:\rec\qa2.txt -Append -Encoding utf8
$pkg = Get-AppxPackage *QuickAssist* | Select-Object -First 1
if (-not $pkg) { Log 'Quick Assist NOT installed'; Shot 'qa2-0-fail.png'; 'done' | Out-File C:\rec\done.marker -Encoding ascii; exit 0 }
Log "installed $($pkg.PackageFullName)"
Start-Process "shell:AppsFolder\$($pkg.PackageFamilyName)!App"
Start-Sleep -Seconds 10
Shot 'qa2-1-start.png'
Dump 'start'
Log 'clicking Help someone'
$ok = Invoke-Named 'invoke' '^Help someone$'
if (-not $ok) { $ok = Invoke-Named 'invoke' 'Help someone' }
Start-Sleep -Seconds 10
Shot 'qa2-2-helpsomeone.png'
Dump 'helpsomeone'
Log 'trying a fake security code through Submit'
Set-FirstEdit 'ABC123XYZ' | Out-Null
Start-Sleep -Seconds 1
Shot 'qa2-3-code.png'
Invoke-Named 'invoke' '^Submit$' | Out-Null
Start-Sleep -Seconds 8
Shot 'qa2-4-submit.png'
Dump 'submit'
Log 'qa2 DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
