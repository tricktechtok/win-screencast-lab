$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class W {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)]
  public static extern bool SystemParametersInfo(uint uAction, uint uParam, string lpvParam, uint fuWinIni);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool repaint);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Shot($n) {
  try {
    $b = New-Object System.Drawing.Bitmap 1920,1080
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen(0,0,0,0,$b.Size)
    $b.Save("C:\rec\$n", [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
  } catch { Log "shot $n failed: $($_.Exception.Message)" }
}

Log 'w5cover start'

# ---- wallpaper: use the Windows 11 default bloom if the image has it ----
$cands = @(
  'C:\Windows\Web\Wallpaper\Windows\img0.jpg',
  'C:\Windows\Web\4K\Wallpaper\Windows\img0_1920x1200.jpg',
  'C:\Windows\Web\4K\Wallpaper\Windows\img0_3840x2160.jpg',
  'C:\Windows\Web\Wallpaper\Windows\img19.jpg'
)
Get-ChildItem 'C:\Windows\Web' -Recurse -Include *.jpg,*.png -ErrorAction SilentlyContinue |
  ForEach-Object { "wallpaper file: $($_.FullName) $($_.Length)" } | Out-File C:\rec\wallpapers.txt -Encoding utf8
$wp = $null
foreach ($c in $cands) { if (Test-Path $c) { $wp = $c; break } }
if (-not $wp) {
  $first = Get-ChildItem 'C:\Windows\Web\Wallpaper' -Recurse -Include *.jpg -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($first) { $wp = $first.FullName }
}
if ($wp) {
  $r = [W]::SystemParametersInfo(0x0014, 0, $wp, 0x01 -bor 0x02)
  Log "wallpaper set to $wp (spi=$r)"
} else { Log 'no wallpaper candidate found' }

# ---- desktop icons: make sure they are shown ----
try {
  $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
  Set-ItemProperty -Path $k -Name HideIcons -Value 0 -Type DWord -ErrorAction SilentlyContinue
  Set-ItemProperty -Path $k -Name HideDesktopIcons -Value 0 -Type DWord -ErrorAction SilentlyContinue
  Log 'HideIcons set to 0'
} catch { Log "icon registry failed: $($_.Exception.Message)" }

# ---- a few desktop shortcuts so the desktop looks lived in ----
$pub = Join-Path $env:PUBLIC 'Desktop'
$ws = New-Object -ComObject WScript.Shell
function MkLink($path, $target, $args, $icon) {
  try {
    $sc = $ws.CreateShortcut($path)
    $sc.TargetPath = $target
    if ($args) { $sc.Arguments = $args }
    if ($icon) { $sc.IconLocation = $icon }
    $sc.Save()
    Log "shortcut made: $path"
  } catch { Log "shortcut $path failed: $($_.Exception.Message)" }
}
MkLink (Join-Path $pub 'This PC.lnk') "$env:SystemRoot\explorer.exe" 'shell:MyComputerFolder' "$env:SystemRoot\System32\imageres.dll,109"
$chrome = @(
  'C:\Program Files\Google\Chrome\Application\chrome.exe',
  'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe'
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($chrome) { MkLink (Join-Path $pub 'Google Chrome.lnk') $chrome '' $chrome }
$zip = 'C:\Program Files\7-Zip\7zFM.exe'
if (Test-Path $zip) { MkLink (Join-Path $pub '7-Zip File Manager.lnk') $zip '' $zip }
New-Item -ItemType Directory -Force (Join-Path $pub 'Projects') | Out-Null
Get-ChildItem $pub -Force | ForEach-Object { "public desktop: $($_.Name)" } | Out-File C:\rec\desktop-items.txt -Encoding utf8

# ---- clean desktop, then the cmd window ----
(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 3
Shot 'c0-desktop.png'
Log 'c0 desktop shot taken'

Set-Content -Path C:\rec\cover.bat -Value @'
@echo off
title Command Prompt
prompt C:\Users\Sam$G
cls
'@ -Encoding ascii
Start-Sleep -Seconds 1
$p = Start-Process cmd.exe -ArgumentList '/k','C:\rec\cover.bat' -PassThru
Start-Sleep -Seconds 3
$p.Refresh()
$h = $p.MainWindowHandle
Log "cmd pid=$($p.Id) hwnd=$h"
if ($h -ne [IntPtr]::Zero) {
  [W]::ShowWindow($h, 9) | Out-Null            # SW_RESTORE
  [W]::MoveWindow($h, 400, 220, 1120, 620, $true) | Out-Null
  Start-Sleep -Milliseconds 700
  [W]::SetWindowPos($h, [IntPtr]::Zero, 400, 220, 1120, 620, 0x0040) | Out-Null
  [W]::SetForegroundWindow($h) | Out-Null
  Log 'cmd window moved and focused'
}
Start-Sleep -Seconds 2
Shot 'c1-cmd.png'
# a burst of shots so at least one catches the blinking caret
for ($i = 1; $i -le 8; $i++) { Shot "c2-shot-$i.png"; Start-Sleep -Milliseconds 140 }
Log 'burst shots taken'
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
Log 'ui ready, waiting for go'

$deadline = (Get-Date).AddSeconds(150)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go received'
if ($h -ne [IntPtr]::Zero) { [W]::SetForegroundWindow($h) | Out-Null }
Start-Sleep -Seconds 14
Shot 'c3-end.png'
Log 'w5cover DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
