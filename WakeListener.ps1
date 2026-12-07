# Wake listener: say "hey Smokey" and your Project Check-in assistant opens.
# ("hey Tyrone", the assistant's old name, still works for now.)
#
# Plain PowerShell, no exe. The listening is done by listen.py (next to this
# file) in two stages, the way smart speakers work: a small keyword spotter
# (sherpa-onnx) catches anything like the phrase, then a speech-to-text model
# (Moonshine) checks the words before it opens. Since 6.6 small detectors
# trained on each phrase (hey_smokey.onnx and hey_tyrone.onnx next to this
# file, on openWakeWord's front end) can call for the check too. It runs on this PC;
# nothing is sent anywhere. The first run sets it up (Python, the engine and
# its models, about 125 MB, in %LOCALAPPDATA%\WakeListener). When it hears the phrase it
# opens the assistant's voice page, which starts talking.
#
# Close calls go to heard.log there, and "He missed me just now" on the menu
# keeps the last 8 seconds in its missed folder, for tuning it to your voice.
#
# The window shows what's going on: which microphone, a live level meter, and
# each time it hears the phrase.
#
# Run it: double-click "Start wake listener.cmd". Quit from the tray icon.
# Check it without a microphone: WakeListener.ps1 -Test
# See the floating button with sample items (nothing else starts): WakeListener.ps1 -Preview [-Theme light|dark] [-Save file.png]
# The Video call picker the same way: WakeListener.ps1 -Preview -Picker [-Theme light|dark] [-Save file.png]

param([switch]$Test, [switch]$Preview, [switch]$Picker, [string]$Theme = "", [string]$Save = "")

$Version = "6.26.1"

# ---- Settings ---------------------------------------------------------------
$Phrase        = "hey Smokey|hey Tyrone"   # what you'll say (two or three words work best); | between phrases for either
$PhraseShown   = ($Phrase -split "\|")[0].Trim()   # the one the windows mention
$Url           = "https://project-checkin.dev.limestonetg.com/assistant?start=voice&close=1&compact=1"   # the Ask chat with Talk here on; close=1: the window closes once the call is saved; compact=1: laid out for the phone-sized window
$Browser       = "edge-app"     # edge-app, chrome-app, or default
# How easily it opens: low, normal or high. Also on the tray icon's menu, which remembers your choice.
$Sensitivity   = "normal"
$EngineFolder  = Join-Path $env:LOCALAPPDATA "WakeListener"
# While the assistant's window is open, the phrase is ignored (so it never opens
# twice); it's found by its title. Also ignored for a few seconds after opening,
# while the page loads and has no title yet.
$AssistantTitle = "Assistant ·"
$GraceSecs     = 15
# The engine's packages, at versions tested with this release.
$Packages      = @("sherpa-onnx==2.0.3", "sounddevice==0.5.6", "numpy==2.5.5", "sentencepiece==0.2.3", "onnxruntime==1.32.0", "truststore==0.10.5")
# -----------------------------------------------------------------------------

$ErrorActionPreference = "Stop"
$ListenPy = Join-Path $PSScriptRoot "listen.py"
$VenvPython = Join-Path $EngineFolder "py\Scripts\python.exe"
$SettingsFile = Join-Path $EngineFolder "settings.txt"
# Choices made from the tray menu (sensitivity, the floating button), kept as name=value lines.
function Get-Setting([string]$name) {
  try { $line = Get-Content $SettingsFile -ErrorAction Stop | Where-Object { $_ -like "$name=*" } | Select-Object -Last 1; if ($line) { return $line.Substring($name.Length + 1) } } catch { }
  return $null
}
function Set-Setting([string]$name, [string]$value) {
  try {
    $null = New-Item -ItemType Directory -Force $EngineFolder
    $lines = @(try { Get-Content $SettingsFile -ErrorAction Stop | Where-Object { $_ -notlike "$name=*" } } catch { })
    Set-Content -Path $SettingsFile -Value ($lines + "$name=$value") -Encoding ASCII
  } catch { }
}
$saved = Get-Setting "sensitivity"; if ($saved -in @("low", "normal", "high")) { $Sensitivity = $saved }

# listen.py as a child process: its output lines, read in the background, one event each.
Add-Type -Language CSharp @'
using System;
using System.Collections.Concurrent;
using System.Diagnostics;
namespace WakeListenerEngine {
  public class Ears {
    public readonly ConcurrentQueue<string> Lines = new ConcurrentQueue<string>();
    Process p;
    public bool Running { get { try { return p != null && !p.HasExited; } catch { return false; } } }
    public void Start(string python, string args) {
      var info = new ProcessStartInfo(python, args) { UseShellExecute = false, RedirectStandardOutput = true, RedirectStandardError = true, CreateNoWindow = true };
      info.EnvironmentVariables["PYTHONIOENCODING"] = "utf-8";
      info.EnvironmentVariables["PYTHONUNBUFFERED"] = "1";
      p = new Process { StartInfo = info, EnableRaisingEvents = true };
      p.OutputDataReceived += (s, e) => { if (e.Data != null) Lines.Enqueue(e.Data); };
      p.ErrorDataReceived += (s, e) => { if (!string.IsNullOrWhiteSpace(e.Data)) Lines.Enqueue("stderr|" + e.Data); };
      p.Start();
      p.BeginOutputReadLine();
      p.BeginErrorReadLine();
    }
    public void Stop() {
      var q = p; p = null;
      if (q == null) return;
      try { if (!q.HasExited) { q.Kill(); q.WaitForExit(3000); } } catch { }
      q.Dispose();
    }
  }
}
'@

