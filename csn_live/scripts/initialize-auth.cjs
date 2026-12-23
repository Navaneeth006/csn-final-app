// One-time helper: initialise Firebase Authentication, then turn on
// Email/Password sign-in. Run: node scripts/initialize-auth.cjs
const fs = require('fs');
const os = require('os');
const path = require('path');
const { loadFirebaseConfig } = require('./firebase-config.cjs');

let PROJECT = '';
const CLIENT_ID =
  '563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com';
const CLIENT_SECRET = 'j9iVZfS8kkCEFUPaAeJV0sAi';

async function accessToken() {
  const file = path.join(os.homedir(), '.config', 'configstore', 'firebase-tools.json');
  const tokens = JSON.parse(fs.readFileSync(file, 'utf8')).tokens;
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'refresh_token',
      refresh_token: tokens.refresh_token,
      client_id: CLIENT_ID,
      client_secret: CLIENT_SECRET,
    }),
  });
  const body = await res.json();
  if (!res.ok) throw new Error('token refresh failed: ' + JSON.stringify(body));
  return body.access_token;
}

async function main() {
  PROJECT = loadFirebaseConfig().project;
  console.log('Project:', PROJECT);
  const token = await accessToken();
  const auth = { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' };

  const init = await fetch(
    `https://identitytoolkit.googleapis.com/v2/projects/${PROJECT}/identityPlatform:initializeAuth`,
    { method: 'POST', headers: auth, body: '{}' },
  );
  console.log('initializeAuth', init.status, (await init.text()).slice(0, 200));

  const patch = await fetch(
    `https://identitytoolkit.googleapis.com/admin/v2/projects/${PROJECT}/config?updateMask=signIn.email`,
    {
      method: 'PATCH',
      headers: auth,
      body: JSON.stringify({ signIn: { email: { enabled: true, passwordRequired: true } } }),
    },
  );
  const body = await patch.json();
  console.log('email sign-in', patch.status, JSON.stringify(body.signIn || body).slice(0, 300));
}

main().catch((e) => {
  console.error(e.message);
  process.exitCode = 1;
});
