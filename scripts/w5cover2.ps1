$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class W2 {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Ansi)]
  public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmDeviceName;
    public short dmSpecVersion; public short dmDriverVersion; public short dmSize; public short dmDriverExtra;
    public int dmFields;
    public int dmPositionX; public int dmPositionY; public int dmDisplayOrientation; public int dmDisplayFixedOutput;
    public short dmColor; public short dmDuplex; public short dmYResolution; public short dmTTOption; public short dmCollate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmFormName;
    public short dmLogPixels; public int dmBitsPerPel; public int dmPelsWidth; public int dmPelsHeight;
    public int dmDisplayFlags; public int dmDisplayFrequency;
    public int dmICMMethod; public int dmICMIntent; public int dmMediaType; public int dmDitherType;
    public int dmReserved1; public int dmReserved2; public int dmPanningWidth; public int dmPanningHeight;
  }
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] public static extern int ChangeDisplaySettings(ref DEVMODE devMode, int flags);
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] public static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE devMode);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool SystemParametersInfo(uint uAction, uint uParam, string lpvParam, uint fuWinIni);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool repaint);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  public static int SetRes(int w, int h) {
    DEVMODE dm = new DEVMODE();
    dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
    EnumDisplaySettings(null, -1, ref dm);
    dm.dmPelsWidth = w; dm.dmPelsHeight = h;
    dm.dmFields = 0x80000 | 0x100000;
    return ChangeDisplaySettings(ref dm, 0);
  }
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Shot($n) {
  try {
    $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $b = New-Object System.Drawing.Bitmap $vs.Width, $vs.Height
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen($vs.Left, $vs.Top, 0, 0, $b.Size)
    $b.Save("C:\rec\$n", [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
  } catch { Log "shot $n failed: $($_.Exception.Message)" }
}

Log 'w5cover2 start'
$r = [W2]::SetRes(1920, 1200)
Log "resolution ChangeDisplaySettings(1920x1200) = $r"
Start-Sleep -Seconds 2
$vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
Log "virtual screen now: $($vs.Width)x$($vs.Height)"

$wp = 'C:\Windows\Web\4K\Wallpaper\Windows\img0_1920x1200.jpg'
if (-not (Test-Path $wp)) { $wp = 'C:\Windows\Web\Wallpaper\Windows\img0.jpg' }
if (Test-Path $wp) {
  $ok = [W2]::SystemParametersInfo(0x0014, 0, $wp, 0x01 -bor 0x02)
  Log "wallpaper $wp spi=$ok"
} else { Log 'wallpaper missing' }

try {
  $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
  Set-ItemProperty -Path $k -Name HideIcons -Value 0 -Type DWord -ErrorAction SilentlyContinue
  Log 'HideIcons 0'
} catch { Log "reg failed: $($_.Exception.Message)" }

$pub = Join-Path $env:PUBLIC 'Desktop'
Get-ChildItem $pub -Force | ForEach-Object { "public desktop: $($_.Name)" } | Out-File C:\rec\desktop-items.txt -Encoding utf8

(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 3
Shot 'd0-desktop.png'
Log 'd0 shot'

$bat = @(
  '@echo off',
  'title Command Prompt',
  'prompt C:\Users\Sam$G',
  'cls'
)
Set-Content -Path C:\rec\cover.bat -Value $bat -Encoding ascii
Start-Sleep -Seconds 1
# non-elevated console so the title bar reads "Command Prompt" without the Administrator prefix
cmd.exe /c start "" runas /trustlevel:0x20000 "cmd.exe /k C:\rec\cover.bat" | Out-Null
Start-Sleep -Seconds 5
$h = [IntPtr]::Zero
for ($i = 1; $i -le 10; $i++) {
  $p = Get-Process cmd -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
  if ($p) { $h = $p.MainWindowHandle; Log "cmd window found pid=$($p.Id) title=[$($p.MainWindowTitle)]"; break }
  Start-Sleep -Seconds 1
}
Get-Process | Where-Object { $_.MainWindowTitle } | ForEach-Object { "window: [$($_.ProcessName)] $($_.MainWindowTitle)" } | Out-File C:\rec\windows.txt -Encoding utf8
if ($h -ne [IntPtr]::Zero) {
  [W2]::ShowWindow($h, 9) | Out-Null
  [W2]::MoveWindow($h, 380, 230, 1160, 640, $true) | Out-Null
  Start-Sleep -Milliseconds 800
  [W2]::SetWindowPos($h, [IntPtr]::Zero, 380, 230, 1160, 640, 0x0040) | Out-Null
  [W2]::SetForegroundWindow($h) | Out-Null
  Log 'cmd window placed'
} else { Log 'cmd window handle not found' }
Start-Sleep -Seconds 2
Shot 'd1-cmd.png'
for ($i = 1; $i -le 10; $i++) { Shot "d2-shot-$i.png"; Start-Sleep -Milliseconds 130 }
Log 'burst done'
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
Log 'ui ready'

$deadline = (Get-Date).AddSeconds(150)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go'
if ($h -ne [IntPtr]::Zero) { [W2]::SetForegroundWindow($h) | Out-Null }
Start-Sleep -Seconds 14
Shot 'd3-end.png'
Log 'w5cover2 DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