# Windows' default recording device: its name and id, and its live level, from the Core Audio API.
# Windows' default recording device: its name and id, and its live level, from the Core Audio API.
Add-Type -Language CSharp @'
using System;
using System.Runtime.InteropServices;
namespace WakeListenerAudio {
  [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDeviceEnumerator {
    int EnumAudioEndpoints(int dataFlow, int stateMask, out IntPtr devices);
    int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
  }
  [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDevice {
    int Activate(ref Guid iid, int clsCtx, IntPtr activationParams, [MarshalAs(UnmanagedType.IUnknown)] out object iface);
    int OpenPropertyStore(int access, out IPropertyStore store);
    int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
  }
  [ComImport, Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IPropertyStore {
    int GetCount(out int count);
    int GetAt(int index, out PropertyKey key);
    int GetValue(ref PropertyKey key, out PropVariant value);
  }
  [ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IAudioMeterInformation { int GetPeakValue(out float peak); }
  [StructLayout(LayoutKind.Sequential)] struct PropertyKey { public Guid fmtid; public int pid; }
  [StructLayout(LayoutKind.Explicit)] struct PropVariant { [FieldOffset(0)] public short vt; [FieldOffset(8)] public IntPtr pointer; [FieldOffset(8)] public long padding; }
  [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumerator { }
  public static class DefaultMicrophone {
    [DllImport("ole32.dll")] static extern int PropVariantClear(ref PropVariant value);
    static IMMDevice Device() {
      var enumerator = (IMMDeviceEnumerator)new MMDeviceEnumerator();
      IMMDevice device;
      return enumerator.GetDefaultAudioEndpoint(1, 0, out device) == 0 ? device : null;
    }
    /// <summary>"id|name" of the default recording device, or "" when there is none.</summary>
    public static string Describe() {
      try {
        var device = Device();
        if (device == null) return "";
        string id; device.GetId(out id);
        IPropertyStore store;
        string name = "Unnamed microphone";
        if (device.OpenPropertyStore(0, out store) == 0) {
          var key = new PropertyKey { fmtid = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0"), pid = 14 };
          PropVariant value;
          if (store.GetValue(ref key, out value) == 0) {
            if (value.vt == 31) name = Marshal.PtrToStringUni(value.pointer);
            PropVariantClear(ref value);
          }
        }
        return id + "|" + name;
      } catch { return ""; }
    }
    static string meterId;
    static IAudioMeterInformation meter;
    /// <summary>The default microphone's live level, 0 to 100 (Windows' own meter), or -1 when there's none.</summary>
    public static int Level() {
      try {
        var device = Device();
        if (device == null) return -1;
        string id; device.GetId(out id);
        if (meter == null || id != meterId) {
          var iid = new Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064");
          object o;
          if (device.Activate(ref iid, 23, IntPtr.Zero, out o) != 0) return -1;
          meter = (IAudioMeterInformation)o; meterId = id;
        }
        float peak; meter.GetPeakValue(out peak);
        return (int)Math.Round(Math.Min(1f, Math.Max(0f, peak)) * 100);
      } catch { meter = null; return -1; }
    }
  }
}
'@

function Get-Microphone {
  if ($env:WAKE_LISTENER_FAKE_MIC) { return [pscustomobject]@{ Id = "test"; Name = "Test recording" } }
  $d = [WakeListenerAudio.DefaultMicrophone]::Describe()
  if (-not $d) { return $null }
  $i = $d.IndexOf("|")
  return [pscustomobject]@{ Id = $d.Substring(0, $i); Name = $d.Substring($i + 1) }
}

# ---- What the window says about updates and SmokeMonitor (plain functions, checked by -Test) ----
$MonitorName = "SmokeMonitor"   # the app's monitor, as the app names it
# The notice strip for an update: @(text, kind). States: available, updating, updated, failed, or none.
function Get-UpdateNotice([string]$state, [string]$to, [string]$current, [string]$why, [bool]$waiting) {
  switch ($state) {
    "available" { if ($waiting) { return @("Update available: $to. It installs when the assistant closes.", "update") } else { return @("Update available: $to. Click here to install it.", "update") } }
    "updating" { return @("Updating to $to... not listening for a minute.", "updating") }
    "updated" { return @("Updated to $current.", "updated") }
    "failed" {
      $w = $(if ($why) { $why.TrimEnd(".") + "." } else { "" })
      return @("Update to $to didn't install. $w Still on ${current}: click to try again.", "failed")
    }
  }
  return @("", "")
}
# SmokeMonitor's open incidents for the window: Notice (the strip, "" when all is well), Kind, and Lines for the
# larger view. $data is the app's answer ({ allClear, open[], degraded[] }), or $null with $problem saying why.
# 6.23.1: each alert opens its incident (a warning its check) and the heading the incidents list, when Project
# Check-in sends where (since 4 Dec 2026). "All clear" only when nothing is open and nothing is a warning: a warning on
# its own heads the section as "1 warning".
function Get-AlertView($data, [string]$problem, [string]$name, [datetime]$now, [string]$site = "") {
  $lines = @()
  if (-not $data) {
    $lines += "#$name"; $lines += $(if ($problem) { "Couldn't check: $problem" } else { "Checking..." })
    return @{ Notice = ""; Kind = ""; Lines = $lines }
  }
  $open = @($data.open | Where-Object { $_ })
  $since = { param($i) try { ([datetime]$i.openedAt).ToLocalTime().ToString($(if (([datetime]$i.openedAt).ToLocalTime().Date -eq $now.Date) { "h:mm tt" } else { "ddd h:mm tt" })) } catch { "" } }
  $sev = { param($i) if ($i.severityLabel) { $i.severityLabel } else { "$($i.severity)" } }
  $go = { param($path) $u = Get-RowLink $site ([string]$path); if ($u) { "`t`t" + $u } else { "" } }
  $head = & $go $data.path
  $warn = @($data.degraded | Where-Object { $_ })
  if (-not $open.Count) {
    if (-not $warn.Count) { $lines += "#$name" + $head; $lines += "All clear"; return @{ Notice = ""; Kind = ""; Lines = $lines } }
    $lines += "#$name ($($warn.Count) warning$(if ($warn.Count -ne 1) { 's' }))" + $head
    foreach ($d in @($warn | Select-Object -First 3)) { $lines += "Warning: $($d.checkName): $($d.detail)" + (& $go $d.path) }
    if ($warn.Count -gt 3) { $lines += "and $($warn.Count - 3) more" + $head }
    return @{ Notice = ""; Kind = ""; Lines = $lines }
  }
  $lines += "#$name ($($open.Count) open)" + $head
  foreach ($i in @($open | Select-Object -First 6)) { $lines += ("$(& $sev $i): $($i.checkName) since $(& $since $i)" + $(if ($i.detail) { " ($($i.detail))" } else { "" }) + (& $go $i.path)) }
  if ($open.Count -gt 6) { $lines += "and $($open.Count - 6) more" + $head }
  $first = $open[0]
  $notice = if ($open.Count -eq 1) { "${name}: $($first.checkName) is down ($(& $sev $first)) since $(& $since $first)" } else { "${name}: $($open.Count) open, worst $($first.checkName) ($(& $sev $first))" }
  return @{ Notice = $notice; Kind = "alert"; Lines = $lines }
}

# Stop on the floating button: what to do next. $state is "asked" (the app was told; the page ends the call within a
# second or two, saves it and closes its window) or "closing" (it didn't, so the window was told to close). $ours: the
# window is one the listener opened (an app window, so closing it closes nothing else).
function Get-StopStep([string]$state, [double]$seconds, [bool]$open, [bool]$ours) {
  if (-not $state) { return "none" }
  if (-not $open) { return "done" }
  if ($state -eq "asked") { if ($seconds -lt 4) { return "wait" } elseif ($ours) { return "close" } else { return "give-up" } }
  if ($state -eq "closing") { if ($seconds -lt 9) { return "wait" } else { return "give-up" } }
  return "none"
}

# Smokey's phone-sized window: where it goes. The place it was left (if it's still on a screen), else about 400 x 820
# (scaled for the display) at the right, above the floating button, kept inside the screen. Returns x, y, width, height.
function Get-PhoneBounds([string]$saved, $area, [double]$scale, [int]$above) {
  if ($saved -match "^(-?\d+),(-?\d+),(\d+),(\d+)$") {
    $x, $y, $w, $h = [int]$Matches[1], [int]$Matches[2], [int]$Matches[3], [int]$Matches[4]
    if ($w -ge 300 -and $h -ge 300 -and $x + 40 -lt $area.Right -and $x + $w - 40 -gt $area.Left -and $y -ge $area.Top - 10 -and $y + 40 -lt $area.Bottom) { return @($x, $y, $w, $h) }
  }
  $w = [int][Math]::Round(400 * $scale); $h = [int][Math]::Min([Math]::Round(820 * $scale), $area.Height - [int](24 * $scale))
  $x = $area.Right - $w - [int](24 * $scale)
  $bottom = if ($above -gt $area.Top + $h) { $above - [int](12 * $scale) } else { $area.Bottom - [int](12 * $scale) }
  $y = [Math]::Max($area.Top + [int](12 * $scale), $bottom - $h)
  return @($x, $y, $w, $h)
}

# The larger view's meetings: every one in the next 24 hours, else the next 3, as Project Check-in sends them
# (an older one sends only the next). One line each: when, then the title; a join link goes after a tab, which the
# button draws as a "Join" you can click.
# 6.23: where a row in the larger view goes on a click: a page of Project Check-in (a path like /records/abc), or a
# meeting's own Outlook link. Anything else opens nothing. Older Project Check-in sends no paths: the rows just don't click.
function Get-RowLink([string]$site, [string]$path, [string]$link = "") {
  if ($link -match '^https://(outlook\.office(365)?\.com|outlook\.live\.com)/\S+$') { return $link }
  if ($site -match '^https://[^/\s]+$' -and $path -match '^/[A-Za-z0-9/_\-]{1,200}$') { return $site + $path }
  return ""
}
function Get-MeetingLines($meetings, $next, [datetime]$now, [string]$site = "") {
  $list = @($meetings | Where-Object { $_ })
  if (-not $list.Count -and $next) { $list = @($next) }
  if (-not $list.Count) { return @("#Meetings", "Nothing else on your calendar.") }
  $soon = @($list | Where-Object { ([datetime]$_.start) -lt $now.AddHours(24) }).Count -eq $list.Count
  $out = @($(if ($soon) { "#Meetings in the next 24 hours ($($list.Count))" } else { "#Next meetings (none in the next 24 hours)" }))
  foreach ($m in $list) {
    $s = [datetime]$m.start
    $when = if ($s -le $now) { "Now" } elseif ($s.Date -eq $now.Date) { $s.ToString("h:mm tt") } else { $s.ToString("ddd h:mm tt") }
    $line = $when + "  " + ([string]$m.subject -replace "\s+", " ").Trim()
    $join = if ([string]$m.joinUrl -match '^https://\S+$') { [string]$m.joinUrl } else { "" }
    $open = Get-RowLink $site ([string]$m.path) ([string]$m.link)
    if ($join -or $open) { $line += "`t" + $join }
    if ($open) { $line += "`t" + $open }
    $out += $line
  }
  return $out
}
# The button's one line: the first meeting, and how many more.
function Get-MeetingWord($meetings, $next, [datetime]$now) {
  $list = @($meetings | Where-Object { $_ })
  if (-not $list.Count -and $next) { $list = @($next) }
  if (-not $list.Count) { return "" }
  $s = [datetime]$list[0].start
  $word = $(if ($s -le $now) { "Now: " + $list[0].subject } else { "Next: " + $list[0].subject + " " + $s.ToString($(if ($s.Date -eq $now.Date) { "h:mm tt" } else { "ddd h:mm tt" })) })
  if ($list.Count -gt 1) { $word += " (+" + ($list.Count - 1) + ")" }
  return $word
}
# Your High to-dos, always at the top whatever you chose to show (Zack, 2 Dec: Smokey reminds you of anything
# high priority every time). The button's line: the first one, and how many more; empty when there are none.
function Get-HighWord($high) {
  $list = @($high | Where-Object { $_ })
  if (-not $list.Count) { return "" }
  $word = "High: " + ([string]$list[0].title -replace "\s+", " ").Trim() + $(if ($list[0].overdue) { " (late)" } else { "" })
  if ($list.Count -gt 1) { $word += " (+" + ($list.Count - 1) + ")" }
  return $word
}
# The larger view's first section: each High to-do, "(late)" where it is. Nothing when there are none.
function Get-TodoLine($t, [string]$site) {
  $line = ([string]$t.title -replace "\s+", " ").Trim() + $(if ($t.overdue) { " (late)" } else { "" })
  $open = Get-RowLink $site ([string]$t.path)
  if ($open) { $line += "`t`t" + $open }
  return $line
}
function Get-HighLines($high, [string]$site = "") {
  $list = @($high | Where-Object { $_ })
  if (-not $list.Count) { return @() }
  return @("#High priority ($($list.Count))") + @($list | ForEach-Object { Get-TodoLine $_ $site })
}

# The floating button's form: "full"; "mini" when hidden while a call is on (a small chip stays, the way back, with
# the microphone button); "hidden" when hidden and nothing is running (the tray icon brings it back).
function Get-PillView([bool]$hidden, [bool]$callOn, [bool]$ringing = $false) {
  if (-not $hidden -or $ringing) { return "full" } elseif ($callOn) { return "mini" } else { return "hidden" }
}
# A meeting call ringing (Project Check-in rings this person's Smokey): the button's word, and what Smokey asks.
function Get-RingWord($ring) {
  if (-not $ring) { return "" }
  return ([string]$ring.from + " is calling")
}
# What the ringer asks out loud before listening for yes or no: nothing, ever (6.18.3). Only a click answers.
function Get-RingPrompt { return "" }
function Get-RingQuestion($ring) {
  if (-not $ring) { return "" }
  $first = ([string]$ring.from -split " ")[0]
  $about = if ($ring.title -and [string]$ring.title -notlike "Call with*") { " about " + [string]$ring.title } else { "" }
  return "$first is calling$about. Do you want to answer?"
}
# The first call still ringing that hasn't rung here before (each call rings once; answered elsewhere, it stops).
function Get-NewRing($ringing, $handled) {
  foreach ($r in @($ringing)) { if ($r -and $r.id -and -not $handled.ContainsKey([string]$r.id)) { return $r } }
  return $null
}
# Why the meeting spaces couldn't be read, in words that say what to do.
function Get-SpaceProblem([string]$why) {
  if ($why -match "401") { return "Smokey's key was refused: connect again from the button" }
  if ($why -match "404") { return "This needs a newer Project Check-in" }
  if ($why -match "timed out|timeout") { return "Project Check-in took too long to answer: try again" }
  return "Couldn't reach Project Check-in: check you're online, then try again"
}
# What the meeting-space submenu shows under "Not a meeting space": the spaces, or why there are none and Try again.
function Get-SpaceMenuRows($spaces, [string]$current, [string]$currentName, [string]$problem, [bool]$reading, [bool]$hasKey) {
  $rows = @()
  $list = @($spaces | Where-Object { $_ -and $_.id })
  if (-not $list.Count -and $current) { $list = @([pscustomobject]@{ id = $current; name = $currentName }) }
  foreach ($sp in $list) { $rows += ,@("space", [string]$sp.id, [string]$sp.name) }
  if (-not @($spaces | Where-Object { $_ -and $_.id }).Count) {
    if (-not $hasKey) { $rows += ,@("note", "", "Connect to Project Check-in first") }
    elseif ($reading -and -not $problem) { $rows += ,@("note", "", "Reading the meeting rooms…") }
    else { $rows += ,@("note", "", $(if ($problem) { $problem } else { "Reading the meeting rooms…" })); $rows += ,@("retry", "", "Try again") }
  }
  return ,$rows
}
# The Video call picker's answer: "call|id,d:id,s:id" rings those teammates and people's PCs (d:), into a meeting room's
# call when one is picked (s:, at most one: the room itself is never rung, its screen joins by itself); "new" is a
# meeting on its own, anything else is cancelled.
function Get-PickResult([string]$answer) {
  if ($answer -eq "new") { return @{ kind = "new"; ids = @(); devices = @(); room = "" } }
  if ($answer -like "call|*") {
    $all = @($answer.Substring(5) -split ",")
    $ids = @($all | Where-Object { $_ -match '^[A-Za-z0-9._-]{1,80}$' })
    $devices = @($all | Where-Object { $_ -cmatch '^d:[a-z0-9][a-z0-9-]{5,63}$' } | ForEach-Object { $_.Substring(2) })
    $room = [string](@($all | Where-Object { $_ -cmatch '^s:[A-Za-z0-9_-]{1,80}$' } | ForEach-Object { $_.Substring(2) }) | Select-Object -First 1)
    if ($ids.Count -or $devices.Count -or $room) { return @{ kind = "call"; ids = $ids; devices = $devices; room = $room } }
  }
  return @{ kind = "cancel"; ids = @(); devices = @(); room = "" }
}
# The picker's rows, grouped: "Meeting rooms" (s:, with Free or In a meeting · 2 in), "People", then people's own PCs
# (d:, with whose: "Your PC", "Peyton's PC"), each group under its heading (h:). A row's second line follows a tab.
function Get-PickRows($list) {
  $names = New-Object System.Collections.Generic.List[string]; $ids = New-Object System.Collections.Generic.List[string]
  $rooms = @($list.rooms | Where-Object { $_ -and $_.id }); $team = @($list.teammates | Where-Object { $_ -and $_.id }); $pcs = @($list.devices | Where-Object { $_ -and $_.id })
  if ($rooms.Count) { $names.Add("Meeting rooms"); $ids.Add("h:rooms"); foreach ($r in $rooms) { $names.Add([string]$r.name + "`t" + $(if ($r.status) { [string]$r.status } else { "Meeting room" })); $ids.Add("s:" + [string]$r.id) } }
  if ($team.Count) { if ($rooms.Count -or $pcs.Count) { $names.Add("People"); $ids.Add("h:people") }; foreach ($m in $team) { $names.Add([string]$m.name); $ids.Add([string]$m.id) } }
  if ($pcs.Count) { $names.Add("People's PCs"); $ids.Add("h:pcs"); foreach ($d in $pcs) { $names.Add($(if ($d.pc) { [string]$d.pc + "`t" + [string]$d.owner } else { "Room: " + [string]$d.name })); $ids.Add("d:" + [string]$d.id) } }
  return @{ names = [string[]]$names.ToArray(); ids = [string[]]$ids.ToArray() }
}
# This PC as a device (a room, a desk): its id is made once and kept; its name is set from the menu (the PC's name until then).
function New-DeviceId([string]$pc) {
  $base = (($pc.ToLower() -replace '[^a-z0-9]+', '-').Trim('-'))
  if ($base.Length -gt 40) { $base = $base.Substring(0, 40).Trim('-') }
  if (-not $base) { $base = "pc" }
  return $base + "-" + ([guid]::NewGuid().ToString("N").Substring(0, 6))
}
function Test-DeviceId([string]$id) { return $id -cmatch '^[a-z0-9][a-z0-9-]{5,63}$' }
function Get-DeviceId {
  $id = Get-Setting "device-id"
  if (-not (Test-DeviceId $id)) { $id = New-DeviceId $env:COMPUTERNAME; Set-Setting "device-id" $id }
  return $id
}
function Get-CleanDeviceName([string]$name, [string]$pc) {
  $n = (($name -replace '[\x00-\x1f\x7f]+', ' ') -replace '\s+', ' ').Trim()
  if ($n.Length -gt 60) { $n = $n.Substring(0, 60).Trim() }
  if ($n) { return $n } else { return $pc }
}
function Get-DeviceName { return Get-CleanDeviceName (Get-Setting "device-name") $env:COMPUTERNAME }
# "Make this a meeting space": the space (id and name) this PC sits ready in. It joins that space's call by itself
# whenever someone is in it and leaves when they've all gone. It is ONLY that space: nobody can call it, it never rings
# and never answers (Project Check-in leaves it out of every call list and refuses calls to it). Not a meeting space
# makes it callable again.
function Get-MeetingSpace { $id = Get-Setting "meeting-space"; if ($id -match '^sp-[a-z0-9]{8}$') { return $id } else { return "" } }
function Get-AutoAnswer { return $false }
# Whether a call may ring here: never on a meeting-space PC (Project Check-in sends none; this is belt and braces).
function Test-TakesCalls([string]$space) { return -not $space }
# Said on every ask, so pickers list this PC while it's on, and a call to this PC rings here only.
function Set-DeviceHeaders($headers) {
  $headers["X-Device-Id"] = Get-DeviceId
  $headers["X-Device-Name"] = [Uri]::EscapeDataString((Get-DeviceName))
  $headers["X-Auto-Answer"] = $(if (Get-AutoAnswer) { "1" } else { "0" })
  $sp = Get-MeetingSpace
  if ($sp) { $headers["X-Meeting-Space"] = $sp }
}
# The space's call to join now (Project Check-in says so while someone is in it and this PC isn't): once, not on
# top of a meeting or a ringing call, and not again within a minute while the window opens.
function Test-SpaceJoin($space, [bool]$busy, [datetime]$lastOpened, [datetime]$now) {
  return [bool]($space -and $space.url -and -not $busy -and ($now - $lastOpened).TotalSeconds -ge 60)
}
# The meeting page keeps this PC's camera, mic and speaker by its name; auto opens a room's call with both on.
function Add-MeetingDevice([string]$u, [string]$name, [bool]$auto) {
  $sep = if ($u.Contains("?")) { "&" } else { "?" }
  return $u + $sep + "device=" + [Uri]::EscapeDataString($name) + $(if ($auto) { "&auto=1" } else { "" })
}
# A call rings, and this PC answers by itself (a room PC): after one ring, and never on top of a meeting already open.
function Test-AutoAnswer([bool]$setting, [bool]$inMeeting) { return $setting -and -not $inMeeting }
# What the window says once a call from the button has started.
function Get-StartedWords($r) {
  $who = @($r.ringing | Where-Object { $_ })
  if ($r.room) {
    if (-not $who.Count) { return "Going into " + [string]$r.room + ": its screen joins by itself." }
    $names = if ($who.Count -gt 1) { (($who[0..($who.Count - 2)]) -join ", ") + " and " + $who[-1] } else { [string]$who[0] }
    return "Going into " + [string]$r.room + " and ringing $names into it."
  }
  if (-not $who.Count) { return "Started a new meeting: it opens in a moment. Nobody has been rung." }
  $names = if ($who.Count -gt 1) { (($who[0..($who.Count - 2)]) -join ", ") + " and " + $who[-1] } else { [string]$who[0] }
  return "Ringing $names" + ": the meeting opens in a moment."
}
# A meeting Smokey started for you by voice or chat ("call Peyton") that hasn't opened here yet.
function Get-NewStarted($started, $handled) {
  foreach ($m in @($started)) { if ($m -and $m.id -and -not $handled.ContainsKey([string]$m.id)) { return $m } }
  return $null
}
# The camera button shows unless a call rings or a meeting is already open.
# Team meetings on now (Project Check-in's live list): the notice strip ("Meeting on: TRAMS meeting (3 in)",
# click to join the first, in the same app window as answering), and a section in the larger view. Nothing
# while this PC is in a meeting or ringing.
function Get-LiveView($live, [bool]$busy) {
  $on = @($live | Where-Object { $_ -and $_.url })
  $lines = @()
  if ($on.Count) {
    $lines += "#Meetings on now ($($on.Count))"
    foreach ($m in ($on | Select-Object -First 4)) { $lines += ([string]$m.title + ": " + [string]$m.people + ", " + $(if ([string]$m.running -eq "Just started") { "just started" } else { [string]$m.running })) }
  }
  if (-not $on.Count -or $busy) { return @{ Notice = ""; Kind = ""; Url = ""; Lines = $lines } }
  $first = $on[0]
  $more = if ($on.Count -gt 1) { ", and $($on.Count - 1) more" } else { "" }
  return @{ Notice = ("Meeting on: " + [string]$first.title + " (" + [string]$first.count + " in)" + $more + ". Click to join."); Kind = "meeting"; Url = [string]$first.url; Lines = $lines }
}
# The meeting window's title: "On a call · Assistant · <title> · Meeting" while in it, "Left the meeting · Assistant · …" once Leave is pressed.
function Test-InMeetingTitle([string]$t) { return ($t -like "*· Meeting") -and -not (Test-LeftMeetingTitle $t) }
function Test-LeftMeetingTitle([string]$t) { return $t -like "Left the meeting · Assistant ·*" }
# "Hey Smokey" is off while a Smokey Meet meeting is going on on this PC (Zack, 6.26.0), in any browser window, not
# only the one the listener opened: so people in the meeting saying "hey Smokey" don't open him on this PC. In the call
# the page's title is "On a call · [Assistant · ]<title>[ · Windowed] · Meeting"; in the lobby (not joined yet) or once
# left it isn't "On a call", so listening carries on there and comes back on its own when the meeting ends. An ordinary
# browser window adds its own words after the page's title (" - Microsoft Edge", " and 2 more pages - Profile 1 - ...").
function Test-MeetingPause([string[]]$titles) {
  foreach ($t in @($titles)) { if (($t -match '^On a call · .+ · Meeting(?:$| and \d+ more pages?| - | — )') -and -not (Test-LeftMeetingTitle $t)) { return $true } }
  return $false
}
# A meeting-room PC's window is maximized and on top, unless someone chose Smaller window in it ("… · Windowed · Meeting").
function Test-WindowedTitle([string]$t) { return $t -like "*· Windowed · Meeting" }
# The window covers its whole screen exactly (browser full screen: no title bar, no taskbar). Both "x,y,width,height".
function Test-FillsScreen([string]$window, [string]$screen) { return [bool]$window -and $window -eq $screen }
# What a meeting-room PC's window needs next (6.24.0, Zack: "maximize but not full screen"): out of the browser's full screen
# first (F11, as 6.23 and earlier put it there), then maximized, keeping its title bar and the taskbar. Smaller window in the
# meeting ("· Windowed") restores it once. Three tries a window at most, so it never fights someone.
function Get-RoomWindowStep([bool]$full, [bool]$maximized, [bool]$windowed, [bool]$restored, [int]$tries) {
  if ($windowed) { if ($full) { return "leave-full" } elseif ($maximized -and -not $restored) { return "restore" } else { return "none" } }
  if ($tries -ge 3) { return "none" }
  if ($full) { return "leave-full" }
  if (-not $maximized) { return "maximize" }
  return "none"
}
function Test-VideoShown([bool]$ringing, [bool]$inMeeting) {
  return (-not $ringing) -and (-not $inMeeting)
}
# Only an https meeting page on the app's own site opens.
# The app moved from project-checkin.dev to project-hub.dev (5 Dec): this listener still polls the old address (its /api
# paths are the ones the move leaves open), while the app now builds its links on the new one. Both are the same site, so
# a meeting link on either opens; without this every room PC refused "That call's meeting link didn't look right".
function Get-SiteKey([string]$u) { return ($u -replace '^https://project-checkin\.dev\.limestonetg\.com', 'https://project-hub.dev.limestonetg.com') }
function Test-MeetingUrl([string]$u, [string]$site) {
  return ($u -match '^https://[^\s/]+/meet/[a-z]{3}-[a-z]{4}-[a-z]{3}(\?\S*)?$') -and (Get-SiteKey $u).StartsWith((Get-SiteKey $site) + "/")
}
# The microphone the button muted: unmuted as soon as the call is over (never left muted after Smokey).
function Get-MicStep([bool]$muted, [bool]$callOn) {
  if ($muted -and -not $callOn) { return "unmute" } else { return "none" }
}

# The floating button with sample items (for -Preview, and drawn once by -Test): the larger view with each kind of
# row (High, Due today with Late, meetings with Join, SmokeMonitor) and a SmokeMonitor banner. Returns the button.
function New-SamplePill([string]$theme, [bool]$expanded) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  if (-not ("WakeUi.Pill" -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot "WakeUi.cs") -ReferencedAssemblies System.Windows.Forms, System.Drawing, System.Speech }
  $p = New-Object WakeUi.Pill
  $p.Version = $Version; $p.Theme = $theme; $p.Expanded = $expanded
  $details = @("#High priority (2)", "Send the Knox SOW (late)", "Call about Sambo's Nuts",
    "#Due today (7, 3 late)", "Review TRAMS budget (late)", "Farragut invoice follow-up (late)", "Update Smokey onboarding doc (late)", "Book the Chamber table", "...and 3 more",
    "#Meetings in the next 24 hours (3)", "Now  Standup`thttps://teams.microsoft.com/l/meetup-join/1", "11:30 AM  Farragut Mayor`thttps://teams.microsoft.com/l/meetup-join/2", "Wed 7:30 AM  Chamber Breakfast",
    "#SmokeMonitor (2 open)", "Major: Sandbox server containers since 9:12 AM (HTTP 503)", "Minor: App 1 since 8:40 AM") -join "`n"
  $p.SetVideo($true)
  $p.SetNotice("SmokeMonitor: Sandbox server containers is down (Major) since 9:12 AM", "alert")
  $p.Display("Sleeping", [WakeUi.Ltg]::StateOk, ("High: Send the Knox SOW (late) (+1) " + [char]0xB7 + " 7 due today (3 late)"), "Start", 40, $details, "circle")
  return $p
}

# The Video call picker's sample people and rooms (rooms are the "d:" ids, as Start-VideoCall sends them).
$SamplePickNames = [string[]]@("Meeting rooms", "Conference Room`tFree", "World Headquarters`tIn a meeting · 2 in", "People", "Caleb Stone", "Leah Moore", "Peyton Hall", "People's PCs", "GROZA`tYour PC", "LTG-03`tYour PC")
$SamplePickIds = [string[]]@("h:rooms", "s:conference-room", "s:world-hq", "h:people", "caleb-stone", "leah-moore", "peyton-hall", "h:pcs", "d:groza", "d:ltg-03")

if ($Preview) {
  Add-Type -Namespace WakeListenerPreview -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
  [void][WakeListenerPreview.Native]::SetProcessDPIAware()
  if ($Picker) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    Add-Type -Path (Join-Path $PSScriptRoot "WakeUi.cs") -ReferencedAssemblies System.Windows.Forms, System.Drawing, System.Speech
    if ($Save) {
      $scale = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero).DpiX / 96
      ([WakeUi.CallPicker]::Sample($SamplePickNames, $SamplePickIds, $scale, $(if ($Theme) { $Theme } else { "light" }), [int[]]@(1, 6))).Save($Save, [System.Drawing.Imaging.ImageFormat]::Png); "Saved $Save"; exit 0
    }
    $area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    "Picker answered: " + [WakeUi.CallPicker]::Pick($SamplePickNames, $SamplePickIds, $area.Left + 200, $area.Top + 120) + " (nobody was rung)"
    exit 0
  }
  $p = New-SamplePill $Theme $true
  if ($Save) {
    $p.Location = New-Object System.Drawing.Point(-8000, -8000); $p.Render()
    $p.Last.Save($Save, [System.Drawing.Imaging.ImageFormat]::Png); "Saved $Save"; exit 0
  }
  $area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
  $p.Show(); $p.Render()
  $p.Location = New-Object System.Drawing.Point(($area.Right - $p.Width - 24), ($area.Bottom - $p.Height - 24)); $p.Render()
  "Preview: the floating button with sample items. Its x closes it. (Clicks are only printed here.)"
  $c = $null
  while ($p.Visible) {
    [System.Windows.Forms.Application]::DoEvents()
    while ($p.Clicks.TryDequeue([ref]$c)) { "click: $c"; if ($c -eq "hide") { $p.Hide() } }
    Start-Sleep -Milliseconds 30
  }
  exit 0
}

if ($Test) {
  # The window's words for updates and SmokeMonitor (no engine needed).
  $ok = $true
  $t = [datetime]"2026-11-27T15:00:00"
  $cases = @(
    @("update available", ((Get-UpdateNotice "available" "6.8.1" "6.8.0" "" $false) -join "|"), "Update available: 6.8.1. Click here to install it.|update"),
    @("update waits for the call", ((Get-UpdateNotice "available" "6.8.1" "6.8.0" "" $true) -join "|"), "Update available: 6.8.1. It installs when the assistant closes.|update"),
    @("updating", ((Get-UpdateNotice "updating" "6.8.1" "6.8.0" "" $false) -join "|"), "Updating to 6.8.1... not listening for a minute.|updating"),
    @("updated", ((Get-UpdateNotice "updated" "" "6.8.1" "" $false) -join "|"), "Updated to 6.8.1.|updated"),
    @("update failed", ((Get-UpdateNotice "failed" "6.8.1" "6.8.0" "the download didn't match its checksum" $false) -join "|"), "Update to 6.8.1 didn't install. the download didn't match its checksum. Still on 6.8.0: click to try again.|failed"),
    @("no update", ((Get-UpdateNotice "" "" "6.8.0" "" $false) -join "|"), "|"))
  $inc = { param($n, $s, $at) [pscustomobject]@{ id = "i$n"; checkName = $n; severity = $s.ToLower(); severityLabel = $s; detail = "HTTP 503"; openedAt = $at } }
  $one = [pscustomobject]@{ allClear = $false; open = @(& $inc "Kitchen site" "Critical" "2026-11-27T14:05:00"); degraded = @() }
  $many = [pscustomobject]@{ allClear = $false; open = @(1..8 | ForEach-Object { & $inc "App $_" "Major" "2026-11-26T09:00:00" }); degraded = @() }
  $clear = [pscustomobject]@{ allClear = $true; open = @(); degraded = @() }
  $v = Get-AlertView $clear "" "SmokeMonitor" $t;  $cases += ,@("alerts: all clear", ($v.Notice + "|" + ($v.Lines -join "/")), "|#SmokeMonitor/All clear")
  $v = Get-AlertView $one "" "SmokeMonitor" $t;    $cases += ,@("alerts: one", ($v.Notice + "|" + $v.Kind + "|" + $v.Lines.Count), ("SmokeMonitor: Kitchen site is down (Critical) since " + ([datetime]"2026-11-27T14:05:00").ToLocalTime().ToString("h:mm tt") + "|alert|2"))
  $v = Get-AlertView $many "" "SmokeMonitor" $t;   $cases += ,@("alerts: many", ($v.Notice + "|" + $v.Lines.Count + "|" + $v.Lines[-1]), "SmokeMonitor: 8 open, worst App 1 (Major)|8|and 2 more")
  $v = Get-AlertView $clear "" "SmokeMonitor" $t;  $cases += ,@("alerts: resolved (gone from the open list)", $v.Notice, "")
  $ms = "https://project-checkin.dev.limestonetg.com"
  $warnOnly = [pscustomobject]@{ checked = 3; allClear = $false; open = @(); degraded = @([pscustomobject]@{ checkName = "Deploy failures"; severityLabel = "Warning"; detail = "4 in the last hour"; path = "/smokemonitor/checks/deploys" }); path = "/smokemonitor/incidents" }
  $v = Get-AlertView $warnOnly "" "SmokeMonitor" $t $ms; $cases += ,@("alerts: a warning is never All clear", ($v.Lines -join "|"), "#SmokeMonitor (1 warning)`t`t$ms/smokemonitor/incidents|Warning: Deploy failures: 4 in the last hour`t`t$ms/smokemonitor/checks/deploys")
  $linked = [pscustomobject]@{ checked = 3; allClear = $false; open = @([pscustomobject]@{ checkName = "App 1"; severity = "major"; severityLabel = "Major"; openedAt = "2026-11-27T14:05:00Z"; detail = ""; path = "/smokemonitor/incidents/i1" }); degraded = @(); path = "/smokemonitor/incidents" }
  $v = Get-AlertView $linked "" "SmokeMonitor" $t $ms; $cases += ,@("alerts: an alert opens its incident", ($v.Lines[1] -split "`t")[-1], "$ms/smokemonitor/incidents/i1")
  $v = Get-AlertView $null "Project Check-in didn't answer" "SmokeMonitor" $t; $cases += ,@("alerts: app unreachable", ($v.Notice + "|" + ($v.Lines -join "/")), "|#SmokeMonitor/Couldn't check: Project Check-in didn't answer")
  $cases += ,@("stop: nothing asked", (Get-StopStep "" 1 $true $true), "none")
  $cases += ,@("stop: window gone, done", (Get-StopStep "asked" 1.5 $false $true), "done")
  $cases += ,@("stop: waits for the page", (Get-StopStep "asked" 2 $true $true), "wait")
  $cases += ,@("stop: page didn't, close its window", (Get-StopStep "asked" 4.2 $true $true), "close")
  $cases += ,@("stop: never closes a window it didn't open", (Get-StopStep "asked" 4.2 $true $false), "give-up")
  $cases += ,@("stop: closed after closing", (Get-StopStep "closing" 5 $false $true), "done")
  $cases += ,@("stop: still there after closing", (Get-StopStep "closing" 9.5 $true $true), "give-up")
  $screen = [pscustomobject]@{ Left = 0; Top = 0; Right = 1920; Bottom = 1040; Height = 1040 }
  $cases += ,@("phone window: first time, right side above the button", ((Get-PhoneBounds "" $screen 1 900) -join ","), "1496,68,400,820")
  $cases += ,@("phone window: scaled display, fits the screen", ((Get-PhoneBounds "" $screen 1.5 1000) -join ","), "1284,18,600,1004")
  $cases += ,@("phone window: where it was left", ((Get-PhoneBounds "100,50,420,700" $screen 1 900) -join ","), "100,50,420,700")
  $cases += ,@("phone window: left on a screen that's gone", ((Get-PhoneBounds "4000,50,420,700" $screen 1 900) -join ","), "1496,68,400,820")
  $cases += ,@("button: shown", (Get-PillView $false $false), "full")
  $cases += ,@("button: shown on a call", (Get-PillView $false $true), "full")
  $cases += ,@("button: hidden, nothing running", (Get-PillView $true $false), "hidden")
  $cases += ,@("button: hidden on a call keeps a way back", (Get-PillView $true $true), "mini")
  $cases += ,@("button: hidden, a call rings: shown", (Get-PillView $true $false $true), "full")
  $peyton = [pscustomobject]@{ id = "r1"; from = "Peyton Hall"; title = "Call with Zack and Peyton"; code = "abc-defg-hij"; url = "https://project-checkin.dev.limestonetg.com/meet/abc-defg-hij?answer=r1&app=1" }
  $knox = [pscustomobject]@{ id = "r2"; from = "Caleb Stone"; title = "Knox Budget meeting"; code = "abc-defg-hik" }
  $cases += ,@("ring: the button's word", (Get-RingWord $peyton), "Peyton Hall is calling")
  $cases += ,@("ring: never asks or listens, so only a click answers", "[$(Get-RingPrompt)]", "[]")
  $cases += ,@("ring: what Smokey asks", (Get-RingQuestion $peyton), "Peyton is calling. Do you want to answer?")
  $cases += ,@("ring: what Smokey asks, a project meeting", (Get-RingQuestion $knox), "Caleb is calling about Knox Budget meeting. Do you want to answer?")
  $cases += ,@("ring: a new call rings", (Get-NewRing @($peyton, $knox) @{}).id, "r1")
  $cases += ,@("ring: a call never rings twice", (Get-NewRing @($peyton, $knox) @{ r1 = $true }).id, "r2")
  $cases += ,@("ring: nothing new", [string](Get-NewRing @($peyton) @{ r1 = $true }), "")
  $cases += ,@("ring: nothing ringing", [string](Get-NewRing @() @{}), "")
  $site = "https://project-checkin.dev.limestonetg.com"
  $cases += ,@("ring: the meeting opens", [string](Test-MeetingUrl $peyton.url $site), "True")
  $cases += ,@("ring: the renamed site opens", [string](Test-MeetingUrl "https://project-hub.dev.limestonetg.com/meet/abc-defg-hij?app=1" $site), "True")
  $cases += ,@("ring: never another site", [string](Test-MeetingUrl "https://evil.example/meet/abc-defg-hij" $site), "False")
  $cases += ,@("ring: never another page", [string](Test-MeetingUrl "$site/settings" $site), "False")
  $cases += ,@("video: picked two to ring", ((Get-PickResult "call|peyton-hall,caleb-stone").ids -join ","), "peyton-hall,caleb-stone")
  $cases += ,@("video: a call", (Get-PickResult "call|peyton-hall").kind, "call")
  $cases += ,@("video: new meeting", (Get-PickResult "new").kind, "new")
  $cases += ,@("video: closed the picker", (Get-PickResult "cancel").kind, "cancel")
  $cases += ,@("video: Call with nobody ticked is no call", (Get-PickResult "call|").kind, "cancel")
  $cases += ,@("video: a strange id is never sent", ((Get-PickResult "call|peyton-hall,../x y").ids -join ","), "peyton-hall")
  $cases += ,@("rooms: a room picked", ((Get-PickResult "call|d:conf-room-1a2b3c").devices -join ","), "conf-room-1a2b3c")
  $cases += ,@("rooms: a room and a teammate", ((Get-PickResult "call|peyton-hall,d:conf-room-1a2b3c").ids -join ","), "peyton-hall")
  $cases += ,@("rooms: a strange device id is never sent", (Get-PickResult "call|d:../x").kind, "cancel")
  $cases += ,@("meeting room: picked alone is a call into its space", "$((Get-PickResult 'call|s:conference-room').kind) $((Get-PickResult 'call|s:conference-room').room)", "call conference-room")
  $cases += ,@("meeting room: one room only, people rung into it", "$((Get-PickResult 'call|s:a-room,s:b-room,peyton-hall').room) $((Get-PickResult 'call|s:a-room,s:b-room,peyton-hall').ids -join ',')", "a-room peyton-hall")
  $cases += ,@("meeting room: a heading is never sent", (Get-PickResult "call|h:rooms").kind, "cancel")
  $pickRows = Get-PickRows ([pscustomobject]@{ rooms = @([pscustomobject]@{ id = "conf"; name = "Conference Room"; status = "Free" }); teammates = @([pscustomobject]@{ id = "peyton-hall"; name = "Peyton Hall" }); devices = @([pscustomobject]@{ id = "groza-f0e57b"; name = "GROZA (Zack's)"; pc = "GROZA"; owner = "Your PC" }) })
  $cases += ,@("picker: rooms, people and PCs each under a heading", ($pickRows.ids -join ","), "h:rooms,s:conf,h:people,peyton-hall,h:pcs,d:groza-f0e57b")
  $cases += ,@("picker: a PC shows whose it is", $pickRows.names[5], "GROZA`tYour PC")
  $cases += ,@("picker: only people needs no heading", ((Get-PickRows ([pscustomobject]@{ teammates = @([pscustomobject]@{ id = "wh"; name = "WH" }) })).ids -join ","), "wh")
  $cases += ,@("spaces: the list, not a failure", ((Get-SpaceMenuRows @([pscustomobject]@{ id = "sp-aaaaaaaa"; name = "General" }) "" "" "" $false $true) | ForEach-Object { $_[0] + ":" + $_[2] }) -join ",", "space:General")
  $cases += ,@("spaces: a failure says what to do, with Try again", ((Get-SpaceMenuRows @() "" "" (Get-SpaceProblem "The operation has timed out") $false $true) | ForEach-Object { $_[0] + ":" + $_[2] }) -join ",", "note:Project Check-in took too long to answer: try again,retry:Try again")
  $cases += ,@("spaces: offline", (Get-SpaceProblem "Unable to connect to the remote server"), "Couldn't reach Project Check-in: check you're online, then try again")
  $cases += ,@("spaces: a refused key", (Get-SpaceProblem "(401) Unauthorized"), "Smokey's key was refused: connect again from the button")
  $cases += ,@("spaces: the saved space stays while reading", ((Get-SpaceMenuRows @() "sp-bbbbbbbb" "Conference Room" "" $true $true) | ForEach-Object { $_[0] + ":" + $_[2] }) -join ",", "space:Conference Room,note:Reading the meeting rooms…")
  $cases += ,@("spaces: not connected", ((Get-SpaceMenuRows @() "" "" "" $false $false) | ForEach-Object { $_[2] }) -join ",", "Connect to Project Check-in first")
  $cases += ,@("video: going into a room", (Get-StartedWords ([pscustomobject]@{ room = "Conference Room"; ringing = @("Peyton Hall") })), "Going into Conference Room and ringing Peyton Hall into it.")
  $cases += ,@("rooms: this PC's id", ([string](Test-DeviceId (New-DeviceId "ZACK-DESKTOP")) + "|" + ((New-DeviceId "ZACK-DESKTOP") -replace '-[0-9a-f]{6}$', '')), "True|zack-desktop")
  $cases += ,@("rooms: an odd PC name still makes an id", [string](Test-DeviceId (New-DeviceId "!!")), "True")
  $cases += ,@("rooms: a name set from the menu", (Get-CleanDeviceName "  Conference   Room " "PC1"), "Conference Room")
  $cases += ,@("rooms: no name set is the PC's name", (Get-CleanDeviceName "" "PC1"), "PC1")
  $cases += ,@("rooms: the meeting keeps this PC's devices", (Add-MeetingDevice "$site/meet/abc-defg-hij?answer=r1&app=1" "Conference Room" $false), "$site/meet/abc-defg-hij?answer=r1&app=1&device=Conference%20Room")
  $cases += ,@("rooms: answered by itself", (Add-MeetingDevice "$site/meet/abc-defg-hij?answer=r1&app=1" "Room" $true), "$site/meet/abc-defg-hij?answer=r1&app=1&device=Room&auto=1")
  $cases += ,@("rooms: still opens", [string](Test-MeetingUrl (Add-MeetingDevice "$site/meet/abc-defg-hij?app=1" "Conference Room" $true) $site), "True")
  $cases += ,@("rooms: answers by itself when set", [string](Test-AutoAnswer $true $false), "True")
  $cases += ,@("rooms: never on top of a meeting", [string](Test-AutoAnswer $true $true), "False")
  $cases += ,@("rooms: off by default", [string](Test-AutoAnswer $false $false), "False")
  $cases += ,@("video: ringing two", (Get-StartedWords ([pscustomobject]@{ ringing = @("Peyton Hall", "Caleb Stone") })), "Ringing Peyton Hall and Caleb Stone: the meeting opens in a moment.")
  $cases += ,@("video: ringing three", (Get-StartedWords ([pscustomobject]@{ ringing = @("A", "B", "C") })), "Ringing A, B and C: the meeting opens in a moment.")
  $cases += ,@("video: a meeting on its own", (Get-StartedWords ([pscustomobject]@{ ringing = @() })), "Started a new meeting: it opens in a moment. Nobody has been rung.")
  $smokeyStarted = [pscustomobject]@{ id = "m:abc-defg-hij"; title = "Call with Zack and Peyton"; ringing = "Peyton Hall"; url = "$site/meet/abc-defg-hij?app=1" }
  $cases += ,@("video: a meeting Smokey started opens", (Get-NewStarted @($smokeyStarted) @{}).id, "m:abc-defg-hij")
  $cases += ,@("video: and only once", [string](Get-NewStarted @($smokeyStarted) @{ "m:abc-defg-hij" = $true }), "")
  $cases += ,@("video: its address opens", [string](Test-MeetingUrl $smokeyStarted.url $site), "True")
  $onNow = @([pscustomobject]@{ code = "abc-defg-hij"; title = "TRAMS meeting"; count = 3; people = "Zack, Peyton and Caleb"; running = "12 min"; url = "$site/meet/abc-defg-hij?app=1" }, [pscustomobject]@{ code = "klm-nopq-rst"; title = "Standup"; count = 1; people = "Leah Moore"; running = "Just started"; url = "$site/meet/klm-nopq-rst?app=1" })
  $lv = Get-LiveView $onNow $false
  $cases += ,@("live: meeting on, on the strip", $lv.Notice, "Meeting on: TRAMS meeting (3 in), and 1 more. Click to join.")
  $cases += ,@("live: the strip joins the first", $lv.Url, "$site/meet/abc-defg-hij?app=1")
  $cases += ,@("live: it opens like answering", [string](Test-MeetingUrl $lv.Url $site), "True")
  $cases += ,@("live: larger view", ($lv.Lines -join "|"), "#Meetings on now (2)|TRAMS meeting: Zack, Peyton and Caleb, 12 min|Standup: Leah Moore, just started")
  $cases += ,@("live: one meeting", (Get-LiveView @($onNow[1]) $false).Notice, "Meeting on: Standup (1 in). Click to join.")
  $cases += ,@("live: no strip while in a meeting or ringing", (Get-LiveView $onNow $true).Notice, "")
  $none = Get-LiveView $null $false
  $cases += ,@("live: nothing on", ("[" + $none.Notice + "]" + @($none.Lines).Count + (Get-LiveView @() $false).Kind), "[]0")
  $cases += ,@("off during meeting: the listener's own meeting window", [string](Test-MeetingPause @("On a call · Assistant · TRAMS meeting · Meeting")), "True")
  $cases += ,@("off during meeting: joined in an ordinary browser window", [string](Test-MeetingPause @("Inbox - Outlook", "On a call · Call with Zack and Peyton · Meeting")), "True")
  $cases += ,@("off during meeting: a room PC's smaller window", [string](Test-MeetingPause @("On a call · Assistant · Projector · Windowed · Meeting")), "True")
  $cases += ,@("off during meeting: Edge adds its name", [string](Test-MeetingPause @("On a call · Call with Zack and Peyton · Meeting - Microsoft​ Edge")), "True")
  $cases += ,@("off during meeting: a window with more tabs", [string](Test-MeetingPause @("On a call · Knox Budget meeting · Meeting and 2 more pages - Work - Microsoft​ Edge")), "True")
  $cases += ,@("off during meeting: Chrome", [string](Test-MeetingPause @("On a call · Standup · Meeting - Google Chrome")), "True")
  $cases += ,@("off during meeting: a page merely named Meeting notes", [string](Test-MeetingPause @("On a call · Assistant · Meeting notes - Microsoft Edge")), "False")
  $cases += ,@("off during meeting: still in the lobby, keeps listening", [string](Test-MeetingPause @("Assistant · TRAMS meeting · Meeting")), "False")
  $cases += ,@("off during meeting: left, listening again", [string](Test-MeetingPause @("Left the meeting · TRAMS meeting · Meeting")), "False")
  $cases += ,@("off during meeting: no meeting, keeps listening", [string](Test-MeetingPause @("On a call · Assistant · Smokey", "Meeting notes - Word")), "False")
  $cases += ,@("off during meeting: nothing open", [string](Test-MeetingPause @()), "False")
  $cases += ,@("leave: in a meeting", [string](Test-InMeetingTitle "On a call · Assistant · TRAMS meeting · Meeting"), "True")
  $cases += ,@("leave: left, not in a meeting", [string](Test-InMeetingTitle "Left the meeting · Assistant · TRAMS meeting · Meeting"), "False")
  $cases += ,@("leave: left closes the window", [string](Test-LeftMeetingTitle "Left the meeting · Assistant · TRAMS meeting · Meeting"), "True")
  $cases += ,@("leave: Smokey's own window stays", [string](Test-LeftMeetingTitle "Assistant · Ask"), "False")
  $spaceCall = [pscustomobject]@{ id = "sp-1a2b3c4d"; name = "General"; url = "$site/meet/abc-defg-hij?app=1&room=conf-room-1a2b3c&auto=1" }
  $cases += ,@("room: maximized unless Smaller window", "$(Test-WindowedTitle 'On a call · Assistant · General · Meeting') $(Test-WindowedTitle 'On a call · Assistant · General · Windowed · Meeting')", "False True")
  $cases += ,@("room: out of full screen, then maximized, not fighting after 3 tries", "$(Get-RoomWindowStep $true $true $false $false 0) $(Get-RoomWindowStep $false $false $false $false 1) $(Get-RoomWindowStep $false $true $false $false 1) $(Get-RoomWindowStep $false $false $false $false 3)", "leave-full maximize none none")
  $cases += ,@("room: Smaller window restores it once and leaves full screen", "$(Get-RoomWindowStep $false $true $true $false 0) $(Get-RoomWindowStep $false $true $true $true 0) $(Get-RoomWindowStep $true $false $true $false 0) $(Get-RoomWindowStep $false $false $true $true 0)", "restore none leave-full none")
  $cases += ,@("space: full screen covers the screen exactly", "$(Test-FillsScreen '0,0,1920,1080' '0,0,1920,1080') $(Test-FillsScreen '-8,-8,1936,1048' '0,0,1920,1080') $(Test-FillsScreen '' '')", "True False False")
  $cases += ,@("space: never rings or answers", "$(Test-TakesCalls 'sp-1a2b3c4d') $(Get-AutoAnswer)", "False False")
  $cases += ,@("space: Not a meeting room takes calls again", [string](Test-TakesCalls ''), "True")
  $cases += ,@("space: someone's in, join", [string](Test-SpaceJoin $spaceCall $false ([datetime]::MinValue) (Get-Date)), "True")
  $cases += ,@("space: not on top of a meeting or a ring", [string](Test-SpaceJoin $spaceCall $true ([datetime]::MinValue) (Get-Date)), "False")
  $cases += ,@("space: not twice while the window opens", [string](Test-SpaceJoin $spaceCall $false (Get-Date).AddSeconds(-20) (Get-Date)), "False")
  $cases += ,@("space: nothing to join", [string](Test-SpaceJoin $null $false ([datetime]::MinValue) (Get-Date)), "False")
  $cases += ,@("space: its address opens", [string](Test-MeetingUrl (Add-MeetingDevice $spaceCall.url "Conference Room PC" $false) $site), "True")
  $cases += ,@("video: the camera button, idle", [string](Test-VideoShown $false $false), "True")
  $cases += ,@("video: no camera button while ringing", [string](Test-VideoShown $true $false), "False")
  $cases += ,@("video: no camera button in a meeting", [string](Test-VideoShown $false $true), "False")
  $cases += ,@("mic: muted on a call stays muted", (Get-MicStep $true $true), "none")
  $cases += ,@("mic: call over, unmute", (Get-MicStep $true $false), "unmute")
  $cases += ,@("mic: not muted, nothing to do", (Get-MicStep $false $false), "none")
  $at = [datetime]"2026-12-01T08:30:00"
  $three = @(
    [pscustomobject]@{ subject = "Standup"; start = "2026-12-01T08:15:00"; end = "2026-12-01T08:45:00"; joinUrl = "https://teams.microsoft.com/l/meetup-join/1" },
    [pscustomobject]@{ subject = "Farragut  Mayor"; start = "2026-12-01T11:30:00"; end = "2026-12-01T12:30:00" },
    [pscustomobject]@{ subject = "Chamber Breakfast"; start = "2026-12-02T07:30:00"; end = "2026-12-02T09:00:00"; joinUrl = "javascript:alert(1)" })
  $cases += ,@("meetings: the next 24 hours", ((Get-MeetingLines $three $null $at) -join "|"), "#Meetings in the next 24 hours (3)|Now  Standup`thttps://teams.microsoft.com/l/meetup-join/1|11:30 AM  Farragut Mayor|Wed 7:30 AM  Chamber Breakfast")
  $later = @([pscustomobject]@{ subject = "Demo"; start = "2026-12-03T09:00:00"; end = "2026-12-03T10:00:00" })
  $cases += ,@("meetings: none in 24 hours, the next ones", ((Get-MeetingLines $later $null $at) -join "|"), "#Next meetings (none in the next 24 hours)|Thu 9:00 AM  Demo")
  $cases += ,@("meetings: an older Project Check-in", ((Get-MeetingLines $null ([pscustomobject]@{ subject = "Demo"; start = "2026-12-01T09:00:00" }) $at) -join "|"), "#Meetings in the next 24 hours (1)|9:00 AM  Demo")
  $cases += ,@("meetings: none", ((Get-MeetingLines @() $null $at) -join "|"), "#Meetings|Nothing else on your calendar.")
  $cases += ,@("meetings: the button's line", (Get-MeetingWord $three $null $at), "Now: Standup (+2)")
  $cases += ,@("meetings: the button's line, later", (Get-MeetingWord $later $null $at), "Next: Demo Thu 9:00 AM")
  $high = @([pscustomobject]@{ title = "Send the Knox SOW"; overdue = $true }, [pscustomobject]@{ title = "Call about Sambo's Nuts"; overdue = $false })
  $cases += ,@("high: the button's line", (Get-HighWord $high), "High: Send the Knox SOW (late) (+1)")
  $cases += ,@("high: one", (Get-HighWord @($high[1])), "High: Call about Sambo's Nuts")
  $cases += ,@("high: none, nothing said", (Get-HighWord @()), "")
  $cases += ,@("high: an older Project Check-in sends none", (Get-HighWord $null), "")
  $cases += ,@("high: the larger view", ((Get-HighLines $high) -join "|"), "#High priority (2)|Send the Knox SOW (late)|Call about Sambo's Nuts")
  $site = "https://project-checkin.dev.limestonetg.com"
  $cases += ,@("click: a to-do opens its page", (Get-TodoLine ([pscustomobject]@{ id = "r1"; title = "Find credit card processor"; overdue = $true; path = "/records/r1" }) $site), "Find credit card processor (late)`t`t$site/records/r1")
  $cases += ,@("click: an older Project Check-in, no link", (Get-TodoLine ([pscustomobject]@{ title = "Call about Sambo's Nuts"; overdue = $false }) $site), "Call about Sambo's Nuts")
  $cases += ,@("click: a strange path opens nothing", "[$(Get-RowLink $site '//evil.example/x')][$(Get-RowLink $site '/records/a b')][$(Get-RowLink $site 'https://evil.example')]", "[][][]")
  $cases += ,@("click: a meeting opens in Outlook, else the calendar", "$(Get-RowLink $site '/calendar' 'https://outlook.office365.com/owa/?itemid=AAMk') $(Get-RowLink $site '/calendar' 'https://evil.example/owa')", "https://outlook.office365.com/owa/?itemid=AAMk $site/calendar")
  $cases += ,@("click: a meeting row keeps Join", ((Get-MeetingLines @([pscustomobject]@{ subject = "Standup"; start = $at.AddMinutes(-5).ToString("o"); end = $at.AddMinutes(25).ToString("o"); joinUrl = "https://teams.microsoft.com/l/1"; path = "/calendar" }) $null $at $site) -join "|"), "#Meetings in the next 24 hours (1)|Now  Standup`thttps://teams.microsoft.com/l/1`t$site/calendar")
  $cases += ,@("high: the larger view, none", ((Get-HighLines @()) -join "|"), "")
  foreach ($c in $cases) {
    $good = $c[1] -ceq $c[2]
    "{0,-8} {1}{2}" -f $(if ($good) { "ok" } else { "WRONG" }), $c[0], $(if ($good) { "" } else { "`n         got:      " + $c[1] + "`n         expected: " + $c[2] })
    $ok = $ok -and $good
  }
  # Windows' own voices say the phrase and other things, with room hiss, and
  # music under some; each recording goes through listen.py the way the
  # microphone's sound does. The phrase must open; other talk mustn't.
  if (-not (Test-Path $VenvPython)) { "engine: not set up in $EngineFolder; start the wake listener once to set it up"; exit 1 }
  Add-Type -AssemblyName System.Speech
  $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
  $voices = @($synth.GetInstalledVoices() | Where-Object { $_.Enabled } | ForEach-Object { $_.VoiceInfo.Name })
  if (-not $voices) { "no Windows voices installed: can't run the voice checks"; exit 1 }
  "voices: " + ($voices -join ", ")
  $a = $voices[0]; $b = if ($voices.Count -gt 1) { $voices[1] } else { $voices[0] }
  $fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(16000, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono)
  $folder = Join-Path ([IO.Path]::GetTempPath()) ("wake-listener-test-" + [guid]::NewGuid())
  $null = New-Item -ItemType Directory $folder
  $rnd = New-Object System.Random 7
  # A recording: a second of room either side, hiss throughout, and optionally a loud chord-and-drum backing.
  function Clip([string]$text, [string]$voice, [int]$rate, [bool]$music, [string]$path) {
    $ms = New-Object System.IO.MemoryStream
    $synth.SelectVoice($voice); $synth.Rate = $rate
    $synth.SetOutputToAudioStream($ms, $fmt); $synth.Speak($text); $synth.SetOutputToNull()
    $bytes = $ms.ToArray()
    $n = $bytes.Length / 2 + 32000
    $out = New-Object byte[] ($n * 2)
    $root = 110 * [Math]::Pow(2, $rnd.Next(0, 12) / 12)
    for ($i = 0; $i -lt $n; $i++) {
      $j = $i - 16000
      $x = $(if ($j -ge 0 -and $j -lt $bytes.Length / 2) { [BitConverter]::ToInt16($bytes, $j * 2) * 0.6 } else { 0 }) + ($rnd.NextDouble() - 0.5) * 80
      if ($music) {
        if ($i % 8000 -eq 0) { $root = 110 * [Math]::Pow(2, $rnd.Next(0, 12) / 12) }
        $t = $i / 16000.0
        $x += 1500 * ([Math]::Sin(2 * [Math]::PI * $root * $t) + [Math]::Sin(2 * [Math]::PI * $root * 1.26 * $t) + [Math]::Sin(2 * [Math]::PI * $root * 1.5 * $t))
      }
      $v = [int][Math]::Max(-32768, [Math]::Min(32767, $x))
      $out[2 * $i] = [byte]($v -band 0xFF); $out[2 * $i + 1] = [byte](($v -shr 8) -band 0xFF)
    }
    $w = New-Object System.IO.BinaryWriter([System.IO.File]::Create($path))
    $w.Write([Text.Encoding]::ASCII.GetBytes("RIFF")); $w.Write([int](36 + $out.Length)); $w.Write([Text.Encoding]::ASCII.GetBytes("WAVEfmt "))
    $w.Write([int]16); $w.Write([int16]1); $w.Write([int16]1); $w.Write([int]16000); $w.Write([int]32000); $w.Write([int16]2); $w.Write([int16]16)
    $w.Write([Text.Encoding]::ASCII.GetBytes("data")); $w.Write([int]$out.Length); $w.Write($out); $w.Close()
  }
  function Wakes([string]$path) {
    $lines = & $VenvPython $ListenPy $EngineFolder $Phrase $Sensitivity --wav $path 2>&1
    $err = $lines | Where-Object { "$_" -like "error|*" } | Select-Object -First 1
    if ($err) { throw "listen.py: $err" }
    return @($lines | Where-Object { "$_" -like "wake|*" }).Count
  }
  $checks = @(
    @("hey Smokey", $a, 0, $false, $true), @("hey Smokey", $b, 0, $false, $true), @("hey Smokey", $a, 3, $false, $true), @("hey Smokey", $b, -3, $false, $true),
    @("hey Smokey", $a, 0, $true, $true), @("hey Smokey", $b, 1, $true, $true),
    @("hey Smokey, what's on my calendar today", $a, 0, $false, $true),
    @("hey Tyrone", $a, 0, $false, $true), @("hey Tyrone", $b, 0, $true, $true),
    @("we drove through the Smoky Mountains", $a, 0, $false, $false), @("Smokey is the Tennessee mascot", $b, 0, $false, $false),
    @("the smoke detector is beeping", $a, 0, $false, $false), @("hey Mikey", $b, 0, $false, $false),
    @("Tyrone called about the permit yesterday", $a, 0, $false, $false), @("My brother Tyrone is coming over tonight", $b, 0, $false, $false),
    @("hey how are you", $b, 0, $false, $false), @("send the budget to finance", $a, 0, $true, $false),
    @("hey there Ron", $a, 0, $false, $false), @("hey Tony, grab the keys", $b, 0, $false, $false), @("high tone", $a, 0, $false, $false))
  $n = 0
  try {
    foreach ($t in $checks) {
      $path = Join-Path $folder ("clip_{0:00}.wav" -f $n++)
      Clip $t[0] $t[1] $t[2] $t[3] $path
      $woke = (Wakes $path) -gt 0
      "{0,-8} `"{1}`" ({2}, speed {3}{4}){5}" -f $(if ($woke) { "opens" } else { "ignored" }), $t[0], $t[1].Split(" ")[1], $t[2], $(if ($t[3]) { ", music" } else { "" }), $(if ($woke -ne $t[4]) { "   <-- WRONG" } else { "" })
      $ok = $ok -and ($woke -eq $t[4])
    }
  } catch { "voice checks: " + $_.Exception.Message + "   <-- WRONG"; $ok = $false }
  Remove-Item -Recurse -Force $folder
  $mic = Get-Microphone
  "microphone: " + $(if ($mic) { $mic.Name } else { "none on this PC" })
  $e = New-Object WakeListenerEngine.Ears
  $e.Start($VenvPython, "`"$ListenPy`" `"$EngineFolder`" `"$Phrase`" $Sensitivity")
  $until = (Get-Date).AddSeconds(15); $first = $null; $line = $null
  while ((Get-Date) -lt $until -and -not $first) { if ($e.Lines.TryDequeue([ref]$line) -and $line -notlike "level|*") { $first = $line } else { Start-Sleep -Milliseconds 100 } }
  $e.Stop()
  if ($first -like "ready|*") { "listening: opened " + $first.Substring(6) }
  else { "listening: " + $(if ($first) { $first } else { "no answer in 15 seconds" }) + $(if (-not $mic) { " (expected: no microphone here)" } else { "   <-- WRONG" }); if ($mic) { $ok = $false } }
  # The floating button draws in both themes, collapsed and larger.
  try {
    foreach ($th in @("light", "dark")) { foreach ($big in @($false, $true)) {
      $sp = New-SamplePill $th $big; $sp.Location = New-Object System.Drawing.Point(-8000, -8000); $sp.Render()
      "{0,-8} pill: {1}, {2} ({3}x{4})" -f "ok", $th, $(if ($big) { "larger view" } else { "small" }), $sp.Last.Width, $sp.Last.Height
      $sp.Dispose()
    } }
  } catch { "pill: " + $_.Exception.Message + "   <-- WRONG"; $ok = $false }
  # The Video call picker: every word fits at 100%, 125% and 150% display scaling, and it draws in both themes.
  try {
    foreach ($sc in @(1.0, 1.25, 1.5)) {
      $long = [string[]]($SamplePickNames + "Conference Room PC`tWorld Headquarters' PC")
      $over = [WakeUi.CallPicker]::Overflow($long, [string[]]($SamplePickIds + "d:conf"), $sc)
      foreach ($th in @("light", "dark")) { [void][WakeUi.CallPicker]::Sample($SamplePickNames, $SamplePickIds, $sc, $th, [int[]]@(2)) }
      "{0,-8} picker: fits at {1}%{2}" -f $(if ($over) { "WRONG" } else { "ok" }), ($sc * 100), $(if ($over) { ": " + $over } else { "" })
      if ($over) { $ok = $false }
    }
  } catch { "picker: " + $_.Exception.Message + "   <-- WRONG"; $ok = $false }
  if ($ok) { exit 0 } else { exit 1 }
}

function Open-Assistant {
  $script:openedAt = Get-Date; $script:keepShown = $false
  $script:ourWindow = [IntPtr]::Zero; $script:trackUntil = (Get-Date).AddSeconds(60)
  if ($env:WAKE_LISTENER_FAKE_MIC) { Write-Host "(test run: the assistant would open now)"; return }
  $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  $chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  # An app-style window: no tabs or address bar, and the browser lets it start talking straight away.
  if ($Browser -eq "edge-app" -and $edge) { Start-Process $edge "--app=$Url" }
  elseif ($Browser -eq "chrome-app" -and $chrome) { Start-Process $chrome "--app=$Url" }
  else { Start-Process $Url }
}

# ---- The window -------------------------------------------------------------
function Width { try { [Math]::Max(40, [Console]::WindowWidth - 1) } catch { 79 } }
$script:meterShown = $false
function Clear-Meter { if ($script:meterShown) { [Console]::Write("`r" + (" " * (Width)) + "`r"); $script:meterShown = $false } }
$script:sayColors = @{ Green = @(74, 222, 128); Cyan = @(103, 232, 249); Yellow = @(250, 204, 21); Red = @(248, 113, 113); DarkGray = @(148, 163, 184); DarkYellow = @(234, 179, 8); White = @(255, 255, 255); Gray = @(226, 232, 240) }
function Say([string]$text, [string]$color = "Gray") {
  Clear-Meter
  $line = "{0}  {1}" -f (Get-Date -Format "HH:mm:ss"), $text
  Write-Host $line -ForegroundColor $color
  if ($script:activity) { $c = $script:sayColors[$color]; if (-not $c) { $c = $script:sayColors.Gray }; $script:activity.Add($line, [System.Drawing.Color]::FromArgb($c[0], $c[1], $c[2])) }
  if ($color -eq "Yellow" -or $color -eq "Red") { Notify $text }
}
$script:windowLoudest = 0
function Show-Meter {
  # While listening: what the engine itself receives. Otherwise Windows' own meter.
  $level = if ($script:ears) { $script:level } else { [WakeListenerAudio.DefaultMicrophone]::Level() }
  if ($level -gt $script:windowLoudest) { $script:windowLoudest = $level }
  $state = if ($level -lt 0) { "no microphone" } elseif (-not $script:ears) { "not listening" } elseif ($level -ge 15) { "hearing sound" } else { "quiet" }
  $shown = [Math]::Max(0, $level)
  $bars = [Math]::Round($shown / 100 * 30)
  $line = "  Mic level [" + ("#" * $bars).PadRight(30, ".") + "] " + ("{0,3}" -f $shown) + "   " + $state
  [Console]::Write("`r" + $line.PadRight((Width)).Substring(0, (Width)))
  $script:meterShown = $true
  if ($script:activity -and $script:activity.Visible) { $script:activity.Meter($line.Trim()) }
  if (Get-Command Step-Pill -ErrorAction SilentlyContinue) { Step-Pill }
}

# ---- The tray icon ----------------------------------------------------------
# It lives next to the clock and keeps listening whatever window is in front.
# The activity window (meter and log) starts hidden; the tray menu shows it.
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace WakeListenerDpi -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
[void][WakeListenerDpi.Native]::SetProcessDPIAware()
Add-Type -Namespace WakeListenerWindow -Name Native -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr window, int show);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
'@
# Is the assistant open? A visible Edge or Chrome window whose title contains $AssistantTitle.
Add-Type -Language CSharp @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
namespace WakeListenerWindows {
  public static class Browser {
    delegate bool EnumProc(IntPtr window, IntPtr param);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc proc, IntPtr param);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr window, StringBuilder text, int max);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr window, int show);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr window);
    /// <summary>Brings the browser window whose title contains titlePart to the front (restoring it if minimized).</summary>
    public static bool Focus(string titlePart) {
      IntPtr hit = IntPtr.Zero;
      EnumWindows((w, p) => {
        var text = new StringBuilder(512);
        GetWindowText(w, text, text.Capacity);
        if (text.ToString().IndexOf(titlePart, StringComparison.OrdinalIgnoreCase) < 0) return true;
        uint pid; GetWindowThreadProcessId(w, out pid);
        try { var name = Process.GetProcessById((int)pid).ProcessName.ToLowerInvariant(); if (name == "msedge" || name == "chrome") { hit = w; return false; } } catch { }
        return true;
      }, IntPtr.Zero);
      if (hit == IntPtr.Zero) return false;
      if (IsIconic(hit)) ShowWindow(hit, 9);
      return SetForegroundWindow(hit);
    }
    /// <summary>The assistant's browser window (visible or hidden), or zero.</summary>
    public static IntPtr Find(string titlePart) {
      IntPtr hit = IntPtr.Zero;
      EnumWindows((w, p) => {
        var text = new StringBuilder(512);
        GetWindowText(w, text, text.Capacity);
        if (text.ToString().IndexOf(titlePart, StringComparison.OrdinalIgnoreCase) < 0) return true;
        uint pid; GetWindowThreadProcessId(w, out pid);
        try { var name = Process.GetProcessById((int)pid).ProcessName.ToLowerInvariant(); if (name == "msedge" || name == "chrome") { hit = w; return false; } } catch { }
        return true;
      }, IntPtr.Zero);
      return hit;
    }
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr window);
    /// <summary>The window still exists and still has the title (the page closes it when the conversation is saved).</summary>
    public static bool Alive(IntPtr w, string titlePart) {
      if (w == IntPtr.Zero || !IsWindow(w)) return false;
      var text = new StringBuilder(512); GetWindowText(w, text, text.Capacity);
      return text.ToString().IndexOf(titlePart, StringComparison.OrdinalIgnoreCase) >= 0;
    }
    public static bool Visible(IntPtr w) { return w != IntPtr.Zero && IsWindowVisible(w); }
    public static string TitleOf(IntPtr w) { if (w == IntPtr.Zero) return ""; var t = new StringBuilder(512); GetWindowText(w, t, t.Capacity); return t.ToString(); }
    public static void Hide(IntPtr w) { if (w != IntPtr.Zero) ShowWindow(w, 0); }
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr w, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out Rect r);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr w);
    struct Rect { public int Left, Top, Right, Bottom; }
    /// <summary>Moves and sizes the window (not its place in front or behind, and without taking focus).</summary>
    public static void Place(IntPtr w, int x, int y, int cx, int cy) { if (w != IntPtr.Zero) SetWindowPos(w, IntPtr.Zero, x, y, cx, cy, 0x0004 | 0x0010); }
    /// <summary>Keeps the window above others (on) or lets it go behind them again (off).</summary>
    public static void OnTop(IntPtr w, bool on) { if (w != IntPtr.Zero) SetWindowPos(w, new IntPtr(on ? -1 : -2), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010); }
    /// <summary>"x,y,width,height", or "" when there's no such window.</summary>
    public static string Bounds(IntPtr w) { Rect r; return w != IntPtr.Zero && GetWindowRect(w, out r) ? r.Left + "," + r.Top + "," + (r.Right - r.Left) + "," + (r.Bottom - r.Top) : ""; }
    public static bool Maximized(IntPtr w) { return w != IntPtr.Zero && IsZoomed(w); }
    public static bool Minimized(IntPtr w) { return w != IntPtr.Zero && IsIconic(w); }
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr window, uint msg, IntPtr wParam, IntPtr lParam);
    /// <summary>Asks the window to close (WM_CLOSE), as its X does: no focus needed, works while it's hidden.</summary>
    public static bool Close(IntPtr w) { return w != IntPtr.Zero && IsWindow(w) && PostMessage(w, 0x0010, IntPtr.Zero, IntPtr.Zero); }
    public static bool Reveal(IntPtr w) { if (w == IntPtr.Zero) return false; ShowWindow(w, IsIconic(w) ? 9 : 5); return SetForegroundWindow(w); }
    public static void Maximize(IntPtr w) { if (w != IntPtr.Zero) ShowWindow(w, 3); }
    public static void Restore(IntPtr w) { if (w != IntPtr.Zero) ShowWindow(w, 9); }
    [DllImport("user32.dll")] static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
    /// <summary>Brings the window to the front and presses F11 in it: the browser's own full screen (in or out).</summary>
    public static bool FullScreenKey(IntPtr w) {
      if (w == IntPtr.Zero || !IsWindow(w)) return false;
      keybd_event(0x12, 0, 0, UIntPtr.Zero); keybd_event(0x12, 0, 2, UIntPtr.Zero);
      if (IsIconic(w)) ShowWindow(w, 9);
      if (!SetForegroundWindow(w)) return false;
      System.Threading.Thread.Sleep(150);
      keybd_event(0x7A, 0, 0, UIntPtr.Zero); keybd_event(0x7A, 0, 2, UIntPtr.Zero);
      return true;
    }
    /// <summary>The titles of every shown browser window (Edge, Chrome, Firefox, Brave) containing titlePart.</summary>
    public static string[] TitlesWith(string titlePart) {
      var hits = new System.Collections.Generic.List<string>();
      EnumWindows((w, p) => {
        if (!IsWindowVisible(w)) return true;
        var text = new StringBuilder(512);
        GetWindowText(w, text, text.Capacity);
        var t = text.ToString();
        if (t.IndexOf(titlePart, StringComparison.OrdinalIgnoreCase) < 0) return true;
        uint pid; GetWindowThreadProcessId(w, out pid);
        try {
          var name = Process.GetProcessById((int)pid).ProcessName.ToLowerInvariant();
          if (name == "msedge" || name == "chrome" || name == "firefox" || name == "brave") hits.Add(t);
        } catch { }
        return true;
      }, IntPtr.Zero);
      return hits.ToArray();
    }
    public static bool HasWindow(string titlePart) {
      bool found = false;
      EnumWindows((w, p) => {
        if (!IsWindowVisible(w)) return true;
        var text = new StringBuilder(512);
        GetWindowText(w, text, text.Capacity);
        if (text.ToString().IndexOf(titlePart, StringComparison.OrdinalIgnoreCase) < 0) return true;
        uint pid; GetWindowThreadProcessId(w, out pid);
        try {
          var name = Process.GetProcessById((int)pid).ProcessName.ToLowerInvariant();
          if (name == "msedge" || name == "chrome") { found = true; return false; }
        } catch { }
        return true;
      }, IntPtr.Zero);
      return found;
    }
  }
}
'@
# Open: a visible assistant window, or the one we hid (it's still there, talking).
$script:assistantWindow = [IntPtr]::Zero
function Test-AssistantOpen {
  try {
    if ([WakeListenerWindows.Browser]::Alive($script:assistantWindow, $AssistantTitle)) { return $true }
    $script:assistantWindow = [IntPtr]::Zero
    return [WakeListenerWindows.Browser]::HasWindow($AssistantTitle)
  } catch { $false }
}
# Shows Smokey's window (it may be hidden); false when there's none.
function Show-Assistant {
  $w = if ([WakeListenerWindows.Browser]::Alive($script:assistantWindow, $AssistantTitle)) { $script:assistantWindow } else { [WakeListenerWindows.Browser]::Find($AssistantTitle) }
  return [WakeListenerWindows.Browser]::Reveal($w)
}

