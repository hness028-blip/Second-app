"""Gives a version that is already in Play (internal testing) to the closed testers. Usage: play_promote.py 5018
Needs PLAY_SA_JSON in the environment. Never touches production."""
import json, os, sys

import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account

API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.shutup.second'
code = str(int(sys.argv[1]))
cred = service_account.Credentials.from_service_account_info(
    json.loads(os.environ['PLAY_SA_JSON']), scopes=['https://www.googleapis.com/auth/androidpublisher'])
cred.refresh(Request())


def call(method, url, **kw):
    r = requests.request(method, url, headers={'Authorization': 'Bearer ' + cred.token}, timeout=120, **kw)
    if r.status_code >= 400:
        try:
            msg = r.json()['error']['message']
        except Exception:
            msg = r.text[:400]
        print(f'::error::Google Play said {r.status_code}: {msg}')
        sys.exit(1)
    return r


edit = call('POST', API + '/edits', json={}).json()['id']
now = call('GET', f'{API}/edits/{edit}/tracks/internal').json()
if code not in [c for r in now.get('releases', []) for c in r.get('versionCodes', [])]:
    print(f'::error::{code} is not the version in internal testing')
    sys.exit(1)
call('PUT', f'{API}/edits/{edit}/tracks/alpha',
     json={'track': 'alpha', 'releases': [{'name': '1.0.' + code, 'versionCodes': [code], 'status': 'completed'}]})
call('POST', f'{API}/edits/{edit}:commit')
print(f'DONE: {code} given to closed testing (alpha)')
