# What a user does first, on a real Windows: install, start, sign in up to Apple's page, maximize, update, remove.
# Pictures of every step go to dist\try. Uses a library of its own.
$ErrorActionPreference = "Stop"
$out = "$PWD\dist\try"; New-Item -ItemType Directory -Force $out | Out-Null
$setup = "$PWD\dist\Canto-Setup-x86_64.exe"
$app = "$env:LOCALAPPDATA\Programs\Canto"
$env:CANTO_HOME = "$env:RUNNER_TEMP\canto-home"; $env:QT_FORCE_STDERR_LOGGING = "1"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class W {
  public struct R { public int L, T, Rt, B; }
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string t);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr e);
}
'@
$bad = @()
function Check([string]$what, [bool]$ok) { "{0}  {1}" -f $(if ($ok) { "ok  " } else { "FAIL" }), $what; if (-not $ok) { $script:bad += $what } }
function Shot([string]$name) {
  $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $i = [Drawing.Bitmap]::new($b.Width, $b.Height)
  $g = [Drawing.Graphics]::FromImage($i); $g.CopyFromScreen(0, 0, 0, 0, $b.Size); $i.Save("$out\$name.png"); $g.Dispose(); $i.Dispose()
}
function Window([string]$title, [int]$seconds = 20) {
  foreach ($n in 1..($seconds * 5)) {
    $h = [IntPtr]::Zero
    while (($h = [W]::FindWindowEx([IntPtr]::Zero, $h, [NullString]::Value, $title)) -ne [IntPtr]::Zero) { if ([W]::IsWindowVisible($h)) { return $h } }
    Start-Sleep -Milliseconds 200
  }
  return [IntPtr]::Zero
}
function Rect($h) { $r = [W+R]::new(); [void][W]::GetWindowRect($h, [ref]$r); $r }
function Click([int]$x, [int]$y) { [void][W]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 150; [W]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [W]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero) }
function Gone([int]$seconds = 10) { foreach ($n in 1..($seconds * 5)) { if (-not (Get-Process canto -ErrorAction SilentlyContinue)) { return $true }; Start-Sleep -Milliseconds 200 }; $false }
function Start-Canto { Start-Process "$app\canto.exe" -RedirectStandardError "$out\log$((Get-Random)).txt" }

try { Set-DisplayResolution -Width 1600 -Height 1000 -Force } catch { "screen stays as it is: $_" }