$script:consoleWindow = [WakeListenerWindow.Native]::GetConsoleWindow()
if (-not $Test) { [void][WakeListenerWindow.Native]::ShowWindow($script:consoleWindow, 0) }
$script:windowShown = $false
function Set-WindowShown([bool]$show) {
  if (-not $script:activity) { return }
  if ($show) { $script:activity.Bring() } else { $script:activity.Hide() }
}
$script:paused = $false
$script:quit = $false
$script:setupRequested = $false
$script:sensitivityChanged = $false
$script:tray = New-Object System.Windows.Forms.NotifyIcon
$script:tray.Icon = [System.Drawing.SystemIcons]::Information
$script:tray.Visible = $true
$script:showItem = New-Object System.Windows.Forms.MenuItem("Show activity window")
$script:showItem.add_Click({ Set-WindowShown $true })
$pauseItem = New-Object System.Windows.Forms.MenuItem("Pause listening")
$pauseItem.add_Click({ $script:paused = -not $script:paused; $this.Text = if ($script:paused) { "Resume listening" } else { "Pause listening" }; Say $(if ($script:paused) { "Paused: it won't open the assistant until you resume." } else { "Resumed." }); Set-TrayText })
# How easily it opens, remembered for next time.
$sensItem = New-Object System.Windows.Forms.MenuItem("Sensitivity")
foreach ($s in @(@("low", "Low: only when it's sure"), @("normal", "Normal"), @("high", "High: from farther away or with music"))) {
  $item = New-Object System.Windows.Forms.MenuItem($s[1])
  $item.Tag = $s[0]
  $item.RadioCheck = $true
  $item.Checked = ($s[0] -eq $Sensitivity)
  $item.add_Click({
    $script:Sensitivity = $this.Tag
    foreach ($i in $sensItem.MenuItems) { $i.Checked = ($i.Tag -eq $this.Tag) }
    Set-Setting "sensitivity" $this.Tag
    Say ("Sensitivity: " + $this.Tag + ".")
    $script:sensitivityChanged = $true
  })
  [void]$sensItem.MenuItems.Add($item)
}
# Close calls, and "it missed me": the last 8 seconds kept (on this PC) so it can be tuned to your voice and room.
$HeardLog = Join-Path $EngineFolder "heard.log"
function Write-Heard([string]$text) {
  try {
    Add-Content -Path $HeardLog -Value ((Get-Date -Format "yyyy-MM-dd HH:mm:ss") + "  " + $text) -Encoding UTF8
    if ((Get-Item $HeardLog).Length -gt 512KB) { $keep = Get-Content $HeardLog -Encoding UTF8 | Select-Object -Last 2000; Set-Content $HeardLog $keep -Encoding UTF8 }
  } catch { }
}
$missedItem = New-Object System.Windows.Forms.MenuItem("He missed me just now (keep the last 8 seconds)")
$missedItem.add_Click({
  if (-not $script:ears) { Say "Not listening right now, so there's nothing to keep." Yellow; return }
  try { Set-Content -Path (Join-Path $EngineFolder "missed.flag") -Value "" -Encoding ASCII } catch { }
})
$heardItem = New-Object System.Windows.Forms.MenuItem("Open what he heard (close calls)")
$heardItem.add_Click({ if (-not (Test-Path $HeardLog)) { Write-Heard "Close calls and wakes are written here." }; Start-Process notepad.exe -ArgumentList "`"$HeardLog`"" })
$setupItem = New-Object System.Windows.Forms.MenuItem("Set up the engine again")
$setupItem.add_Click({ $script:setupRequested = $true; $script:setupForced = $true })
$openItem = New-Object System.Windows.Forms.MenuItem("Open the assistant now")
$openItem.add_Click({ try { Open-Assistant } catch { } })
$quitItem = New-Object System.Windows.Forms.MenuItem("Quit (stop listening)")
$quitItem.add_Click({ $script:quit = $true })
$script:tray.ContextMenu = New-Object System.Windows.Forms.ContextMenu(,[System.Windows.Forms.MenuItem[]]@($script:showItem, $pauseItem, $sensItem, $missedItem, $heardItem, $openItem, $setupItem, (New-Object System.Windows.Forms.MenuItem("-")), $quitItem))
$script:tray.add_DoubleClick({ Set-WindowShown $true })
$script:lastHeard = ""
function Set-TrayText {
  $micName = if ($script:micName) { $script:micName } else { "no microphone" }
  $text = $(if ($script:paused) { "Wake listener $Version`: paused" } else { "Wake listener $Version`: listening" }) + "`n" + $micName + $(if ($script:lastHeard) { "`nLast: " + $script:lastHeard } else { "" })
  $script:tray.Text = if ($text.Length -gt 63) { $text.Substring(0, 63) } else { $text }
}
$script:lastBalloon = [datetime]::MinValue
function Notify([string]$text) {
  if ($script:windowShown -or ((Get-Date) - $script:lastBalloon).TotalSeconds -lt 60) { return }
  $script:lastBalloon = Get-Date
  $script:tray.ShowBalloonTip(8000, "Wake listener", $text, [System.Windows.Forms.ToolTipIcon]::Warning)
}
# Waits, keeping the tray menu responsive and the meter moving.
function Idle([int]$ms) { $until = (Get-Date).AddMilliseconds($ms); while ((Get-Date) -lt $until -and -not $script:quit) { [System.Windows.Forms.Application]::DoEvents(); Show-Meter; Start-Sleep -Milliseconds 100 } }

Add-Type -Path (Join-Path $PSScriptRoot "WakeUi.cs") -ReferencedAssemblies System.Windows.Forms, System.Drawing, System.Speech

# Mute (the microphone button on Floating Smokey during a call): mutes the PC's microphones the way Windows' own
# mute does, so Smokey's page gets silence straight away and the call carries on. Only microphones that weren't muted
# already are muted, and exactly those are unmuted: on the button again, when the call ends, on Quit, or (if the
# listener stopped mid-call) the next time it starts.
$script:muted = $false; $script:mutedMics = @()
function Unmute-Mics([string]$said) {
  try { [void][WakeUi.Mic]::Unmute([string[]]@($script:mutedMics)) } catch { }
  $script:muted = $false; $script:mutedMics = @(); Set-Setting "muted-mics" ""
  if ($said) { Say $said Cyan }
}
function Switch-Mute {
  if ($script:muted) { Unmute-Mics "Microphone unmuted: Smokey can hear you again."; Update-Pill; return }
  if (-not $script:assistantOpen) { return }
  $why = ""
  try { $ids = @([WakeUi.Mic]::MuteAll()) } catch { $ids = @(); $why = Why $_ }
  if ($ids.Count -gt 0) {
    $script:muted = $true; $script:mutedMics = $ids
    Set-Setting "muted-mics" ($ids -join "|")
    Say "Microphone muted: Smokey can't hear you, and the call goes on. Click the microphone again to unmute." Cyan
  } elseif ($why) { Say ("Couldn't mute the microphone: " + $why) Yellow }
  else { Say "Couldn't mute the microphone: Windows has none to mute (it may be muted already)." Yellow }
  Update-Pill
}
$left = Get-Setting "muted-mics"
if ($left) { $script:mutedMics = @($left.Split("|") | Where-Object { $_ }); Unmute-Mics "Unmuted the microphone the last call left muted." }

# The activity window: what the listener is doing. Hidden until you double-click
# the floating button (or choose it from the menu); closing it only hides it.
$script:activity = New-Object WakeUi.Activity("Wake listener " + $Version)

# ---- The floating button ----------------------------------------------------
# Floating Smokey (WakeUi.cs): always on top. It shows whether Smokey is
# listening, and Start or Stop: Start opens the assistant, Stop ends the
# conversation the way End discussion does (so it's saved). Click it to bring
# the assistant to the front; the microphone button (during a call) mutes you; the x hides it;
# double-click it for the activity window; drag it
# anywhere (it's remembered); right-click for the menu. Under it, what you
# chose from "Show on the button": to-dos due today, Kitchen orders, the next
# meeting, the last talk with Smokey (read from Project Check-in with your key).
$GlanceUrl = ($Url -replace "/assistant.*$", "") + "/api/teams/messages/intake/summary"
# The state's colours are the design system's status tones (WakeUi.Ltg), always with a word and a shape.
$script:pillColors = @{
  listening = [WakeUi.Ltg]::StateOk; open = [WakeUi.Ltg]::StateInfo; connecting = [WakeUi.Ltg]::StateInfo
  paused = [WakeUi.Ltg]::StateNeutral; setup = [WakeUi.Ltg]::StateWarn
  problem = [WakeUi.Ltg]::StateBad
}
$pill = New-Object WakeUi.Pill
$pill.Expanded = ((Get-Setting "expanded") -eq "1")
$script:pillShapes = @{ listening = "circle"; open = "oncall"; connecting = "ring"; paused = "pause"; setup = "ring"; problem = "warning"; updating = "updating" }
$script:pillColors.updating = $script:pillColors.setup
$script:pillShapes.muted = "muted"; $script:pillColors.muted = $script:pillColors.setup
$script:pillShapes.ringing = "ringing"; $script:pillColors.ringing = [WakeUi.Ltg]::StateOk
$script:pillShapes.meeting = "oncall"; $script:pillColors.meeting = $script:pillColors.open
$pill.Version = $Version
$pill.Display("Starting", $script:pillColors.setup, "", "", -1, "", "ring")
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$at = New-Object System.Drawing.Point(($area.Right - $pill.Width - 24), ($area.Bottom - $pill.Height - 24))
$placed = Get-Setting "button"
if ($placed -match "^(-?\d+),(-?\d+)$") {
  $p = New-Object System.Drawing.Point([int]$Matches[1], [int]$Matches[2])
  if ([System.Windows.Forms.Screen]::AllScreens | Where-Object { $_.WorkingArea.Contains($p) }) { $at = $p }
}
$pill.Location = $at

# What to show under it, and the key it reads your day with.
$script:showChoices = @(@("due", "To-dos due today"), @("kitchen", "Kitchen orders"), @("next", "Meetings"), @("last", "Last talk with Smokey"))
function Get-Shown { $v = Get-Setting "show"; if ($null -eq $v) { return @("due", "next") } else { return @($v.Split(",") | Where-Object { $_ }) } }
$showItem2 = New-Object System.Windows.Forms.MenuItem("Show on the button")
foreach ($c in $script:showChoices) {
  $item = New-Object System.Windows.Forms.MenuItem($c[1]); $item.Tag = $c[0]; $item.Checked = ((Get-Shown) -contains $c[0])
  $item.add_Click({
    $this.Checked = -not $this.Checked
    Set-Setting "show" ((@($showItem2.MenuItems | Where-Object { $_.Checked -and $_.Tag } | ForEach-Object { $_.Tag })) -join ",")
    $script:glanceAt = [datetime]::MinValue
  })
  [void]$showItem2.MenuItems.Add($item)
}
[void]$showItem2.MenuItems.Add("-")
$connectItem = New-Object System.Windows.Forms.MenuItem("Connect to Project Check-in...")
$connectItem.add_Click({ $script:connectRequested = $true })
[void]$showItem2.MenuItems.Add($connectItem)
$pasteItem = New-Object System.Windows.Forms.MenuItem("Paste a key instead...")
$pasteItem.add_Click({ $script:pasteRequested = $true })
[void]$showItem2.MenuItems.Add($pasteItem)
function Get-Key {
  $sealed = Get-Setting "key"
  if (-not $sealed) { return $null }
  try { $s = ConvertTo-SecureString $sealed; return [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)) } catch { return $null }
}
# Connect: opens Project Check-in's one-click page; it posts a fresh key back to
# this PC (http://localhost:<port>/connect) with the one-time state we sent.
$script:linkServer = $null; $script:linkTask = $null; $script:linkState = $null; $script:linkUntil = [datetime]::MinValue
function Connect-App {
  Stop-LinkServer
  $rnd = New-Object System.Random
  $script:linkState = -join (1..32 | ForEach-Object { "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"[$rnd.Next(62)] })
  foreach ($try in 1..10) {
    $port = $rnd.Next(49200, 64000)
    $server = New-Object System.Net.HttpListener
    $server.Prefixes.Add("http://localhost:$port/")
    try { $server.Start(); $script:linkServer = $server; break } catch { $server.Close() }
  }
  if (-not $script:linkServer) { Say "Couldn't open a local port to receive the key: use Paste a key instead from the menu." Yellow; return }
  $script:linkTask = $script:linkServer.GetContextAsync()
  $script:linkUntil = (Get-Date).AddMinutes(5)
  $page = ($Url -replace "/assistant.*$", "") + "/settings/datalink/listener?port=$port&state=" + $script:linkState
  Say "Connecting to Project Check-in: press Connect on the page that opened (it waits five minutes)." Cyan
  $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($Browser -eq "edge-app" -and $edge) { Start-Process $edge "--app=$page" } else { Start-Process $page }
}
function Stop-LinkServer {
  if ($script:linkServer) { try { $script:linkServer.Stop(); $script:linkServer.Close() } catch { } }
  $script:linkServer = $null; $script:linkTask = $null
}
# Waits for the page's post without holding anything up.
function Step-Link {
  if (-not $script:linkServer) { return }
  # Connected: the page's answer goes out first, then the port closes.
  if ($script:linkDone) { if (((Get-Date) - $script:linkDone).TotalSeconds -ge 2) { $script:linkDone = $null; Stop-LinkServer }; return }
  if ((Get-Date) -gt $script:linkUntil) { Stop-LinkServer; Say "Connecting timed out: choose Connect to Project Check-in again." DarkYellow; return }
  $t = $script:linkTask
  if (-not $t -or -not $t.IsCompleted) { return }
  $ctx = $null
  try { $ctx = $t.Result } catch { Stop-LinkServer; return }
  $ok = $false
  try {
    if ($ctx.Request.HttpMethod -eq "POST" -and $ctx.Request.Url.AbsolutePath -eq "/connect") {
      $body = (New-Object System.IO.StreamReader($ctx.Request.InputStream, [Text.Encoding]::UTF8)).ReadToEnd()
      $form = @{}
      foreach ($pair in $body.Split("&")) { $kv = $pair.Split("=", 2); if ($kv.Count -eq 2) { $form[[Uri]::UnescapeDataString($kv[0].Replace("+", " "))] = [Uri]::UnescapeDataString($kv[1].Replace("+", " ")) } }
      if ($form["state"] -eq $script:linkState -and $form["key"] -match "^pci_[A-Za-z0-9_-]{20,100}$") {
        Set-Setting "key" (ConvertFrom-SecureString (ConvertTo-SecureString $form["key"] -AsPlainText -Force))
        $ok = $true
      }
    }
    $html = if ($ok) { "<!doctype html><meta charset=utf-8><title>Connected</title><body style='font-family:Segoe UI,sans-serif;padding:40px;background:#0c1e36;color:#fff'><h1>Connected</h1><p>Floating Smokey will show your day in a moment. You can close this window.</p><script>setTimeout(function(){window.close()},2500)</script>" } else { "<!doctype html><meta charset=utf-8><title>Not connected</title><body style='font-family:Segoe UI,sans-serif;padding:40px'><h1>Not connected</h1><p>That didn't come from this connect. Choose Connect to Project Check-in from the wake listener's menu again.</p>" }
    $bytes = [Text.Encoding]::UTF8.GetBytes($html)
    $ctx.Response.ContentType = "text/html; charset=utf-8"; $ctx.Response.StatusCode = $(if ($ok) { 200 } else { 400 })
    $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length); $ctx.Response.Close()
  } catch { }
  if ($ok) {
    $script:linkDone = Get-Date
    $script:glanceAt = [datetime]::MinValue
    Say "Connected to Project Check-in: Floating Smokey shows your day." Green
  } else { $script:linkTask = $script:linkServer.GetContextAsync() }
}
# The fallback: paste a key made on the Datalink page.
function Paste-Key {
  Add-Type -AssemblyName Microsoft.VisualBasic
  $key = [Microsoft.VisualBasic.Interaction]::InputBox("Paste a key from Project Check-in: Settings > Datalink > Make a key (name it Wake listener). It's kept encrypted for your Windows account only.", "Connect to Project Check-in", "")
  if (-not $key) { return }
  $key = $key.Trim()
  if ($key -notmatch "^pci_[A-Za-z0-9_-]{20,100}$") { [void][System.Windows.Forms.MessageBox]::Show("That isn't a Project Check-in key: they start with pci_. Make one under Settings > Datalink.", "Connect to Project Check-in"); return }
  Set-Setting "key" (ConvertFrom-SecureString (ConvertTo-SecureString $key -AsPlainText -Force))
  $script:glanceAt = [datetime]::MinValue
  Say "Connected to Project Check-in: the button shows your day." Green
}

# Your day, read every two minutes in the background (the page never waits on it).
$script:glance = $null; $script:glanceAt = [datetime]::MinValue; $script:glanceTask = $null; $script:glanceProblem = ""
function Step-Glance {
  $shown = Get-Shown
  if (-not $shown.Count) { $script:glance = $null; return }
  $t = $script:glanceTask
  if ($t -and $t.IsCompleted) {
    $script:glanceTask = $null
    if ($t.Status -eq "RanToCompletion") { try { $script:glance = $t.Result | ConvertFrom-Json; $script:glanceProblem = "" } catch { $script:glanceProblem = "couldn't read your day" } }
    else {
      $why = $t.Exception.InnerException
      $script:glanceProblem = if ("$why" -match "401") { "the key was refused: connect again" } else { "Project Check-in didn't answer" }
    }
    $t.Dispose()
  }
  if ($script:glanceTask -or ((Get-Date) - $script:glanceAt).TotalSeconds -lt 120) { return }
  $key = Get-Key
  if (-not $key) { $script:glanceProblem = "Click here to show your day"; return }
  $script:glanceAt = Get-Date
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $web = New-Object System.Net.WebClient
  $web.Headers["Authorization"] = "Bearer $key"; $web.Headers["User-Agent"] = "WakeListener"; $web.Encoding = [Text.Encoding]::UTF8
  $script:glanceTask = $web.DownloadStringTaskAsync($GlanceUrl)
}
# SmokeMonitor's open incidents, once a minute while "Show SmokeMonitor alerts" is on (read only, with the same key).
$MonitorUrl = ($Url -replace "/assistant.*$", "") + "/api/teams/messages/intake/monitor"
$script:monitor = $null; $script:monitorProblem = ""; $script:monitorAt = [datetime]::MinValue; $script:monitorTask = $null
function Step-Monitor {
  if ((Get-Setting "monitor-alerts") -ne "yes") { $script:monitor = $null; return }
  $t = $script:monitorTask
  if ($t -and $t.IsCompleted) {
    $script:monitorTask = $null
    if ($t.Status -eq "RanToCompletion") {
      try { $script:monitor = $t.Result | ConvertFrom-Json; $script:monitorProblem = ""; if ($script:monitor.name) { $script:MonitorName = [string]$script:monitor.name } }
      catch { $script:monitor = $null; $script:monitorProblem = "the answer couldn't be read" }
    } else {
      $why = "$($t.Exception.InnerException)"
      $script:monitor = $null
      $script:monitorProblem = if ($why -match "401") { "the key was refused: connect again" } elseif ($why -match "403") { "your account can't see $MonitorName" } elseif ($why -match "404") { "this needs a newer Project Check-in" } else { "Project Check-in didn't answer" }
    }
    $t.Dispose()
  }
  if ($script:monitorTask -or ((Get-Date) - $script:monitorAt).TotalSeconds -lt 60) { return }
  $key = Get-Key
  if (-not $key) { $script:monitorProblem = "connect to Project Check-in first (click the button)"; return }
  $script:monitorAt = Get-Date
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $web = New-Object System.Net.WebClient
  $web.Headers["Authorization"] = "Bearer $key"; $web.Headers["User-Agent"] = "WakeListener"; $web.Encoding = [Text.Encoding]::UTF8
  $script:monitorTask = $web.DownloadStringTaskAsync($MonitorUrl)
}
# The team's meeting spaces, for "Make this a meeting space": read in the background every two minutes (and at once
# when asked), so the menu opens straight away with the last list. 6.22: it used to read while the menu opened, with
# five seconds to answer, and any failure showed only "Couldn't read the spaces just now".
$script:spaceList = @(); $script:spaceProblem = ""; $script:spaceAt = [datetime]::MinValue; $script:spaceTask = $null; $script:spaceWeb = $null; $script:spaceLogged = $null
[Net.ServicePointManager]::DefaultConnectionLimit = [Math]::Max(16, [Net.ServicePointManager]::DefaultConnectionLimit)
function Step-Spaces([bool]$now = $false) {
  try {
    $t = $script:spaceTask
    # A read that hasn't answered in 15 seconds is given up (it would otherwise hold a connection for good).
    if ($t -and -not $t.IsCompleted -and ((Get-Date) - $script:spaceAt).TotalSeconds -ge 15) { try { $script:spaceWeb.CancelAsync() } catch { }; $script:spaceTimedOut = $true }
    if ($t -and $t.IsCompleted) {
      $script:spaceTask = $null
      $ms = [int]((Get-Date) - $script:spaceAt).TotalMilliseconds
      if ($t.Status -eq "RanToCompletion") {
        try {
          $script:spaceList = @(($t.Result | ConvertFrom-Json).spaces | Where-Object { $_ -and $_.id })
          $script:spaceProblem = $(if ($script:spaceList.Count) { "" } else { "Project Check-in has no meeting rooms yet: add one on its Meet page" })
          $names = (@($script:spaceList | ForEach-Object { [string]$_.name }) -join ", ")
          if ($now -or $script:spaceLogged -ne $names) { Say ("Meeting rooms read in $ms ms: " + $(if ($names) { $names } else { "none yet" }) + ".") DarkGray; $script:spaceLogged = $names }
        } catch { $script:spaceProblem = "Project Check-in's answer couldn't be read: try again"; Say ("Couldn't read the meeting rooms: the answer couldn't be read (" + $_.Exception.Message + ").") DarkYellow }
      } else {
        $why = if ($script:spaceTimedOut -or $t.Status -eq "Canceled") { "The operation has timed out" } else { "$($t.Exception.InnerException)" }
        $script:spaceProblem = Get-SpaceProblem $why; $script:spaceLogged = $null
        Say ("Couldn't read the meeting rooms after $ms ms: " + $script:spaceProblem + " (" + ($why -split "`n")[0].Trim() + ").") DarkYellow
      }
      $script:spaceTimedOut = $false
      try { $script:spaceWeb.Dispose() } catch { }; $script:spaceWeb = $null
    }
    if ($script:spaceTask -or (-not $now -and ((Get-Date) - $script:spaceAt).TotalSeconds -lt 120)) { return }
    $key = Get-Key
    if (-not $key) { $script:spaceProblem = "Connect to Project Check-in first"; return }
    $script:spaceAt = Get-Date
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $web = New-Object System.Net.WebClient
    $h = @{}; Set-DeviceHeaders $h
    $web.Headers["Authorization"] = "Bearer $key"; $web.Headers["User-Agent"] = "WakeListener"; $web.Encoding = [Text.Encoding]::UTF8
    foreach ($k in $h.Keys) { $web.Headers[$k] = [string]$h[$k] }
    $script:spaceWeb = $web
    $script:spaceTask = $web.DownloadStringTaskAsync($MeetUrl)
  } catch {
    $script:spaceTask = $null; $script:spaceProblem = "Couldn't reach Project Check-in: check you're online, then try again"
    Say ("Couldn't read the meeting rooms: " + $_.Exception.Message) DarkYellow
  }
}
# Try again: drop a read still waiting and start a fresh one.
function Restart-Spaces {
  if ($script:spaceTask -and -not $script:spaceTask.IsCompleted) { try { $script:spaceWeb.CancelAsync() } catch { } }
  $script:spaceTask = $null; $script:spaceProblem = ""; $script:spaceTimedOut = $false
  Say "Reading the meeting rooms again..." DarkGray
  Step-Spaces $true
}
# A call rings here once: the ring only. It's answered only by a click on Answer (6.18.3: no spoken yes, which heard
# yes in background noise and the ring itself and answered GROZA with nobody there; no answering by itself), and
# otherwise rings until Project Check-in gives up and it's a missed call. Answering opens the meeting in its own app window. A call answered
# in a browser, declined there or given up stops ringing here too (a missed call goes into Smokey's chat).
$Site = $Url -replace "/assistant.*$", ""
$CallsUrl = $Site + "/api/teams/messages/intake/calls"
$MeetUrl = $Site + "/api/teams/messages/intake/meet"
$script:startedHandled = @{}
$script:live = @(); $script:liveUrl = ""; $script:spaceOpenedAt = [datetime]::MinValue
$RingSound = Join-Path $env:WINDIR "Media\Ring05.wav"
$script:ring = $null; $script:ringsHandled = @{}; $script:callsAt = [datetime]::MinValue; $script:callsTask = $null
$script:answerTask = $null; $script:answerOpen = $false; $script:answerUrl = ""; $script:ringer = $null
function Step-Calls {
  $t = $script:callsTask
  if ($t -and $t.IsCompleted) {
    $script:callsTask = $null
    if ($t.Status -eq "RanToCompletion") {
      $list = $null
      try { $list = @(($t.Result | ConvertFrom-Json).ringing) } catch { }
      if ($null -ne $list) {
        if ($script:ring -and -not ($list | Where-Object { $_ -and [string]$_.id -eq [string]$script:ring.id })) {
          Say ("The call from " + $script:ring.from + " stopped ringing.") DarkGray
          Stop-Ring
        }
        if (-not $script:ring -and (Test-TakesCalls (Get-MeetingSpace))) { $new = Get-NewRing $list $script:ringsHandled; if ($new) { Start-Ring $new } }
      }
      # This PC is a meeting space and someone is in it: join, as the room, with camera and mic on.
      $sp = $null
      try { $sp = ($t.Result | ConvertFrom-Json).space } catch { }
      if (Test-SpaceJoin $sp ([bool]$script:ring -or [bool]$script:inMeeting) $script:spaceOpenedAt (Get-Date)) {
        $script:spaceOpenedAt = Get-Date
        Say ("Someone is in " + [string]$sp.name + ": this PC is joining.") Green
        Open-Meeting ([string]$sp.url) $false $true
      }
      # Team meetings on now, for the "Meeting on" strip and the larger view.
      try { $script:live = @(($t.Result | ConvertFrom-Json).live) } catch { }
      # A meeting Smokey started for him ("call Peyton" by voice or in chat): it opens here, once.
      $started = $null
      try { $started = @(($t.Result | ConvertFrom-Json).started) } catch { }
      $m = if ($started -and -not $script:ring -and -not $script:inMeeting) { Get-NewStarted $started $script:startedHandled } else { $null }
      if ($m) {
        $script:startedHandled[[string]$m.id] = $true
        Say ("Smokey started your call" + $(if ($m.ringing) { " with " + $m.ringing } else { "" }) + ": opening the meeting.") Green
        Open-Meeting ([string]$m.url)
        Send-Opened ([string]$m.id)
      }
    }
    $t.Dispose()
  }
  $a = $script:answerTask
  if ($a -and $a.IsCompleted) {
    $script:answerTask = $null
    if ($script:answerOpen) {
      $u = $script:answerUrl
      if ($a.Status -eq "RanToCompletion") { try { $r = $a.Result | ConvertFrom-Json; if ($r.url) { $u = [string]$r.url } } catch { } }
      else { Say "Project Check-in didn't take the answer: opening the meeting anyway." DarkYellow }
      # Answered by itself: straight in with camera and mic on (the ring's own address joins at once).
      if ($script:answerAuto) { $u = $script:answerUrl }
      Open-Meeting $u ([bool]$script:answerAuto)
    }
    $a.Dispose()
  }
  if ($script:callsTask -or ((Get-Date) - $script:callsAt).TotalSeconds -lt 4) { return }
  $key = Get-Key
  if (-not $key) { return }
  $script:callsAt = Get-Date
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $web = New-Object System.Net.WebClient
  $web.Headers["Authorization"] = "Bearer $key"; $web.Headers["User-Agent"] = "WakeListener"; $web.Encoding = [Text.Encoding]::UTF8
  try { Set-DeviceHeaders $web.Headers } catch { }
  $script:callsTask = $web.DownloadStringTaskAsync($CallsUrl)
}
function Start-Ring($r) {
  $script:ring = $r; $script:ringProblemSaid = $false; $script:ringsHandled[[string]$r.id] = $true
  Say ("Call from " + $r.from + ": " + $r.title + ". Answer or Decline on the button; unanswered, it becomes a missed call.") Cyan
  if (-not $script:ringer) { $script:ringer = New-Object WakeUi.Ringer }
  # Only the ring: no question and no listening (an empty question never listens), and never answered by itself.
  $script:autoAt = $null
  try { $script:ringer.Start((Get-RingPrompt), $RingSound) } catch { Say ("Couldn't ring: " + (Why $_)) DarkYellow }
}
function Stop-Ring {
  if ($script:ringer) { try { $script:ringer.Stop() } catch { } }
  $script:ring = $null; $script:autoAt = $null
}
function Send-RingAnswer([bool]$yes, [bool]$auto = $false) {
  $r = $script:ring
  if (-not $r) { return }
  Stop-Ring
  $script:answerOpen = $yes; $script:answerUrl = [string]$r.url; $script:answerAuto = $auto
  Say $(if ($yes) { "Answering " + $r.from + ": the meeting opens in a moment." } else { "Declined the call from " + $r.from + "." }) $(if ($yes) { "Green" } else { "Gray" })
  $key = Get-Key
  if (-not $key) { if ($yes) { Open-Meeting $script:answerUrl $auto }; return }
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $web = New-Object System.Net.WebClient
  $web.Headers["Authorization"] = "Bearer $key"; $web.Headers["User-Agent"] = "WakeListener"; $web.Headers["Content-Type"] = "application/json"; $web.Encoding = [Text.Encoding]::UTF8
  $body = @{ id = [string]$r.id; answer = $yes } | ConvertTo-Json -Compress
  $script:answerTask = $web.UploadStringTaskAsync($CallsUrl, "POST", $body)
}
# Tells Project Check-in a meeting Smokey started has opened here, so it isn't offered again.
function Send-Opened([string]$id) {
  $key = Get-Key
  if (-not $key -or $env:WAKE_LISTENER_FAKE_MIC) { return }
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $web = New-Object System.Net.WebClient
  $web.Headers["Authorization"] = "Bearer $key"; $web.Headers["User-Agent"] = "WakeListener"; $web.Headers["Content-Type"] = "application/json"; $web.Encoding = [Text.Encoding]::UTF8
  $body = @{ id = $id; opened = $true } | ConvertTo-Json -Compress
  try { [void]$web.UploadStringTaskAsync($CallsUrl, "POST", $body) } catch { }
}
# The camera button: pick teammates (or New meeting), then Project Check-in starts the meeting, rings them,
# and it opens here in the meeting window. Nobody is rung without the picker's Call.
function Start-VideoCall {
  $key = Get-Key
  if (-not $key) { Say "Connect to Project Check-in first, then start a video call." DarkYellow; $script:connectRequested = $true; return }
  $headers = @{ Authorization = "Bearer $key"; "User-Agent" = "WakeListener" }
  Set-DeviceHeaders $headers
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  try { $list = Invoke-RestMethod -Uri $MeetUrl -Headers $headers -TimeoutSec 10 }
  catch { Say ("Couldn't get your teammates from Project Check-in (" + (Why $_) + "). Try again in a moment.") DarkYellow; return }
  # Meeting rooms (join the room's call), people, then people's own PCs, each group under its heading.
  $rows = Get-PickRows $list
  $pick = Get-PickResult ([WakeUi.CallPicker]::Pick($rows.names, $rows.ids, $pill.Left, $pill.Top + $pill.Height + 8))
  if ($pick.kind -eq "cancel") { return }
  $send = @{ with = @($pick.ids); devices = @($pick.devices) }
  if ($pick.room) { $send.room = $pick.room }
  $body = $send | ConvertTo-Json -Compress
  try { $r = Invoke-RestMethod -Uri $MeetUrl -Method Post -Headers $headers -ContentType "application/json" -Body $body -TimeoutSec 15 }
  catch { Say ("The call didn't start (" + (Why $_) + "). Nobody was rung; try again.") DarkYellow; return }
  Say (Get-StartedWords $r) Green
  Open-Meeting ([string]$r.url)
}
# Hang up: the meeting's window closes, which leaves the meeting (the others carry on).
function Stop-Meeting {
  $w = [WakeListenerWindows.Browser]::Find($AssistantTitle)
  if ($w -ne [IntPtr]::Zero -and ([WakeListenerWindows.Browser]::TitleOf($w) -like "*· Meeting")) {
    [void][WakeListenerWindows.Browser]::Close($w); Say "Hung up: the meeting window closed." Gray
  } else { Say "No meeting window to hang up." DarkGray }
}
# The meeting, in its own app window (larger than Smokey's phone-sized one). Its title starts "On a call · Assistant",
# so the listener treats it as a call: the phrase is ignored and the button shows In a meeting.
# A to-do, the To-do page or the calendar from the larger view (6.23): a Project Check-in page opens the way the
# listener opens Project Check-in (its own app window with edge-app or chrome-app, else the browser); a meeting's
# Outlook link opens in the browser.
function Open-Item([string]$u) {
  if ($env:WAKE_LISTENER_FAKE_MIC) { Write-Host "(test run: would open $u)"; Write-Check ("opened (test run): " + $u); return }
  $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  $chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($u.StartsWith($Site + "/") -and $Browser -eq "edge-app" -and $edge) { Start-Process $edge "--app=$u" }
  elseif ($u.StartsWith($Site + "/") -and $Browser -eq "chrome-app" -and $chrome) { Start-Process $chrome "--app=$u" }
  else { Start-Process $u }
  Say ("Opened " + $(if ($u.StartsWith($Site + "/")) { $u.Substring($Site.Length) } else { "the meeting in Outlook" }) + ".") DarkGray
}
function Open-Meeting([string]$u, [bool]$auto = $false, [bool]$space = $false) {
  if (-not (Test-MeetingUrl $u $Site)) { Say "That call's meeting link didn't look right, so it wasn't opened." DarkYellow; return }
  $u = Add-MeetingDevice $u (Get-DeviceName) $auto
  if ($env:WAKE_LISTENER_FAKE_MIC) { Write-Host "(test run: the meeting would open now)"; return }
  $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  $chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
  # A meeting room's window opens maximized (not full screen); the listener keeps it so (Update-SpaceWindow), as Edge may ignore the
  # flag when it's already running.
  $size = if ($space) { "--start-maximized" } else { "--window-size=1200,800" }
  if ($Browser -eq "edge-app" -and $edge) { Start-Process $edge @("--app=$u", $size) }
  elseif ($Browser -eq "chrome-app" -and $chrome) { Start-Process $chrome @("--app=$u", $size) }
  else { Start-Process $u }
}
# A meeting-room PC's meeting window: maximized with its title bar and the taskbar showing, not full screen (6.24.0), and above
# other windows. Smaller window in the meeting ("· Windowed" in its title) restores it and lets it go behind, until Fill the screen.
$script:spaceWin = [IntPtr]::Zero; $script:spaceTries = 0; $script:spaceNextTry = [datetime]::MinValue; $script:spaceWindowed = $false; $script:spaceOnTop = $false; $script:spaceRestored = $false
function Update-SpaceWindow([IntPtr]$w, [string]$title) {
  if ($w -eq [IntPtr]::Zero) { $script:spaceWin = [IntPtr]::Zero; return }
  if ($w -ne $script:spaceWin) { $script:spaceWin = $w; $script:spaceTries = 0; $script:spaceNextTry = (Get-Date).AddSeconds(2); $script:spaceWindowed = $false; $script:spaceOnTop = $false; $script:spaceRestored = $false }
  $screen = try { $b = [System.Windows.Forms.Screen]::FromHandle($w).Bounds; "$($b.X),$($b.Y),$($b.Width),$($b.Height)" } catch { "" }
  $full = Test-FillsScreen ([WakeListenerWindows.Browser]::Bounds($w)) $screen
  $windowed = Test-WindowedTitle $title
  if ($windowed -and -not $script:spaceWindowed) { $script:spaceWindowed = $true; $script:spaceRestored = $false; [WakeListenerWindows.Browser]::OnTop($w, $false); $script:spaceOnTop = $false }
  if (-not $windowed -and $script:spaceWindowed) { $script:spaceWindowed = $false; $script:spaceTries = 0; $script:spaceNextTry = Get-Date }
  if (-not $windowed -and -not $script:spaceOnTop) { [WakeListenerWindows.Browser]::OnTop($w, $true); $script:spaceOnTop = $true }
  if ((Get-Date) -lt $script:spaceNextTry) { return }
  $step = Get-RoomWindowStep $full ([WakeListenerWindows.Browser]::Maximized($w)) $windowed $script:spaceRestored $script:spaceTries
  if ($step -eq "none") { return }
  $script:spaceNextTry = (Get-Date).AddSeconds(3)
  if (-not $windowed) { $script:spaceTries++ }
  switch ($step) {
    "leave-full" { if ([WakeListenerWindows.Browser]::FullScreenKey($w)) { Say "The meeting room's window is leaving full screen." Gray } }
    "maximize" { [WakeListenerWindows.Browser]::Maximize($w); Say "The meeting room's window is maximized." Gray }
    "restore" { [WakeListenerWindows.Browser]::Restore($w); $script:spaceRestored = $true; Say "The meeting room's window is smaller now." Gray }
  }
}
function Get-GlanceLine {
  $shown = Get-Shown
  if (-not $script:glance) { return $(if ($shown.Count) { $script:glanceProblem } else { "" }) }
  $g = $script:glance; $parts = @()
  $h = Get-HighWord $g.high; if ($h) { $parts += $h }
  if ($shown -contains "due") { $parts += $(if ($g.dueToday) { "$($g.dueToday) due today" + $(if ($g.overdue) { " ($($g.overdue) late)" } else { "" }) } else { "Nothing due today" }) }
  if ($shown -contains "kitchen") { $parts += "Kitchen $($g.kitchen)" }
  if ($shown -contains "next") { $m = Get-MeetingWord $g.meetings $g.nextMeeting (Get-Date); if ($m) { $parts += $m } }
  if ($shown -contains "last") { if ($g.lastTalk) { $parts += ("Last talk " + ([datetime]$g.lastTalk.at).ToString("ddd h:mm tt")) } }
  return ($parts -join " · ")
}

