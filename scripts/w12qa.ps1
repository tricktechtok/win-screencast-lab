$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class Q12 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string cls, string title);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int SystemParametersInfo(int action, int p, string v, int winini);
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Shot($name) {
  try { $b = New-Object System.Drawing.Bitmap 1920,1080; $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(0,0,0,0,$b.Size); $b.Save("C:\rec\$name", [System.Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $b.Dispose(); Log "shot $name ok" } catch { Log "shot failed" }
}
# 1. dark neutral wallpaper
$wp = 'C:\rec\wall.png'
$b = New-Object System.Drawing.Bitmap 1920,1080
$g = [System.Drawing.Graphics]::FromImage($b)
$c1 = [System.Drawing.Color]::FromArgb(255, 16, 20, 26)
$c2 = [System.Drawing.Color]::FromArgb(255, 8, 10, 14)
$br = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Point 0,0), (New-Object System.Drawing.Point 1920,1080), $c1, $c2)
$g.FillRectangle($br, 0, 0, 1920, 1080)
$g.Dispose(); $br.Dispose()
$b.Save($wp, [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value '10'
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name TileWallpaper -Value '0'
[Q12]::SystemParametersInfo(20, 0, $wp, 3) | Out-Null
Log 'wallpaper set'
# 2. auto-hide the taskbar
try {
  $sr = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3' -Name Settings
  $bytes = $sr.Settings
  $bytes[8] = $bytes[8] -bor 0x01
  Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3' -Name Settings -Value $bytes
  taskkill /f /im explorer.exe 2>$null | Out-Null
  Start-Sleep -Seconds 2
  Start-Process explorer.exe
  Start-Sleep -Seconds 4
  Log 'taskbar auto-hide set and explorer restarted'
} catch { Log "taskbar auto-hide failed: $($_.Exception.Message)" }
# 3. close the paging-file System Properties popup
foreach ($t in @('System Properties')) {
  $h = [Q12]::FindWindow($null, $t)
  if ($h -ne [IntPtr]::Zero) { [Q12]::PostMessage($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null; Log "sent WM_CLOSE to $t" }
}
Start-Sleep -Seconds 2
# 4. install and open Quick Assist
$pkg = Get-AppxPackage *QuickAssist* | Select-Object -First 1
if (-not $pkg) {
  (winget install --id 9P7BP5VNWKX5 --source msstore --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-String) | Out-File C:\rec\w12.txt -Append -Encoding utf8
  $pkg = Get-AppxPackage *QuickAssist* | Select-Object -First 1
}
if (-not $pkg) { Log 'Quick Assist missing'; 'done' | Out-File C:\rec\done.marker -Encoding ascii; exit 0 }
Start-Process "shell:AppsFolder\$($pkg.PackageFamilyName)!App"
Start-Sleep -Seconds 10
$AE = [System.Windows.Automation.AutomationElement]
$hwnd = [IntPtr]::Zero
foreach ($w in $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
  try { if ($w.Current.Name -eq 'Quick Assist') { $hwnd = [IntPtr]$w.Current.NativeWindowHandle } } catch {}
}
Log "quick assist hwnd: $hwnd"
if ($hwnd -ne [IntPtr]::Zero) {
  [Q12]::SetWindowPos($hwnd, [IntPtr]::Zero, 710, 60, 500, 900, 0x0040) | Out-Null
  [Q12]::SetForegroundWindow($hwnd) | Out-Null
}
Start-Sleep -Seconds 3
Shot 'w12-0-window.png'
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
$deadline = (Get-Date).AddSeconds(120)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go received'
# 5. gentle mouse movement across the window
for ($i = 0; $i -lt 14; $i++) {
  $x = 780 + [int](120 * [math]::Sin($i / 3.0))
  $y = 300 + [int](160 * [math]::Cos($i / 4.0))
  [Q12]::SetCursorPos($x, $y) | Out-Null
  Start-Sleep -Milliseconds 380
}
Shot 'w12-1-final.png'
Log 'w12 DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
