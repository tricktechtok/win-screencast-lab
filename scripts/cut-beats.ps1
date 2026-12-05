param([string]$Prefix = 'clip', [string]$Source = 'C:\rec\demo.mkv')
# Cuts one clip per beat recorded in C:\rec\beats.txt (lines: HH:mm:ss.fff|name).
$ErrorActionPreference = 'Continue'
$startDt = [datetime]::Parse((Get-Content C:\rec\recstart.txt -Raw).Trim())
$beats = @()
if (Test-Path C:\rec\beats.txt) {
  foreach ($line in Get-Content C:\rec\beats.txt) {
    $parts = $line.Split('|')
    if ($parts.Count -ge 2) {
      try {
        $t = [datetime]::Parse($parts[0].Trim())
        $beats += [pscustomobject]@{ Name = $parts[1].Trim(); T = [math]::Round(($t - $startDt).TotalSeconds, 2) }
      } catch {}
    }
  }
}
"beats found: $($beats.Count)" | Out-File C:\rec\cutlog.txt -Encoding ascii
for ($i = 0; $i -lt $beats.Count; $i++) {
  $from = [math]::Max(0, $beats[$i].T - 0.6)
  if ($i -lt $beats.Count - 1) { $to = $beats[$i + 1].T - 0.2 } else { $to = $from + 12 }
  $dur = [math]::Round($to - $from, 2)
  if ($dur -lt 1) { continue }
  $safe = ($beats[$i].Name -replace '[^A-Za-z0-9\-]', '-')
  $out = "C:\rec\$Prefix-$($i+1)-$safe.mp4"
  ffmpeg -y -ss $from -t $dur -i $Source -c:v libx264 -preset veryfast -crf 22 -pix_fmt yuv420p -an $out 2>&1 | Out-Null
  "$($beats[$i].Name): from=$from dur=$dur out=$out ok=$(Test-Path $out)" | Out-File C:\rec\cutlog.txt -Append -Encoding ascii
}