# The larger view: each chosen item under its own heading, in full.
function Get-GlanceDetails {
  $shown = Get-Shown
  if (-not $script:glance) {
    $why = if ($script:glanceProblem) { $script:glanceProblem } else { "Reading your day..." }
    return "#Your day`n" + $why
  }
  $g = $script:glance; $out = @(Get-HighLines $g.high $Site)
  if ($shown -contains "due") {
    $out += "#Due today (" + $g.dueToday + $(if ($g.overdue) { ", $($g.overdue) late" } else { "" }) + ")"
    if ($g.today -and @($g.today).Count) { foreach ($t in @($g.today)) { $out += (Get-TodoLine $t $Site) } } else { $out += "Nothing due today." }
    if ($g.dueToday -gt @($g.today).Count) { $more = Get-RowLink $Site ([string]$g.todayPath); $out += ("...and " + ($g.dueToday - @($g.today).Count) + " more" + $(if ($more) { "`t`t" + $more } else { "" })) }
  }
  if ($shown -contains "kitchen") {
    $out += "#Kitchen ($($g.kitchen))"
    if ($g.kitchenOrders -and @($g.kitchenOrders).Count) { $out += @($g.kitchenOrders) } else { $out += "No orders waiting." }
  }
  if ($shown -contains "next") {
    $out += Get-MeetingLines $g.meetings $g.nextMeeting (Get-Date) $Site
  }
  if ($shown -contains "last") {
    $out += "#Last talk with Smokey"
    $out += $(if ($g.lastTalk) { ([datetime]$g.lastTalk.at).ToString("ddd h:mm tt") + $(if ($g.lastTalk.summary) { ": " + $g.lastTalk.summary } else { "" }) } else { "None yet." })
  }
  if (-not $out.Count) { return "#Your day`nChoose what to show: right-click > Show on the button." }
  return ($out | ForEach-Object { ($_ -replace "[\r\n]+", " ") }) -join "`n"
}

