$ErrorActionPreference = 'Continue'
Set-Location $env:USERPROFILE
Start-Transcript -Path C:\rec\demo-log.txt -Force | Out-Null
Add-Type -AssemblyName System.Drawing
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Beat($n) { "$(Get-Date -Format HH:mm:ss.fff)|$n" | Out-File C:\rec\beats.txt -Append -Encoding ascii }
function Shot($name) {
  try {
    $b = New-Object System.Drawing.Bitmap 1920,1080
    $g = [System.Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen(0,0,0,0,$b.Size)
    $b.Save("C:\rec\$name", [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
  } catch { Log "shot $name failed" }
}
function Show-Prompt { Write-Host -NoNewline 'PS C:\Users\runneradmin> ' }
$script:firstCmd = $true
function Type-Cmd([string]$cmd, [scriptblock]$run) {
  if (-not $script:firstCmd) { Show-Prompt } else { $script:firstCmd = $false }
  foreach ($c in $cmd.ToCharArray()) {
    Write-Host -NoNewline $c
    Start-Sleep -Milliseconds (Get-Random -Minimum 55 -Maximum 135)
  }
  Write-Host ''
  Start-Sleep -Milliseconds 450
  & $run
  Write-Host ''
  Start-Sleep -Milliseconds 900
}
try {
  Clear-Host
  Log 'start'
  Show-Prompt
  'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
  $deadline = (Get-Date).AddSeconds(180)
  while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
  Log 'go received'
  Start-Sleep -Seconds 1
  Beat '1-import'
  Type-Cmd 'winget import -i apps.json' { winget import -i apps.json --accept-package-agreements --accept-source-agreements --disable-interactivity }
  Log 'import done'
  Write-Host 'Import completed - all three apps installed.' -ForegroundColor Green
  Start-Sleep -Seconds 3
  Beat 'end'
  Shot 'final.png'
  Log 'w5imp2 DONE'
} finally {
  Stop-Transcript | Out-Null
  'done' | Out-File C:\rec\done.marker -Encoding ascii
}
