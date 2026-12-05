$ErrorActionPreference = 'Continue'
Set-Location $env:USERPROFILE
Start-Transcript -Path C:\rec\demo-log.txt -Force | Out-Null
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class KB {
  [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, int dwExtraInfo);
  public static void WinTap() {
    keybd_event(0x5B, 0, 0, 0);
    System.Threading.Thread.Sleep(90);
    keybd_event(0x5B, 0, 2, 0);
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

  Beat '1-chrome-typed'
  Type-Cmd 'winget install Google.Chrome' { winget install --id Google.Chrome -e --accept-source-agreements --accept-package-agreements --disable-interactivity }
  Log 'chrome done'

  Beat '2-7zip-typed'
  Type-Cmd 'winget install 7zip.7zip' { winget install --id 7zip.7zip -e --accept-source-agreements --accept-package-agreements --disable-interactivity }
  Log '7zip done'

  Beat '3-vlc-typed'
  Type-Cmd 'winget install VideoLAN.VLC' { winget install --id VideoLAN.VLC -e --accept-source-agreements --accept-package-agreements --disable-interactivity }
  Log 'vlc done'
  Start-Sleep -Seconds 2

  Beat '4-startmenu'
  Log 'start menu moments'
  try {
    $ws = New-Object -ComObject WScript.Shell
    [KB]::WinTap()
    Start-Sleep -Milliseconds 2200
    Shot 'start-0-open.png'
    $i = 0
    foreach ($q in @('chrome', '7-zip', 'vlc')) {
      $i++
      try { $ws.SendKeys($q) } catch { Log "sendkeys failed for $q : $($_.Exception.Message)" }
      Start-Sleep -Milliseconds 2600
      Shot "start-$i-$q.png"
      Start-Sleep -Milliseconds 700
      try { $ws.SendKeys('^a'); Start-Sleep -Milliseconds 250; $ws.SendKeys('{BACKSPACE}') } catch { Log "clear failed: $($_.Exception.Message)" }
      Start-Sleep -Milliseconds 1400
    }
    try { $ws.SendKeys('{ESC}') } catch {}
    Start-Sleep -Milliseconds 900
    # All apps list attempt
    try {
      Add-Type -AssemblyName UIAutomationClient
      Add-Type -AssemblyName UIAutomationTypes
      $AE = [System.Windows.Automation.AutomationElement]
      [KB]::WinTap()
      Start-Sleep -Milliseconds 1800
      $cond = New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)
      $btns = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Descendants, $cond)
      $aa = $null
      foreach ($b in $btns) { try { if ($b.Current.Name -eq 'All apps' -or $b.Current.Name -eq 'All Apps') { $aa = $b; break } } catch {} }
      if ($aa) {
        try { $aa.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() } catch { }
        Start-Sleep -Milliseconds 2500
        Shot 'start-4-allapps.png'
        Log 'all apps list opened'
      } else {
        Log 'all apps button not found'
      }
      try { $ws.SendKeys('{ESC}') } catch {}
    } catch { Log "all apps attempt failed: $($_.Exception.Message)" }
    Start-Sleep -Seconds 2
    Shot 'start-5-final.png'
  } catch { Log "start menu block failed: $($_.Exception.Message)" }
  Beat 'end'
  Log 'w5type2 DONE'
} finally {
  Stop-Transcript | Out-Null
  'done' | Out-File C:\rec\done.marker -Encoding ascii
}
