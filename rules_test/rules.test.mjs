import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import { doc, getDoc, setDoc, getDocs, collection, deleteDoc, updateDoc, writeBatch, serverTimestamp, query, where } from 'firebase/firestore';
import test from 'node:test';

const env = await initializeTestEnvironment({
  projectId: 'demo-rafiq',
  firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8085 },
});
const ctx = (uid, email, verified = true) =>
  env.authenticatedContext(uid, { email, email_verified: verified }).firestore();
const T = (uid) => ctx(uid, uid + '@univ-oran1.dz');        // teacher mailbox
const S = (uid) => ctx(uid, uid + '@gmail.com');           // student mailbox
const Su = (uid) => ctx(uid, uid + '@gmail.com', false);   // unverified student

await env.withSecurityRulesDisabled(async (c) => {
  const d = c.firestore();
  for (const t of ['t1', 't2']) await setDoc(doc(d, `accounts/${t}`), { role: 'teacher', first: 'a', last: 'b' });
  await setDoc(doc(d, 'accounts/stu1'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  await setDoc(doc(d, 'accounts/stu2'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' }); // same bac declared
  await setDoc(doc(d, 'accounts/stu3'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r2', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  await setDoc(doc(d, 'accounts/stu4'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  await setDoc(doc(d, 'accounts/stu5'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1', gk: '2' });
  await setDoc(doc(d, 'accounts/stu6'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1', tid: 't2' });
  await setDoc(doc(d, 'accounts/stu7'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r7', gk: '1', specialty: 'Other', year: 'Y', group: '1' });  // other specialty
  await setDoc(doc(d, 'accounts/stu8'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r8', gk: '9', specialty: 'S', year: 'Y', group: '9' });      // group not published
  await setDoc(doc(d, 'accounts/stu9'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r9', gk: '1', specialty: 'S', year: 'Z', group: '1' });      // other year
  await setDoc(doc(d, 'catalog/t1'), { module: 'M', specialty: 'S', year: 'Y', groups: ['1'], code: 'code1' });
  await setDoc(doc(d, 'portals/code2'), { ownerUid: 't2', courseName: 'c2' });
  await setDoc(doc(d, 'portals/code2/records/r1'), { firstName: 'a', gk: '1' });
  await setDoc(doc(d, 'users/t1/students/s1'), { regNo: '1', firstName: 'a', lastName: 'b', group: 'g' });
  await setDoc(doc(d, 'users/t1/grades/s1'), { research: 5 });
  await setDoc(doc(d, 'portals/code1'), { ownerUid: 't1', courseName: 'c' });
  await setDoc(doc(d, 'portals/code1/records/r1'), { firstName: 'a', gk: '1' });
  await setDoc(doc(d, 'portals/code1/records/r2'), { firstName: 'b', gk: '1' });
  await setDoc(doc(d, 'accounts/stu11'), { role: 'student', verified: true, first: 'c', last: 'd', bac: 'r11', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  await setDoc(doc(d, 'portals/code1/records/r11'), { firstName: 'c', gk: '1' });
  await setDoc(doc(d, 'accounts/stu12'), { role: 'student', first: 'e', last: 'f', bac: 'r12', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  await setDoc(doc(d, 'portals/code1/records/r12'), { firstName: 'e', gk: '1' });
  // an entry tagged for another teacher does not open a portal it does not own
  await setDoc(doc(d, 'catalog/code9'), { module: 'X', specialty: 'S', year: 'Y', groups: ['1'], code: 'code9', ownerUid: 't2' });
  await setDoc(doc(d, 'portals/code9'), { ownerUid: 't1' });
});

test('accounts: create once, no role change, no reading others', async () => {
  await assertSucceeds(setDoc(doc(ctx('n1', 'n1@x.com'), 'accounts/n1'), { role: 'student', first: 'a', last: 'b', bac: 'abcd', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' }));
  await assertFails(updateDoc(doc(ctx('n1', 'n1@x.com'), 'accounts/n1'), { role: 'teacher' }));
  await assertFails(setDoc(doc(ctx('n2', 'n2@x.com'), 'accounts/n3'), { role: 'student', first: 'a', last: 'b', bac: 'abcd' }));
  await assertFails(setDoc(doc(ctx('n4', 'n4@x.com'), 'accounts/n4'), { role: 'admin', first: 'a', last: 'b' }));
  await assertFails(setDoc(doc(ctx('n5', 'n5@x.com'), 'accounts/n5'), { role: 'student', first: 'a', last: 'b' })); // no bac
  await assertFails(setDoc(doc(ctx('n6', 'n6@x.com'), 'accounts/n6'), { role: 'student', first: 'a', last: 'b', bac: 'abcd' })); // no module/specialty/year/group
  await assertFails(getDoc(doc(S('stu3'), 'accounts/stu1')));
  await assertSucceeds(getDoc(doc(S('stu3'), 'accounts/stu3')));
});

test('student signup accepts the university IDs the current form sends', async () => {
  const fields = { role: 'student', first: 'a', last: 'b', bac: '20261234', gk: '1',
    specialty: 'S', year: 'Y', group: '1', facultyId: 'faculty-1', departmentId: 'department-1', specialtyId: 'specialty-1' };
  const signup = (id, extra = {}) => setDoc(doc(ctx(id, `${id}@gmail.com`), `accounts/${id}`), { ...fields, ...extra });
  await assertSucceeds(signup('withStructure'));
  await assertFails(signup('withFalseApproval', { role: 'admin' }));
  await assertFails(signup('teacherWithStructure', { role: 'teacher', approved: false }));
  await assertFails(signup('withBadStructure', { facultyId: 'x'.repeat(81) }));
});

test('teacher sign-up profile is accepted, and starts unapproved', async () => {
  await assertSucceeds(setDoc(doc(ctx('tn', 'tn@univ-msila.dz', false), 'accounts/tn'), { role: 'teacher', first: 'mayouf', last: 'raouf', approved: false }));
  // the approval flag is not optional: a teacher sign-up cannot skip the queue
  await assertFails(setDoc(doc(ctx('tn2', 'tn2@univ-msila.dz', false), 'accounts/tn2'), { role: 'teacher', first: 'mayouf', last: 'raouf' }));
  await assertFails(setDoc(doc(ctx('tn3', 'tn3@univ-msila.dz', false), 'accounts/tn3'), { role: 'teacher', first: 'mayouf', last: 'raouf', approved: true }));
});

test('teacher can save a student the way the app writes it', async () => {
  const d = T('t1');
  await assertSucceeds(setDoc(doc(d, 'users/t1/students/new1'), { regNo: '35614219', firstName: 'a', lastName: 'b', group: '', email: '', phone: '', specialty: 'S', year: 'ليسانس 2' }));
});

test('teacher cannot read another teacher roster', async () => {
  await assertSucceeds(getDoc(doc(T('t1'), 'users/t1/students/s1')));
  await assertFails(getDoc(doc(T('t2'), 'users/t1/students/s1')));
  await assertFails(getDocs(collection(T('t2'), 'users/t1/students')));
  await assertFails(getDoc(doc(T('t2'), 'users/t1/grades/s1')));
  await assertFails(setDoc(doc(T('t2'), 'users/t1/students/s9'), { regNo: '9' }));
  // Firebase teaching survives an unverified mailbox after manual approval;
  // public signup remains blocked until that approval is granted.
  await assertFails(getDoc(doc(ctx('tn', 'tn@univ-msila.dz', false), 'users/tn/students/s1')));
});

test('teacher area needs a .dz mailbox and an approved teacher profile', async () => {
  await assertFails(getDoc(doc(ctx('t1', 't1@gmail.com'), 'users/t1/students/s1')));
  await assertFails(getDoc(doc(S('stu1'), 'users/stu1/students/s1')));
  await assertFails(setDoc(doc(ctx('stu1', 'stu1@univ-oran1.dz'), 'users/stu1/students/x'), { regNo: '1' })); // student profile, even with .dz
});

test('grades stay on their own scales (6/5/5/2)', async () => {
  await assertSucceeds(setDoc(doc(T('t1'), 'users/t1/grades/s2'), { research: 6, exam1: 5, exam2: 0, participation: 2 }));
  await assertFails(setDoc(doc(T('t1'), 'users/t1/grades/s3'), { research: 6.5 }));
  await assertFails(setDoc(doc(T('t1'), 'users/t1/grades/s3'), { exam1: 5.5 }));
  await assertFails(setDoc(doc(T('t1'), 'users/t1/grades/s3'), { participation: 2.5 }));
  await assertFails(setDoc(doc(T('t1'), 'users/t1/grades/s3'), { exam1: -1 }));
});

// The record whose id is his own registration number is his; the next student's is not.
test('a record is readable only by the student whose number it is', async () => {
  await assertFails(getDoc(doc(S('stu1'), 'portals/code1/records/r1')));       // a matching number alone gives no access
  await assertFails(getDoc(doc(S('stu1'), 'portals/code1/records/r2')));      // another student's record
  await assertFails(getDoc(doc(S('stu3'), 'portals/code1/records/r1')));      // and the other way round
  // listing stays closed: a teacher reads one record at a time, never the roster
  await assertFails(getDocs(collection(S('stu1'), 'portals/code1/records')));
  await assertFails(getDocs(collection(T('t1'), 'portals/code1/records')));
});

const REQ = (uid, bac, over = {}) => ({ uid, bac, name: 'a', ...over });

test('accounts: student profile no longer needs a module or teacher', async () => {
  await assertSucceeds(setDoc(doc(ctx('m1', 'm1@x.com'), 'accounts/m1'), { role: 'student', first: 'a', last: 'b', bac: 'abcd', gk: '1', specialty: 'S', year: 'Y', group: '1' }));
  await assertFails(setDoc(doc(ctx('m2', 'm2@x.com'), 'accounts/m2'), { role: 'student', first: 'a', last: 'b', bac: 'abcd', gk: '1', year: 'Y', group: '1' + 'x'.repeat(50) }));
});

test('request: a verified student joins a published course, whatever his specialty or year', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'accounts/stu10'), { role: 'student', first: 'a', last: 'b', bac: 'r1', gk: '1', specialty: 'S', year: 'Y', group: '1' });
  });
  await assertFails(setDoc(doc(S('stu10'), 'portals/code1/requests/stu10'), REQ('stu10', 'r1')));       // not attested
  await assertSucceeds(setDoc(doc(S('stu7'), 'portals/code1/requests/stu7'), REQ('stu7', 'r7')));       // other specialty: the course is what he picks
  await assertSucceeds(setDoc(doc(S('stu9'), 'portals/code1/requests/stu9'), REQ('stu9', 'r9')));       // other year: no longer a gate
  // his group is not published, but the group is checked when the claim binds
  // him to a record of the teacher's list, not at request time
  await assertSucceeds(setDoc(doc(S('stu8'), 'portals/code1/requests/stu8'), REQ('stu8', 'r8')));
  await assertFails(setDoc(doc(S('stu3'), 'portals/code1/requests/stu3'), REQ('stu3', 'r1')));          // bac differs from profile
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/requests/stu3'), REQ('stu3', 'r2')));          // someone else's uid
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/requests/stu1'), REQ('stu1', 'r1', { extra: 1 })));
  await assertFails(setDoc(doc(T('t2'), 'portals/code1/requests/t2'), REQ('t2', 'r1')));                // teacher
  await assertFails(setDoc(doc(S('stu1'), 'portals/code2/requests/stu1'), REQ('stu1', 'r1')));          // module with no catalog entry
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/requests/stu1'), REQ('stu1', 'r1')));
  await assertSucceeds(setDoc(doc(S('stu3'), 'portals/code1/requests/stu3'), REQ('stu3', 'r2')));
  await assertSucceeds(setDoc(doc(S('stu5'), 'portals/code1/requests/stu5'), REQ('stu5', 'r1')));       // profile group 1, record group key differs
});

test('request: the specialty on the account never decides the join', async () => {
  // The teacher publishes «علوم انسانية واجتماعية»; the student's registration
  // screen stores «جذع مشترك علوم إنسانية». Equality alone denied every one of
  // those requests and the teacher's queue stayed empty.
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'accounts/t3'), { role: 'teacher', first: 'a', last: 'b', approved: true });
    await setDoc(doc(d, 'catalog/codeC'), { module: 'M', specialty: 'علوم انسانية واجتماعية', year: 'ليسانس 1', groups: ['1'], code: 'codeC', ownerUid: 't3' });
    await setDoc(doc(d, 'portals/codeC'), { ownerUid: 't3', courseName: 'M' });
    await setDoc(doc(d, 'accounts/stuC'), {
      role: 'student', verified: true, first: 'a', last: 'b', bac: 'rC', gk: '1',
      specialty: 'جذع مشترك علوم إنسانية', year: 'ليسانس 1', group: '1',
    });
    await setDoc(doc(d, 'accounts/stuD'), {
      role: 'student', verified: true, first: 'a', last: 'b', bac: 'rD', gk: '1',
      specialty: 'علوم انسانية', year: 'ليسانس 1', group: '1',
    });
    await setDoc(doc(d, 'accounts/stuE'), {
      role: 'student', verified: true, first: 'a', last: 'b', bac: 'rE', gk: '1',
      specialty: 'علوم الطبيعة', year: 'ليسانس 1', group: '1',
    });
  });
  await assertSucceeds(setDoc(doc(S('stuC'), 'portals/codeC/requests/stuC'), REQ('stuC', 'rC')));
  await assertSucceeds(setDoc(doc(S('stuD'), 'portals/codeC/requests/stuD'), REQ('stuD', 'rD')));
  await assertSucceeds(setDoc(doc(S('stuE'), 'portals/codeC/requests/stuE'), REQ('stuE', 'rE'))); // another specialty entirely, and still in
});

// The production Firebase rules also require a claim bound to this account.
test('a verified student with a claim reads his own record and only that one', async () => {
  await assertFails(getDoc(doc(S('stu11'), 'portals/code1/records/r11')));
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'portals/code1/claims/r11'), { uid: 'stu11', name: 'c' });
  });
  await assertSucceeds(getDoc(doc(S('stu11'), 'portals/code1/records/r11')));
  await assertFails(getDoc(doc(S('stu11'), 'portals/code1/records/r1')));       // another student's record
  await assertFails(getDoc(doc(S('stu12'), 'portals/code1/records/r12')));      // his card is not attested yet
  await assertFails(getDocs(collection(S('stu11'), 'portals/code1/requests'))); // listing is teacher only
  await assertSucceeds(getDoc(doc(S('stu1'), 'portals/code1/requests/stu1')));  // own request
  await assertFails(getDoc(doc(S('stu3'), 'portals/code1/requests/stu1')));     // not someone else's
  await assertSucceeds(getDocs(collection(T('t1'), 'portals/code1/requests'))); // the owner lists
  await assertFails(getDocs(collection(T('t2'), 'portals/code1/requests')));    // another teacher does not
});

test('approval: only the owning teacher, only for the requesting student and the matching record', async () => {
  await assertFails(setDoc(doc(T('t2'), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a' }));       // other teacher
  await assertFails(setDoc(doc(T('t1'), 'portals/code1/claims/r1'), { uid: 'stu2', name: 'a' }));       // no request from stu2
  await assertFails(setDoc(doc(T('t1'), 'portals/code1/claims/r2'), { uid: 'stu1', name: 'a' }));       // stu1 asked for r1, not r2
  await assertFails(setDoc(doc(T('t1'), 'portals/code1/claims/r1'), { uid: 'stu5', name: 'a' }));       // group key mismatch
  await assertFails(setDoc(doc(T('t1'), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a', x: 1 }));
  await assertSucceeds(setDoc(doc(T('t1'), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a' }));
  await assertSucceeds(getDoc(doc(S('stu1'), 'portals/code1/records/r1')));                             // now unlocked
  await assertFails(getDoc(doc(S('stu1'), 'portals/code1/records/r2')));                                // only his own record
  await assertFails(getDoc(doc(S('stu3'), 'portals/code1/records/r1')));
  await assertFails(setDoc(doc(T('t1'), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'x' }));       // no update
});

test('the claim is scoped to its own portal, even for the same registration', async () => {
  await assertSucceeds(getDoc(doc(S('stu1'), 'portals/code1/records/r1')));
  await assertFails(getDoc(doc(S('stu1'), 'portals/code2/records/r1')));
  await assertFails(getDoc(doc(S('stu1'), 'portals/code2/records/r2')));
  await assertFails(setDoc(doc(T('t2'), 'portals/code2/claims/r2'), { uid: 'stu1', name: 'a' }));
});

test('teacher can reject or reset; student can withdraw own request', async () => {
  await assertFails(deleteDoc(doc(T('t2'), 'portals/code1/requests/stu3')));
  await assertFails(deleteDoc(doc(S('stu1'), 'portals/code1/requests/stu3')));
  await assertSucceeds(deleteDoc(doc(T('t1'), 'portals/code1/requests/stu3')));
  await assertSucceeds(deleteDoc(doc(S('stu5'), 'portals/code1/requests/stu5')));
  await assertFails(deleteDoc(doc(S('stu1'), 'portals/code1/claims/r1')));
  await assertSucceeds(getDoc(doc(T('t1'), 'portals/code1/claims/r1')));
  await assertSucceeds(deleteDoc(doc(T('t1'), 'portals/code1/claims/r1')));
  // Removing the binding removes the student's access; the teacher's record is retained.
  await assertFails(getDoc(doc(S('stu1'), 'portals/code1/records/r1')));
  await assertSucceeds(getDoc(doc(T('t1'), 'portals/code1/records/r1')));
  await assertFails(getDoc(doc(S('stu3'), 'portals/code1/records/r1')));
});

test('owner reads records; others cannot write; portal ownership', async () => {
  await assertSucceeds(getDoc(doc(T('t1'), 'portals/code1/records/r1')));
  await assertFails(getDoc(doc(T('t2'), 'portals/code1/records/r1')));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/records/r1'), { firstName: 'x' }));
  await assertFails(setDoc(doc(T('t2'), 'portals/code1'), { ownerUid: 't2' }));
  await assertSucceeds(setDoc(doc(T('t2'), 'portals/code4'), { ownerUid: 't2' }));
  await assertFails(setDoc(doc(T('t2'), 'portals/code3'), { ownerUid: 't1' }));
});

test('catalog: signed-in read, only the owning teacher writes own entry', async () => {
  const e = { module: 'M', specialty: 'S', year: 'Y', groups: ['1'], code: 'code1' };
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/t1'), e));
  await assertFails(setDoc(doc(T('t2'), 'catalog/t1'), e));          // other teacher
  await assertFails(setDoc(doc(S('stu1'), 'catalog/stu1'), e));      // student
  await assertFails(setDoc(doc(T('t1'), 'catalog/t1'), { ...e, extra: 1 }));
  // Signed-in students read the list of modules; a stranger with no account does not.
  await assertSucceeds(getDoc(doc(S('stu1'), 'catalog/t1')));
  await assertSucceeds(getDocs(collection(S('stu1'), 'catalog')));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'catalog/t1')));
  await assertFails(getDocs(collection(env.unauthenticatedContext().firestore(), 'catalog')));
  await assertFails(deleteDoc(doc(T('t2'), 'catalog/t1')));
});

test('catalog per module: keyed by code, owner tagged, joinable, not hijackable', async () => {
  await assertSucceeds(setDoc(doc(T('t1'), 'portals/code5'), { ownerUid: 't1', courseName: 'second' }));
  const e = { module: 'M2', specialty: 'S', year: 'Y', groups: ['1'], code: 'code5', ownerUid: 't1' };
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/code5'), e));
  await assertFails(setDoc(doc(T('t2'), 'catalog/code5'), e));                         // other teacher cannot write it
  await assertFails(setDoc(doc(T('t2'), 'catalog/code5'), { ...e, ownerUid: 't2' }));  // nor take it over
  await assertFails(setDoc(doc(T('t1'), 'catalog/code6'), e));                          // key must equal code
  await assertFails(setDoc(doc(T('t1'), 'catalog/code7'), { ...e, code: 'code7', ownerUid: 't2' })); // cannot tag another owner
  await assertFails(setDoc(doc(S('stu1'), 'catalog/code8'), { ...e, code: 'code8', ownerUid: 'stu1' })); // student
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/code5'), { ...e, module: 'M2b' }));  // owner updates
  await assertFails(setDoc(doc(T('t1'), 'catalog/code5'), { ...e, ownerUid: 't2' }));    // cannot hand it over
  await assertSucceeds(getDoc(doc(S('stu1'), 'catalog/code5')));
  // students can join the second module through its code-keyed entry
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code5/requests/stu1'), REQ('stu1', 'r1')));
  await assertSucceeds(setDoc(doc(S('stu7'), 'portals/code5/requests/stu7'), REQ('stu7', 'r7'))); // other specialty joins too
  await assertSucceeds(setDoc(doc(S('stu9'), 'portals/code5/requests/stu9'), REQ('stu9', 'r9'))); // and another year
  // an entry tagged for another teacher does not open a portal it does not own
  await assertFails(setDoc(doc(S('stu3'), 'portals/code9/requests/stu3'), REQ('stu3', 'r2')));
  await assertFails(deleteDoc(doc(T('t2'), 'catalog/code5')));
  await assertSucceeds(deleteDoc(doc(T('t1'), 'catalog/code5')));
  // module list and per-module course documents live in the teacher's private area
  await assertSucceeds(setDoc(doc(T('t1'), 'users/t1/private/modules'), { ids: ['main', 'mx'], active: 'mx' }));
  await assertSucceeds(setDoc(doc(T('t1'), 'users/t1/private/course_mx'), { name: 'M2', portalCode: '' }));
  await assertFails(getDoc(doc(T('t2'), 'users/t1/private/course_mx')));
  await assertSucceeds(setDoc(doc(T('t1'), 'users/t1/students/s9'), { regNo: '9', firstName: 'a', lastName: 'b', group: 'g', mid: 'mx' }));
});

test.after(() => env.cleanup());

// ---- research submissions
const SUB = (over = {}) => ({ name: 'b.pdf', bytes: 1000, at: 1765000000000, ...over });
test('submissions: only the approved student writes own, only owner lists', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a' });
    await setDoc(doc(d, 'portals/code1/claims/r2'), { uid: 'stu3', name: 'a' });
    await setDoc(doc(d, 'accounts/nv6'), { role: 'student', first: 'a', last: 'b', bac: 'r6', gk: '1', specialty: 'S', year: 'Y', group: '1' });
    await setDoc(doc(d, 'portals/code1/claims/r6'), { uid: 'nv6', name: 'a' });
  });
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/submissions/r1'), SUB()));
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/submissions/r1'), SUB({ name: 'new.pdf' }))); // replace
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/submissions/r2'), SUB()));      // not his number
  await assertFails(setDoc(doc(S('stu2'), 'portals/code1/submissions/r1'), SUB({ name: 'b2.pdf' }))); // matching number but no claim
  await assertFails(setDoc(doc(S('stu3'), 'portals/code1/submissions/r1'), SUB()));      // not his number
  await assertFails(setDoc(doc(S('stu4'), 'portals/code1/submissions/r2'), SUB()));      // his number is r1, not r2
  await assertSucceeds(setDoc(doc(Su('stu1'), 'portals/code1/submissions/r1'), SUB({ name: 'c.pdf' }))); // the mailbox no longer decides
  await assertFails(setDoc(doc(Su('nv6'), 'portals/code1/submissions/r6'), SUB()));    // not attested yet
  await assertFails(setDoc(doc(S('stu1'), 'portals/code2/submissions/r1'), SUB()));   // the other portal never bound a claim
  await assertFails(setDoc(doc(S('stu3'), 'portals/code2/submissions/r1'), SUB()));      // another student's number is refused everywhere
  await assertFails(setDoc(doc(T('t1'), 'portals/code1/submissions/r1'), SUB()));        // teacher cannot forge
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/submissions/r1'), SUB({ x: 1 })));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/submissions/r1'), SUB({ bytes: 20000000 })));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/submissions/r1'), SUB({ bytes: 0 })));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/submissions/r1'), SUB({ name: 'x'.repeat(121) })));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/submissions/r1'), SUB({ at: 'today' })));
  await assertSucceeds(getDoc(doc(S('stu1'), 'portals/code1/submissions/r1')));
  await assertFails(getDoc(doc(S('stu3'), 'portals/code1/submissions/r1')));            // other student
  await assertSucceeds(getDoc(doc(T('t1'), 'portals/code1/submissions/r1')));
  await assertFails(getDoc(doc(T('t2'), 'portals/code1/submissions/r1')));
  await assertSucceeds(getDocs(collection(T('t1'), 'portals/code1/submissions')));
  await assertFails(getDocs(collection(T('t2'), 'portals/code1/submissions')));
  await assertFails(getDocs(collection(S('stu1'), 'portals/code1/submissions')));
  await assertFails(deleteDoc(doc(S('stu1'), 'portals/code1/submissions/r1')));
  await assertSucceeds(deleteDoc(doc(T('t1'), 'portals/code1/submissions/r1')));
});


test('messages and QR check-in', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a' });
    await setDoc(doc(d, 'portals/code1/live/current'), { sid: 'ses1', token: 'tok2', prev: 'tok1', at: 1 });
    await setDoc(doc(d, 'portals/code1/claims/r6'), { uid: 'nv6', name: 'a' });
  });
  const msg = { from: 's', text: 'سؤال', at: 1 };
  const th = { name: 'a', lastText: 'سؤال', lastAt: 1, lastFrom: 's' };
  // student writes in his own thread
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/threads/r1/msgs/m1'), msg));
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/threads/r1'), th));
  await assertSucceeds(getDoc(doc(S('stu1'), 'portals/code1/threads/r1')));
  await assertSucceeds(getDocs(collection(S('stu1'), 'portals/code1/threads/r1/msgs')));
  // not someone else's thread, not as teacher, not unverified, not too long, not extra fields
  await assertFails(setDoc(doc(S('stu3'), 'portals/code1/threads/r1/msgs/m2'), msg));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/threads/r1/msgs/m3'), { ...msg, from: 't' }));
  await assertSucceeds(setDoc(doc(Su('stu1'), 'portals/code1/threads/r1/msgs/m4'), msg));  // the mailbox no longer decides
  await assertFails(setDoc(doc(Su('nv6'), 'portals/code1/threads/r6/msgs/m4'), msg));  // not attested yet
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/threads/r1/msgs/m5'), { ...msg, text: 'x'.repeat(1001) }));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/threads/r1/msgs/m6'), { ...msg, extra: 1 }));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/threads/r1'), { ...th, lastFrom: 't' }));
  await assertFails(getDocs(collection(S('stu3'), 'portals/code1/threads/r1/msgs')));
  await assertFails(getDocs(collection(S('stu1'), 'portals/code1/threads')));
  await assertFails(updateDoc(doc(S('stu1'), 'portals/code1/threads/r1/msgs/m1'), { text: 'edit' }));
  // teacher replies, lists, other teacher cannot
  await assertSucceeds(setDoc(doc(T('t1'), 'portals/code1/threads/r1/msgs/m7'), { from: 't', text: 'رد', at: 2 }));
  await assertSucceeds(setDoc(doc(T('t1'), 'portals/code1/threads/r1'), { ...th, lastFrom: 't' }));
  await assertSucceeds(getDocs(collection(T('t1'), 'portals/code1/threads')));
  await assertFails(setDoc(doc(T('t1'), 'portals/code1/threads/r1/msgs/m8'), { from: 's', text: 'x', at: 3 }));
  await assertFails(setDoc(doc(T('t2'), 'portals/code1/threads/r1/msgs/m9'), { from: 't', text: 'x', at: 3 }));
  // QR: live code is teacher-only
  await assertFails(getDoc(doc(S('stu1'), 'portals/code1/live/current')));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/live/current'), { sid: 'ses1', token: 'mine', prev: '-', at: 1 }));
  await assertSucceeds(getDoc(doc(T('t1'), 'portals/code1/live/current')));
  const ci = (token, sid = 'ses1') => ({ sid, reg: 'r1', uid: 'stu1', token, at: 5 });
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/checkins/ses1_r1'), ci('tok2')));
  await assertFails(updateDoc(doc(S('stu1'), 'portals/code1/checkins/ses1_r1'), { token: 'tok1' }));
  await env.withSecurityRulesDisabled(async (c) => { await deleteDoc(doc(c.firestore(), 'portals/code1/checkins/ses1_r1')); });
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/checkins/ses1_r1'), ci('tok1')));            // previous code still works
  await env.withSecurityRulesDisabled(async (c) => { await deleteDoc(doc(c.firestore(), 'portals/code1/checkins/ses1_r1')); });
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/checkins/ses1_r1'), ci('old')));                // wrong code
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/checkins/ses2_r1'), ci('tok2', 'ses2')));       // other session
  await assertFails(setDoc(doc(S('stu3'), 'portals/code1/checkins/ses1_r1'), { ...ci('tok2'), uid: 'stu3' })); // not his number
  await assertFails(setDoc(doc(Su('nv6'), 'portals/code1/checkins/ses1_r6'), { ...ci('tok2'), reg: 'r6', uid: 'nv6' })); // not attested yet
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/checkins/ses1_zz'), ci('tok2')));               // id mismatch
  await assertSucceeds(getDocs(collection(T('t1'), 'portals/code1/checkins')));
  await assertFails(getDocs(collection(S('stu1'), 'portals/code1/checkins')));
  // session closed: live deleted, nobody can check in
  await assertSucceeds(deleteDoc(doc(T('t1'), 'portals/code1/live/current')));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/checkins/ses1_r1'), ci('tok2')));
});

