// Create the three default CSN.Live logins and seed starter club data.
// Run: node scripts/provision-defaults.cjs
// It uses the Firebase CLI login on this computer. No key file is written.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { loadFirebaseConfig } = require('./firebase-config.cjs');

const { project: PROJECT, apiKey: API_KEY } = loadFirebaseConfig({ requireApiKey: true });
const CLIENT_ID =
  '563584335869-fgrhgmd47bqnekij5i8b5pr03ho849e6.apps.googleusercontent.com';
const CLIENT_SECRET = 'j9iVZfS8kkCEFUPaAeJV0sAi';

// Passwords are not stored in this public script. Put the staff logins in
// scripts/seed-accounts.local.json (ignored by git):
// { "accounts": [ { "email", "password", "claims", "label" }, ... ] }
const ACCOUNTS_FILE = path.join(__dirname, 'seed-accounts.local.json');
if (!fs.existsSync(ACCOUNTS_FILE)) {
  throw new Error(
    'Create scripts/seed-accounts.local.json with the staff accounts before running this script.',
  );
}
const ACCOUNTS = JSON.parse(fs.readFileSync(ACCOUNTS_FILE, 'utf8')).accounts;

const CLUBS = [
  {
    id: 'red-table',
    name: 'Red Table Club',
    about:
      'A snooker and pool club in the heart of Bengaluru. We host weekly leagues, cue-sport tournaments and live match nights.',
    address: 'Indiranagar, Bengaluru, Karnataka',
    phone: '+91 98450 00001',
    email: 'redtable@csnlive.app',
    logo: '',
  },
  {
    id: 'city-cues',
    name: 'City Cues Club',
    about:
      'A friendly community club for cue sports and evening events. Open to members and guests every day.',
    address: 'Malleshwaram, Bengaluru, Karnataka',
    phone: '+91 98450 00002',
    email: 'citycues@csnlive.app',
    logo: '',
  },
];

function iso(daysFromNow, hour) {
  const d = new Date();
  d.setDate(d.getDate() + daysFromNow);
  d.setHours(hour, 0, 0, 0);
  return d.toISOString();
}

const EVENTS = [
  {
    id: 'red-table-friday-league',
    clubId: 'red-table',
    title: 'Friday Night League',
    about:
      'Our weekly league night. Six frames, two tables, open to all members. Come early to warm up.',
    status: 'Upcoming',
    kind: 'Event',
    date: iso(2, 19),
    endsAt: iso(2, 22),
    autoSchedule: true,
    youtube: '',
    thumbnail: '',
  },
  {
    id: 'city-cues-open-cup',
    clubId: 'city-cues',
    title: 'City Cues Open Cup',
    about:
      'A one-day 8-ball tournament with a knockout draw. Entry is open to members and guests.',
    status: 'Upcoming',
    kind: 'Tournament',
    date: iso(9, 10),
    endsAt: iso(9, 18),
    autoSchedule: true,
    youtube: '',
    thumbnail: '',
  },
  {
    id: 'red-table-sunday-stream',
    clubId: 'red-table',
    title: 'Sunday Showcase',
    about:
      'A live stream of our top table. Follow the scoreboard and watch the frames as they happen.',
    status: 'Completed',
    kind: 'Event',
    date: iso(-7, 18),
    endsAt: iso(-7, 21),
    autoSchedule: true,
    youtube: '',
    thumbnail: '',
  },
];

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

async function createUser(account) {
  const signUp = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${API_KEY}`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: account.email,
        password: account.password,
        returnSecureToken: true,
      }),
    },
  );
  const body = await signUp.json();
  if (signUp.ok) return { uid: body.localId, created: true };
  if (body?.error?.message === 'EMAIL_EXISTS') {
    const signIn = await fetch(
      `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${API_KEY}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          email: account.email,
          password: account.password,
          returnSecureToken: true,
        }),
      },
    );
    const signedIn = await signIn.json();
    if (!signIn.ok) throw new Error(`${account.email}: ${signedIn?.error?.message}`);
    return { uid: signedIn.localId, created: false };
  }
  throw new Error(`${account.email}: ${body?.error?.message || signUp.status}`);
}

async function setClaims(token, uid, claims) {
  for (const url of [
    `https://identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts:update`,
    `https://identitytoolkit.googleapis.com/admin/v2/projects/${PROJECT}/accounts:update`,
  ]) {
    const res = await fetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ localId: uid, customAttributes: JSON.stringify(claims) }),
    });
    const body = await res.json().catch(() => ({}));
    if (res.ok) return { ok: true, url, body };
    console.log('  claims try failed', res.status, JSON.stringify(body).slice(0, 200));
  }
  return { ok: false };
}

function firestoreValue(value) {
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') return { integerValue: String(value) };
  return { stringValue: value ?? '' };
}

async function writeDoc(token, collection, id, data) {
  const fields = Object.fromEntries(
    Object.entries(data).map(([key, value]) => [key, firestoreValue(value)]),
  );
  const res = await fetch(
    `https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents/${collection}/${id}`,
    {
      method: 'PATCH',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ fields }),
    },
  );
  const body = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`${collection}/${id}: ${res.status} ${JSON.stringify(body).slice(0, 300)}`);
  return body.name;
}

async function main() {
  const token = await accessToken();

  console.log('Accounts');
  for (const account of ACCOUNTS) {
    const user = await createUser(account);
    const claims = await setClaims(token, user.uid, account.claims);
    console.log(
      ` - ${account.email} (${account.label}) uid=${user.uid} ${user.created ? 'created' : 'exists'} claims=${claims.ok ? 'set' : 'FAILED'}`,
    );
  }

  console.log('Clubs');
  for (const club of CLUBS) {
    console.log(' -', await writeDoc(token, 'clubs', club.id, club));
  }

  console.log('Events');
  for (const event of EVENTS) {
    console.log(' -', await writeDoc(token, 'events', event.id, event));
  }
}

main().catch((error) => {
  console.error(error.message || error);
  process.exitCode = 1;
});
