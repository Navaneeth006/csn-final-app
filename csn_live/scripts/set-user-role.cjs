const { applicationDefault, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

const [email, role, clubId] = process.argv.slice(2);
const projectId = process.env.GOOGLE_CLOUD_PROJECT || process.env.FIREBASE_PROJECT_ID;

if (!email || !['admin', 'club'].includes(role) || (role === 'club' && !clubId)) {
  console.error('Usage: node set-user-role.cjs <email> <admin|club> [clubId]');
  process.exit(2);
}
if (!projectId) {
  console.error('Set FIREBASE_PROJECT_ID to the Firebase project ID first.');
  process.exit(2);
}

initializeApp({ credential: applicationDefault(), projectId });

async function main() {
  const auth = getAuth();
  const user = await auth.getUserByEmail(email);
  const claims = { ...(user.customClaims || {}) };
  delete claims.admin;
  delete claims.clubId;
  if (role === 'admin') claims.admin = true;
  if (role === 'club') claims.clubId = clubId;
  await auth.setCustomUserClaims(user.uid, claims);
  console.log(`Assigned ${role} access to ${email}. Ask them to sign out and back in.`);
}

main().catch((error) => {
  console.error(error.message || error);
  process.exitCode = 1;
});
