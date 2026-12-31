"""Read-only health checks streamed via SSH. No deployed program or credential is loaded."""
import ipaddress
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import time

ETC = Path('/etc')
BACKUPS = Path('/var/backups')
CURRENT = 'fengge-vps'


def entries():
    # A previous installation may have a different directory and systemd prefix.
    for d in ETC.glob('*-vps'):
        if not re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9_-]{0,60}-vps', d.name):
            continue
        if d.is_symlink():
            raise ValueError
        if d.is_dir() and any((d / n).exists() for n in ('deploy.json', 'credentials.json', 'sub-proxy.json')):
            yield d


def identify():
    candidates = list(entries())
    if len(candidates) != 1:
        raise ValueError
    d = candidates[0]
    metadata = d / 'deploy.json'
    for entry, kind in ((d, stat.S_ISDIR), (metadata, stat.S_ISREG)):
        s = entry.lstat()
        if not kind(s.st_mode) or s.st_uid != 0 or s.st_mode & 0o022:
            raise ValueError
    if metadata.stat().st_size > 65536:
        raise ValueError
    data = json.loads(metadata.read_bytes())
    if not isinstance(data, dict) or not isinstance(data.get('ip'), str):
        raise ValueError
    return d.name, str(ipaddress.IPv4Address(data['ip']))


def run(*args):
    try:
        result = subprocess.run(args, capture_output=True, text=True, timeout=8,
                                env={'PATH': '/usr/sbin:/usr/bin:/sbin:/bin', 'LC_ALL': 'C'})
        return result.stdout.strip() if result.returncode == 0 else None
    except (OSError, subprocess.TimeoutExpired, UnicodeError):
        return None


def recent_backup(prefix):
    folder = BACKUPS / prefix
    if folder.is_symlink():
        return False
    now = time.time()
    for f in folder.glob('config-*.tar.gz'):
        s = f.lstat()
        if (stat.S_ISREG(s.st_mode) and s.st_size and s.st_uid == 0
                and not s.st_mode & 0o077 and 0 <= now - s.st_mtime <= 48*3600):
            return True
    return False


def inspect(prefix, ip):
    for label, unit in [('面板', 'x-ui.service'), ('Web', 'nginx.service'),
                        ('AI 接口', 'cli-proxy-api.service'), ('订阅', prefix+'-sub.service'),
                        ('证书续期', prefix+'-cert-renew.timer'), ('接口更新', 'cliproxy-auto-update.timer'),
                        ('规则刷新', prefix+'-rules.timer'), ('配置备份', prefix+'-backup.timer')]:
        yield label + ('定时器' if unit.endswith('.timer') else '服务'), run(
            '/usr/bin/systemctl', 'is-active', unit) == 'active'
    listeners = run('/usr/bin/ss', '-Hlnt')
    ports = {r.split()[3].rsplit(':', 1)[-1] for r in (listeners or '').splitlines() if len(r.split()) >= 4}
    for port in (80, 443, 2443, 2096, 8318, 53998):
        yield f'TCP {port} 本机监听', str(port) in ports
    live = ETC / 'letsencrypt/live' / ip
    # Verify SAN and trust chain as well as remaining lifetime. Never open the private key.
    cert = str(live / 'cert.pem')
    yield '证书信任链、IP 与剩余有效期超过一天', (
        run('/usr/bin/openssl', 'verify', '-purpose', 'sslserver', '-verify_ip', ip,
            '-untrusted', str(live / 'chain.pem'), cert) is not None and
        run('/usr/bin/openssl', 'x509', '-in', cert, '-noout', '-checkend', '86400') is not None)
    yield '近 48 小时有非空且权限受限的配置备份', recent_backup(prefix)


def main():
    if os.geteuid() != 0:
        sys.exit('请使用有只读检查权限的管理员 SSH 别名。')
    if sys.argv[1:] == ['preflight']:
        found = list(entries())
        if any(d.name != CURRENT for d in found) or (not found and (ETC / 'x-ui/x-ui.db').exists()):
            sys.exit('检测到旧版部署或其他面板，已停止上传。请先运行 check，勿覆盖原机。')
        if found:
            identify()
        return 0
    prefix, ip = identify()
    if prefix != CURRENT:
        print('已识别旧版部署。本次仅检查，保留现有路径及配置。')
    rows = list(inspect(prefix, ip))
    for name, ok in rows:
        print(('PASS  ' if ok else '待查  ') + name)
    passed = sum(bool(ok) for _, ok in rows)
    print(f'只读体检：{passed}/{len(rows)} 通过。未检查外网连通性、订阅内容或续期演练。')
    return int(passed != len(rows))


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, RecursionError):
        sys.exit('无法唯一、安全地识别部署或读取状态。请核对 SSH 别名和管理员权限，勿重新安装。')
