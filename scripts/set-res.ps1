# Try to set 1920x1080; log result to C:\rec\notes.txt
$done = $false
try {
  Set-DisplayResolution -Width 1920 -Height 1080 -Force -ErrorAction Stop
  "resolution: Set-DisplayResolution 1920x1080 OK" | Out-File C:\rec\notes.txt -Append
  $done = $true
} catch { "resolution: Set-DisplayResolution unavailable ($($_.Exception.Message))" | Out-File C:\rec\notes.txt -Append }
if (-not $done) {
  try {
    Add-Type @'
using System;
using System.Runtime.InteropServices;
public class Disp {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Ansi)]
  public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmDeviceName;
    public short dmSpecVersion; public short dmDriverVersion; public short dmSize; public short dmDriverExtra;
    public int dmFields;
    public int dmPositionX; public int dmPositionY; public int dmDisplayOrientation; public int dmDisplayFixedOutput;
    public short dmColor; public short dmDuplex; public short dmYResolution; public short dmTTOption; public short dmCollate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmFormName;
    public short dmLogPixels; public int dmBitsPerPel; public int dmPelsWidth; public int dmPelsHeight;
    public int dmDisplayFlags; public int dmDisplayFrequency;
    public int dmICMMethod; public int dmICMIntent; public int dmMediaType; public int dmDitherType;
    public int dmReserved1; public int dmReserved2; public int dmPanningWidth; public int dmPanningHeight;
  }
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] public static extern int ChangeDisplaySettings(ref DEVMODE devMode, int flags);
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] public static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE devMode);
}
'@
    $dm = New-Object Disp+DEVMODE
    $dm.dmSize = [System.Runtime.InteropServices.Marshal]::SizeOf($dm)
    [Disp]::EnumDisplaySettings($null, -1, [ref]$dm) | Out-Null
    $dm.dmPelsWidth = 1920; $dm.dmPelsHeight = 1080
    $dm.dmFields = 0x80000 -bor 0x100000
    $r = [Disp]::ChangeDisplaySettings([ref]$dm, 0)
    "resolution: ChangeDisplaySettings result=$r (0=success)" | Out-File C:\rec\notes.txt -Append
  } catch { "resolution: PInvoke failed ($($_.Exception.Message))" | Out-File C:\rec\notes.txt -Append }
}
Add-Type -AssemblyName System.Windows.Forms
$vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
"resolution now: $($vs.Width)x$($vs.Height)" | Out-File C:\rec\notes.txt -Append
