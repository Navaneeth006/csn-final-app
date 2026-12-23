// Read-only check: which sign-in methods are enabled in Firebase Auth.
// Run: node scripts/auth-status.cjs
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
  const res = await fetch(
    `https://identitytoolkit.googleapis.com/admin/v2/projects/${PROJECT}/config`,
    { headers: { Authorization: `Bearer ${token}` } },
  );
  const body = await res.json();
  console.log('config', res.status);
  if (!res.ok) {
    console.log(JSON.stringify(body).slice(0, 400));
    return;
  }
  for (const [name, value] of Object.entries(body.signIn || {})) {
    console.log(' -', name, ':', value.enabled ? 'enabled' : 'disabled');
  }
  console.log('authorizedDomains:', (body.authorizedDomains || []).join(', '));
}

main().catch((e) => {
  console.error(e.message);
  process.exitCode = 1;
});
