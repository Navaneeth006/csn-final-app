// CSN.Live admin helpers. Only an account with the admin claim can call them.
// setClubLogin: create a club login, or set a new password for an existing one.
// deleteClubLogin: remove the login of a deleted club.
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

initializeApp();

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function requireAdmin(request) {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in as the admin first.');
  }
  if (request.auth.token.admin !== true) {
    throw new HttpsError(
      'permission-denied',
      'Only the CSN.Live admin can manage club logins.',
    );
  }
}

function readEmail(value) {
  const email = String(value ?? '').trim().toLowerCase();
  if (email.length > 254 || !EMAIL_PATTERN.test(email)) {
    throw new HttpsError('invalid-argument', 'Enter a valid email address.');
  }
  return email;
}

function readPassword(value) {
  const password = String(value ?? '');
  if (password.length < 8) {
    throw new HttpsError(
      'invalid-argument',
      'Use a password with at least 8 characters.',
    );
  }
  if (!/[A-Za-z]/.test(password) || !/[0-9]/.test(password)) {
    throw new HttpsError(
      'invalid-argument',
      'Use a password with at least one letter and one number.',
    );
  }
  return password;
}

function readClubId(value) {
  const clubId = String(value ?? '').trim();
  if (!clubId || clubId.length > 120) {
    throw new HttpsError('invalid-argument', 'The club ID is missing.');
  }
  return clubId;
}

async function findUser(email) {
  try {
    return await getAuth().getUserByEmail(email);
  } catch (error) {
    if (error.code === 'auth/user-not-found') return null;
    throw error;
  }
}

exports.setClubLogin = onCall(async (request) => {
  requireAdmin(request);
  const email = readEmail(request.data && request.data.email);
  const password = readPassword(request.data && request.data.password);
  const clubId = readClubId(request.data && request.data.clubId);
  const auth = getAuth();
  const user = await findUser(email);

  if (user) {
    const claims = user.customClaims || {};
    if (claims.admin === true) {
      throw new HttpsError(
        'already-exists',
        'This email is the admin account. Use a different email for the club.',
      );
    }
    if (claims.clubId && claims.clubId !== clubId) {
      throw new HttpsError(
        'already-exists',
        'This email is already the login for another club. Use a different email.',
      );
    }
    await auth.updateUser(user.uid, { password });
    if (claims.clubId !== clubId) {
      await auth.setCustomUserClaims(user.uid, { ...claims, clubId });
    }
    return { email, created: false };
  }

  const created = await auth.createUser({ email, password });
  await auth.setCustomUserClaims(created.uid, { clubId });
  return { email, created: true };
});

exports.deleteClubLogin = onCall(async (request) => {
  requireAdmin(request);
  const email = readEmail(request.data && request.data.email);
  const clubId = readClubId(request.data && request.data.clubId);
  const auth = getAuth();
  const user = await findUser(email);
  if (!user) return { email, deleted: false };
  const claims = user.customClaims || {};
  if (claims.admin === true || claims.clubId !== clubId) {
    throw new HttpsError(
      'failed-precondition',
      'This email is not the login for this club, so nothing was removed.',
    );
  }
  await auth.deleteUser(user.uid);
  return { email, deleted: true };
});
