"""Prints which version is on every Play testing track. Reads only, changes nothing."""
import json, os
import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account

API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/' + (os.environ.get('PKG') or 'com.shutup.second')
cred = service_account.Credentials.from_service_account_info(
    json.loads(os.environ['PLAY_SA_JSON']), scopes=['https://www.googleapis.com/auth/androidpublisher'])
cred.refresh(Request())
H = {'Authorization': 'Bearer ' + cred.token}
e = requests.post(API + '/edits', headers=H, json={}, timeout=60).json()
if 'id' not in e:
    raise SystemExit('PLAY SAYS: ' + str(e))
r = requests.get(f"{API}/edits/{e['id']}/tracks", headers=H, timeout=60).json()
for t in r.get('tracks', []):
    for x in t.get('releases', []) or [{}]:
        print('TRACK', t['track'], x.get('status'), x.get('versionCodes'), x.get('name'), x.get('countryTargeting'))
print('TRACK raw error', r['error'].get('message')) if 'error' in r else None
requests.delete(f"{API}/edits/{e['id']}", headers=H, timeout=60)
