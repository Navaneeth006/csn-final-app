// One-time helper: enable Google Cloud APIs for the CSN.Live Firebase project
// with the Firebase CLI's own login. Run: node scripts/enable-apis.cjs
const fs = require('fs');
const os = require('os');
const path = require('path');
const { loadFirebaseConfig } = require('./firebase-config.cjs');

let PROJECT = '';
const APIS = [
  'firestore.googleapis.com',
  'firebasestorage.googleapis.com',
  'storage.googleapis.com',
  'identitytoolkit.googleapis.com',
];
const CLIENT_ID =
  '563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com';
const CLIENT_SECRET = 'j9iVZfS8kkCEFUPaAeJV0sAi';

function readTokens() {
  const file = path.join(os.homedir(), '.config', 'configstore', 'firebase-tools.json');
  return JSON.parse(fs.readFileSync(file, 'utf8')).tokens;
}

async function accessToken() {
  const tokens = readTokens();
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
  const token = await accessToken();
  console.log('Project:', PROJECT);
  for (const api of APIS) {
    const res = await fetch(
      `https://serviceusage.googleapis.com/v1/projects/${PROJECT}/services/${api}:enable`,
      { method: 'POST', headers: { Authorization: `Bearer ${token}` } },
    );
    const body = await res.json();
    console.log(api, res.status, res.ok ? 'enabled' : JSON.stringify(body).slice(0, 300));
  }
  await enableEmailSignIn(token);
}

async function enableEmailSignIn(token) {
  const res = await fetch(
    `https://identitytoolkit.googleapis.com/admin/v2/projects/${PROJECT}/config?updateMask=signIn.email`,
    {
      method: 'PATCH',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ signIn: { email: { enabled: true, passwordRequired: true } } }),
    },
  );
  const body = await res.json();
  const email = body.signIn && body.signIn.email;
  console.log('email/password sign-in', res.status, JSON.stringify(email || body).slice(0, 300));
}

main().catch((e) => {
  console.error(e.message);
  process.exitCode = 1;
});
