"""Publish only the reviewed static localization patch; retain private CI backups."""
import ftplib,os,json,hashlib,io
from pathlib import Path
base=Path('tools/site-patches');items=json.loads((base/'manifest.json').read_text())
hashof=lambda data:hashlib.sha256(data).hexdigest()
host=os.environ['FTP_HOST'].strip().split('://')[-1].rstrip('/')
backup=Path('site-backup');backup.mkdir(exist_ok=True)
with ftplib.FTP(host,timeout=120) as ftp:
    ftp.login(os.environ['FTP_USER'].strip(),os.environ['FTP_PASSWORD'].strip())
    ftp.cwd(os.environ.get('FTP_SITE_DIR','/domains/evgeniymamonov.com/public_html'))
    def read(path,allow_missing=False):
        out=io.BytesIO()
        try:ftp.retrbinary('RETR '+path,out.write)
        except ftplib.error_perm as e:
            if allow_missing and str(e).startswith('550'):return None
            raise
        return out.getvalue()
    staged=[]
    for item in items:
        target=item['remote'];data=(base/item['local']).read_bytes();old=read(target,True)
        if old is not None and hashof(old)==hashof(data):
            print('Already current:',target);continue
        if item['expected'] is None:
            if old is not None:raise RuntimeError('New target already exists with different content: '+target)
        elif old is None or hashof(old)!=item['expected']:
            raise RuntimeError('Live file changed since review: '+target)
        if old is not None:
            saved=backup/target;saved.parent.mkdir(parents=True,exist_ok=True);saved.write_bytes(old)
        stage=target+'.new-'+os.environ.get('GITHUB_RUN_ID','checked')
        ftp.storbinary('STOR '+stage,io.BytesIO(data))
        if hashof(read(stage))!=hashof(data):raise RuntimeError('Staged content mismatch: '+target)
        staged.append((target,stage,old,data))
    published=[]
    try:
        for target,stage,old,data in staged:
            ftp.rename(stage,target);published.append((target,old))
            if hashof(read(target))!=hashof(data):raise RuntimeError('Published content mismatch: '+target)
            print('Published checked localization:',target)
    except Exception:
        for target,old in reversed(published):
            if old is None:ftp.delete(target)
            else:ftp.storbinary('STOR '+target,io.BytesIO(old))
        raise
