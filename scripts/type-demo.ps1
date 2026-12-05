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
  Type-Cmd 'winget install Google.Chrome' { winget install --id Google.Chrome -e --accept-source-agreements --accept-package-agreements --disable-interactivity }
  Log 'chrome done'
  Type-Cmd 'winget install 7zip.7zip' { winget install --id 7zip.7zip -e --accept-source-agreements --accept-package-agreements --disable-interactivity }
  Log '7zip done'
  Type-Cmd 'winget install VideoLAN.VLC' { winget install --id VideoLAN.VLC -e --accept-source-agreements --accept-package-agreements --disable-interactivity }
  Log 'vlc done'
  Type-Cmd 'winget export -o apps.json' { winget export -o apps.json --accept-source-agreements }
  Log 'export done'
  Type-Cmd 'type apps.json' { Get-Content apps.json }
  Log 'cat done'
  Type-Cmd 'winget import -i apps.json' {
    $ip = Start-Process winget -ArgumentList 'import','-i','apps.json','--accept-package-agreements','--accept-source-agreements','--disable-interactivity' -RedirectStandardOutput C:\rec\import-out.txt -RedirectStandardError C:\rec\import-err.txt -NoNewWindow -PassThru
    $shown = 0
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt 100) {
      if (Test-Path C:\rec\import-out.txt) {
        $lines = Get-Content C:\rec\import-out.txt -ErrorAction SilentlyContinue
        if ($lines) { for ($i = $shown; $i -lt $lines.Count; $i++) { Write-Host $lines[$i] }; $shown = $lines.Count }
      }
      if ($ip.HasExited) { break }
      Start-Sleep -Seconds 2
    }
    if (-not $ip.HasExited) {
      Stop-Process -Id $ip.Id -Force -ErrorAction SilentlyContinue
      Write-Host ''
      Write-Host 'Cancelling the import here for the demo: this manifest covers every package on the machine, so a full import would take a very long time.' -ForegroundColor Yellow
    }
  }
  Log 'import done'
  Write-Host 'All commands completed.' -ForegroundColor Green
} finally {
  Stop-Transcript | Out-Null
  Marker
}