// ---- v1.3.0: student-card check, reviewed by a teacher in the app ----

const CARD = (over = {}) => ({
  img: 'A'.repeat(200), name: 'a b', specialty: 'S', year: 'Y', group: '1',
  status: 'pending', reason: '', submittedAt: serverTimestamp(), ...over,
});

test('card: a student files his own photo, with his own identity only', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    for (const u of ['nv1', 'nv2', 'nv3']) {
      await setDoc(doc(d, `accounts/${u}`), { role: 'student', first: 'a', last: 'b', bac: 'abcd', gk: '1', specialty: 'S', year: 'Y', group: '1' });
    }
  });
  const s = S('nv1');
  await assertFails(setDoc(doc(s, 'verifications/nv2'), CARD()));                       // someone else's card
  await assertFails(setDoc(doc(T('t1'), 'verifications/t1'), CARD()));                  // a teacher has no card
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ name: 'x y' })));         // name not his own
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ specialty: 'Other' })));
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ group: '9' })));
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ img: 'A' })));            // too small
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ img: 'A'.repeat(700001) }))); // too large
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ status: 'verified' })));  // no self-approval
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ extra: 1 })));
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ submittedAt: new Date() })));
  await assertSucceeds(setDoc(doc(s, 'verifications/nv1'), CARD()));
  // his own photo can be replaced only after a rejection, not while pending
  await assertFails(setDoc(doc(s, 'verifications/nv1'), CARD({ img: 'B'.repeat(200) })));
});