# Puts the current state on the button.
function Update-Pill {
  if ((Get-MicStep $script:muted ([bool]$script:assistantOpen)) -eq "unmute") { Unmute-Mics "The call ended: microphone unmuted." }
  $state, $word = if ($script:ring) { "ringing", (Get-RingWord $script:ring) }
    elseif ($script:updateState -eq "updating") { "updating", ("Updating to " + $script:update.Version + "...") }
    elseif ($script:stopState) { "connecting", "Stopping..." }
    elseif ($script:assistantOpen -and $script:muted) { "muted", "Muted" }
    elseif ($script:setupNeeded) { "setup", "Setting up" }
    elseif ($script:assistantOpen -and $script:inMeeting) { "meeting", "In a meeting" }
    elseif ($script:assistantOpen -and $script:onCall) { "open", "On a call" }
    elseif ($script:assistantOpen) { "connecting", "Connecting" }
    elseif ($script:meetingPause) { "paused", "Off during meeting" }
    elseif ($script:paused) { "paused", "Paused" }
    elseif (-not $script:micFound) { "problem", "No microphone" }   # Windows has no default recording device
    elseif ($script:lastStartError -and -not $script:micName) { "problem", "Engine stopped" }   # a mic, but listen.py failed
    elseif (-not $script:micName -or -not $script:ears) { "setup", "Starting" }
    else { "listening", "Sleeping" }
  $action = if ($state -eq "meeting") { "Hang up" } elseif ($script:setupNeeded -or $state -in @("updating", "ringing") -or $script:stopState) { "" } elseif ($script:assistantOpen) { "Stop" } else { "Start" }
  $lvl = if ($state -eq "listening") { [int]([Math]::Round([Math]::Min(100, [Math]::Max(0, $script:level)) / 10) * 10) } else { -1 }
  # The notice strip: an update first (it needs him), else an open SmokeMonitor incident.
  if ($script:updateState -eq "updated" -and (Get-Date) -gt $script:updatedUntil) { $script:updateState = $null }
  $to = if ($script:update) { [string]$script:update.Version } else { "" }
  $note = Get-UpdateNotice $script:updateState $to $Version $script:updateWhy ([bool]$script:assistantOpen)
  $alerts = if ((Get-Setting "monitor-alerts") -eq "yes") { Get-AlertView $script:monitor $script:monitorProblem $MonitorName (Get-Date) $Site } else { $null }
  $liveView = Get-LiveView $script:live ([bool]$script:ring -or [bool]($script:assistantOpen -and $script:inMeeting))
  $script:liveUrl = ""
  if (-not $note[0] -and $liveView.Notice) { $note = @($liveView.Notice, $liveView.Kind); $script:liveUrl = $liveView.Url }
  if (-not $note[0] -and $alerts) { $note = @($alerts.Notice, $alerts.Kind) }
  $details = Get-GlanceDetails
  if ($liveView.Lines.Count) { $details = ($liveView.Lines -join "`n") + "`n" + $details }
  if ($alerts) { $details = $details + "`n" + ($alerts.Lines -join "`n") }
  # Shown, the small chip (hidden during a call), or hidden.
  $view = Get-PillView $script:pillHidden ([bool]$script:assistantOpen) ([bool]$script:ring)
  $pill.SetRing($(if ($script:ring) { [string]$script:ring.from } else { "" }))
  $pill.SetVideo((Test-VideoShown ([bool]$script:ring) ([bool]($script:assistantOpen -and $script:inMeeting))))
  if ($view -eq "hidden") { if ($pill.Visible) { $pill.Hide() } }
  else {
    $pill.SetCall([bool]$script:assistantOpen, [bool]$script:muted, ($view -eq "mini"))
    if (-not $pill.Visible) { $pill.Show(); $pill.Render() }
  }
  if ($pill.Visible) { $pill.SetNotice($note[0], $note[1]); $pill.Display($word, $script:pillColors[$state], (Get-GlanceLine), $action, $lvl, $details, $script:pillShapes[$state]) }
}
# What was done with it.
# A self-check of the running tray app (6.22.2): WAKE_LISTENER_SELFCHECK=<file> (with WAKE_LISTENER_FAKE_MIC) runs the
# real listener for about 40 seconds, opens its menus and panel the way a person would, writes what Windows would show
# (the menus' own items, read back from Windows) to <file>, and quits. Nothing is rung, opened or sent.
Add-Type -Namespace WakeListenerCheck -Name Menus -MemberDefinition @'
[DllImport("user32.dll")] public static extern int GetMenuItemCount(IntPtr menu);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetMenuString(IntPtr menu, uint item, System.Text.StringBuilder text, int max, uint flags);
[DllImport("user32.dll")] public static extern uint GetMenuState(IntPtr menu, uint item, uint flags);
[DllImport("user32.dll")] public static extern IntPtr GetSubMenu(IntPtr menu, int pos);
public static string Read(IntPtr menu) {
  var parts = new System.Collections.Generic.List<string>();
  int n = GetMenuItemCount(menu);
  for (uint i = 0; i < n; i++) {
    var sb = new System.Text.StringBuilder(256); GetMenuString(menu, i, sb, 256, 0x400);
    uint st = GetMenuState(menu, i, 0x400);
    parts.Add(((st & 0x8) != 0 ? "[x] " : "") + sb.ToString() + ((st & 0x3) != 0 ? " (greyed)" : ""));
  }
  return string.Join(" | ", parts.ToArray());
}
'@
$script:checkFile = $env:WAKE_LISTENER_SELFCHECK; $script:checkStart = Get-Date; $script:checkDone = @{}
function Write-Check([string]$line) { if ($script:checkFile) { Add-Content -Path $script:checkFile -Value ((Get-Date -Format "HH:mm:ss") + "  " + $line) -Encoding UTF8 } }
# Opens a submenu the way Windows does when the pointer reaches it (its Popup), so whatever the menu does then runs.
function Invoke-MenuPopup($item) { $m = $item.GetType().GetMethod("OnPopup", [Reflection.BindingFlags]"NonPublic,Instance"); [void]$m.Invoke($item, @([EventArgs]::Empty)) }
# What Windows shows for a submenu: the one its parent menu points at (taken before it's opened, as Windows does).
function Read-Shown($item) { $h = [WakeListenerCheck.Menus]::GetSubMenu($script:tray.ContextMenu.Handle, $item.Index); return [WakeListenerCheck.Menus]::Read($h) }
function Read-Opened($item) { $h = [WakeListenerCheck.Menus]::GetSubMenu($script:tray.ContextMenu.Handle, $item.Index); Invoke-MenuPopup $item; return [WakeListenerCheck.Menus]::Read($h) }
function Step-SelfCheck {
  if (-not $script:checkFile -or -not $env:WAKE_LISTENER_FAKE_MIC) { return }
  $t = ((Get-Date) - $script:checkStart).TotalSeconds
  $at = { param($sec, $name) if ($t -ge $sec -and -not $script:checkDone[$name]) { $script:checkDone[$name] = $true; return $true }; return $false }
  if (& $at 1 "rooms-1") { Write-Check ("rooms, opened at start: " + (Read-Opened $spaceItem)) }
  if (& $at 10 "rooms-2") { Write-Check ("rooms, opened after 10 s: " + (Read-Opened $spaceItem)) }
  if (& $at 11 "retry") {
    $retry = @($spaceItem.MenuItems | Where-Object { $_.Text -eq "Try again" }) | Select-Object -First 1
    if ($retry) { $retry.PerformClick(); Write-Check "rooms: clicked Try again" } else { Write-Check "rooms: no Try again (the list is there)"; Restart-Spaces }
  }
  if (& $at 18 "rooms-3") { Write-Check ("rooms, opened after Try again: " + (Read-Opened $spaceItem)) }
  if (& $at 19 "appearance") {
    foreach ($a in @("light", "dark", "system")) { Set-Appearance $a; Write-Check ("appearance " + $a + ": Ltg.Current is " + $(if ([WakeUi.Ltg]::Current() -eq [WakeUi.Ltg]::Light) { "Light" } else { "Dark" }) + "; menu " + (Read-Shown $appearanceItem)) }
  }
  if (& $at 20 "glance") { Write-Check ("panel: " + ((Get-GlanceDetails) -replace "`t", " -> " -replace "`n", " || ")) }
  if (& $at 21 "picker") {
    try { $h = @{ Authorization = "Bearer $(Get-Key)"; "User-Agent" = "WakeListener" }; Set-DeviceHeaders $h; $rows = Get-PickRows (Invoke-RestMethod -Uri $MeetUrl -Headers $h -TimeoutSec 15); Write-Check ("picker rows: " + (($rows.names | ForEach-Object { $_ -replace "`t", " / " }) -join " | ")) }
    catch { Write-Check ("picker: couldn't read (" + $_.Exception.Message + ")") }
  }
  if (& $at 21 "alerts") {
    $v = Get-AlertView $script:monitor $script:monitorProblem $MonitorName (Get-Date) $Site
    Write-Check ("smokemonitor: " + (($v.Lines | ForEach-Object { $_ -replace "`t", " -> " }) -join " || "))
    $f = $pill.GetType().GetField("rowLinks", [Reflection.BindingFlags]"NonPublic,Instance"); $rl = $f.GetValue($pill)
    Write-Check ("panel: " + $rl.Count + " clickable rows drawn (expanded " + $pill.Expanded + ")")
    if ($rl.Count) { try {
      $r0 = $rl[0].Key; $pt = New-Object System.Drawing.Point(($r0.X + 20), ($r0.Y + [int]($r0.Height / 2)))
      $pill.GetType().GetMethod("OnMouseMove", [Reflection.BindingFlags]"NonPublic,Instance").Invoke($pill, [object[]]@(([System.Windows.Forms.MouseEventArgs]::new([System.Windows.Forms.MouseButtons]::None, 0, $pt.X, $pt.Y, 0)).psobject.BaseObject))
      Write-Check ("panel: pointer over the first row: cursor " + $(if ($pill.Cursor -eq [System.Windows.Forms.Cursors]::Hand) { "Hand" } else { [string]$pill.Cursor }) + ", lit " + ($pill.GetType().GetField("hover", [Reflection.BindingFlags]"NonPublic,Instance").GetValue($pill) -eq $r0))
    } catch { Write-Check ("panel: hover check failed: " + $_.Exception.InnerException.Message + " " + $_.Exception.Message) } }
  }
  if (& $at 22 "click") {
    $first = @(@((Get-GlanceDetails) -split "`n") + @((Get-AlertView $script:monitor $script:monitorProblem $MonitorName (Get-Date) $Site).Lines) | Where-Object { $_ -match "`t[^`t]*`t(https://\S+)$" } | ForEach-Object { $Matches[1] })
    if ($first.Count) { foreach ($u in $first) { $pill.Clicks.Enqueue("item|" + $u) }; Write-Check ("panel: clicked " + $first.Count + " rows: " + ($first -join " , ")) } else { Write-Check "panel: no clickable rows" }
  }
  if (& $at 40 "quit") { Write-Check "done"; $script:quit = $true }
}
function Step-Pill {
  Step-SelfCheck
  Step-Glance
  Step-Monitor
  Step-Spaces
  if (Get-Command Sync-SpaceMenu -ErrorAction SilentlyContinue) { Sync-SpaceMenu }
  Step-Calls
  $click = $null
  while ($pill.Clicks.TryDequeue([ref]$click)) {
    switch -Wildcard ($click) {
      "start" { $script:openRequested = $true }
      "stop" { $script:stopRequested = $true }
      "mute" { Switch-Mute }
      "answer" { Send-RingAnswer $true }
      "decline" { Send-RingAnswer $false }
      "video" { Start-VideoCall }
      "hangup" { Stop-Meeting }
      "hide" { Set-PillShown $false }
      "restore" { Set-PillShown $true }
      "front" {
        if (Test-AssistantOpen) {
          $w = [WakeListenerWindows.Browser]::Find($AssistantTitle)
          if ([WakeListenerWindows.Browser]::Visible($w)) { $script:assistantWindow = $w; [WakeListenerWindows.Browser]::Hide($w); $script:keepShown = $false }
          else { [void](Show-Assistant); $script:keepShown = $true }
        } elseif (-not (Get-Key)) { $script:connectRequested = $true }
      }
      "activity" { Set-WindowShown $true }
      "menu" { $script:tray.ContextMenu.Show($pill, $pill.PointToClient([System.Windows.Forms.Cursor]::Position)) }
      "moved|*" { Set-Setting "button" $click.Substring(6) }
      "open|*" { $u = $click.Substring(5); if ($u -match '^https://\S+$') { Start-Process $u } }
      "item|*" { $u = $click.Substring(5); if ($u -and $u -eq (Get-RowLink $Site ($u.Substring([Math]::Min($u.Length, $Site.Length))) $u)) { Open-Item $u } }
      "expanded|*" { Set-Setting "expanded" $click.Substring(9); $script:glanceAt = [datetime]::MinValue }
      "notice" {
        if ($script:updateState -in @("available", "failed")) { $script:updateNow = $true }
        elseif ($script:liveUrl) { Say "Joining the meeting that's on." Green; Open-Meeting $script:liveUrl; $script:liveUrl = "" }
      }
    }
  }
  if ($script:connectRequested) { $script:connectRequested = $false; Connect-App }
  if ($script:pasteRequested) { $script:pasteRequested = $false; Paste-Key }
  Step-Link
  Step-Track
  Step-Phone
  Step-Hide
  Step-Stop
  Update-Pill
}
# Smokey's window hides itself a few seconds after it opens (once the voice has
# started), so only Floating Smokey shows; he keeps talking. Click the button to
# show it again. "Show Smokey's window" on the menu turns the hiding off.
$script:openedAt = $null; $script:keepShown = $false
$script:ourWindow = [IntPtr]::Zero; $script:trackUntil = [datetime]::MinValue
# The window the listener just opened (an app window: closing it closes nothing else). Found by its title within a minute.
function Step-Track {
  if ($script:ourWindow -ne [IntPtr]::Zero -or (Get-Date) -gt $script:trackUntil) { return }
  $w = [WakeListenerWindows.Browser]::Find($AssistantTitle)
  if ($w -ne [IntPtr]::Zero) { $script:ourWindow = $w }
}
# Smokey's phone-sized window (the Ask chat, compact): placed where it was left (or at the right, above the floating
# button), kept on top of other windows unless unpinned ("Keep Smokey's window on top"), its place and size remembered.
# Its title bar's buttons: maximise = the full app (the sidebar comes back; the call goes on), restore = phone-sized again,
# minimise = back to just the floating button (the call goes on; click the button or its window button to bring it back).
$script:phonePlaced = $false; $script:phoneTop = $null; $script:phoneSavedAt = [datetime]::MinValue; $script:phoneLast = ""
function Step-Phone {
  $w = $script:ourWindow
  if ($Browser -notlike "*-app" -or $w -eq [IntPtr]::Zero -or -not [WakeListenerWindows.Browser]::Alive($w, $AssistantTitle)) { $script:phonePlaced = $false; $script:phoneTop = $null; return }
  if (-not $script:phonePlaced) {
    $script:phonePlaced = $true
    $area = [System.Windows.Forms.Screen]::FromPoint($pill.Location).WorkingArea
    $g = $pill.CreateGraphics(); $scale = $g.DpiX / 96; $g.Dispose()
    $b = Get-PhoneBounds (Get-Setting "phone-window") $area $scale $(if ($pill.Visible) { $pill.Top } else { 0 })
    [WakeListenerWindows.Browser]::Place($w, $b[0], $b[1], $b[2], $b[3])
    $script:phoneLast = $b -join ","
  }
  $big = [WakeListenerWindows.Browser]::Maximized($w)
  if ([WakeListenerWindows.Browser]::Minimized($w) -and [WakeListenerWindows.Browser]::Visible($w)) {
    $script:assistantWindow = $w
    [WakeListenerWindows.Browser]::Hide($w); $script:keepShown = $false
    Say "Smokey's window is tucked away: the call goes on. Click the floating button to bring it back." DarkGray
    return
  }
  $top = (-not $big) -and ((Get-Setting "window-on-top") -ne "no")
  if ($top -ne $script:phoneTop) { [WakeListenerWindows.Browser]::OnTop($w, $top); $script:phoneTop = $top }
  # Moved or resized by hand: remembered (not while maximised), at most every 2 seconds.
  if (-not $big -and [WakeListenerWindows.Browser]::Visible($w) -and ((Get-Date) - $script:phoneSavedAt).TotalSeconds -ge 2) {
    $now = [WakeListenerWindows.Browser]::Bounds($w)
    if ($now -and $now -ne $script:phoneLast) { $script:phoneLast = $now; $script:phoneSavedAt = Get-Date; Set-Setting "phone-window" $now }
  }
}
function Step-Hide {
  if (-not $script:openedAt) { return }
  if ((Get-Setting "hide-window") -ne "yes" -or $script:keepShown) { $script:openedAt = $null; return }
  if (((Get-Date) - $script:openedAt).TotalSeconds -lt 6) { return }
  $w = [WakeListenerWindows.Browser]::Find($AssistantTitle)
  if ($w -ne [IntPtr]::Zero) {
    $script:assistantWindow = $w
    [WakeListenerWindows.Browser]::Hide($w)
    $script:openedAt = $null
    Say "Smokey's window is hidden while he talks: click Floating Smokey to show it." DarkGray
  } elseif (((Get-Date) - $script:openedAt).TotalSeconds -gt 60) { $script:openedAt = $null }
}
$hideItem = New-Object System.Windows.Forms.MenuItem("Hide Smokey's window while he talks (just the floating button)")
$topItem = New-Object System.Windows.Forms.MenuItem("Keep Smokey's window on top")
$topItem.Checked = ((Get-Setting "window-on-top") -ne "no")
$topItem.add_Click({ $this.Checked = -not $this.Checked; Set-Setting "window-on-top" $(if ($this.Checked) { "yes" } else { "no" }); $script:phoneTop = $null })
$hideItem.Checked = ((Get-Setting "hide-window") -eq "yes")
$hideItem.add_Click({ $this.Checked = -not $this.Checked; Set-Setting "hide-window" $(if ($this.Checked) { "yes" } else { "no" }) })

