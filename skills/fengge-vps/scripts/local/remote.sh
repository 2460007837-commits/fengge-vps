#!/usr/bin/env bash
# 分离日常只读体检和部署流程。
#   remote.sh <ssh名称> check
#
#   remote.sh <ssh名称> upload
#   remote.sh <ssh名称> init --ip 1.2.3.4 --alias bwg --timezone America/Los_Angeles [--quota-gb 1000 --reset-day 1]
#   remote.sh <ssh名称> base | cert | xui | sub | cliproxy | maint | verify [--full]
#   remote.sh <ssh名称> kiwivm --veid 数字 --key-file 文件   # 搬瓦工：订阅用量改用官方读数（--remove 取消）
#   remote.sh <ssh名称> save [--lang en]   # 把登录信息保存到桌面（中文「我的服务器-<名称>-订阅和账号.md」，其他语言「my-server-<名称>-subscriptions-and-accounts-<语言>.md」），不在终端显示
set -euo pipefail
ALIAS="${1:?用法：remote.sh <ssh名称> <阶段> [参数]}"; shift
CMD="${1:?缺少阶段名}"; shift
HERE="$(cd "$(dirname "$0")/.." && pwd)"
REMOTE=/root/fengge-vps-deploy
fail() { echo "[remote] $*" >&2; exit 2; }
[[ "$ALIAS" =~ ^[A-Za-z][A-Za-z0-9.-]{0,30}$ ]] || fail "请使用已配置的 SSH 别名"
[[ "$CMD" =~ ^[a-z]+$ ]] || fail "无效操作"
# 只在现有受信任的 SSH 连接上运行本地检查代码。禁止转发、自动加主机密钥和复用旧隧道。
inspect_server() {
    local mode="$1"
    ssh -T -S none -o BatchMode=yes -o ConnectTimeout=15 -o StrictHostKeyChecking=yes \
      -o UpdateHostKeys=no -o ForwardAgent=no -o ForwardX11=no -o ClearAllForwardings=yes \
      -o PermitLocalCommand=no "$ALIAS" \
      "if [ \$(/usr/bin/id -u) = 0 ]; then exec /usr/bin/python3 -ISB - $mode; else exec /usr/bin/sudo -n /usr/bin/python3 -ISB - $mode; fi" \
      < "$HERE/local/check.py"
}
if [ "$CMD" = check ]; then
    [ "$#" = 0 ] || fail "check 不接受其他参数"
    inspect_server check
    exit 0
fi

SUDO=""
uid=$(ssh -o BatchMode=yes "$ALIAS" 'id -u') || fail "SSH 登录失败"
[ "$uid" = 0 ] || SUDO="sudo -n"

case "$CMD" in
  upload)
    inspect_server preflight
    tar -C "$HERE" -czf - server | ssh -o BatchMode=yes "$ALIAS" "$SUDO rm -rf $REMOTE && $SUDO mkdir -p $REMOTE && $SUDO tar -xzf - -C $REMOTE"
    echo "[remote] 已上传到 $ALIAS:$REMOTE"
    ;;
  save)
    LANG_CODE="zh"
    [ "${1:-}" = "--lang" ] && LANG_CODE="${2:?--lang 需要语言代码}"
    case "$LANG_CODE" in zh|en|ko|ja|ar|es|fr|ru|de|pt) ;; *) fail "不支持此语言" ;; esac
    umask 077
    # 放在桌面方便找到。Windows（Git Bash / WSL）问系统要真正的桌面位置（可能被 OneDrive 挪走了）；都找不到时放在主目录
    dir="$HOME/Desktop"
    if command -v powershell.exe >/dev/null 2>&1; then
      win=$(powershell.exe -NoProfile -Command "[Environment]::GetFolderPath('Desktop')" 2>/dev/null | tr -d '\r')
      if [ -n "$win" ]; then
        if command -v cygpath >/dev/null 2>&1; then d=$(cygpath -u "$win"); elif command -v wslpath >/dev/null 2>&1; then d=$(wslpath -u "$win"); else d=""; fi
        [ -n "$d" ] && [ -d "$d" ] && dir="$d"
      fi
    fi
    [ -d "$dir" ] || dir="$HOME"
    if [ "$LANG_CODE" = zh ]; then out="$dir/我的服务器-${ALIAS}-订阅和账号.md"; else out="$dir/my-server-${ALIAS}-subscriptions-and-accounts-${LANG_CODE}.md"; fi
    tmp=$(mktemp "$dir/.fengge-vps-$ALIAS.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    trap 'exit 2' HUP INT TERM
    if ! ssh -o BatchMode=yes "$ALIAS" "$SUDO python3 $REMOTE/server/fengge-vps.py export --lang $(printf '%q' "$LANG_CODE")" > "$tmp" || [ ! -s "$tmp" ]; then
      fail "导出失败，未发布文件"
    fi
    chmod 600 "$tmp"
    # 硬链接原子发布完整文件。已有文件、目录及失效符号链接均跳过。
    # 同时导出时只有一个进程能创建该名称，其他进程继续尝试下一个编号。
    base="${out%.md}"
    # link 直接调用 link(2)，不会把第二个参数当成目标文件夹。
    if type -P link >/dev/null; then publish=(link)
    elif [ "$(uname -s)" = Darwin ]; then publish=(ln -h)
    else publish=(ln -T)
    fi
    i=1
    while :; do
      if [ ! -e "$out" ] && [ ! -L "$out" ]; then
        if "${publish[@]}" "$tmp" "$out" 2>/dev/null; then
          [ "$tmp" -ef "$out" ] || fail "目标目录已改变，请检查保存位置"
          break
        fi
        [ -e "$out" ] || [ -L "$out" ] || fail "无法安全另存，请检查本地目录权限和硬链接支持"
      fi
      i=$((i+1))
      out="$base-$i.md"
    done
    echo "[remote] 登录信息已保存：${out}（请妥善保管，勿分享）"
    ;;
  kiwivm)
    # 搬瓦工：订阅用量改用 KiwiVM 官方读数。API Key 放在只有本人可读的文件里，经 ssh 标准输入传过去，用完删除
    if [ "${1:-}" = "--remove" ]; then
      ssh -o BatchMode=yes "$ALIAS" "$SUDO python3 $REMOTE/server/fengge-vps.py kiwivm --remove"
      exit
    fi
    [ "${1:-}" = "--veid" ] && [ "${3:-}" = "--key-file" ] && [ -f "${4:-}" ] \
      || { echo "用法：remote.sh <ssh名称> kiwivm --veid 数字 --key-file 文件 | --remove" >&2; exit 2; }
    veid="$2" keyfile="$4"
    trap 'rm -f "$keyfile"' EXIT
    key=$(tr -d '[:space:]' < "$keyfile")
    printf '{"veid": "%s", "api_key": "%s"}' "$veid" "$key" \
      | ssh -o BatchMode=yes "$ALIAS" "$SUDO python3 $REMOTE/server/fengge-vps.py kiwivm"
    ;;
  init|base|cert|xui|sub|cliproxy|maint|verify|traffic|backup|all)
    args=""; for x in "$@"; do args="$args $(printf '%q' "$x")"; done
    ssh -o BatchMode=yes -o ServerAliveInterval=30 "$ALIAS" "$SUDO python3 $REMOTE/server/fengge-vps.py $CMD$args"
    ;;
  *) fail "不支持此操作" ;;
esac