test('card: only the student and the admin read it, and only the admin decides', async () => {
  const s = S('nv1');
  await assertFails(getDoc(doc(S('nv2'), 'verifications/nv1')));     // not his own, not a reviewer
  await assertFails(getDocs(collection(S('nv2'), 'verifications')));
  await assertSucceeds(getDoc(doc(s, 'verifications/nv1')));
  await assertFails(getDoc(doc(T('t1'), 'verifications/nv1')));      // a card is the student's ID: no teacher reads it
  await assertFails(getDocs(collection(T('t1'), 'verifications')));
  await assertSucceeds(getDoc(doc(A('adm1'), 'verifications/nv1')));
  await assertSucceeds(getDocs(collection(A('adm1'), 'verifications')));

  const decide = (status, over = {}) => ({ status, reason: '', reviewedBy: 'adm1', reviewedAt: serverTimestamp(), img: '', ...over });
  await assertFails(updateDoc(doc(s, 'verifications/nv1'), decide('verified', { reviewedBy: 'nv1' })));  // self
  await assertFails(updateDoc(doc(T('t1'), 'verifications/nv1'), decide('verified', { reviewedBy: 't1' }))); // a teacher decides nothing
  await assertFails(updateDoc(doc(A('adm1'), 'verifications/nv1'), decide('verified', { img: 'A'.repeat(200) }))); // photo kept
  await assertFails(updateDoc(doc(A('adm1'), 'verifications/nv1'), decide('verified', { name: 'zz' })));      // verdict only
  await assertFails(updateDoc(doc(A('adm1'), 'verifications/nv1'), decide('maybe')));
  await assertFails(updateDoc(doc(A('adm1'), 'verifications/nv1'), decide('rejected', { reason: 'x'.repeat(141) })));
  await assertFails(updateDoc(doc(A('adm1'), 'verifications/nv2'), decide('verified')));                     // nothing pending
  await assertSucceeds(updateDoc(doc(A('adm1'), 'verifications/nv1'), decide('verified')));
});

