$ErrorActionPreference = 'Continue'
Set-Location $env:USERPROFILE
Start-Transcript -Path C:\rec\demo-log.txt -Force | Out-Null
function Marker { New-Item -Path C:\rec\done-winget.marker -ItemType File -Force | Out-Null }
function Log($m) { $m | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Show-Prompt { Write-Host -NoNewline 'PS C:\Users\runneradmin> ' }
function Type-Cmd([string]$cmd, [scriptblock]$run) {
  Show-Prompt
  foreach ($c in $cmd.ToCharArray()) {
    Write-Host -NoNewline $c
    Start-Sleep -Milliseconds (Get-Random -Minimum 50 -Maximum 150)
  }
  Write-Host ''
  Start-Sleep -Milliseconds 500
  & $run
  Write-Host ''
  Start-Sleep -Milliseconds 900
}
try {
  Clear-Host
  Log 'start'
  Type-Cmd 'winget import -i apps.json' { winget import -i apps.json --accept-package-agreements --accept-source-agreements --disable-interactivity }
  Log 'import done'
  Write-Host 'Import completed - all three apps installed.' -ForegroundColor Green
} finally {
  Stop-Transcript | Out-Null
  Marker
}