# Stop: the listener tells Project Check-in (with its key) to end this person's call. The open page asks once a second,
# so within a second or two it ends the call exactly as End discussion does: Smokey stops, the session ends, the
# conversation is saved, the microphone is let go and the window closes. Nothing depends on the window having focus
# or being shown. If it's still open 4 seconds later, the listener closes its own window (as its X would) and the app
# saves the call from ElevenLabs instead. A window the listener didn't open is never closed.
$StopUrl = ($Url -replace "/assistant.*$", "") + "/api/teams/messages/intake/stop"
$script:stopState = $null; $script:stopAt = [datetime]::MinValue; $script:stopTask = $null
function Stop-Assistant {
  if (-not (Test-AssistantOpen) -or $script:stopState) { return }
  $script:stopState = "asked"; $script:stopAt = Get-Date
  Say "Stopping the conversation (the floating button)." Cyan
  $key = Get-Key
  if ($key) {
    try {
      [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
      $web = New-Object System.Net.WebClient
      $web.Headers["Authorization"] = "Bearer $key"; $web.Headers["User-Agent"] = "WakeListener"; $web.Headers["Content-Type"] = "application/json"
      $script:stopTask = $web.UploadStringTaskAsync($StopUrl, "POST", "{}")
    } catch { Say ("Couldn't reach Project Check-in to stop it: " + (Why $_)) Yellow }
  } else {
    # Not connected to Project Check-in: the page's own Escape, if the window will take it; the close below backs it up.
    if (Show-Assistant) { Start-Sleep -Milliseconds 250; [System.Windows.Forms.SendKeys]::SendWait("{ESC}") }
  }
  Update-Pill
}
function Step-Stop {
  $t = $script:stopTask
  if ($t -and $t.IsCompleted) {
    $script:stopTask = $null
    if ($t.Status -ne "RanToCompletion") { Say ("Project Check-in didn't take the stop (" + $(if ("$($t.Exception.InnerException)" -match "401") { "the key was refused" } else { "no answer" }) + "): closing the window instead.") Yellow; $script:stopAt = (Get-Date).AddSeconds(-4) }
    $t.Dispose()
  }
  if (-not $script:stopState) { return }
  $ours = $script:ourWindow -ne [IntPtr]::Zero -and [WakeListenerWindows.Browser]::Alive($script:ourWindow, $AssistantTitle)
  switch (Get-StopStep $script:stopState ((Get-Date) - $script:stopAt).TotalSeconds (Test-AssistantOpen) $ours) {
    "done" { $script:stopState = $null; Say "Stopped: the conversation ended and was saved." Green }
    "close" {
      [void][WakeListenerWindows.Browser]::Close($script:ourWindow)
      $script:stopState = "closing"
      Say "The page didn't end it in time: closing Smokey's window (the conversation is still saved)." Yellow
    }
    "give-up" { $script:stopState = $null; Say "Couldn't end the conversation from here: use End discussion in Smokey's window." Yellow; [void](Show-Assistant) }
  }
}
# Hide (the x on the button, or the menu): hidden until you bring it back from the tray icon (a click, or "Show
# floating button"). While a call is on, a small Smokey chip stays instead (click it to show the button), so there's
# always a way to see the call, mute or stop it.
$script:pillHidden = $false; $script:hideTold = $false
function Set-PillShown([bool]$show) {
  $script:pillHidden = -not $show
  $script:pillItem.Text = if ($show) { "Hide floating button" } else { "Show floating button" }
  Set-Setting "button-shown" $(if ($show) { "yes" } else { "no" })
  if (-not $show -and -not $script:hideTold) {
    $script:hideTold = $true
    $script:tray.ShowBalloonTip(6000, "Smokey", "The floating button is hidden. Click the tray icon to bring it back.", [System.Windows.Forms.ToolTipIcon]::Info)
  }
  Update-Pill
}
$script:pillItem = New-Object System.Windows.Forms.MenuItem("Hide floating button")
$script:pillItem.add_Click({ Set-PillShown $script:pillHidden })
$script:tray.add_MouseClick({ if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left -and $script:pillHidden) { Set-PillShown $true } })
$script:tray.ContextMenu.MenuItems.Add(1, $script:pillItem) | Out-Null
$script:tray.ContextMenu.MenuItems.Add(3, $showItem2) | Out-Null
$script:tray.ContextMenu.MenuItems.Add(4, $hideItem) | Out-Null
$script:tray.ContextMenu.MenuItems.Add(5, $topItem) | Out-Null
if ((Get-Setting "button-shown") -ne "no") { $pill.Show() } else { $script:pillHidden = $true; $script:pillItem.Text = "Show floating button" }

