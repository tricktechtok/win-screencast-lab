$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class W3 {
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
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] public static extern int ChangeDisplaySettings(ref DEVMODE devMode, int flags);
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] public static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE devMode);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool SystemParametersInfo(uint a, uint b, string c, uint d);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool repaint);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);

  public static List<IntPtr> found = new List<IntPtr>();
  public static string lines = "";
  static bool Cb(IntPtr h, IntPtr l) {
    if (!IsWindowVisible(h)) return true;
    StringBuilder c = new StringBuilder(256); GetClassName(h, c, 256);
    StringBuilder t = new StringBuilder(512); GetWindowText(h, t, 512);
    uint pid; GetWindowThreadProcessId(h, out pid);
    string cl = c.ToString(), ti = t.ToString();
    if (cl == "ConsoleWindowClass" || ti.Length > 0) {
      lines += h.ToInt64() + "\t" + pid + "\t" + cl + "\t" + ti + "\n";
      if (cl == "ConsoleWindowClass") found.Add(h);
    }
    return true;
  }
  public static string List() { lines = ""; found.Clear(); EnumWindows(Cb, IntPtr.Zero); return lines; }
  public static IntPtr FirstConsole() { lines = ""; found.Clear(); EnumWindows(Cb, IntPtr.Zero); return found.Count > 0 ? found[found.Count - 1] : IntPtr.Zero; }
  public static string Modes() {
    string o = ""; DEVMODE dm = new DEVMODE(); dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
    int i = 0;
    while (EnumDisplaySettings(null, i, ref dm)) {
      if (dm.dmBitsPerPel >= 32) o += dm.dmPelsWidth + "x" + dm.dmPelsHeight + " ";
      i++;
    }
    return o;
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

Log 'w5cover3 start'
[W3]::Modes() | Out-File C:\rec\modes.txt -Encoding ascii
# resolution: Hyper-V cmdlet first, then P/Invoke
$ok = $false
try { Set-DisplayResolution -Width 1920 -Height 1200 -Force -ErrorAction Stop; Log 'Set-DisplayResolution 1920x1200 OK'; $ok = $true } catch { Log "Set-DisplayResolution 1200 failed: $($_.Exception.Message)" }
Start-Sleep -Seconds 2
$vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
Log "virtual screen now: $($vs.Width)x$($vs.Height)"
"$($vs.Width)x$($vs.Height)" | Out-File C:\rec\size.txt -Encoding ascii
if ($vs.Height -lt 1100) {
  try { Set-DisplayResolution -Width 1920 -Height 1080 -Force -ErrorAction Stop; Log 'fell back to 1920x1080' } catch { Log 'fallback resolution failed' }
  Start-Sleep -Seconds 2
  $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
  "$($vs.Width)x$($vs.Height)" | Out-File C:\rec\size.txt -Encoding ascii
  Log "virtual screen after fallback: $($vs.Width)x$($vs.Height)"
}

# classic console host instead of Windows Terminal
try {
  $startup = 'HKCU:\Console\%%Startup'
  New-Item -Path $startup -Force | Out-Null
  Set-ItemProperty -Path $startup -Name 'DelegationConsole' -Value '{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}' -Type String
  Set-ItemProperty -Path $startup -Name 'DelegationTerminal' -Value '{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}' -Type String
  Log 'default terminal set to conhost'
} catch { Log "conhost registry failed: $($_.Exception.Message)" }

# wallpaper: Windows 11 default bloom
$wp = 'C:\Windows\Web\4K\Wallpaper\Windows\img0_1920x1200.jpg'
if (-not (Test-Path $wp)) { $wp = 'C:\Windows\Web\Wallpaper\Windows\img0.jpg' }
$spi = [W3]::SystemParametersInfo(0x0014, 0, $wp, 0x03)
Log "wallpaper $wp spi=$spi"
try { Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name HideIcons -Value 0 -Type DWord -ErrorAction SilentlyContinue } catch {}

(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 3
Shot 'e0-desktop.png'
Log 'e0 shot'

# a real standard user called Sam, so the console is genuinely C:\Users\Sam and not elevated
$pwPlain = 'Str0ng!Passw0rd#2026'
$pw = ConvertTo-SecureString $pwPlain -AsPlainText -Force
$madeSam = $false
try {
  if (-not (Get-LocalUser -Name Sam -ErrorAction SilentlyContinue)) {
    New-LocalUser -Name Sam -Password $pw -PasswordNeverExpires -ErrorAction Stop | Out-Null
    Log 'local user Sam created'
  } else { Log 'local user Sam already exists' }
  $madeSam = $true
} catch { Log "creating Sam failed: $($_.Exception.Message)" }

$h = [IntPtr]::Zero
$how = 'none'
if ($madeSam) {
  try {
    $cred = New-Object System.Management.Automation.PSCredential('Sam', $pw)
    Start-Process -FilePath cmd.exe -ArgumentList '/k','title Command Prompt & cls' -Credential $cred -LoadUserProfile -ErrorAction Stop
    Log 'started cmd as Sam'
    for ($i = 1; $i -le 20; $i++) {
      Start-Sleep -Seconds 2
      $null = [W3]::List()
      $h = [W3]::FirstConsole()
      if ($h -ne [IntPtr]::Zero) { Log "console window found after $($i*2)s hwnd=$h"; $how = 'sam'; break }
    }
  } catch { Log "starting cmd as Sam failed: $($_.Exception.Message)" }
}
if ($h -eq [IntPtr]::Zero) {
  Log 'falling back to runas /trustlevel'
  $bat = @('@echo off', 'title Command Prompt', 'prompt C:\Users\Sam$G', 'cls')
  Set-Content -Path C:\rec\cover.bat -Value $bat -Encoding ascii
  cmd.exe /c start "" runas /trustlevel:0x20000 "cmd.exe /k C:\rec\cover.bat" | Out-Null
  for ($i = 1; $i -le 10; $i++) {
    Start-Sleep -Seconds 2
    $h = [W3]::FirstConsole()
    if ($h -ne [IntPtr]::Zero) { Log "console window found (fallback) hwnd=$h"; $how = 'trustlevel'; break }
  }
}
$how | Out-File C:\rec\how.txt -Encoding ascii
[W3]::List() | Out-File C:\rec\windows.txt -Encoding utf8

if ($h -ne [IntPtr]::Zero) {
  [W3]::ShowWindow($h, 9) | Out-Null
  [W3]::MoveWindow($h, 380, 230, 1160, 640, $true) | Out-Null
  Start-Sleep -Milliseconds 800
  [W3]::SetWindowPos($h, [IntPtr]::Zero, 380, 230, 1160, 640, 0x0040) | Out-Null
  [W3]::SetForegroundWindow($h) | Out-Null
  Log 'console window placed'
} else { Log 'NO CONSOLE WINDOW FOUND' }
Start-Sleep -Seconds 2
Shot 'e1-cmd.png'
for ($i = 1; $i -le 10; $i++) { Shot "e2-shot-$i.png"; Start-Sleep -Milliseconds 130 }
Log 'burst done'
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
Log 'ui ready'

$deadline = (Get-Date).AddSeconds(150)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go'
if ($h -ne [IntPtr]::Zero) { [W3]::SetForegroundWindow($h) | Out-Null }
Start-Sleep -Seconds 14
Shot 'e3-end.png'
Log 'w5cover3 DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