test('accounts: only the platform opens a student account, only with a pending card, only once', async () => {
  const open = (uid, over = {}) => ({ verified: true, verifiedBy: 'adm1', verifiedAt: serverTimestamp(), ...over });
  await assertFails(updateDoc(doc(S('nv2'), 'accounts/nv2'), open('nv2', { verifiedBy: 'nv2' })));   // self
  await assertFails(updateDoc(doc(S('nv2'), 'accounts/nv2'), { verified: false }));                  // student writes the flag at all
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/nv2'), open('nv2')));                                // no card filed
  await assertFails(updateDoc(doc(T('t1'), 'accounts/nv2'), { verified: true, verifiedBy: 't1', verifiedAt: serverTimestamp() })); // a teacher decides nothing
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/adm1'), open('adm1')));                                // an admin is not a student
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/nv2'), { ...open('nv2'), role: 'teacher' }));        // profile frozen
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/nv2'), { verified: true, verifiedBy: 'adm1', verifiedAt: new Date() }));

  await assertSucceeds(setDoc(doc(S('nv2'), 'verifications/nv2'), CARD()));
  // the app sends both writes in one batch
  const d = A('adm1');
  const b = writeBatch(d);
  b.update(doc(d, 'verifications/nv2'), { status: 'verified', reason: '', reviewedBy: 'adm1', reviewedAt: serverTimestamp(), img: '' });
  b.update(doc(d, 'accounts/nv2'), open('nv2'));
  await assertSucceeds(b.commit());
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/nv2'), open('nv2')));                                // already open
  await assertSucceeds(getDoc(doc(S('nv2'), 'verifications/nv2')));
});

