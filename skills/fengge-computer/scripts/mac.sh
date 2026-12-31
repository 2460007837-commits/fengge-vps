#!/bin/bash
# Fengge VPS | macOS client diagnostics. No network requests.
# Read-only commands
# status [verge] | preferences | profiles <browser>
# fix-lang <browser> <folder> --confirm requires explicit consent.
set -u

HERE=$(cd "$(dirname "$0")" && pwd)
VERGE="$HOME/Library/Application Support/io.github.clash-verge-rev.clash-verge-rev"
SUPPORT="$HOME/Library/Application Support"
FIREFOX="$SUPPORT/Firefox"
# List local clients so users can check for overlapping routes.
PROXY='clashx|clash for|mihomo.party|mihomo-party|flclash|surge|stash|quantumult|shadowrocket|v2rayu|v2rayx|v2rayn|shadowsocks|qv2ray|nekoray|nekobox|hiddify|sing-box|karing|expressvpn|nordvpn|surfshark|protonvpn|mullvad|astrill|letsvpn|快连|psiphon|lantern|uu加速|uubooster|xunyou|迅游|leigod|雷神|qiyou|奇游'
# Work and mesh VPNs may conflict too, but they are the user's business: only mention them.
WORKVPN='anyconnect|globalprotect|forticlient|tailscale|zerotier|wireguard|openvpn|tunnelblick'

line() { printf '%-5s %-14s %s\n' "$1" "$2" "$3"; }

# --- Clash Verge: reads single settings by key, never prints the files (they hold node passwords) ---

top_key() { awk -v k="$2:" 'index($0,k)==1 {print $2; exit}' "$1" 2>/dev/null; }
block_key() { awk -v b="^$2:" -v k="$3:" '$0~b{t=1;next} t&&/^[^ ]/{t=0} t&&$1==k{print $2; exit}' "$1" 2>/dev/null; }

clash_status() {
  local rt="$VERGE/clash-verge.yaml" mode tun dns ipv6
  if pgrep -x clash-verge >/dev/null; then
    line INFO clash-verge "process detected"
  else
    line INFO clash-verge "process not detected"
  fi
  if [ ! -r "$rt" ]; then line SKIP clash-config "runtime settings unavailable"; return; fi
  mode=$(top_key "$rt" mode)
  case "$mode" in rule|direct|global) ;; *) mode=unknown ;; esac
  tun=$(block_key "$rt" tun enable)
  case "$tun" in true|false) ;; *) tun=unknown ;; esac
  dns=$(block_key "$rt" dns enhanced-mode)
  case "$dns" in fake-ip|redir-host|normal) ;; *) dns=unknown ;; esac
  ipv6=$(top_key "$rt" ipv6)
  case "$ipv6" in true|false) ;; *) ipv6=unknown ;; esac
  line INFO clash-config "mode=$mode tun=$tun dns=$dns ipv6=$ipv6"
}

others_status() {
  local names proxy work vpn
  names=$(ps -axo comm= | grep -Ev '^/(System|usr|sbin|bin)/' | sed 's#.*/\([^/]*\.app\)/.*#\1#; s#.*/##' | sort -u)
  proxy=$(printf '%s\n' "$names" | grep -Ei "$PROXY" | grep -Eiv 'clash.verge|verge-mihomo' | paste -sd, - | sed 's/,/, /g')
  work=$(printf '%s\n' "$names" | grep -Ei "$WORKVPN" | paste -sd, - | sed 's/,/, /g')
  vpn=$(scutil --nc list 2>/dev/null | grep -c '(Connected)')
  [ -z "$proxy" ] || line INFO other-proxy "possible local client process detected"
  if [ -n "$work" ] || [ "$vpn" -gt 0 ]; then line INFO work-vpn "possible concurrent VPN detected"; fi
  return 0
}

ipv6_status() {
  local count
  count=$(set -o pipefail; ifconfig 2>/dev/null | awk '$1=="inet6" && $2!~/^(::1$|fe80:)/ {n++} END{print n+0}') ||
    { line SKIP system-ipv6 "interface status unavailable"; return; }
  line INFO system-ipv6 "IPv6 addresses excluding loopback and fe80: prefix: $count"
}

tz_status() {
  local tz
  tz=$(readlink /etc/localtime | sed 's#.*/zoneinfo/##')
  line INFO timezone "${tz:-unknown}"
}

# --- Browsers ---------------------------------------------------------------

browser() { # key -> "App Name|data dir"
  case "$1" in
    chrome) echo "Google Chrome|$SUPPORT/Google/Chrome" ;;
    edge) echo "Microsoft Edge|$SUPPORT/Microsoft Edge" ;;
    brave) echo "Brave Browser|$SUPPORT/BraveSoftware/Brave-Browser" ;;
    firefox) echo "Firefox|$FIREFOX" ;;
    *) return 1 ;;
  esac
}

locale_tag() { defaults read -g AppleLocale 2>/dev/null | sed 's/_/-/; s/@.*//'; }

