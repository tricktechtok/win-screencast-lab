$ErrorActionPreference = 'Continue'
Start-Transcript -Path C:\rec\demo-log.txt -Force | Out-Null
function Marker { New-Item -Path C:\rec\done-winget.marker -ItemType File -Force | Out-Null }
try {
  Clear-Host
  Write-Host '== winget version ==' -ForegroundColor Cyan
  winget --version
  Write-Host ''
  Write-Host '== install: Google Chrome ==' -ForegroundColor Yellow
  winget install --id Google.Chrome -e --accept-source-agreements --accept-package-agreements --disable-interactivity
  Write-Host ''
  Write-Host '== install: 7-Zip ==' -ForegroundColor Yellow
  winget install --id 7zip.7zip -e --accept-source-agreements --accept-package-agreements --disable-interactivity
  Write-Host ''
  Write-Host '== install: VLC media player ==' -ForegroundColor Yellow
  winget install --id VideoLAN.VLC -e --accept-source-agreements --accept-package-agreements --disable-interactivity
  Write-Host ''
  Write-Host '== export installed packages to JSON ==' -ForegroundColor Yellow
  winget export -o C:\rec\winget-export.json --accept-source-agreements
  Get-Content C:\rec\winget-export.json -TotalCount 15
  Write-Host ''
  Write-Host '== import from JSON ==' -ForegroundColor Yellow
  winget import -i C:\rec\winget-export.json --accept-package-agreements --accept-source-agreements --disable-interactivity
  Write-Host ''
  Write-Host '== DONE ==' -ForegroundColor Green
} finally {
  Stop-Transcript | Out-Null
  Marker
}