test('a student the admin has not attested cannot ask to join a module', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'accounts/nv4'), { role: 'student', first: 'a', last: 'b', bac: 'r1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  });
  await assertFails(setDoc(doc(S('nv4'), 'portals/code1/requests/nv4'), REQ('nv4', 'r1')));
  await assertSucceeds(setDoc(doc(S('stu6'), 'portals/code1/requests/stu6'), REQ('stu6', 'r1')));
});

test('specialty: a different field, or no field at all, still joins the published course', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'portals/codeS'), { ownerUid: 't1' });
    await setDoc(doc(d, 'catalog/codeS'), { module: 'M', specialty: 'علوم إنسانية واجتماعية', year: 'Y', groups: ['1'], code: 'codeS', ownerUid: 't1' });
    await setDoc(doc(d, 'accounts/sp1'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', gk: '1', specialty: 'علوم انسانية واجتماعية', year: 'Y', group: '1' });
    await setDoc(doc(d, 'accounts/sp2'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', gk: '1', specialty: 'علوم الطبيعة', year: 'Y', group: '1' });
    await setDoc(doc(d, 'accounts/sp3'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', gk: '1', specialty: '', year: 'Y', group: '1' });
  });
  // hamza and spacing differ from the published entry, same field
  await assertSucceeds(setDoc(doc(S('sp1'), 'portals/codeS/requests/sp1'), REQ('sp1', 'r1')));
  // the specialty is not a gate any more: the course is what the student picks
  await assertSucceeds(setDoc(doc(S('sp2'), 'portals/codeS/requests/sp2'), REQ('sp2', 'r1')));   // another field
  await assertSucceeds(setDoc(doc(S('sp3'), 'portals/codeS/requests/sp3'), REQ('sp3', 'r1')));   // no field at all
});

// ---- admin role
const A = (uid) => ctx(uid, uid + '@rafiq-admin.dz');

await env.withSecurityRulesDisabled(async (c) => {
  const d = c.firestore();
  await setDoc(doc(d, 'accounts/adm1'), { role: 'admin', first: 'a', last: 'b' });
  await setDoc(doc(d, 'accounts/adm2'), { role: 'admin', first: 'a', last: 'b' });
  await setDoc(doc(d, 'accounts/pend1'), { role: 'teacher', first: 'a', last: 'b', approved: false });
  await setDoc(doc(d, 'accounts/pend2'), { role: 'teacher', first: 'a', last: 'b', approved: true });
  await setDoc(doc(d, 'accounts/sus2'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r1', gk: '1', specialty: 'S', year: 'Y', group: '1' });
});

test('admin: lists every account; a teacher or a student cannot', async () => {
  await assertSucceeds(getDocs(collection(A('adm1'), 'accounts')));
  await assertFails(getDocs(collection(T('t1'), 'accounts')));
  await assertFails(getDocs(collection(S('stu1'), 'accounts')));
  await assertSucceeds(getDoc(doc(A('adm1'), 'accounts/pend1')));
  await assertFails(getDoc(doc(T('t1'), 'accounts/pend1')));
});

test('admin: a new teacher works only after the approval, and only the admin approves', async () => {
  const roster = { regNo: '1', firstName: 'a', lastName: 'b', group: 'g', specialty: 'S', year: 'Y' };
  await assertFails(setDoc(doc(T('pend1'), 'users/pend1/students/s1'), roster));               // waiting for approval
  await assertFails(updateDoc(doc(T('pend1'), 'accounts/pend1'), { approved: true, approvedBy: 'pend1', approvedAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(T('t1'), 'accounts/pend1'), { approved: true, approvedBy: 't1', approvedAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/pend1'), { approved: true }));          // no audit trail
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/pend1'), { first: 'x' }));              // profile stays frozen
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/pend1'), { approved: true, approvedBy: 'adm1', approvedAt: serverTimestamp() }));
  await assertSucceeds(setDoc(doc(T('pend1'), 'users/pend1/students/s1'), roster));
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/pend1'), { approved: false, approvedBy: 'adm1', approvedAt: serverTimestamp() }));
  await assertFails(setDoc(doc(T('pend1'), 'users/pend1/students/s2'), roster));               // taken back
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/pend1'), { approved: true, approvedBy: 'adm1', approvedAt: serverTimestamp() }));
});

test('admin: a suspended account keeps its data and loses its writes', async () => {
  const roster = { regNo: '1', firstName: 'a', lastName: 'b', group: 'g', specialty: 'S', year: 'Y' };
  await assertSucceeds(setDoc(doc(T('pend2'), 'users/pend2/students/s1'), roster));
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/pend2'), { status: 'paused', statusBy: 'adm1', statusAt: serverTimestamp() })); // not a status we know
  await assertFails(updateDoc(doc(T('t1'), 'accounts/pend2'), { status: 'suspended', statusBy: 't1', statusAt: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/pend2'), { status: 'suspended', statusBy: 'adm1', statusAt: serverTimestamp() }));
  await assertFails(getDoc(doc(T('pend2'), 'users/pend2/students/s1')));                       // data is there, access is not
  await assertSucceeds(getDoc(doc(A('adm1'), 'accounts/pend2')));                              // the record itself stays readable
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/pend2'), { status: 'active', statusBy: 'adm1', statusAt: serverTimestamp() }));
  await assertSucceeds(getDoc(doc(T('pend2'), 'users/pend2/students/s1')));

  // a suspended student cannot ask to join a module
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/sus2'), { status: 'suspended', statusBy: 'adm1', statusAt: serverTimestamp() }));
  await assertFails(setDoc(doc(S('sus2'), 'portals/code1/requests/sus2'), REQ('sus2', 'r1')));
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/sus2'), { status: 'active', statusBy: 'adm1', statusAt: serverTimestamp() }));
  await assertSucceeds(setDoc(doc(S('sus2'), 'portals/code1/requests/sus2'), REQ('sus2', 'r1')));

  // an admin account is not suspended from a client, so nobody locks everyone out
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/adm2'), { status: 'suspended', statusBy: 'adm1', statusAt: serverTimestamp() }));
});

test('admin: promotes an approved teacher only, never himself', async () => {
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/tn'), { role: 'admin' }));     // never approved
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/pend2'), { role: 'admin' }));
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/adm1'), { role: 'admin' }));  // self promotion
  await assertFails(updateDoc(doc(T('t1'), 'accounts/t2'), { role: 'admin' }));      // a teacher never promotes
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/pend2'), { role: 'student' })); // one way only
});

test('notices: the admin writes, everyone reads, nobody else writes', async () => {
  await assertSucceeds(setDoc(doc(A('adm1'), 'notices/n1'), { title: 'صيانة', text: 'عطلة يوم الخميس', by: 'adm1', at: serverTimestamp() }));
  await assertFails(setDoc(doc(A('adm1'), 'notices/n1b'), { title: 'x'.repeat(81), text: 'y', by: 'adm1', at: serverTimestamp() }));
  await assertFails(setDoc(doc(T('t1'), 'notices/n2'), { text: 'x', by: 't1', at: serverTimestamp() }));
  await assertFails(setDoc(doc(S('stu1'), 'notices/n3'), { text: 'x', by: 'stu1', at: serverTimestamp() }));
  await assertFails(setDoc(doc(A('adm1'), 'notices/n4'), { text: '', by: 'adm1', at: serverTimestamp() }));
  await assertSucceeds(getDocs(collection(S('stu1'), 'notices')));
  await assertSucceeds(getDocs(collection(T('t1'), 'notices')));
  await assertSucceeds(deleteDoc(doc(A('adm1'), 'notices/n1')));
});

test('admin: reads the teacher data the reports need, but never writes it', async () => {
  // The admin sees the marks and the rosters; the teacher still owns them.
  await assertSucceeds(getDoc(doc(A('adm1'), 'users/t1/grades/s1')));
  await assertSucceeds(getDocs(collection(A('adm1'), 'users/t1/students')));
  await assertSucceeds(getDoc(doc(A('adm1'), 'users/t1/attendance/a1')));
  await assertFails(setDoc(doc(A('adm1'), 'users/t1/grades/s9'), { research: 1 }));
  await assertFails(setDoc(doc(A('adm1'), 'users/t1/students/s9'), { regNo: '9', firstName: 'a', lastName: 'b' }));
  // Another teacher still cannot read them.
  await assertFails(getDoc(doc(T('t2'), 'users/t1/grades/s1')));
});

test('platform lists: the admin writes them, a teacher still publishes his own entry', async () => {
  await assertFails(setDoc(doc(T('t1'), 'platform/catalog'), { specialtiesNorm: ['x'] }));
  await assertSucceeds(getDoc(doc(S('stu1'), 'platform/catalog')));      // missing doc reads as empty
  await assertSucceeds(setDoc(doc(A('adm1'), 'platform/catalog'), {
    specialties: ['S'], years: ['Y'], groups: ['g1'],
    specialtiesNorm: ['s'], yearsNorm: ['y'],
    updatedBy: 'adm1', updatedAt: serverTimestamp(),
  }));
  const entry = (code, over = {}) => ({ module: 'M', specialty: 'S', year: 'Y', groups: ['g1'], code, ownerUid: 't1', ...over });
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/codeP1'), entry('codeP1')));
  // The lists guide the admin and the students, they no longer refuse a teacher's own publish:
  // a free-typed specialty, year or roster group must not lock him out of his own module.
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/codeP2'), entry('codeP2', { specialty: 'Z' })));
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/codeP3'), entry('codeP3', { year: 'Z' })));
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/codeP4'), entry('codeP4', { groups: ['g1', 'g7'] })));
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/codeP4b'), entry('codeP4b', { groups: ['g 1'] })));
  await assertFails(setDoc(doc(T('t2'), 'catalog/codeP2'), entry('codeP2')));  // still only the owner
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/codeP5'), entry('codeP5', { specialty: 's' })));  // case is normalised
  await env.withSecurityRulesDisabled(async (c) => { await deleteDoc(doc(c.firestore(), 'platform/catalog')); });
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/codeP6'), entry('codeP6', { specialty: 'Z' })));  // no lists, no restriction yet
});


test('settings: the admin keeps them, everyone reads, nobody else writes', async () => {
  await assertFails(setDoc(doc(T('t1'), 'settings/registration'), { open: false }));
  await assertFails(setDoc(doc(S('stu1'), 'settings/registration'), { open: false }));
  await assertSucceeds(setDoc(doc(A('adm1'), 'settings/registration'), { open: false }));
  await assertSucceeds(getDoc(doc(S('stu1'), 'settings/registration')));
  // Registration closed: no new account, teacher or student.
  await assertFails(setDoc(doc(ctx('n9', 'n9@x.com'), 'accounts/n9'), { role: 'student', first: 'a', last: 'b', bac: 'abcd', module: 'M', specialty: 'S', year: 'Y', group: '1', tid: 't1', gk: '1' }));
  await assertSucceeds(setDoc(doc(A('adm1'), 'settings/registration'), { open: true }));
  await assertSucceeds(setDoc(doc(ctx('n10', 'n10@x.com'), 'accounts/n10'), { role: 'student', first: 'a', last: 'b', bac: 'abcd', module: 'M', specialty: 'S', year: 'Y', group: '1', tid: 't1', gk: '1' }));
});

test('activity log: the admin writes his own entries only, nobody edits them', async () => {
  await assertFails(setDoc(doc(T('t1'), 'activity/a1'), { by: 't1', at: serverTimestamp(), action: 'x' }));
  await assertFails(setDoc(doc(A('adm1'), 'activity/a1'), { by: 'adm2', at: serverTimestamp(), action: 'x' }));  // not under his own uid
  await assertFails(setDoc(doc(A('adm1'), 'activity/a1'), { by: 'adm1', at: serverTimestamp(), action: 'x'.repeat(41) }));
  await assertSucceeds(setDoc(doc(A('adm1'), 'activity/a1'), { by: 'adm1', at: serverTimestamp(), action: 'block', target: 'stu1', detail: 'suspended' }));
  await assertSucceeds(getDocs(collection(A('adm2'), 'activity')));
  await assertFails(getDocs(collection(T('t1'), 'activity')));
  await assertFails(updateDoc(doc(A('adm1'), 'activity/a1'), { action: 'y' }));
  await assertFails(deleteDoc(doc(A('adm1'), 'activity/a1')));
});

test('admin: moves a student to another group, with the portal key and the trail', async () => {
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/stu3'), { group: '2', gk: '2' }));                                             // no trail
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/stu3'), { group: '2', gk: '2', groupAt: serverTimestamp() }));                  // no writer recorded
  await assertFails(updateDoc(doc(T('t1'), 'accounts/stu3'), { group: '2', gk: '2', groupBy: 't1', groupAt: serverTimestamp() }));     // a teacher never moves a student
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/stu3'), { group: '2', gk: '2', groupBy: 'adm1', groupAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(A('adm1'), 'accounts/stu3'), { bac: 'r9', group: '2', gk: '2', groupBy: 'adm1', groupAt: serverTimestamp() }));  // only the group fields
});

test('admin: removes a teacher profile, never a student or another admin', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'accounts/del1'), { role: 'teacher', first: 'a', last: 'b', approved: true });
    await setDoc(doc(d, 'accounts/del2'), { role: 'student', first: 'a', last: 'b', bac: 'r1' });
  });
  await assertFails(deleteDoc(doc(A('adm1'), 'accounts/del2')));     // never a student
  await assertFails(deleteDoc(doc(A('adm1'), 'accounts/adm2')));     // never another admin
  await assertFails(deleteDoc(doc(T('t1'), 'accounts/del1')));       // never by a teacher
  await assertSucceeds(deleteDoc(doc(A('adm1'), 'accounts/del1')));
});

test('admin: clears a teacher data on removal, and moderates the catalog', async () => {
  await assertSucceeds(deleteDoc(doc(A('adm1'), 'users/t1/students/s1')));
  await assertSucceeds(deleteDoc(doc(A('adm1'), 'users/t1/grades/s1')));
  await assertFails(setDoc(doc(A('adm1'), 'users/t1/students/s8'), { regNo: '8', firstName: 'a', lastName: 'b' }));
  // catalog: the admin can correct or remove a module, a teacher cannot touch another's
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'catalog/codeA1'), { module: 'M', specialty: 'S', year: 'Y', groups: ['g1'], code: 'codeA1', ownerUid: 't2' });
  });
  await assertFails(updateDoc(doc(T('t1'), 'catalog/codeA1'), { module: 'X', specialty: 'S', year: 'Y', groups: ['g1'], code: 'codeA1', ownerUid: 't2' }));
  await assertSucceeds(updateDoc(doc(A('adm1'), 'catalog/codeA1'), { module: 'X', specialty: 'S', year: 'Y', groups: ['g1'], code: 'codeA1', ownerUid: 't2' }));
  await assertSucceeds(deleteDoc(doc(A('adm1'), 'catalog/codeA1')));
});

test('admin: sees every module, its records and its check-ins, and decides a join request', async () => {
  await assertSucceeds(getDocs(collection(A('adm1'), 'portals')));
  await assertFails(getDocs(collection(T('t1'), 'portals')));
  await assertSucceeds(getDocs(collection(A('adm1'), 'portals/code1/requests')));
  await assertSucceeds(getDoc(doc(A('adm1'), 'portals/code1/records/r1')));
  await assertSucceeds(getDocs(collection(A('adm1'), 'portals/code1/checkins')));
  await assertFails(getDocs(collection(T('t2'), 'portals/code1/checkins')));
  // the admin may clear a request, but never write a record
  await assertSucceeds(deleteDoc(doc(A('adm1'), 'portals/code1/requests/stu1')));
  await assertFails(setDoc(doc(A('adm1'), 'portals/code1/records/r9'), { firstName: 'x', gk: '1' }));
});

test('notices: an audience the admin picks, still readable by everyone', async () => {
  await assertSucceeds(setDoc(doc(A('adm1'), 'notices/nA'), { title: 'للمدرسين', text: 'x', audience: 'teachers', by: 'adm1', at: serverTimestamp() }));
  await assertFails(setDoc(doc(A('adm1'), 'notices/nB'), { title: 'x', text: 'y', audience: 'aliens', by: 'adm1', at: serverTimestamp() }));
  await assertSucceeds(setDoc(doc(A('adm1'), 'notices/nC'), { title: 'x', text: 'y', audience: 'students', specialty: 'S', by: 'adm1', at: serverTimestamp() }));
});

test('shared space: one thread per module, the teacher and that module students only', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a' });
  });
  // a student registers himself in the space from the claim he already holds
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/members/stu1'), { uid: 'stu1', reg: 'r1', name: 'خولة' }));
  // a student registers himself with his own number, never with another student's
  await assertSucceeds(setDoc(doc(S('stu3'), 'portals/code1/members/stu3'), { uid: 'stu3', reg: 'r2', name: 'c' }));
  await assertFails(setDoc(doc(S('stu3'), 'portals/code1/members/stu3'), { uid: 'stu3', reg: 'r1', name: 'c' }));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/members/stu3'), { uid: 'stu3', reg: 'r1', name: 'c' }));
  // the teacher writes in his module's space and reads it back
  await assertSucceeds(setDoc(doc(T('t1'), 'portals/code1/discussion/m1'), { from: 't', uid: 't1', name: 'الأستاذ', text: 'مرحبا', at: 1 }));
  await assertSucceeds(getDocs(collection(T('t1'), 'portals/code1/discussion')));
  // the module's student reads the same thread and answers in it
  await assertSucceeds(getDocs(collection(S('stu1'), 'portals/code1/discussion')));
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/discussion/m2'), { from: 's', uid: 'stu1', name: 'خولة', text: 'سؤال', at: 2 }));
  // a student who is not attached to this module gets nothing, and another teacher neither
  await assertFails(getDocs(collection(S('stu2'), 'portals/code1/discussion')));
  await assertFails(setDoc(doc(S('stu2'), 'portals/code1/discussion/m3'), { from: 's', uid: 'stu2', name: 'b', text: 'x', at: 3 }));
  await assertFails(getDocs(collection(T('t2'), 'portals/code1/discussion')));
  // a message is written once and never edited
  await assertFails(updateDoc(doc(T('t1'), 'portals/code1/discussion/m1'), { text: 'x' }));
  // the author may remove his own message, and nobody else may remove it
  await assertFails(deleteDoc(doc(S('stu1'), 'portals/code1/discussion/m1')));
  await assertFails(deleteDoc(doc(T('t2'), 'portals/code1/discussion/m1')));
  await assertSucceeds(deleteDoc(doc(T('t1'), 'portals/code1/discussion/m1')));
});

