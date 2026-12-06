$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class W6 {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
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
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool SetWindowText(IntPtr h, string s);
  public static string Title(IntPtr h) { StringBuilder t = new StringBuilder(512); GetWindowText(h, t, 512); return t.ToString(); }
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
  public static IntPtr LastConsole() { lines = ""; found.Clear(); EnumWindows(Cb, IntPtr.Zero); return found.Count > 0 ? found[found.Count - 1] : IntPtr.Zero; }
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
function SecureStr([string]$s) {
  $ss = New-Object System.Security.SecureString
  foreach ($ch in $s.ToCharArray()) { $ss.AppendChar($ch) }
  $ss.MakeReadOnly()
  return $ss
}

Log 'w5cover7 start'
try { Set-DisplayResolution -Width 1600 -Height 1200 -Force -ErrorAction Stop; Log 'Set-DisplayResolution 1600x1200 OK' } catch { Log "1600x1200 failed: $($_.Exception.Message)" }
Start-Sleep -Seconds 3
$vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
if ($vs.Height -lt 1100) {
  try { Set-DisplayResolution -Width 1920 -Height 1080 -Force -ErrorAction Stop } catch {}
  Start-Sleep -Seconds 2
  $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
  Log 'FALLBACK 1920x1080'
}
"$($vs.Width)x$($vs.Height)" | Out-File C:\rec\size.txt -Encoding ascii
Log "virtual screen: $($vs.Width)x$($vs.Height)"

try {
  $startup = 'HKCU:\Console\%%Startup'
  New-Item -Path $startup -Force | Out-Null
  Set-ItemProperty -Path $startup -Name 'DelegationConsole' -Value '{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}' -Type String
  Set-ItemProperty -Path $startup -Name 'DelegationTerminal' -Value '{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}' -Type String
  Log 'conhost default set'
} catch { Log "conhost reg failed: $($_.Exception.Message)" }

$wp = 'C:\Windows\Web\4K\Wallpaper\Windows\img0_1920x1200.jpg'
if (-not (Test-Path $wp)) { $wp = 'C:\Windows\Web\Wallpaper\Windows\img0.jpg' }
Log "wallpaper spi=$([W6]::SystemParametersInfo(0x0014, 0, $wp, 0x03))"

(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 3
Shot 'g0-desktop.png'
Log 'g0 shot'

$pwPlain = 'SamPass2026xyzw!'   # 16 chars to satisfy the local password policy
$h = [IntPtr]::Zero
$how = 'none'
$ss = SecureStr $pwPlain
Log "secure string built len=$($pwPlain.Length)"
try {
  $existing = Get-LocalUser -Name Sam -ErrorAction SilentlyContinue
  if (-not $existing) {
    New-LocalUser -Name Sam -Password $ss -PasswordNeverExpires -ErrorAction Stop | Out-Null
    Log 'New-LocalUser Sam OK'
  } else { Log 'Sam already exists' }
  try { Add-LocalGroupMember -Group Users -Member Sam -ErrorAction Stop; Log 'added Sam to Users' } catch { Log "group add: $($_.Exception.Message)" }
} catch { Log "creating Sam failed: $($_.Exception.Message)" }

try {
  $cred = New-Object System.Management.Automation.PSCredential('Sam', $ss)
  Log 'credential built'
  $arg = '/k "cd /d %USERPROFILE% & title Command Prompt & cls"'
  Start-Process -FilePath cmd.exe -ArgumentList $arg -Credential $cred -LoadUserProfile -WorkingDirectory 'C:\Windows\System32' -ErrorAction Stop
  Log 'cmd launched as Sam'
  for ($i = 1; $i -le 30; $i++) {
    Start-Sleep -Seconds 2
    $h = [W6]::LastConsole()
    if ($h -ne [IntPtr]::Zero) { Log "console found after $($i*2)s hwnd=$h"; $how = 'sam'; break }
  }
} catch { Log "launch as Sam failed: $($_.Exception.Message)" }

if ($h -eq [IntPtr]::Zero) {
  Log 'fallback: runas /trustlevel'
  $bat = @('@echo off', 'title Command Prompt', 'prompt C:\Users\Sam$G', 'cls')
  Set-Content -Path C:\rec\cover.bat -Value $bat -Encoding ascii
  cmd.exe /c start "" runas /trustlevel:0x20000 "cmd.exe /k C:\rec\cover.bat" | Out-Null
  for ($i = 1; $i -le 10; $i++) {
    Start-Sleep -Seconds 2
    $h = [W6]::LastConsole()
    if ($h -ne [IntPtr]::Zero) { Log "console found (fallback) hwnd=$h"; $how = 'trustlevel'; break }
  }
}
$how | Out-File C:\rec\how.txt -Encoding ascii
[W6]::List() | Out-File C:\rec\windows.txt -Encoding utf8

if ($h -ne [IntPtr]::Zero) {
  Log "title before: [$([W6]::Title($h))]"
  [W6]::SetWindowText($h, 'Command Prompt') | Out-Null
  Start-Sleep -Milliseconds 500
  Log "title after SetWindowText: [$([W6]::Title($h))]"
  [W6]::ShowWindow($h, 9) | Out-Null
  [W6]::MoveWindow($h, 300, 170, 1000, 560, $true) | Out-Null
  Start-Sleep -Milliseconds 800
  [W6]::SetWindowPos($h, [IntPtr]::Zero, 300, 170, 1000, 560, 0x0040) | Out-Null
  [W6]::SetForegroundWindow($h) | Out-Null
  Log 'console placed'
} else { Log 'NO CONSOLE WINDOW' }
Start-Sleep -Seconds 2
Shot 'g1-cmd.png'
for ($i = 1; $i -le 14; $i++) { Shot "g2-shot-$i.png"; Start-Sleep -Milliseconds 110 }
Log 'burst done'
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
Log 'ui ready'

$deadline = (Get-Date).AddSeconds(150)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go'
if ($h -ne [IntPtr]::Zero) { [W6]::SetForegroundWindow($h) | Out-Null }
Start-Sleep -Seconds 14
Shot 'g3-end.png'
Log 'w5cover7 DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