# ---- Setting up the engine (first run, or after an update) ------------------
# A Python of our own (a virtual environment in $EngineFolder) with the engine's
# packages, and its model. Python itself comes from python.org through winget
# when the PC has none.
function Find-Python {
  foreach ($v in @("3.13", "3.12", "3.14", "3.11")) {
    try { $out = & py "-$v" -c "import sys; print(sys.executable)" 2>$null; if ($LASTEXITCODE -eq 0 -and $out) { return ($out | Select-Object -Last 1).Trim() } } catch { }
  }
  foreach ($c in @("python", "python3")) {
    $cmd = Get-Command $c -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source -notmatch "WindowsApps") {
      try { $ok = & $cmd.Source -c "import sys; print(sys.version_info >= (3, 11))" 2>$null; if ($ok -eq "True") { return $cmd.Source } } catch { }
    }
  }
  return $null
}
# Runs a program, keeping the tray responsive; its output lines go to $log. Returns its exit code.
function Invoke-Quietly([string]$file, [string]$arguments, [scriptblock]$log) {
  $e = New-Object WakeListenerEngine.Ears
  $e.Start($file, $arguments)
  $line = $null
  while ($e.Running -or $e.Lines.Count) {
    while ($e.Lines.TryDequeue([ref]$line)) { & $log $line }
    [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 150
  }
  return 0
}
function Test-Engine {
  if (-not (Test-Path $VenvPython)) { return $false }
  $marker = Join-Path $EngineFolder "packages.txt"
  if (-not (Test-Path $marker) -or (Get-Content $marker -Raw).Trim() -ne ($Packages -join " ")) { return $false }
  # The spotter, the speech check and the speech detector (listen.py's MODELS).
  foreach ($f in @("sherpa-onnx-kws-zipformer-gigaspeech-3.3M-2024-01-01\tokens.txt", "sherpa-onnx-moonshine-base-en-quantized-2026-02-27\decoder_model_merged.ort", "silero_vad.int8.onnx", "melspectrogram.onnx", "embedding_model.onnx")) {
    if (-not (Test-Path (Join-Path $EngineFolder $f))) { return $false }
  }
  return $true
}
function Install-Engine {
  $null = New-Item -ItemType Directory -Force $EngineFolder
  Set-WindowShown $true
  Say "Setting up the listening engine (once, a few minutes; it needs the internet)." White
  if (-not (Test-Path $VenvPython)) {
    $python = Find-Python
    if (-not $python) {
      Say "Installing Python 3.12 from python.org (for this Windows account only)..." Cyan
      $winget = Get-Command winget -ErrorAction SilentlyContinue
      if (-not $winget) { Say "Python isn't installed and winget isn't available. Install Python 3.12 from https://www.python.org/downloads/ (tick 'Add python.exe to PATH'), then start the wake listener again." Red; return $false }
      $p = Start-Process $winget.Source -ArgumentList "install -e --id Python.Python.3.12 --scope user --silent --accept-package-agreements --accept-source-agreements" -PassThru -WindowStyle Hidden
      while (-not $p.HasExited) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 300 }
      $python = Find-Python
      if (-not $python) { $python = Get-ChildItem "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName }
      if (-not $python) { Say "Python didn't install. Install Python 3.12 from https://www.python.org/downloads/, then start the wake listener again." Red; return $false }
    }
    Say ("Using " + $python) DarkGray
    Say "Making the wake listener's own Python environment..." Cyan
    & $python -m venv (Join-Path $EngineFolder "py") 2>&1 | Out-Null
    if (-not (Test-Path $VenvPython)) { Say "Couldn't make the Python environment in $EngineFolder." Red; return $false }
  }
  Say "Installing the engine (sherpa-onnx and the microphone library)..." Cyan
  $null = Invoke-Quietly $VenvPython ("-m pip install --disable-pip-version-check --no-input -q " + ($Packages -join " ")) { param($l) if ($l -notmatch "notice") { Say $l DarkGray } }
  $check = & $VenvPython -c "import sherpa_onnx, sounddevice, numpy, sentencepiece; print('ok')" 2>$null
  if ($check -ne "ok") { Say "The engine didn't install. Check the internet connection, then choose 'Set up the engine again' from the tray icon." Red; return $false }
  Set-Content -Path (Join-Path $EngineFolder "packages.txt") -Value ($Packages -join " ") -Encoding ASCII
  $failed = $false
  $null = Invoke-Quietly $VenvPython ("`"$ListenPy`" --setup `"$EngineFolder`"") { param($l) $parts = $l.Split("|", 2); if ($parts[0] -eq "error") { $script:setupError = $parts[1]; Say ("Model: " + $parts[1]) Red } else { Say ("Model: " + $parts[-1]) DarkGray } }
  if (-not (Test-Engine)) {
    # An HTTPS-inspecting proxy or antivirus whose certificate Windows doesn't trust either (listen.py checks through Windows since 6.11.1).
    if ($script:setupError -match "CERTIFICATE_VERIFY_FAILED") { Say "The speech model didn't download: this PC doesn't trust GitHub's certificate. Security software that inspects HTTPS can cause this. Open https://github.com in Edge on this PC: if it warns about the certificate, that's the cause. Then choose 'Set up the engine again' from the tray icon." Red; return $false }
    Say "The speech model didn't download. Check the internet connection, then choose 'Set up the engine again' from the tray icon." Red; return $false
  }
  Say "The engine is ready." Green
  return $true
}

# ---- Listening --------------------------------------------------------------
$script:ears = $null
$script:level = 0
function Start-Listening {
  Stop-Listening
  $e = New-Object WakeListenerEngine.Ears
  $wav = $env:WAKE_LISTENER_FAKE_MIC
  $e.Start($VenvPython, ("`"$ListenPy`" `"$EngineFolder`" `"$Phrase`" $Sensitivity" + $(if ($wav) { " --wav `"$wav`" --realtime" } else { "" })))
  $script:ears = $e
  $script:earsStarted = Get-Date
}
function Stop-Listening {
  $e = $script:ears; $script:ears = $null
  if ($e) { $e.Stop() }
}
function Why($err) { $e = $err.Exception; while ($e.InnerException) { $e = $e.InnerException }; return $e.Message }

# ---- Updating itself --------------------------------------------------------
# On start and once a day, it asks GitHub for the latest release. A newer one is
# downloaded, its checksum checked when GitHub gives one, its script checked to
# be readable, then copied over these files, and the listener starts again.
# Never while the assistant is open.
$UpdateApi = "https://api.github.com/repos/LimestoneTechnologyGroup/wake-listener/releases/latest"
function Find-Update {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $r = Invoke-RestMethod -Uri $UpdateApi -Headers @{ "User-Agent" = "WakeListener"; "Accept" = "application/vnd.github+json" } -TimeoutSec 20
  $latest = [version]($r.tag_name -replace "^v", "")
  if ($latest -le [version]$Version) { return $null }
  $asset = $r.assets | Where-Object { $_.name -eq "WakeListener.zip" } | Select-Object -First 1
  if (-not $asset) { return $null }
  return [pscustomobject]@{ Version = $latest; Url = $asset.browser_download_url; Digest = $asset.digest; Notes = $r.name }
}
function Install-Update($u, [string]$into) {
  if (-not $into -or -not (Test-Path (Join-Path $into "WakeListener.ps1"))) { throw "the wake listener's folder wasn't found" }
  $work = Join-Path ([IO.Path]::GetTempPath()) ("wake-listener-update-" + [guid]::NewGuid())
  $null = New-Item -ItemType Directory $work
  try {
    $zip = Join-Path $work "WakeListener.zip"
    Invoke-WebRequest -Uri $u.Url -OutFile $zip -UseBasicParsing -TimeoutSec 120 -Headers @{ "User-Agent" = "WakeListener" }
    if ($u.Digest -match "^sha256:([0-9a-f]{64})$") {
      if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant() -ne $Matches[1]) { throw "the download didn't match its checksum" }
    }
    Expand-Archive -Path $zip -DestinationPath (Join-Path $work "x") -Force
    $script = Join-Path $work "x\WakeListener.ps1"
    if (-not (Test-Path $script)) { throw "the download has no WakeListener.ps1" }
    $errs = $null; $null = [System.Management.Automation.Language.Parser]::ParseFile($script, [ref]$null, [ref]$errs)
    if ($errs) { throw "the new script didn't read cleanly" }
    Get-ChildItem (Join-Path $work "x") -File | Copy-Item -Destination $into -Force
    return $true
  } finally { Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue }
}
function Restart-Listener {
  $cmd = Join-Path $PSScriptRoot "Start wake listener.cmd"
  if (Test-Path $cmd) { Start-Process -FilePath $cmd -WorkingDirectory $PSScriptRoot -WindowStyle Minimized }
  else { Start-Process powershell.exe -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$PSCommandPath`"") -WindowStyle Minimized }
  $script:quit = $true
}
$script:nextUpdateCheck = (Get-Date).AddSeconds(30)
$script:updateNow = $false
# The window shows each step: "Update available" (click to install; with auto-update=no it waits for that click),
# "Updating to X..." (listening stops for the minute it takes), then "Updated to X" for two minutes after it starts
# again, or "didn't install", why, and that the old version is still running (click to retry). It never updates
# while the assistant is open: the main loop doesn't get here until it closes.
$script:update = $null; $script:updateState = $null; $script:updateWhy = ""; $script:updatedUntil = [datetime]::MinValue
$updatedFile = Join-Path $EngineFolder "updated.txt"
if (Test-Path $updatedFile) {
  $was = (Get-Content $updatedFile -Raw -ErrorAction SilentlyContinue) -split "\|"
  Remove-Item $updatedFile -Force -ErrorAction SilentlyContinue
  if ($was.Count -ge 2 -and $was[1].Trim() -eq $Version) { $script:updateState = "updated"; $script:updatedUntil = (Get-Date).AddMinutes(2) }
}
function Step-Update([bool]$asked) {
  $script:nextUpdateCheck = (Get-Date).AddHours(6)
  if ($env:WAKE_LISTENER_FAKE_MIC) { return }
  try { $u = Find-Update } catch { if ($asked) { Say ("Couldn't check for updates: " + (Why $_)) Yellow }; return }
  if (-not $u) {
    $script:update = $null; if ($script:updateState -in @("available", "failed")) { $script:updateState = $null }
    if ($asked) { Say "You have the latest version ($Version)." Green }
    return
  }
  $script:update = $u
  if (-not $asked -and (Get-Setting "auto-update") -eq "no") {
    if ($script:updateState -ne "available") { Say ("Update available: " + $u.Version + ". Click the notice on the button to install it.") Cyan }
    $script:updateState = "available"; Update-Pill
    return
  }
  $script:updateState = "updating"; $script:updateWhy = ""
  Stop-Listening
  Update-Pill; [System.Windows.Forms.Application]::DoEvents()
  Say ("Updating to " + $u.Version + ": not listening for the minute it takes.") Cyan
  try {
    if (Install-Update $u $PSScriptRoot) {
      Set-Content -Path $updatedFile -Value ($Version + "|" + $u.Version) -Encoding ASCII
      Say ("Updated to " + $u.Version + ": starting it again.") Green
      $script:tray.ShowBalloonTip(5000, "Wake listener updated", ("Now on " + $u.Version + ". It's starting again."), [System.Windows.Forms.ToolTipIcon]::Info)
      Restart-Listener
    }
  } catch {
    $script:updateState = "failed"; $script:updateWhy = (Why $_)
    Say ("The update to " + $u.Version + " didn't install: " + $script:updateWhy + " Still on $Version and listening again. Click the notice on the button to try again, or it tries in 6 hours.") Yellow
  }
}
$updateItem = New-Object System.Windows.Forms.MenuItem("Check for updates")
$updateItem.add_Click({ $script:updateNow = $true })
$script:tray.ContextMenu.MenuItems.Add($script:tray.ContextMenu.MenuItems.Count - 2, $updateItem) | Out-Null
# Off unless chosen: open incidents and outages on the button (visual only; SmokeMonitor already messages and calls).
$monitorItem = New-Object System.Windows.Forms.MenuItem("Show $MonitorName alerts")
$monitorItem.Checked = ((Get-Setting "monitor-alerts") -eq "yes")
$monitorItem.add_Click({
  $on = -not $monitorItem.Checked; $monitorItem.Checked = $on
  Set-Setting "monitor-alerts" $(if ($on) { "yes" } else { "no" })
  $script:monitorAt = [datetime]::MinValue
  Say $(if ($on) { "$MonitorName alerts: on. Open incidents show on the button." } else { "$MonitorName alerts: off." }) DarkGray
})
$script:tray.ContextMenu.MenuItems.Add($script:tray.ContextMenu.MenuItems.Count - 2, $monitorItem) | Out-Null
# This PC as a room or device: its name in everyone's Video call picker (unless it's made a meeting space: then it's only that space).
$deviceItem = New-Object System.Windows.Forms.MenuItem("This PC's name for calls: " + (Get-DeviceName) + "...")
$deviceItem.add_Click({
  Add-Type -AssemblyName Microsoft.VisualBasic
  $n = [Microsoft.VisualBasic.Interaction]::InputBox("The name others see when they call this PC (for example Conference Room). Calling it rings only this PC.", "This PC's name for calls", (Get-DeviceName))
  if ($n -and $n.Trim()) { $clean = Get-CleanDeviceName $n $env:COMPUTERNAME; Set-Setting "device-name" $clean; $deviceItem.Text = "This PC's name for calls: $clean..."; Say "This PC is called $clean for calls now." DarkGray }
})
$script:tray.ContextMenu.MenuItems.Add($script:tray.ContextMenu.MenuItems.Count - 2, $deviceItem) | Out-Null
# "Make this a meeting space" (it replaced "Answer calls by itself"): pick one of the team's spaces, read from
# Project Check-in when the menu opens. The PC then sits ready in it: joins when anyone does, leaves when they go.
$spaceItem = New-Object System.Windows.Forms.MenuItem("Make this a meeting room")
function Set-MeetingSpace([string]$id, [string]$name) {
  Set-Setting "meeting-space" $id; Set-Setting "meeting-space-name" $name
  Say $(if ($id) { "This PC is the $name meeting room now: it joins whenever someone is in $name, with camera and mic on, and leaves when they go. It's only that room: nobody can call it, and it never rings." } else { "This PC isn't a meeting room now: others can call it again, and calls ring and wait for you." }) DarkGray
}
function Update-SpaceMenu {
  $spaceItem.MenuItems.Clear()
  $current = Get-MeetingSpace
  $none = New-Object System.Windows.Forms.MenuItem("Not a meeting room")
  $none.RadioCheck = $true; $none.Checked = -not $current
  $none.add_Click({ Set-MeetingSpace "" "" })
  $spaceItem.MenuItems.Add($none) | Out-Null
  foreach ($row in (Get-SpaceMenuRows $script:spaceList $current (Get-Setting "meeting-space-name") $script:spaceProblem ([bool]$script:spaceTask) ([bool](Get-Key)))) {
    if ($row[0] -eq "space") {
      $item = New-Object System.Windows.Forms.MenuItem($row[2])
      $item.RadioCheck = $true; $item.Checked = ($row[1] -eq $current)
      $item.Tag = "$($row[1])|$($row[2])"
      $item.add_Click({ param($sender) $parts = ([string]$sender.Tag).Split("|", 2); Set-MeetingSpace $parts[0] $parts[1] })
    } elseif ($row[0] -eq "retry") {
      $item = New-Object System.Windows.Forms.MenuItem($row[2])
      $item.add_Click({ Restart-Spaces })
    } else { $item = New-Object System.Windows.Forms.MenuItem($row[2]); $item.Enabled = $false }
    $spaceItem.MenuItems.Add($item) | Out-Null
  }
}
# 6.23.1: the submenu is rebuilt only while it's closed, from the timer, whenever what it would show changes. Before,
# it was rebuilt in its own Popup: that replaces the submenu Windows is about to show with a new one, and Windows
# shows the old one anyway, so the menu kept what it was built with at start ("Reading the meeting rooms…", and
# before 6.22 "Couldn't read the spaces just now") however the read went.
$script:spaceMenuSig = $null
function Get-SpaceMenuSig { return ((@($script:spaceList | ForEach-Object { [string]$_.id + "=" + [string]$_.name }) -join ",") + "|" + $script:spaceProblem + "|" + [bool]$script:spaceTask + "|" + (Get-MeetingSpace) + "|" + [bool](Get-Key)) }
function Sync-SpaceMenu {
  $sig = Get-SpaceMenuSig
  if ($sig -eq $script:spaceMenuSig) { return }
  $script:spaceMenuSig = $sig
  Update-SpaceMenu
}
Sync-SpaceMenu
# Opening it only asks for a fresh read when the last is old; the list it brings shows the next time.
$spaceItem.add_Popup({ if (((Get-Date) - $script:spaceAt).TotalSeconds -ge 30) { Step-Spaces $true } })
$script:tray.ContextMenu.MenuItems.Add($script:tray.ContextMenu.MenuItems.Count - 2, $spaceItem) | Out-Null
# Appearance (6.22): System (follows Windows' light or dark apps, and switches when Windows does), Light or Dark, for the
# floating Smokey, its panel, the Video call picker and the call windows. Saved as a setting.
function Get-Appearance { $a = Get-Setting "appearance"; if ($a -in @("light", "dark")) { return $a } else { return "system" } }
function Set-Appearance([string]$a) {
  if ($a -notin @("system", "light", "dark")) { $a = "system" }
  Set-Setting "appearance" $a; [WakeUi.Ltg]::Choice = $a
  foreach ($mi in $appearanceItem.MenuItems) { $mi.Checked = ([string]$mi.Tag -eq $a) }
  Say ("Appearance: " + $(if ($a -eq "system") { "System (follows Windows)" } else { (Get-Culture).TextInfo.ToTitleCase($a) }) + ".") DarkGray
}
$appearanceItem = New-Object System.Windows.Forms.MenuItem("Appearance")
foreach ($choice in @(@("system", "System (follows Windows)"), @("light", "Light"), @("dark", "Dark"))) {
  $mi = New-Object System.Windows.Forms.MenuItem($choice[1]); $mi.RadioCheck = $true; $mi.Tag = $choice[0]
  $mi.add_Click({ param($sender) Set-Appearance ([string]$sender.Tag) })
  $appearanceItem.MenuItems.Add($mi) | Out-Null
}
[WakeUi.Ltg]::Choice = Get-Appearance
foreach ($mi in $appearanceItem.MenuItems) { $mi.Checked = ([string]$mi.Tag -eq (Get-Appearance)) }
$script:tray.ContextMenu.MenuItems.Add($script:tray.ContextMenu.MenuItems.Count - 2, $appearanceItem) | Out-Null

# The version, at the top of the menu (the tray icon's and Floating Smokey's).
$versionItem = New-Object System.Windows.Forms.MenuItem("Wake listener $Version")
$versionItem.Enabled = $false
$script:tray.ContextMenu.MenuItems.Add(0, $versionItem) | Out-Null
$script:tray.ContextMenu.MenuItems.Add(1, (New-Object System.Windows.Forms.MenuItem("-"))) | Out-Null

# ---- Start ------------------------------------------------------------------
Clear-Host
Write-Host "Wake listener $Version" -ForegroundColor White
Write-Host "Say `"$PhraseShown`" and your assistant opens. A neural keyword engine listens, on this PC only."
Write-Host "Opens: $Url"
Say "Floating Smokey shows whether he's listening. Start opens him, Stop ends the conversation, the microphone button mutes you during a call, the x hides it (click the tray icon to bring it back); double-click it for this window, drag it anywhere, right-click for options." White
Say "Closing this window only hides it: the listener keeps running. Quit from the menu." White
Write-Host ""
Set-TrayText
$needSetup = -not (Test-Engine)
if (-not $needSetup) {
  Say ("Sensitivity: " + $Sensitivity + ". Engine ready in " + $EngineFolder) DarkGray
  $script:tray.ShowBalloonTip(6000, "Wake listener is on", "Say `"$PhraseShown`" and your assistant opens. It's listening in the tray; right-click the icon for options.", [System.Windows.Forms.ToolTipIcon]::Info)
}

$mic = $null
$last = [datetime]::MinValue
$since = Get-Date
$quietWarned = $false
$nextMicCheck = Get-Date
$restartAt = $null
$nextSetupTry = Get-Date
$lastLevelAt = Get-Date
# While the assistant is open it has the microphone: the listener lets go of it,
# and opens it afresh a couple of seconds after the assistant closes (a Bluetooth
# headset switches modes in between).
$handedOver = $false
$nextWindowCheck = Get-Date
$meetingHeld = $false; $script:meetingPause = $false

while (-not $script:quit) {
  $script:setupNeeded = $needSetup; $script:assistantOpen = $handedOver
  if ($script:stopRequested) { $script:stopRequested = $false; Stop-Assistant }
  # The floating button was clicked: open the assistant now.
  if ($script:openRequested) {
    $script:openRequested = $false
    if (-not $handedOver -and -not $needSetup) {
      Say "Opening the assistant (the floating button)." Cyan
      $script:lastHeard = (Get-Date -Format "HH:mm") + " opened"; Set-TrayText
      $last = Get-Date
      Stop-Listening
      $handedOver = $true; $script:assistantOpen = $true
      try { Open-Assistant } catch { Say ("Couldn't open the assistant: " + $_.Exception.Message) Red }
      continue
    } elseif (Test-AssistantOpen) {
      # Already open (on a call, or saving): show that window. Never a second conversation beside the first.
      if (Show-Assistant) { $script:keepShown = $true }
      Say "Smokey's window is already open: showing it instead of starting another." DarkGray
    } elseif (-not $needSetup) { try { Open-Assistant } catch { } }
  }
  # Setting up the engine: on the first run, and when asked from the tray.
  if (($needSetup -and (Get-Date) -ge $nextSetupTry) -or $script:setupRequested) {
    $script:setupRequested = $false
    if (-not $handedOver) {
      Stop-Listening
      if ($script:setupForced) { Remove-Item (Join-Path $EngineFolder "packages.txt") -ErrorAction SilentlyContinue; $script:setupForced = $false }
      if (Install-Engine) { $needSetup = $false; Say "Listening for `"$PhraseShown`" now." White } else { $needSetup = $true; $nextSetupTry = (Get-Date).AddMinutes(2) }
      $restartAt = Get-Date
    }
  }

  # Every second: is the assistant open? Let go of the mic while it is; listen afresh when it closes.
  if ((Get-Date) -ge $nextWindowCheck) {
    $nextWindowCheck = (Get-Date).AddSeconds(1)
    $open = (Test-AssistantOpen) -or (((Get-Date) - $last).TotalSeconds -lt $GraceSecs)
    $openTitle = [WakeListenerWindows.Browser]::TitleOf([WakeListenerWindows.Browser]::Find($AssistantTitle))
    $script:onCall = $open -and ($openTitle -like "On a call*")
    $script:inMeeting = $open -and (Test-InMeetingTitle $openTitle)
    # A meeting-room PC's meeting is its room: maximized and on top (it only joins its room; it takes no calls).
    if ($script:inMeeting -and (Get-MeetingSpace)) {
      $mw = [WakeListenerWindows.Browser]::Find(" · Meeting")
      try { Update-SpaceWindow $mw ([WakeListenerWindows.Browser]::TitleOf($mw)) } catch { }
    } elseif ($script:spaceWin -ne [IntPtr]::Zero) { $script:spaceWin = [IntPtr]::Zero }
    # Leave pressed in the meeting window: it closes (the page closes itself too when it can), and the button goes back to idle.
    if (Test-LeftMeetingTitle $openTitle) {
      $lw = [WakeListenerWindows.Browser]::Find($AssistantTitle)
      if ($lw -ne [IntPtr]::Zero) { [void][WakeListenerWindows.Browser]::Close($lw); Say "Left the meeting: its window closed." Gray }
    }
    # A Smokey Meet meeting going on in any browser window here (not Smokey's own window, handled just below): not listening.
    $held = (-not $open) -and (Test-MeetingPause ([WakeListenerWindows.Browser]::TitlesWith(" · Meeting")))
    $script:meetingPause = $held
    if ($held -and -not $meetingHeld) {
      $meetingHeld = $true
      Stop-Listening
      Say "A Smokey Meet meeting is on on this PC: `"$PhraseShown`" is off until it ends." DarkGray
      $script:lastHeard = "off during meeting"; Set-TrayText
    } elseif (-not $held -and $meetingHeld) {
      $meetingHeld = $false
      Say "The meeting ended: listening for `"$PhraseShown`" again in a moment."
      $script:lastHeard = (Get-Date -Format "HH:mm") + " meeting ended"; Set-TrayText
      $restartAt = (Get-Date).AddSeconds(2)
    }
    if ($open -and -not $handedOver) {
      $handedOver = $true
      Stop-Listening
      Say "The assistant is open: not listening until it closes." DarkGray
      $script:lastHeard = "assistant open"; Set-TrayText
    } elseif (-not $open -and $handedOver) {
      $handedOver = $false
      Say "The assistant closed: listening again in a moment."
      $script:lastHeard = (Get-Date -Format "HH:mm") + " last call"; Set-TrayText
      $restartAt = (Get-Date).AddSeconds(2)
    }
  }
  if ($handedOver -or $needSetup -or $meetingHeld) {
    [System.Windows.Forms.Application]::DoEvents(); Show-Meter; Start-Sleep -Milliseconds 100
    continue
  }

  # A newer version: on start, every 6 hours, or when asked (the tray, or the notice on the button).
  if ($script:updateNow -or (Get-Date) -ge $script:nextUpdateCheck) {
    $asked = $script:updateNow; $script:updateNow = $false
    Step-Update $asked
    if ($script:quit) { break }
  }

  # A new sensitivity from the tray: listen again with it.
  if ($script:sensitivityChanged) { $script:sensitivityChanged = $false; $restartAt = Get-Date }

  # Every few seconds: follow the default microphone, (re)opening it whenever it changes.
  if ((Get-Date) -ge $nextMicCheck -or ($restartAt -and (Get-Date) -ge $restartAt)) {
    $nextMicCheck = (Get-Date).AddSeconds(3)
    $now = Get-Microphone
    $script:micFound = [bool]$now
    if (-not $now) {
      if ($mic -or -not $script:noMicSaid) { Say "No microphone found. Plug one in or set a default in Settings > System > Sound > Input. Checking every few seconds." Yellow; $script:noMicSaid = $true }
      Stop-Listening; $mic = $null
      $script:micName = $null; Set-TrayText
    } else {
      $script:noMicSaid = $false
      $due = $restartAt -and (Get-Date) -ge $restartAt
      if (-not $script:ears -or -not $mic -or $now.Id -ne $mic.Id -or $due) {
        if ($mic -and $now.Id -ne $mic.Id) { Say "The default microphone changed: listening on the new one." }
        $mic = $now; $restartAt = $null
        try {
          Start-Listening
          $lastLevelAt = Get-Date
          $since = Get-Date; $script:windowLoudest = 0; $quietWarned = $false
        } catch {
          Say ("Couldn't start listening: " + (Why $_) + " Trying again in a few seconds.") Red
          Stop-Listening
          $restartAt = (Get-Date).AddSeconds(5)
        }
      }
    }
  }

  # What the engine says.
  $line = $null
  while ($script:ears -and $script:ears.Lines.TryDequeue([ref]$line)) {
    $parts = $line.Split("|", 2)
    switch ($parts[0]) {
      "level" { $script:level = [int]$parts[1]; $lastLevelAt = Get-Date }
      "ready" {
        Say ("Listening on: " + $parts[1]) Green
        $script:micName = $parts[1]; $script:lastStartError = $null; Set-TrayText
        $host.UI.RawUI.WindowTitle = "Wake listener: listening on " + $parts[1]
        # A Bluetooth headset's microphone is phone-call quality: say so once per microphone.
        if ($parts[1] -match "Hands-Free|Headset|Bluetooth|\bBT\b|AG Audio" -and $script:btWarned -ne $parts[1]) {
          $script:btWarned = $parts[1]
          Say "That microphone sounds like Bluetooth, which sends phone-call-quality sound while it's listening. For the best hearing, plug it in by USB (or use its USB dongle)." DarkYellow
        }
        $script:lastStartError = $null
      }
      "stalled" { Say "The microphone stopped sending sound: opening it again." DarkYellow; Stop-Listening; $restartAt = Get-Date }
      "error" {
        if ($parts[1] -ne $script:lastStartError) { Say ("The listener stopped: " + $parts[1] + " Trying again in a few seconds.") Red }
        $script:lastStartError = $parts[1]
        Stop-Listening; $restartAt = (Get-Date).AddSeconds(5)
      }
      "stderr" { }
      "heard" {
        # The speech check's verdict on a close call: yes|no, how it got there, and the words.
        $h = $parts[1].Split("|", 3)
        $how = @{ sure = "spotter, sure"; spotter = "spotter"; speech = "speech" }[$h[1]]
        $words = if ($h.Count -gt 2 -and $h[2]) { "`"" + $h[2] + "`"" } else { "(no words)" }
        Write-Heard ($(if ($h[0] -eq "yes") { "Opened" } else { "Not opened" }) + " ($how): " + $words)
        if ($h[0] -ne "yes") { Say ("Close, but not the phrase: " + $words) DarkGray }
      }
      "note" { Say $parts[1] DarkYellow; Write-Heard ("Note: " + $parts[1]) }
      "saved" {
        $h = $parts[1].Split("|", 2)
        $words = if ($h.Count -gt 1 -and $h[1]) { "`"" + $h[1] + "`"" } else { "(no words)" }
        Say ("Kept the last 8 seconds: " + $h[0] + ". It heard: " + $words) Green
        Write-Heard ("Missed (you said so): " + $h[0] + "  heard " + $words)
      }
      "wake" {
        if (((Get-Date) - $last).TotalSeconds -lt $GraceSecs) { Say "Heard `"$PhraseShown`": it's opening now, ignored." DarkGray }
        elseif (Test-AssistantOpen) { Say "Heard `"$PhraseShown`": the assistant is already open, ignored." DarkGray }
        elseif ($script:paused) { Say "Heard `"$PhraseShown`": paused, so not opening." DarkGray }
        elseif ($script:meetingPause) { Say "Heard `"$PhraseShown`": a meeting is on here, so not opening." DarkGray }
        else {
          Say "Heard `"$PhraseShown`": opening the assistant." Cyan
          $script:lastHeard = (Get-Date -Format "HH:mm") + " opened"; Set-TrayText
          $last = Get-Date
          # Let go of the microphone first, so the assistant gets it cleanly.
          Stop-Listening
          $handedOver = $true
          Say "The assistant is open: not listening until it closes." DarkGray
          try { Open-Assistant } catch { Say ("Couldn't open the assistant: " + $_.Exception.Message) Red }
        }
      }
    }
    if ($handedOver) { break }
  }
  if ($handedOver) { continue }

  # The engine quit without saying why, or went quiet: start it again.
  if ($script:ears -and (-not $script:ears.Running) -and $script:ears.Lines.Count -eq 0) {
    if ($env:WAKE_LISTENER_FAKE_MIC) { $restartAt = Get-Date } else { Say "The listener stopped: starting it again." DarkYellow; $restartAt = (Get-Date).AddSeconds(2) }
    Stop-Listening
  } elseif ($script:ears -and ((Get-Date) - $lastLevelAt).TotalSeconds -gt 20 -and ((Get-Date) - $script:earsStarted).TotalSeconds -gt 20) {
    Say "The listener isn't answering: starting it again." DarkYellow
    Stop-Listening; $restartAt = Get-Date
  }

  # Silent too long: say so once (the meter should move when you talk).
  if ($script:ears -and ((Get-Date) - $since).TotalSeconds -ge 20) {
    if ($script:windowLoudest -lt 3 -and -not $quietWarned -and $script:micName) { Say ("No sound at all from " + $script:micName + " for 20 seconds: check its mute button and its input volume (Settings > System > Sound > Input).") DarkYellow; $quietWarned = $true }
    if ($script:windowLoudest -ge 3) { $quietWarned = $false }
    $script:windowLoudest = 0; $since = Get-Date
  }

  [System.Windows.Forms.Application]::DoEvents()
  Show-Meter
  Start-Sleep -Milliseconds 100
}

# Quit from the tray: tidy up (a muted microphone is unmuted).
if ($script:muted) { Unmute-Mics "Microphone unmuted." }
Stop-Listening
Stop-LinkServer
$pill.Close(); $script:activity.Dispose()
$script:tray.Visible = $false
$script:tray.Dispose()
