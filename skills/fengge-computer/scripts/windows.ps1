# Fengge VPS | Windows client diagnostics. No network requests.
# Read-only commands
# status [verge] | preferences | profiles <browser>
# fix-lang <browser> <folder> -ConfirmChange requires explicit consent.
# Keep this file ASCII: Windows PowerShell 5.1 reads files without a BOM in the local code page.
param(
  [Parameter(Position = 0)][string]$Command = 'status',
  [Parameter(Position = 1)][string]$Arg1 = '',
  [Parameter(Position = 2)][string]$Arg2 = '',
  [switch]$ConfirmChange
)
$ErrorActionPreference = 'Continue'
$Verge = Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev'
# List local clients so users can check for overlapping routes.
$ProxyNames = '^(clash for windows|clash-win\d*|clashx|mihomo-party|flclash|v2rayn|v2rayu|shadowsocks|qv2ray|nekoray|nekobox|hiddify|sing-box|karing|expressvpn.*|nordvpn.*|surfshark.*|protonvpn.*|mullvad.*|astrill.*|letsvpn|psiphon.*|lantern|uu|uubooster|xunyou.*|leigod.*|qiyou.*)$'
# Work and mesh VPNs may conflict too, but they are the user's business: only mention them.
$WorkNames = '^(vpnui|vpnagent|pangps|pangpa|forticlient|fortitray|tailscale.*|zerotier.*|wireguard|openvpn.*)$'

function Line($State, $Item, $Text) { '{0,-5} {1,-14} {2}' -f $State, $Item, $Text }

# --- Clash Verge: reads single settings by key, never prints the files (they hold node passwords) ---

function Top-Key($File, $Key) {
  foreach ($l in [IO.File]::ReadAllLines($File)) {
    if ($l -match ('^{0}:\s*(.*)$' -f [regex]::Escape($Key))) { return $Matches[1].Trim() }
  }
  ''
}

function Block-Key($File, $Block, $Key) {
  $in = $false
  foreach ($l in [IO.File]::ReadAllLines($File)) {
    if ($l -match ('^{0}:' -f [regex]::Escape($Block))) { $in = $true; continue }
    if ($in -and $l -match '^\S') { $in = $false }
    if ($in -and $l -match ('^\s+{0}:\s*(.*)$' -f [regex]::Escape($Key))) { return $Matches[1].Trim() }
  }
  ''
}

function Clash-Status {
  $rt = Join-Path $Verge 'clash-verge.yaml'
  if (Get-Process -Name 'clash-verge' -ErrorAction SilentlyContinue) { Line INFO clash-verge 'process detected' }
  else { Line INFO clash-verge 'process not detected' }
  if (-not (Test-Path -LiteralPath $rt)) { Line SKIP clash-config 'runtime settings unavailable'; return }
  try {
    $mode = Top-Key $rt 'mode'
    if ($mode -notin @('global','rule','direct')) { $mode = 'unknown' }
    $tun = Block-Key $rt 'tun' 'enable'
    if ($tun -notin @('true','false')) { $tun = 'unknown' }
    $dns = Block-Key $rt 'dns' 'enhanced-mode'
    if ($dns -notin @('fake-ip','redir-host','normal')) { $dns = 'unknown' }
    $ipv6 = Top-Key $rt 'ipv6'
    if ($ipv6 -notin @('true','false')) { $ipv6 = 'unknown' }
    Line INFO clash-config "mode=$mode tun=$tun dns=$dns ipv6=$ipv6"
  } catch { Line SKIP clash-config 'could not parse runtime settings' }
}

function Others-Status {
  $names = Get-Process -ErrorAction SilentlyContinue | Select-Object -ExpandProperty ProcessName -Unique
  $proxy = @($names | Where-Object { $_ -match $ProxyNames -and $_ -notmatch 'clash-verge|verge-mihomo' })
  $work = @($names | Where-Object { $_ -match $WorkNames })
  $work += @(Get-VpnConnection -ErrorAction SilentlyContinue | Where-Object ConnectionStatus -eq 'Connected' | Select-Object -ExpandProperty Name)
  if ($proxy.Count) { Line INFO other-proxy 'possible local client process detected' }
  if ($work.Count) { Line INFO work-vpn 'possible concurrent VPN detected' }
}

function Ipv6-Status {
  try {
    $ip = @(Get-NetIPAddress -AddressFamily IPv6 -ErrorAction Stop | Where-Object { $_.IPAddress -notmatch '^(fe80:|::1$)' })
    Line INFO system-ipv6 ("IPv6 addresses excluding loopback and fe80: prefix: " + $ip.Count)
  } catch { Line SKIP system-ipv6 'interface status unavailable' }
}

function Tz-Status {
  try { Line INFO timezone (Get-TimeZone -ErrorAction Stop).Id }
  catch { Line SKIP timezone 'time zone unavailable' }
}