# key -> "folder<TAB>name<TAB>last<TAB>languages", one per profile
profile_rows() {
  local key=$1 nd name dir d n last v
  nd=$(browser "$key") || return 1
  name=${nd%%|*}; dir=${nd#*|}
  [ -d "$dir" ] || return 0
  if [ "$key" = firefox ]; then
    last=$(awk '/^\[Install/{i=1;next} /^\[/{i=0} i&&/^Default=/{sub(/^Default=/,""); print; exit}' "$dir/profiles.ini" 2>/dev/null)
    for d in "$dir"/Profiles/*/; do
      d=${d%/}; [ -f "$d/prefs.js" ] || continue
      v=$(cat "$d/prefs.js" "$d/user.js" 2>/dev/null | sed -n 's/.*"intl.accept_languages", *"\([^"]*\)".*/\1/p' | tail -1)
      printf '%s\t%s\t%s\t%s\n' "Profiles/${d##*/}" "${d##*/}" "$([ "Profiles/${d##*/}" = "$last" ] && echo last)" "$v"
    done
    return 0
  fi
  [ -f "$dir/Local State" ] || return 0
  osascript -l JavaScript "$HERE/chrome-lang.js" profiles "$dir/Local State" 2>/dev/null | while IFS="$(printf '\t')" read -r d n last; do
    [ -f "$dir/$d/Preferences" ] || continue
    v=$(osascript -l JavaScript "$HERE/chrome-lang.js" read "$dir/$d/Preferences" 2>/dev/null)
    printf '%s\t%s\t%s\t%s\n' "$d" "$n" "$last" "$v"
  done
}

lang_status() {
  local key rows total
  for key in chrome edge brave firefox; do
    rows=$(profile_rows "$key")
    [ -n "$rows" ] || continue
    total=$(printf '%s\n' "$rows" | grep -c .)
    line INFO lang "$key: $total available profiles (profiles $key)"
  done
}

status() {
  line INFO os "macOS $(sw_vers -productVersion)"
  if [ "${1:-}" = verge ]; then
    clash_status
  elif pgrep -x clash-verge >/dev/null; then
    line INFO clash-verge "process detected"
  fi
  others_status
  ipv6_status
}

profiles() {
  local key=${1:-} rows
  browser "$key" >/dev/null || { echo "usage: mac.sh profiles chrome|edge|brave|firefox" >&2; return 2; }
  rows=$(profile_rows "$key")
  [ -n "$rows" ] || { echo "no profiles found"; return 0; }
  printf 'folder\tname\tlast used\tlanguages\n%s\n' "$rows"
}

fix_lang() {
  local key=${1:-} want=${2:-} nd name dir row d n v keep rest u
  nd=$(browser "$key") || { echo "usage: mac.sh fix-lang chrome|edge|brave|firefox <folder> --confirm" >&2; return 2; }
  name=${nd%%|*}; dir=${nd#*|}
  if pgrep -x "$name" >/dev/null || { [ "$key" = firefox ] && pgrep -x firefox >/dev/null; }; then
    line SKIP lang "$name is open: the user quits it (Command+Q), then run fix-lang again"; return 1
  fi
  if [ -z "$want" ] || [ "${3:-}" != --confirm ]; then
    line SKIP lang "explicit profile folder and --confirm required"; return 2
  fi
  case "/$want/" in *"/../"*|*"/./"*|*"//"*) line FAIL lang "invalid folder"; return 2 ;; esac
  row=$(profile_rows "$key" | awk -F'\t' -v w="$want" '$1==w' | head -1)

  [ -n "$row" ] || { line FAIL lang "$name: profile not found (profiles $key)"; return 1; }
  d=$(printf '%s' "$row" | cut -f1); n=$(printf '%s' "$row" | cut -f2)
  keep=$(locale_tag)
  local suffix="fengge-backup-$(date +%Y%m%d-%H%M%S)-$$"
  if [ "$key" = firefox ]; then
    u="$dir/$d/user.js"
    v=$(printf '%s' "$row" | cut -f4)
    rest=$(printf '%s' "${v:-$keep}" | tr -d ' ' | tr ',' '\n' | grep -Eiv '^en(-|$)' | paste -sd, - | sed 's/,/, /g')
    if [ -f "$u" ]; then
      cp -p "$u" "$u.$suffix" || return 1
      awk '!/"intl[.]accept_languages"/' "$u" > "$u.$suffix.tmp" || return 1
      mv "$u.$suffix.tmp" "$u" || return 1
    fi
    echo "user_pref(\"intl.accept_languages\", \"en-US, en${rest:+, $rest}\");" >> "$u" || return 1
    line DONE lang "$name: en-US, en${rest:+, $rest} (backup suffix: $suffix if file existed)"
    return 0
  fi
  cp -p "$dir/$d/Preferences" "$dir/$d/Preferences.$suffix" || return 1
  if v=$(osascript -l JavaScript "$HERE/chrome-lang.js" write "$dir/$d/Preferences" "$keep" --confirm 2>&1); then
    line DONE lang "$name, profile \"$n\": $v (backup: Preferences.$suffix)"
  else
    line FAIL lang "$name, profile \"$n\": $v"; return 1
  fi
}

case "${1:-status}" in
  status) status "${2:-}" ;;
  profiles) profiles "${2:-}" ;;
  preferences) tz_status; lang_status; line INFO location "check location permissions in System Settings" ;;
  fix-lang) fix_lang "${2:-}" "${3:-}" "${4:-}" ;;
  *) echo "usage: mac.sh status [verge] | profiles <browser> | preferences | fix-lang <browser> <folder> --confirm" >&2; exit 2 ;;
esac