test('matching: another specialty or another year still joins the module', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'accounts/stu20'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r20', tid: 't1', gk: '1', module: 'M', specialty: 'علوم انسانية', year: 'اولى', group: '1' });
    await setDoc(doc(d, 'accounts/stu21'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r21', tid: 't1', gk: '1', module: 'M', specialty: 'علوم سياسية', year: 'اولى', group: '1' });
    await setDoc(doc(d, 'accounts/stu22'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r22', tid: 't1', gk: '1', module: 'M', specialty: 'علوم انسانية', year: 'ليسانس 2', group: '1' });
    await setDoc(doc(d, 'portals/code20'), { ownerUid: 't1', courseName: 'c20' });
    await setDoc(doc(d, 'portals/code20/records/r20'), { firstName: 'a', gk: '1' });
  });
  // the teacher published "جذع مشترك علوم إنسانية" / "ليسانس 1"
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/code20'), { module: 'مدخل الى علم المكتبات', specialty: 'جذع مشترك علوم إنسانية', year: 'ليسانس 1', groups: ['1'], code: 'code20', ownerUid: 't1' }));
  // his own student, who typed the specialty and the year his own way, gets in
  await assertSucceeds(setDoc(doc(S('stu20'), 'portals/code20/requests/stu20'), { uid: 'stu20', bac: 'r20', name: 'a b', group: '1', first: 'a', last: 'b', specialty: 'علوم انسانية', year: 'اولى' }));
  // another specialty, and another year, join too
  await assertSucceeds(setDoc(doc(S('stu21'), 'portals/code20/requests/stu21'), { uid: 'stu21', bac: 'r21', name: 'a b', group: '1', first: 'a', last: 'b', specialty: 'علوم سياسية', year: 'اولى' }));
  await assertSucceeds(setDoc(doc(S('stu22'), 'portals/code20/requests/stu22'), { uid: 'stu22', bac: 'r22', name: 'a b', group: '1', first: 'a', last: 'b', specialty: 'علوم انسانية', year: 'ليسانس 2' }));
});

test('matching: a master year joins a licence course too', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'accounts/stu30'), { role: 'student', verified: true, first: 'a', last: 'b', bac: 'r30', tid: 't1', gk: '1', module: 'M', specialty: 'علوم انسانية', year: 'ماستر 1', group: '1' });
    await setDoc(doc(d, 'catalog/code30'), { module: 'مدخل الى علم المكتبات', specialty: 'جذع مشترك علوم إنسانية', year: 'ليسانس 1', groups: ['1'], code: 'code30', ownerUid: 't1' });
    await setDoc(doc(d, 'portals/code30'), { ownerUid: 't1', courseName: 'c30' });
    await setDoc(doc(d, 'portals/code30/records/r30'), { firstName: 'a', gk: '1' });
  });
  await assertSucceeds(setDoc(doc(S('stu30'), 'portals/code30/requests/stu30'), { uid: 'stu30', bac: 'r30', name: 'a b', group: '1', first: 'a', last: 'b', specialty: 'علوم انسانية', year: 'ماستر 1' }));
});

