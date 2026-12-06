$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class M9 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, int e);
  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    System.Threading.Thread.Sleep(250);
    mouse_event(0x0002, 0, 0, 0, 0);
    mouse_event(0x0004, 0, 0, 0, 0);
  }
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\psr.txt -Append -Encoding ascii }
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
function Window-List {
  try {
    $kids = [System.Windows.Automation.AutomationElement]::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($w in $kids) { try { if ($w.Current.Name) { Log "window: $($w.Current.Name)" } } catch {} }
  } catch { Log 'window list failed' }
}


$os = Get-CimInstance Win32_OperatingSystem
Log "OS: $($os.Caption) $($os.Version) build $($os.BuildNumber) $($os.OSArchitecture)"
(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 2
foreach ($exe in @('C:\Windows\System32\psr.exe','C:\Windows\SysWOW64\psr.exe')) {
  foreach ($mode in @('plain','record')) {
    if (-not (Test-Path $exe)) { Log "missing $exe"; continue }
    $tag = (Split-Path (Split-Path $exe) -Leaf) + '-' + $mode
    Log "launch $exe $mode"
    $args2 = @()
    if ($mode -eq 'record') { $args2 = @('/start','/output','C:\rec\test.zip','/sc','1','/gui','1') }
    try {
      if ($args2.Count) { $p = Start-Process $exe -ArgumentList $args2 -PassThru -ErrorAction Stop }
      else { $p = Start-Process $exe -PassThru -ErrorAction Stop }
      Start-Sleep -Milliseconds 800
      Shot "psr-$tag-early.png"
      Start-Sleep -Seconds 3
      $p.Refresh()
      Log "pid $($p.Id) exited=$($p.HasExited)"
      if ($p.HasExited) { Log "exit code=$($p.ExitCode)" }
      Window-List
      Shot "psr-$tag-late.png"
      if (-not $p.HasExited) { Start-Process $exe -ArgumentList '/stop' -Wait; Start-Sleep -Seconds 2; Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
    } catch { Log "launch error $($_.Exception.Message)" }
  }
}
Get-ChildItem C:\rec\test* | ForEach-Object { Log "output $($_.Name) $($_.Length) bytes" }
Get-WinEvent -FilterHashtable @{LogName='Application';StartTime=(Get-Date).AddMinutes(-10)} -ErrorAction SilentlyContinue | Where-Object { $_.Message -like '*psr.exe*' } | ForEach-Object { Log "event $($_.Id): $($_.Message)" }
(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 1
[System.Windows.Forms.SendKeys]::SendWait('^{ESC}')
Start-Sleep -Seconds 1
[System.Windows.Forms.SendKeys]::SendWait('psr')
Start-Sleep -Seconds 3
Shot 'psr-search-clean.png'
[System.Windows.Forms.SendKeys]::SendWait('{ESC}')
Start-Process winver.exe
Start-Sleep -Seconds 3
Shot 'psr-winver.png'
Log 'probe complete'