# The pages of the setup program, as the user sees them
$p = Start-Process $setup -PassThru; Start-Sleep 6; Shot "1-setup"; Stop-Process $p -Force; Get-Process Canto-Setup* -ErrorAction SilentlyContinue | Stop-Process -Force
$p = Start-Process $setup "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG=`"$out\setup.log`"" -PassThru -Wait
Check "setup ends well" ($p.ExitCode -eq 0)
Check "program is there" (Test-Path "$app\canto.exe")
Check "start menu entry" (Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Canto.lnk")
"installed size: $([math]::Round((Get-ChildItem $app -Recurse | Measure-Object Length -Sum).Sum / 1MB)) MB"

$p = Start-Process "$app\canto.exe" "--self-test" -PassThru -Wait -RedirectStandardOutput "$out\self.txt" -RedirectStandardError "$out\self-errors.txt"
Get-Content "$out\self.txt", "$out\self-errors.txt"
Check "self-test" ($p.ExitCode -eq 0)

$python = (Get-Command python).Source
# Without Qt's tools in reach: only what was installed may be used
$env:PATH = "$env:SystemRoot\System32;$env:SystemRoot"; Remove-Item Env:QT_* -ErrorAction SilentlyContinue; $env:QT_FORCE_STDERR_LOGGING = "1"
$began = Get-Date; Start-Canto; $main = Window "Canto"
Check "window opens" ($main -ne [IntPtr]::Zero); "after $([math]::Round(((Get-Date) - $began).TotalSeconds, 1)) s"
Start-Sleep 10; Shot "2-welcome"
$r = Rect $main; $x = [int](($r.L + $r.Rt) / 2); $y = [int](($r.T + $r.B) / 2); "window $($r.L),$($r.T) $($r.Rt - $r.L)x$($r.B - $r.T)"
Click $x ($y + 74); Start-Sleep 12; Shot "3-sign-in"
$signIn = Window "Sign in with Apple" 2; if ($signIn -eq [IntPtr]::Zero) { $signIn = Window "Apple ile Giriş Yap" 2 }
Check "sign-in window" ($signIn -ne [IntPtr]::Zero)
if ($signIn -ne [IntPtr]::Zero) { $s = Rect $signIn; Click ($s.Rt - 22) ($s.T + 22) }
Start-Sleep 2; Shot "4-closed"
Click $x ($y + 122); Start-Sleep 2; Shot "5-home"
[void][W]::PostMessage($main, 0x112, [IntPtr]0xF030, [IntPtr]::Zero); Start-Sleep 2; Shot "6-maximized"
$r = Rect $main; $free = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
Check "maximized fills the free screen" ($r.L -eq $free.Left -and $r.T -eq $free.Top -and $r.Rt -eq $free.Right -and $r.B -eq $free.Bottom)
[void][W]::PostMessage($main, 0x112, [IntPtr]0xF120, [IntPtr]::Zero); Start-Sleep 1; Shot "7-restored"
[void][W]::PostMessage($main, 0x112, [IntPtr]0xF020, [IntPtr]::Zero); Start-Sleep 1; Check "minimizes" ([W]::IsIconic($main))
[void][W]::PostMessage($main, 0x112, [IntPtr]0xF120, [IntPtr]::Zero); Start-Sleep 1

Start-Process "$app\canto.exe"; Start-Sleep 3
Check "a second start hands over" (@(Get-Process canto).Count -eq 1)
$process = Get-Process canto; $cpu = $process.CPU; Start-Sleep 5; $process.Refresh()
"at rest: $([math]::Round(($process.CPU - $cpu) / 5 * 100, 1)) % of one core, $([math]::Round($process.WorkingSet64 / 1MB)) MB"

# An update while Canto is open: it closes, is replaced and comes back
$p = Start-Process $setup "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /OPEN=1" -PassThru; $p.WaitForExit()
Start-Sleep 5; Check "open again after an update" ((Window "Canto") -ne [IntPtr]::Zero -and @(Get-Process canto).Id -ne $process.Id)
Start-Process "$app\canto.exe" "--quit"; Check "quits when asked" (Gone)

# Apple's player with an account that does not exist: everything up to the account has to work
& $python -c @"
import json,sqlite3,os
c=sqlite3.connect(os.path.join(os.environ['CANTO_HOME'],'data','canto.db'))
c.execute('insert or replace into kv(key,value) values(?,?)',('apple_session',json.dumps(dict(signedIn=True,storefront='tr',developerToken='',musicUserToken='x'*40,displayName=''))))
c.commit()
"@
Start-Canto; Start-Sleep 20; Shot "8-player"
Get-Process msedgewebview2 -ErrorAction SilentlyContinue | Measure-Object WorkingSet64 -Sum | ForEach-Object { "web part: $($_.Count) processes, $([math]::Round($_.Sum / 1MB)) MB" }
Check "the player page lives" (@(Get-Process msedgewebview2 -ErrorAction SilentlyContinue).Count -gt 0)
Start-Process "$app\canto.exe" "--quit"; Check "quits with the player" (Gone)

$p = Start-Process "$app\unins000.exe" "/VERYSILENT /SUPPRESSMSGBOXES" -PassThru -Wait; Start-Sleep 3
Check "nothing is left behind" (-not (Test-Path "$app\canto.exe") -and -not (Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Canto.lnk"))
Get-Content "$out\log*.txt" | Select-Object -Unique -First 60
if ($bad) { throw "$($bad.Count) failed: $($bad -join ', ')" }
