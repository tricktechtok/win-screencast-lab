$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class M7 {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, int e);
  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    System.Threading.Thread.Sleep(200);
    mouse_event(0x0002, 0, 0, 0, 0);
    mouse_event(0x0004, 0, 0, 0, 0);
  }
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Beat($n) { "$(Get-Date -Format HH:mm:ss.fff)|$n" | Out-File C:\rec\beats.txt -Append -Encoding ascii }
function Shot($name) {
  try {
    $b = New-Object System.Drawing.Bitmap 1920,1080
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen(0,0,0,0,$b.Size)
    $b.Save("C:\rec\$name", [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
  } catch { Log "shot $name failed: $($_.Exception.Message)" }
}

$desk = [Environment]::GetFolderPath('Desktop')
Log "desktop folder: $desk"
$existing = Get-ChildItem $desk -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'GodMode*' }
if ($existing) { Log "removing pre-existing $($existing.FullName)"; $existing | Remove-Item -Force -Recurse -ErrorAction SilentlyContinue }
Start-Process explorer.exe $desk
Start-Sleep -Seconds 5
powershell -ExecutionPolicy Bypass -File C:\rec\maximize.ps1 -TitleLike 'Desktop'
Start-Sleep -Seconds 3
Shot 'g0-desktop.png'
Get-ChildItem $desk -Force | ForEach-Object { "desktop item: $($_.Name)" } | Out-File C:\rec\notes.txt -Append -Encoding utf8
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
Log 'ui ready, waiting for go'

$deadline = (Get-Date).AddSeconds(120)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go received'
Start-Sleep -Seconds 1

$ws = New-Object -ComObject WScript.Shell
Beat 'a-desktop'
Start-Sleep -Seconds 3
[M7]::Click(960, 520)
Start-Sleep -Milliseconds 600
Beat 'b-newfolder'
$ws.SendKeys('^+n')
Start-Sleep -Seconds 1
foreach ($chunk in @('GodMode.', '{{}', 'ED7BA470', '-8E54', '-465E', '-825C', '-99712043E01C', '{}}')) {
  $ws.SendKeys($chunk)
  Start-Sleep -Milliseconds 300
}
Start-Sleep -Seconds 1
Shot 'g1-typed.png'
$ws.SendKeys('{ENTER}')
Start-Sleep -Seconds 2
Beat 'c-created'
Start-Sleep -Seconds 2
Shot 'g2-created.png'
$ws.SendKeys('{ENTER}')
Start-Sleep -Seconds 4
powershell -ExecutionPolicy Bypass -File C:\rec\maximize.ps1 -TitleLike 'GodMode'
Start-Sleep -Seconds 3
Shot 'g3-open.png'
Beat 'd-open'
Start-Sleep -Seconds 2
[M7]::Click(960, 520)
Start-Sleep -Milliseconds 500
Beat 'e-scroll'
for ($i = 1; $i -le 4; $i++) {
  $ws.SendKeys('{PGDN}')
  Start-Sleep -Seconds 2
  Shot "g4-scroll$i.png"
}
Beat 'end'
Log 'w7god DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
