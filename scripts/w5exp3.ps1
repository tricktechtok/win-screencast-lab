$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class WX3 {
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string cls, string title);
  public static string FocusTitle(string title) { IntPtr h = FindWindow(null, title); if (h == IntPtr.Zero) return "not found"; ShowWindow(h, 3); SetForegroundWindow(h); return "ok"; }
  public static string FocusClass(string cls) { IntPtr h = FindWindow(cls, null); if (h == IntPtr.Zero) return "not found"; ShowWindow(h, 3); SetForegroundWindow(h); return "ok"; }
  public static string MaxClass(string cls) { IntPtr h = FindWindow(cls, null); if (h == IntPtr.Zero) return "not found"; ShowWindow(h, 3); SetForegroundWindow(h); return "ok"; }
}
'@
function Log($m) { "$(Get-Date -Format HH:mm:ss.fff) $m" | Out-File C:\rec\progress.txt -Append -Encoding ascii }
function Beat($n) { "$(Get-Date -Format HH:mm:ss.fff)|$n" | Out-File C:\rec\beats.txt -Append -Encoding ascii }
function Shot($name) {
  try { $b = New-Object System.Drawing.Bitmap 1920,1080; $g = [System.Drawing.Graphics]::FromImage($b); $g.CopyFromScreen(0,0,0,0,$b.Size); $b.Save("C:\rec\$name", [System.Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $b.Dispose(); Log "shot $name ok" } catch { Log "shot failed" }
}
$demo = 'C:\Users\Sam\Documents'
$promptText = "PS $demo> "
function Prompt { Write-Host -NoNewline $promptText }
function Type-Line([string]$text) { foreach ($c in $text.ToCharArray()) { Write-Host -NoNewline $c; Start-Sleep -Milliseconds (Get-Random -Minimum 60 -Maximum 130) }; Write-Host ''; Start-Sleep -Milliseconds 450 }
try { chcp 65001 | Out-Null } catch {}
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
try { $OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
New-Item -ItemType Directory -Force $demo | Out-Null
Set-Location $demo
$Host.UI.RawUI.WindowTitle = 'Windows PowerShell'
Clear-Host
Log 'start'
Prompt
'ready' | Out-File C:\rec\ui-ready.marker -Encoding ascii
$deadline = (Get-Date).AddSeconds(180)
while (-not (Test-Path C:\rec\go.marker) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
Log 'go received'
Start-Sleep -Seconds 1
Clear-Host
Prompt
Beat 'a-prompt'
Start-Sleep -Seconds 3

Beat 'b-export-type'
Type-Line 'winget export -o apps.json'
winget export -o apps.json 2>&1 | ForEach-Object { Write-Host $_ }
Log 'export done'
Write-Host ''
Prompt
Beat 'c-export-done'
Start-Sleep -Seconds 2

Beat 'd-file'
Type-Line 'dir'
Get-ChildItem | Format-Table Mode, LastWriteTime, Length, Name -AutoSize | Out-String -Width 120 | Write-Host
Start-Sleep -Seconds 3
Start-Process explorer.exe $demo
Start-Sleep -Seconds 4
$AE = [System.Windows.Automation.AutomationElement]
try {
  $kids = $AE::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($w in $kids) {
    try {
      if ($w.Current.ClassName -eq 'CabinetWClass') {
        $w.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).SetWindowVisualState([System.Windows.Automation.WindowVisualState]::Maximized)
        Log "explorer maximized via UIA: $($w.Current.Name)"
      }
    } catch { Log "uia maximize failed: $($_.Exception.Message)" }
  }
} catch { Log 'uia scan failed' }
Start-Sleep -Seconds 3
Shot 'w5-file.png'
Start-Sleep -Seconds 3
Log "focus terminal: $([WX3]::FocusClass('CASCADIA_HOSTING_WINDOW_CLASS'))"
Start-Sleep -Seconds 2

Beat 'e-7zip-type'
Type-Line 'winget install 7zip.7zip'
winget install --id 7zip.7zip -e --accept-source-agreements --accept-package-agreements --disable-interactivity 2>&1 | ForEach-Object { Write-Host $_ }
Log '7zip done'
Write-Host ''
Prompt
Beat 'f-7zip-done'
Start-Sleep -Seconds 3

Beat 'g-vlc-type'
Type-Line 'winget install VideoLAN.VLC'
winget install --id VideoLAN.VLC -e --accept-source-agreements --accept-package-agreements --disable-interactivity 2>&1 | ForEach-Object { Write-Host $_ }
Log 'vlc done'
Write-Host ''
Prompt
Beat 'h-vlc-done'
Start-Sleep -Seconds 6
Log 'w5exp3 DONE'
'done' | Out-File C:\rec\done.marker -Encoding ascii
