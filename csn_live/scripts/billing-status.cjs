// Read-only check: list billing accounts and the billing state of projects.
// Run: node scripts/billing-status.cjs
const fs = require('fs');
const os = require('os');
const path = require('path');
const { loadFirebaseConfig } = require('./firebase-config.cjs');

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

async function get(token, url) {
  const res = await fetch(url, { headers: { Authorization: `Bearer ${token}` } });
  return { status: res.status, body: await res.json() };
}

async function main() {
  const token = await accessToken();

  const accounts = await get(token, 'https://cloudbilling.googleapis.com/v1/billingAccounts');
  console.log('billing accounts:', accounts.status);
  for (const account of accounts.body.billingAccounts || []) {
    console.log(' -', account.name, '|', account.displayName, '| open:', account.open);
  }

  for (const project of [loadFirebaseConfig().project]) {
    const info = await get(
      token,
      `https://cloudbilling.googleapis.com/v1/projects/${project}/billingInfo`,
    );
    console.log(project, '->', info.status, JSON.stringify(info.body).slice(0, 220));
  }
}

main().catch((e) => {
  console.error(e.message);
  process.exitCode = 1;
});
