# Tests how the Claude relay puts work on main (ClaudeRelay.ps1, Land-Commit), in Windows PowerShell 5.1:
#   powershell -NoProfile -ExecutionPolicy Bypass -File test\relay-golive.test.ps1
# It uses a throwaway git repo in the temp folder and a pretend GitHub, so it changes nothing real and needs no sign-in.
$ErrorActionPreference = "Stop"
$relay = Join-Path (Split-Path -Parent $PSScriptRoot) "ClaudeRelay.ps1"
$tokens = $null; $problems = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($relay, [ref]$tokens, [ref]$problems)
if ($problems.Count) { $problems | ForEach-Object { Write-Host "line $($_.Extent.StartLineNumber): $($_.Message)" }; exit 1 }
Write-Host "ok   the relay parses in PowerShell $($PSVersionTable.PSVersion)"

# Only the functions under test, so the relay itself never starts.
$want = @("Clip", "Site-Name", "Land-Words", "Get-GitHub", "Close-Pull", "Land-Commit")
$found = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $want -contains $n.Name }, $true))
if ($found.Count -ne $want.Count) { Write-Host "FAIL found $($found.Count) of $($want.Count) functions"; exit 1 }
foreach ($f in $found) { . ([scriptblock]::Create($f.Extent.Text)) }

$script:bad = 0
function Check([string]$what, $ok, $saw = "") { if ($ok) { Write-Host "ok   $what" } else { $script:bad++; Write-Host "FAIL $what $saw" } }
function Start-Sleep { param([int]$Seconds) $script:now = $script:now.AddSeconds($Seconds) }
function Get-Date { return $script:now }
$script:now = [DateTime]::Now
$PullMinutes = 30