test('student: no email link; the card is the proof and the admin opens the account', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'accounts/nv5'), { role: 'student', first: 'a', last: 'b', bac: 'r1', gk: '1', specialty: 'S', year: 'Y', group: '1' });
  });
  const u = Su('nv5');                                                  // mailbox never confirmed
  await assertSucceeds(setDoc(doc(u, 'verifications/nv5'), CARD()));     // the photo is the proof
  await assertFails(setDoc(doc(u, 'portals/code1/requests/nv5'), REQ('nv5', 'r1')));   // nothing open yet
  await assertFails(getDoc(doc(u, 'portals/code1/records/r1')));
  const d = A('adm1');
  const b = writeBatch(d);
  b.update(doc(d, 'verifications/nv5'), { status: 'verified', reason: '', reviewedBy: 'adm1', reviewedAt: serverTimestamp(), img: '' });
  b.update(doc(d, 'accounts/nv5'), { verified: true, verifiedBy: 'adm1', verifiedAt: serverTimestamp() });
  await assertSucceeds(b.commit());
  await assertSucceeds(setDoc(doc(u, 'portals/code1/requests/nv5'), REQ('nv5', 'r1')));
});

// ---- the manager queue inside the Rafiq app: the two reads and the two
// writes it makes, refused for anyone without the admin role.
test('manager queue: only an admin reads the two queues and decides', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    const d = c.firestore();
    await setDoc(doc(d, 'accounts/mq1'), { role: 'teacher', first: 'mq', last: 'one', approved: false, email: 'mq1@univ-oran1.dz' });
    await setDoc(doc(d, 'verifications/mq2'), { img: 'A'.repeat(200), name: 'x y', specialty: 'S', year: 'Y', group: '1', status: 'pending', reason: '', submittedAt: new Date() });
    await setDoc(doc(d, 'accounts/mq2'), { role: 'student', first: 'x', last: 'y', bac: 'rq2', gk: '1', specialty: 'S', year: 'Y', group: '1' });
  });
  const pendingTeachers = (db) => getDocs(query(collection(db, 'accounts'), where('approved', '==', false)));
  const pendingCards = (db) => getDocs(collection(db, 'verifications'));
  // reads: a student and a teacher are refused both queues
  await assertFails(pendingTeachers(S('mq3')));
  await assertFails(pendingCards(S('mq3')));
  await assertFails(pendingTeachers(T('t1')));
  await assertFails(pendingCards(T('t1')));
  // writes: a student and a teacher cannot approve a teacher or attest a card
  await assertFails(updateDoc(doc(S('mq3'), 'accounts/mq1'), { approved: true, approvedBy: 'mq3', approvedAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(T('t1'), 'accounts/mq1'), { approved: true, approvedBy: 't1', approvedAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(S('mq3'), 'accounts/mq2'), { verified: true, verifiedBy: 'mq3', verifiedAt: serverTimestamp() }));
  // the admin does exactly what the screen sends
  await assertSucceeds(pendingTeachers(A('adm1')));
  await assertSucceeds(pendingCards(A('adm1')));
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/mq1'), { approved: true, approvedBy: 'adm1', approvedAt: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(A('adm1'), 'accounts/mq2'), { verified: true, verifiedBy: 'adm1', verifiedAt: serverTimestamp() }));
});