function Location-Status {
  $v = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' -ErrorAction SilentlyContinue).Value
  if ($v -eq 'Deny') { Line INFO location 'location services are off' }
  elseif ($v -eq 'Allow') { Line INFO location 'location services are on' }
  else { Line INFO location 'could not read it: check in Windows Settings' }
}

# --- Browsers ---------------------------------------------------------------

function Browser($Key) {
  switch ($Key) {
    'chrome' { @{ Name = 'Google Chrome'; Proc = 'chrome'; Dir = "$env:LOCALAPPDATA\Google\Chrome\User Data" } }
    'edge' { @{ Name = 'Microsoft Edge'; Proc = 'msedge'; Dir = "$env:LOCALAPPDATA\Microsoft\Edge\User Data" } }
    'brave' { @{ Name = 'Brave'; Proc = 'brave'; Dir = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data" } }
    'firefox' { @{ Name = 'Firefox'; Proc = 'firefox'; Dir = "$env:APPDATA\Mozilla\Firefox" } }
    default { $null }
  }
}

# Parses JSON with case-sensitive keys (Chrome's files can hold keys that differ only in case).
function Parse-Json($Text) {
  try {
    Add-Type -AssemblyName System.Web.Extensions -ErrorAction Stop
    $s = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $s.MaxJsonLength = [int]::MaxValue
    $s.RecursionLimit = 10000
    return $s.DeserializeObject($Text)
  } catch {
    return $null
  }
}

function Get-Key($Dict, $Key) { if ($Dict -is [System.Collections.IDictionary] -and $Dict.Contains($Key)) { $Dict[$Key] } else { $null } }

function Read-Text($Path) { [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8) }

function Chrome-Langs($Text) {
  $intl = Get-Key (Parse-Json $Text) 'intl'
  $v = Get-Key $intl 'selected_languages'
  if (-not $v) { $v = Get-Key $intl 'accept_languages' }
  if ($v -is [string]) { $v } else { '' }
}

# One object per profile: Folder, Name, Last, Langs
function Profile-Rows($Key) {
  $b = Browser $Key
  if (-not $b -or -not (Test-Path $b.Dir)) { return @() }
  if ($Key -eq 'firefox') {
    $last = ''
    $ini = Join-Path $b.Dir 'profiles.ini'
    if (Test-Path $ini) {
      $inInstall = $false
      foreach ($l in [IO.File]::ReadAllLines($ini)) {
        if ($l -match '^\[Install') { $inInstall = $true; continue }
        if ($l -match '^\[') { $inInstall = $false }
        if ($inInstall -and $l -match '^Default=(.*)$') { $last = $Matches[1].Trim() -replace '\\', '/'; break }
      }
    }
    return @(Get-ChildItem (Join-Path $b.Dir 'Profiles') -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path (Join-Path $_.FullName 'prefs.js') } | ForEach-Object {
      $langs = ''
      foreach ($f in @('prefs.js', 'user.js')) {
        $p = Join-Path $_.FullName $f
        if (Test-Path $p) { foreach ($l in [IO.File]::ReadAllLines($p)) { if ($l -match '"intl\.accept_languages",\s*"([^"]*)"') { $langs = $Matches[1] } } }
      }
      [pscustomobject]@{ Folder = "Profiles/$($_.Name)"; Name = $_.Name; Last = ("Profiles/$($_.Name)" -eq $last); Langs = $langs }
    })
  }
  $ls = Join-Path $b.Dir 'Local State'
  if (-not (Test-Path $ls)) { return @() }
  $state = Get-Key (Parse-Json (Read-Text $ls)) 'profile'
  $cache = Get-Key $state 'info_cache'
  $lastUsed = Get-Key $state 'last_used'
  if (-not $cache) { return @() }
  return @(foreach ($d in $cache.Keys) {
    $pref = Join-Path (Join-Path $b.Dir $d) 'Preferences'
    if (-not (Test-Path $pref)) { continue }
    $name = Get-Key $cache[$d] 'name'
    [pscustomobject]@{ Folder = $d; Name = $(if ($name) { $name } else { $d }); Last = ($d -eq $lastUsed); Langs = (Chrome-Langs (Read-Text $pref)) }
  })
}

function Lang-Status {
  foreach ($key in @('chrome', 'edge', 'brave', 'firefox')) {
    $b = Browser $key
    $rows = @(Profile-Rows $key)
    if (-not $rows.Count) { continue }
    Line INFO lang ('{0}: {1} available profiles (profiles {2})' -f $b.Name, $rows.Count, $key)
  }
}

# Sets one key inside "intl" and leaves the rest of the text as it was.
function Put-Intl($Text, $Key, $Want) {
  $m = [regex]::Match($Text, '("intl"\s*:\s*\{[^{}]*?"' + $Key + '"\s*:\s*")[^"]*"')
  if ($m.Success) { $g = $m.Groups[1]; return $Text.Substring(0, $g.Index + $g.Length) + $Want + '"' + $Text.Substring($m.Index + $m.Length) }
  $m = [regex]::Match($Text, '"intl"\s*:\s*\{\s*\}')
  if ($m.Success) { return $Text.Substring(0, $m.Index) + '"intl":{"' + $Key + '":"' + $Want + '"}' + $Text.Substring($m.Index + $m.Length) }
  $m = [regex]::Match($Text, '"intl"\s*:\s*\{')
  if ($m.Success) { $e = $m.Index + $m.Length; return $Text.Substring(0, $e) + '"' + $Key + '":"' + $Want + '",' + $Text.Substring($e) }
  $m = [regex]::Match($Text, '^\s*\{')
  $e = $m.Index + $m.Length
  return $Text.Substring(0, $e) + '"intl":{"' + $Key + '":"' + $Want + '"},' + $Text.Substring($e)
}

function English-First($Now) {
  $rest = @(($Now -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^en(-|$)' })
  (@('en-US', 'en') + $rest) -join ','
}

function Fix-Lang($Key, $Want) {
  $ErrorActionPreference = 'Stop'
  $b = Browser $Key
  if (-not $b) { Write-Error 'usage: fix-lang chrome|edge|brave|firefox <folder> -ConfirmChange'; return }
  if (Get-Process -Name $b.Proc -ErrorAction SilentlyContinue) {
    Line SKIP lang ('{0} is still running (closed windows can keep it in the tray or as Startup boost): the user quits it fully, then run fix-lang again' -f $b.Name)
    return
  }
  $rows = @(Profile-Rows $Key)
  if (-not $Want -or -not $ConfirmChange) { Line SKIP lang 'explicit profile folder and -ConfirmChange required'; return }
  if ($Want -match '(^[\\/]|:|(?:^|[\\/])\.\.?(?:[\\/]|$))') { Line FAIL lang 'invalid folder'; return }
  $row = @($rows | Where-Object { $_.Folder -eq $Want })[0]
  $suffix = 'fengge-backup-' + [guid]::NewGuid()

  if (-not $row) { Line FAIL lang ('{0}: profile not found (profiles {1})' -f $b.Name, $Key); return }
  $keep = (Get-Culture).Name
  $utf8 = New-Object Text.UTF8Encoding($false)
  if ($Key -eq 'firefox') {
    $u = Join-Path (Join-Path $b.Dir $row.Folder) 'user.js'
    $langs = (English-First $(if ($row.Langs) { $row.Langs } else { $keep })) -replace ',', ', '
    $lines = @()
    if (Test-Path $u) { Copy-Item -LiteralPath $u -Destination "$u.$suffix" -ErrorAction Stop; $lines = @([IO.File]::ReadAllLines($u) | Where-Object { $_ -notmatch '"intl\.accept_languages"' }) }
    $lines += ('user_pref("intl.accept_languages", "{0}");' -f $langs)
    [IO.File]::WriteAllLines($u, [string[]]$lines, $utf8)
    Line DONE lang ('{0}: {1} (backup suffix: {2} if file existed)' -f $b.Name, $langs, $suffix)
    return
  }
  $pref = Join-Path (Join-Path $b.Dir $row.Folder) 'Preferences'
  $text = Read-Text $pref
  $langs = English-First $(if ($row.Langs) { $row.Langs } else { $keep })
  $out = Put-Intl $text 'selected_languages' $langs
  $acc = Get-Key (Get-Key (Parse-Json $text) 'intl') 'accept_languages'
  if ($acc) { $out = Put-Intl $out 'accept_languages' $langs }
  try { $check = Chrome-Langs $out } catch { $check = '' }
  if ($check -ne $langs) { Line FAIL lang ('{0}, profile "{1}": could not edit the file; left unchanged' -f $b.Name, $row.Name); return }
  Copy-Item -LiteralPath $pref -Destination "$pref.$suffix" -ErrorAction Stop
  [IO.File]::WriteAllText($pref, $out, $utf8)
  Line DONE lang ('{0}: {1} (backup suffix: {2})' -f $b.Name, $langs, $suffix)
}

function Show-Profiles($Key) {
  if (-not (Browser $Key)) { Write-Error 'usage: profiles chrome|edge|brave|firefox'; return }
  $rows = @(Profile-Rows $Key)
  if (-not $rows.Count) { 'no profiles found'; return }
  $rows | Format-Table Folder, Name, Last, Langs -AutoSize | Out-String -Width 200
}

switch ($Command) {
  'status' {
    Line INFO os ('Windows ' + [Environment]::OSVersion.Version)
    if ($Arg1 -eq 'verge') { Clash-Status }
    elseif (Get-Process -Name 'clash-verge' -ErrorAction SilentlyContinue) {
      Line INFO clash-verge 'process detected'
    }
    Others-Status; Ipv6-Status
  }
  'profiles' { Show-Profiles $Arg1 }
  'preferences' { Tz-Status; Location-Status; Lang-Status }
  'fix-lang' { Fix-Lang $Arg1 $Arg2 }
  default { Write-Error 'usage: windows.ps1 status [verge] | profiles <browser> | preferences | fix-lang <browser> <folder> -ConfirmChange' }
}
