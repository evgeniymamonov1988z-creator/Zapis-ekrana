"""Upload only checked installers; stage first and verify the remote sizes."""
import ftplib
import os
from pathlib import Path

root = Path('installers')
files = [root / name for name in ('Ekrannik-Setup.exe', 'Ekrannik-Full-Setup.exe', 'Ekrannik-Unlock.exe')]
for p in files:
    if not p.is_file():
        raise RuntimeError('Missing checked installer: ' + p.name)
host = os.environ['FTP_HOST'].strip().split('://')[-1].rstrip('/')
user = os.environ['FTP_USER'].strip()
password = os.environ['FTP_PASSWORD'].strip()
remote = os.environ.get('FTP_SITE_DIR', '/domains/evgeniymamonov.com/public_html')
with ftplib.FTP(host, timeout=120) as ftp:
    ftp.login(user, password)
    ftp.cwd(remote)
    for p in files:
        stage = p.name + '.new-' + os.environ.get('GITHUB_RUN_ID', 'checked')
        with p.open('rb') as f:
            ftp.storbinary('STOR ' + stage, f, blocksize=262144)
        ftp.voidcmd('TYPE I')
        if ftp.size(stage) != p.stat().st_size:
            raise RuntimeError('Remote upload size mismatch: ' + p.name)
    for p in files:
        stage = p.name + '.new-' + os.environ.get('GITHUB_RUN_ID', 'checked')
        try:
            ftp.rename(stage, p.name)
        except ftplib.error_perm:
            ftp.delete(p.name)
            ftp.rename(stage, p.name)
        print('Published checked installer:', p.name, p.stat().st_size)
