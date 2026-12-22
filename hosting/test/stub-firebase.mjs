// A stand-in for the Firebase Auth SDK, used only by the fixture tests.
// The page is loaded with __stub=<behaviour> in the query, so a case can make
// the SDK answer a valid code, an expired one, an invalid one, or a refusal
// while saving, without any network and without a real project.
const q = new URLSearchParams(location.search);
const behaviour = q.get('__stub') || 'ok';

const fail = (code) => Object.assign(new Error(code), { code });

export function initializeApp() { return { name: '[stub]' }; }
export function getAuth() { return { stub: true }; }

export async function verifyPasswordResetCode() {
  if (behaviour === 'expired') throw fail('auth/expired-action-code');
  if (behaviour === 'invalid') throw fail('auth/invalid-action-code');
  return 'student@univ-msila.dz';
}

export async function confirmPasswordReset() {
  if (behaviour === 'weak') throw fail('auth/weak-password');
  if (behaviour === 'expired') throw fail('auth/expired-action-code');
  return;
}

export async function applyActionCode() {
  if (behaviour === 'expired') throw fail('auth/expired-action-code');
  if (behaviour === 'invalid') throw fail('auth/invalid-action-code');
  return;
}

export async function checkActionCode() {
  if (behaviour === 'expired') throw fail('auth/expired-action-code');
  if (behaviour === 'invalid') throw fail('auth/invalid-action-code');
  return { data: { email: 'old.address@univ-msila.dz' } };
}
