$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Beat($n) { "$(Get-Date -Format HH:mm:ss.fff)|$n" | Out-File C:\rec\beats.txt -Append -Encoding ascii }
function Shot($name) {
  try {
    $b = New-Object System.Drawing.Bitmap 1920,1080
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen(0,0,0,0,$b.Size)
    $b.Save("C:\rec\$name", [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
    Log "shot $name ok"
  } catch { Log "shot failed" }
}
try { chcp 65001 | Out-Null } catch {}
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
try { $OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
New-Item -ItemType Directory -Force 'C:\Users\Sam' | Out-Null
Set-Location 'C:\Users\Sam'
$Host.UI.RawUI.WindowTitle = 'Windows PowerShell'
cls
Log 'start'
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
$deadline = (Get-Date).AddSeconds(180)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go received'
Start-Sleep -Seconds 1
cls
Start-Sleep -Milliseconds 500
Beat 'a-type'
Write-Host -NoNewline 'PS C:\Users\Sam> '
foreach ($c in 'winget install 7zip.7zip'.ToCharArray()) {
  Write-Host -NoNewline $c
  Start-Sleep -Milliseconds (Get-Random -Minimum 65 -Maximum 125)
}
Write-Host ''
Start-Sleep -Milliseconds 500
$out = winget install --id 7zip.7zip -e --accept-source-agreements --accept-package-agreements --disable-interactivity 2>&1 | Out-String
foreach ($line in ($out -split "`r?`n")) { if ($line.Trim().Length -gt 0) { Write-Host $line } }
Log 'install finished'
Write-Host ''
Write-Host -NoNewline 'PS C:\Users\Sam> '
Beat 'b-done'
Start-Sleep -Milliseconds 700
Shot 'w5one-final.png'
Start-Sleep -Seconds 3
Log 'w5one DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