// ---- teaching assignments: teacher + module + groups, one year ------------
const MOD = (by) => ({ name: 'مدخل الى علم المكتبات', code: 'M1', specialty: 'S', year: 'Y', coefficient: '2', createdBy: by, createdAt: serverTimestamp() });
const ASG = (moduleId, yearKey, groups, portalCode = 'code1') => ({ moduleId, teacherUid: 't1', yearKey, groups, portalCode, createdAt: serverTimestamp() });
const LOCK = (moduleId, yearKey, groupKey, assignmentId, by) => ({ moduleId, yearKey, groupKey, assignmentId, teacherUid: by, createdAt: serverTimestamp() });

test('module: a teacher writes the department record, a student cannot', async () => {
  await assertSucceeds(setDoc(doc(T('t1'), 'modules/m1'), MOD('t1')));
  await assertFails(setDoc(doc(S('stu1'), 'modules/m2'), MOD('stu1')));
  await assertFails(setDoc(doc(T('t2'), 'modules/m1'), MOD('t2')));         // no overwrite
  await assertFails(setDoc(doc(T('t1'), 'modules/m3'), { ...MOD('t1'), createdBy: 't2' })); // not someone else's
});

test('assignment: one per teacher per module per year, and nobody else writes it', async () => {
  await assertSucceeds(setDoc(doc(T('t1'), 'assignments/m1__Y__t1'), ASG('m1', 'Y', ['1', '7'])));
  await assertFails(setDoc(doc(T('t1'), 'assignments/m1__Y__t1'), ASG('m1', 'Y', ['1'])));  // create only
  await assertFails(setDoc(doc(T('t1'), 'assignments/wrong__Y__t1'), ASG('m1', 'Y', ['1']))); // id must be built
  await assertFails(setDoc(doc(T('t1'), 'assignments/m1__Y__t1x'), { ...ASG('m1', 'Y', ['1']), teacherUid: 't2' }));
  await assertFails(setDoc(doc(S('stu1'), 'assignments/m1__Y__stu1'), { ...ASG('m1', 'Y', ['1']), teacherUid: 'stu1' }));
  await assertSucceeds(updateDoc(doc(T('t1'), 'assignments/m1__Y__t1'), { groups: ['1', '7', '9'] }));
  await assertFails(updateDoc(doc(T('t1'), 'assignments/m1__Y__t1'), { teacherUid: 't2' }));
});

test('group lock: the same group of the same module and year cannot be taken twice', async () => {
  await assertSucceeds(setDoc(doc(T('t1'), 'groupLocks/m1__Y__1'), LOCK('m1', 'Y', '1', 'm1__Y__t1', 't1')));
  // the second teacher's claim is an update of an existing document, and updates are refused
  await assertFails(setDoc(doc(T('t2'), 'groupLocks/m1__Y__1'), LOCK('m1', 'Y', '1', 'm1__Y__t1', 't2')));
  await assertSucceeds(setDoc(doc(T('t2'), 'assignments/m1__Y__t2'), { ...ASG('m1', 'Y', ['2']), teacherUid: 't2' }));
  await assertSucceeds(setDoc(doc(T('t2'), 'groupLocks/m1__Y__2'), LOCK('m1', 'Y', '2', 'm1__Y__t2', 't2')));
  await assertFails(setDoc(doc(T('t2'), 'groupLocks/m1__Y__3'), LOCK('m1', 'Y', '3', 'm1__Y__t1', 't2'))); // not his assignment
  await assertFails(deleteDoc(doc(T('t1'), 'groupLocks/m1__Y__1')));                                       // locks are permanent
});

test('retired group paths stay closed, and the module discussion stays private', async () => {
  await assertFails(getDocs(collection(T('t1'), 'portals/code1/spaces/1/messages')));
  await assertFails(getDocs(collection(S('stu1'), 'portals/code1/spaces/1/messages')));
  await assertSucceeds(getDocs(collection(S('stu1'), 'portals/code1/discussion')));
  await assertFails(getDocs(collection(S('stu2'), 'portals/code1/discussion')));
});

test('teacher notes: private copies for the claimed recipient only', async () => {
  const teacher = T('t1');
  async function saveNote(target, id, reg = 'r1') {
    const data = { module: 'code1', student: 's1', reg, uid: target,
      kind: 'mark', sessionId: '', body: 'راجع الدرس', authorName: 'a', by: 't1', at: serverTimestamp() };
    const batch = writeBatch(teacher);
    batch.set(doc(teacher, `users/t1/notes/${id}`), data);
    batch.set(doc(teacher, `users/${target}/notes/${id}`), data);
    return batch.commit();
  }
  await assertSucceeds(saveNote('stu1', 'matched'));
  await assertSucceeds(getDoc(doc(S('stu1'), 'users/stu1/notes/matched')));
  await assertFails(getDoc(doc(S('stu2'), 'users/stu1/notes/matched')));
  await assertFails(getDoc(doc(S('stu1'), 'users/t1/notes/matched')));
  await assertFails(saveNote('stu2', 'not-matched'));
  await assertFails(saveNote('stu1', 'wrong-registration', 'r2'));
  await assertFails(deleteDoc(doc(S('stu1'), 'users/stu1/notes/matched')));
});

test('exams: teacher controls their module; only enrolled students and administrators read', async () => {
  const setter = (db) => setDoc(doc(db, 'exams/for-code1'), { module: 'code1', group: '1',
    at: new Date('2027-01-04T09:00:00Z'), minutes: 90, room: '', note: '', by: 't1', createdAt: serverTimestamp() });
  const list = (db) => getDocs(query(collection(db, 'exams'), where('module', '==', 'code1')));
  await assertSucceeds(setter(T('t1')));
  await assertSucceeds(list(T('t1')));
  await assertSucceeds(list(S('stu1')));
  await assertFails(list(S('stu2')));
  await assertFails(list(T('t2')));
  await assertSucceeds(getDocs(collection(A('adm1'), 'exams')));
  await assertFails(updateDoc(doc(A('adm1'), 'exams/for-code1'), { room: 'other' }));
});

test('claims: the teacher lists his module claims, a student cannot', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a' });
  });
  await assertSucceeds(getDocs(collection(T('t1'), 'portals/code1/claims')));
  await assertFails(getDocs(collection(S('stu1'), 'portals/code1/claims')));
  await assertFails(getDocs(collection(T('t2'), 'portals/code1/claims')));
});
