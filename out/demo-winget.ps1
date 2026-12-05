$ErrorActionPreference = 'Continue'
Start-Transcript -Path C:\rec\demo-log.txt -Force | Out-Null
function Marker { New-Item -Path C:\rec\done-winget.marker -ItemType File -Force | Out-Null }
function Log($m) { $m | Out-File C:\rec\progress.txt -Append }
try {
  Clear-Host
  Log 'start'
  Write-Host '== winget version ==' -ForegroundColor Cyan
  winget --version
  Log 'version done'
  Write-Host ''
  Write-Host '== install: Google Chrome ==' -ForegroundColor Yellow
  winget install --id Google.Chrome -e --accept-source-agreements --accept-package-agreements --disable-interactivity
  Log 'chrome done'
  Write-Host ''
  Write-Host '== install: 7-Zip ==' -ForegroundColor Yellow
  winget install --id 7zip.7zip -e --accept-source-agreements --accept-package-agreements --disable-interactivity
  Log '7zip done'
  Write-Host ''
  Write-Host '== install: VLC media player ==' -ForegroundColor Yellow
  winget install --id VideoLAN.VLC -e --accept-source-agreements --accept-package-agreements --disable-interactivity
  Log 'vlc done'
  Write-Host ''
  Write-Host '== export installed packages to JSON ==' -ForegroundColor Yellow
  winget export -o C:\rec\winget-export.json --accept-source-agreements
  Get-Content C:\rec\winget-export.json -TotalCount 15
  Log 'export done'
  Write-Host ''
  Write-Host '== import small manifest (7-Zip only) ==' -ForegroundColor Yellow
  $manifest = @'
{
  "$schema": "https://aka.ms/winget-packages.schema.2.0.json",
  "CreationDate": "2026-12-05T00:00:00.000-00:00",
  "Sources": [
    {
      "Packages": [ { "PackageIdentifier": "7zip.7zip" } ],
      "SourceDetails": { "Argument": "https://cdn.winget.microsoft.com/cache", "Identifier": "Microsoft.Winget.Source_8wekyb3d8bbwe", "Name": "winget", "Type": "Microsoft.PreIndexed.Package" }
    }
  ],
  "WinGetVersion": "1.12.350"
}
'@
  $manifest | Set-Content C:\rec\import-demo.json -Encoding UTF8
  winget import -i C:\rec\import-demo.json --accept-package-agreements --accept-source-agreements --disable-interactivity
  Log 'import done'
  Write-Host ''
  Write-Host '== DONE ==' -ForegroundColor Green
} finally {
  Stop-Transcript | Out-Null
  Marker
}
