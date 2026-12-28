"""Sends Second.aab to Google Play. Usage: play_upload.py Second.aab internal[,alpha]
Needs PLAY_SA_JSON (the service account key) in the environment. Never prints the key."""
import json, os, sys, time

import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account

PKG = os.environ.get('PKG') or 'com.shutup.second'
API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/' + PKG
UP = 'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/' + PKG
CHUNK = 32 * 1024 * 1024


class PlayError(Exception):
    pass


def main():
    path, tracks = sys.argv[1], [t.strip() for t in sys.argv[2].split(',') if t.strip()]
    if 'production' in tracks:
        sys.exit('This script never publishes to production.')
    try:
        info = json.loads(os.environ['PLAY_SA_JSON'])
        cred = service_account.Credentials.from_service_account_info(
            info, scopes=['https://www.googleapis.com/auth/androidpublisher'])
    except (KeyError, ValueError):
        sys.exit('PLAY_SA_JSON is not a full service account key file.')

    def call(method, url, **kw):
        headers = kw.pop('headers', {})
        for n in range(5):
            if not cred.valid:
                cred.refresh(Request())
            try:
                r = requests.request(method, url, headers={**headers, 'Authorization': 'Bearer ' + cred.token},
                                     timeout=600, **kw)
            except requests.ConnectionError:
                if n == 4:
                    raise
                time.sleep(5 * (n + 1))
                continue
            if r.status_code < 500:
                break
            time.sleep(5 * (n + 1))
        if r.status_code >= 400:
            try:
                msg = r.json()['error']['message']
            except Exception:
                msg = r.text[:400]
            raise PlayError('Google Play said %d: %s' % (r.status_code, msg))
        return r

    edit = call('POST', API + '/edits', json={}).json()['id']
    size = os.path.getsize(path)
    start = call('POST', f'{UP}/edits/{edit}/bundles?uploadType=resumable&ackBundleInstallationWarning=true',
                 headers={'X-Upload-Content-Type': 'application/octet-stream', 'X-Upload-Content-Length': str(size)})
    place, sent, last = start.headers['Location'], 0, None
    with open(path, 'rb') as f:
        while sent < size:
            f.seek(sent)
            data = f.read(CHUNK)
            last = call('PUT', place, data=data, allow_redirects=False,
                        headers={'Content-Range': f'bytes {sent}-{sent + len(data) - 1}/{size}'})
            if last.status_code == 308:
                got = last.headers.get('Range')
                sent = int(got.split('-')[1]) + 1 if got else 0
            else:
                sent = size
            print(f'sent {sent // 1048576} of {size // 1048576} MB', flush=True)
    code = str(last.json()['versionCode'])

    def release(edit_id, status):
        for t in tracks:
            call('PUT', f'{API}/edits/{edit_id}/tracks/{t}',
                 json={'track': t, 'releases': [{'name': '1.0.' + code, 'versionCodes': [code], 'status': status}]})
        call('POST', f'{API}/edits/{edit_id}:commit')

    if os.environ.get('MIC') == 'true':
        # the version that uses the mic in the background: Play shows its form (App content > Foreground service) only after a
        # bundle with that permission is there. It goes in as a DRAFT next to the running release: testers keep what they have.
        t = tracks[0]
        now = [r for r in call('GET', f'{API}/edits/{edit}/tracks/{t}').json().get('releases', []) if r.get('status') != 'draft']
        call('PUT', f'{API}/edits/{edit}/tracks/{t}',
             json={'track': t, 'releases': now + [{'name': f'1.0.{code} mic', 'versionCodes': [code], 'status': 'draft'}]})
        call('POST', f'{API}/edits/{edit}:commit')
        print(f'DONE: {code} is a DRAFT on {t}; still live: {[r.get("versionCodes") for r in now]}')
        return
    if os.environ.get('DRAFT') == '1':
        release(edit, 'draft')
        print(f'DONE: {code} is a DRAFT on {", ".join(tracks)} of {PKG}')
        return
    try:
        release(edit, 'completed')
        print(f'DONE: {code} is live on {", ".join(tracks)}')
    except PlayError as e:
        if 'draft' not in str(e).lower():
            raise
        # Google allows only draft releases until the app's setup in Play Console is finished
        release(edit, 'draft')
        print(f'::warning::{code} is in Play Console as a DRAFT on {", ".join(tracks)}: Google wants the app setup '
              'finished first. Open the release there and press Start rollout.')


if __name__ == '__main__':
    try:
        main()
    except PlayError as e:
        print('::error::' + str(e))
        sys.exit(1)
