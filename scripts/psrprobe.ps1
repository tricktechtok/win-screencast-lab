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
$sys = "$env:WINDIR\System32\psr.exe"
Log "Test-Path $sys : $(Test-Path $sys)"
if (Test-Path $sys) {
  $vi = (Get-Item $sys).VersionInfo
  Log "psr.exe version: $($vi.FileVersion) / product $($vi.ProductVersion) / size $((Get-Item $sys).Length)"
}
$cmd = Get-Command psr.exe -ErrorAction SilentlyContinue
if ($cmd) { Log "Get-Command psr.exe: $($cmd.Source)" } else { Log 'Get-Command psr.exe: not on PATH' }
Log 'any psr* under Windows dir:'
(Get-ChildItem "$env:WINDIR" -Filter 'psr*' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 10 | ForEach-Object { $_.FullName }) | Out-File C:\rec\psr.txt -Append -Encoding utf8
$bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
Log "primary screen (virtualized): $($bounds.Width)x$($bounds.Height)"
Shot 'psr-0-desktop.png'

# Start menu search for psr
$ws = New-Object -ComObject WScript.Shell
Log 'pressing Win key'
[System.Windows.Forms.SendKeys]::SendWait('^{ESC}')
Start-Sleep -Seconds 2
Shot 'psr-1-start.png'
[System.Windows.Forms.SendKeys]::SendWait('psr')
Start-Sleep -Seconds 4
Shot 'psr-2-start-typed.png'
Window-List
[System.Windows.Forms.SendKeys]::SendWait('{ESC}')
Start-Sleep -Seconds 1

# direct launch attempt
Log 'trying to launch psr.exe directly'
try {
  $p = Start-Process psr.exe -PassThru -ErrorAction Stop
  Log "started psr pid $($p.Id)"
  Start-Sleep -Seconds 5
  Shot 'psr-3-launched.png'
  Window-List
  $p2 = Get-Process psr -ErrorAction SilentlyContinue
  if ($p2) { Log "psr process running: $($p2.MainWindowTitle)" } else { Log 'psr process not running after launch' }
  Stop-Process -Name psr -Force -ErrorAction SilentlyContinue
} catch { Log "psr launch failed: $($_.Exception.Message)" }
Shot 'psr-4-final.png'
Log 'psrprobe DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
