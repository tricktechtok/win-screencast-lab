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
Start-Sleep -Milliseconds 200
Beat 'a-type'
Write-Host -NoNewline 'PS C:\Users\Sam> '
foreach ($c in 'winget install 7zip.7zip'.ToCharArray()) {
  Write-Host -NoNewline $c
  Start-Sleep -Milliseconds (Get-Random -Minimum 28 -Maximum 52)
}
Write-Host ''
Start-Sleep -Milliseconds 150
$raw = winget install --id 7zip.7zip --exact --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-String
$keep = New-Object System.Collections.ArrayList
foreach ($l in ($raw -split "`r?`n")) {
  foreach ($frag in ($l -split "`r")) {
    $t = $frag.TrimEnd()
    $tt = $t.Trim()
    if ($tt.Length -eq 0) { continue }
    if ($tt -match 'Downloading https') { continue }
    if ($tt -match 'installer hash') { continue }
    if ($tt -match 'MB / ') { continue }
    if ($tt -match '^[\\|/\-]+$') { continue }
    [void]$keep.Add($t)
  }
}
foreach ($k in $keep) { Write-Host $k }
Log 'install finished'
Write-Host ''
Write-Host -NoNewline 'PS C:\Users\Sam> '
Beat 'b-done'
Start-Sleep -Milliseconds 700
Shot 'w5one-final.png'
Start-Sleep -Seconds 3
Log 'w5one DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