$root = Join-Path ([IO.Path]::GetTempPath()) ("relay-test-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
$bare = Join-Path $root "origin.git"; $wt = Join-Path $root "wt"
function Git-Quiet { $ErrorActionPreference = "Continue"; $o = (& git @args 2>&1 | Out-String); if ($LASTEXITCODE) { throw "git $args : $o" }; return $o.Trim() }
function New-Repo {
  if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
  $null = New-Item -ItemType Directory -Path $root
  $null = Git-Quiet init -q --bare -b main $bare
  $null = Git-Quiet clone -q $bare $wt
  $null = Git-Quiet -C $wt config user.email "test@example.invalid"
  $null = Git-Quiet -C $wt config user.name "Test"
  $null = Git-Quiet -C $wt checkout -q -B main
  Set-Content -LiteralPath (Join-Path $wt "a.txt") -Value "one"
  $null = Git-Quiet -C $wt add -A; $null = Git-Quiet -C $wt commit -q -m "first"
  $null = Git-Quiet -C $wt push -q origin main "main:dev"
  Set-Content -LiteralPath (Join-Path $wt "a.txt") -Value "two"
  $null = Git-Quiet -C $wt commit -q -am "second"
}
function Refs { return @((Git-Quiet -C $bare for-each-ref "--format=%(refname:short)") -split "\r?\n" | Where-Object { $_ }) }
function Tip([string]$b) { return (Git-Quiet -C $bare rev-parse $b) }

# ---- The GitHub sign-in git has, read before it's replaced below ----
New-Repo
$null = Git-Quiet -C $wt remote set-url origin "https://github.com/Owner/some-repo.git"
# Written to the file: PowerShell 5.1 drops the empty value and the quotes on a command line. The empty one clears the PC's own helpers.
$lf = "`n"
[IO.File]::AppendAllText((Join-Path $wt ".git\config"), "[credential]$lf`thelper = $lf`thelper = `"!f() { cat >/dev/null; echo username=u; echo password=not-a-real-token; }; f`"$lf")
$gh = Get-GitHub $wt
Check "reads the repo and the sign-in from git" ($gh -and $gh.name -eq "Owner/some-repo" -and $gh.token -eq "not-a-real-token") "read: $(if ($gh) { $gh.name } else { 'nothing' }); git config: $(Git-Quiet -C $wt config --get-all credential.helper)"
$null = Git-Quiet -C $wt remote set-url origin "https://example.invalid/x/y.git"
Check "another host is refused" ($null -eq (Get-GitHub $wt))

# ---- A pretend GitHub ----
$script:signedIn = $true
function Get-GitHub([string]$repo) { if ($script:signedIn) { return @{ name = "Owner/some-repo"; token = "x" } }; return $null }
function GitHub-Api($gh, [string]$method, [string]$path, $body = $null) {
  $script:calls += "$method $path"
  if ($method -eq "POST" -and $path -like "*/pulls") { $script:head = $body.head; $script:body = $body; return [pscustomobject]@{ number = 7; html_url = "https://example.invalid/7"; node_id = "N" } }
  if ($path -eq "graphql") { if ($script:autoOn) { return [pscustomobject]@{ data = 1 } }; return [pscustomobject]@{ errors = @("off") } }
  if ($method -eq "GET" -and $path -like "*/pulls/7") {
    $script:polls++
    $merged = $script:byRelay -or ($script:autoOn -and $script:conclusion -eq "success" -and $script:polls -gt 2)
    return [pscustomobject]@{ merged = $merged; state = "open"; mergeable = $script:mergeable; merge_commit_sha = "abcdef1234567890" }
  }
  if ($path -like "*/check-runs*") {
    if ($script:polls -lt 2 -or -not $script:conclusion) { return [pscustomobject]@{ check_runs = @() } }
    return [pscustomobject]@{ check_runs = @([pscustomobject]@{ status = "completed"; conclusion = $script:conclusion; started_at = "2027-01-01T00:00:00Z" }) }
  }
  if ($method -eq "PUT") { $script:byRelay = $true; return $null }
  if ($method -eq "DELETE") { $null = Git-Quiet -C $bare update-ref -d ("refs/heads/" + $script:head); return $null }
  return $null
}
function Land($g, [bool]$auto = $true, [string]$conclusion = "success", $mergeable = $true) {
  New-Repo
  $script:calls = @(); $script:said = @(); $script:polls = 0; $script:byRelay = $false; $script:head = ""
  $script:autoOn = $auto; $script:conclusion = $conclusion; $script:mergeable = $mergeable
  $script:before = Tip "main"; $script:error1 = ""; $script:result = $null
  try { $script:result = Land-Commit "s1" $wt $g "live" "Say ""hi"" & more" "It's still on its branch." { param($tx, $c) $script:said += $tx } } catch { $script:error1 = [string]$_.Exception.Message }
}
$pull = @{ branch = "main"; pull = "Pull request checks"; site = "dev" }

Land $pull
Check "a pull request lands and returns the merged commit" ($script:result -eq "abcdef1234567890") "$($script:result) $($script:error1)"
Check "main and dev were not pushed to" ((Tip "main") -eq $script:before -and (Tip "dev") -eq $script:before)
Check "its branch never looks like a subthread's" ($script:head -like "smokey-live/live-s1-*") $script:head
Check "GitHub merges it, not the relay" (-not ($script:calls -like "PUT *")) ($script:calls -join "; ")

Land $pull $false
Check "with auto-merge off, the relay merges it after the check" ($script:result -eq "abcdef1234567890" -and @($script:calls -like "PUT *").Count -eq 1) "$($script:error1) $($script:calls -join '; ')"

Land $pull $false "failure"
Check "a failed check never merges" (-not $script:result -and -not ($script:calls -like "PUT *") -and $script:error1 -like "*checks on GitHub failed*") $script:error1
Check "and its pull request is closed and its branch removed" (@($script:calls -like "PATCH *").Count -eq 1 -and -not ((Refs) -like "smokey-live*")) ((Refs) -join ",")

Land $pull $true "" $false
Check "a clash with main is closed" ($script:error1 -like "*clashes with newer changes*" -and @($script:calls -like "PATCH *").Count -eq 1) $script:error1

Land $pull $false ""
Check "with no check result it gives up after the time limit, unmerged" ($script:error1 -like "*hadn't merged after 30 minutes*" -and -not ($script:calls -like "PUT *")) $script:error1

$script:signedIn = $false
Land $pull
Check "without a GitHub sign-in nothing is pushed" ($script:error1 -like "*no GitHub sign-in*" -and @(Refs).Count -eq 2) $script:error1

Land @{ branch = "main" }
Check "a project without pull is still pushed to main" ((Tip "main") -eq $script:result -and (Tip "dev") -eq $script:before) $script:error1

Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
if ($script:bad) { Write-Host "$($script:bad) failed"; exit 1 }
Write-Host "All passed"; exit 0
