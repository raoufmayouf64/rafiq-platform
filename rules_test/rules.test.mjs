import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import { doc, getDoc, setDoc, getDocs, collection, deleteDoc, updateDoc } from 'firebase/firestore';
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
  await setDoc(doc(d, 'accounts/stu1'), { role: 'student', first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  await setDoc(doc(d, 'accounts/stu2'), { role: 'student', first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' }); // same bac declared
  await setDoc(doc(d, 'accounts/stu3'), { role: 'student', first: 'a', last: 'b', bac: 'r2', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  await setDoc(doc(d, 'accounts/stu4'), { role: 'student', first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1' });
  await setDoc(doc(d, 'accounts/stu5'), { role: 'student', first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1', gk: '2' });
  await setDoc(doc(d, 'accounts/stu6'), { role: 'student', first: 'a', last: 'b', bac: 'r1', tid: 't1', gk: '1', module: 'M', specialty: 'S', year: 'Y', group: '1', tid: 't2' });
  await setDoc(doc(d, 'users/t1/students/s1'), { regNo: '1', firstName: 'a', lastName: 'b', group: 'g' });
  await setDoc(doc(d, 'users/t1/grades/s1'), { research: 5 });
  await setDoc(doc(d, 'portals/code1'), { ownerUid: 't1', courseName: 'c' });
  await setDoc(doc(d, 'portals/code1/records/r1'), { firstName: 'a', gk: '1' });
  await setDoc(doc(d, 'portals/code1/records/r2'), { firstName: 'b', gk: '1' });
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

test('teacher sign-up profile is accepted', async () => {
  await assertSucceeds(setDoc(doc(ctx('tn', 'tn@univ-msila.dz', false), 'accounts/tn'), { role: 'teacher', first: 'mayouf', last: 'raouf' }));
});

test('teacher can save a student the way the app writes it', async () => {
  const d = T('t1');
  await assertSucceeds(setDoc(doc(d, 'users/t1/students/new1'), { regNo: '35614219', firstName: 'a', lastName: 'b', group: '', email: '', phone: '', specialty: 'S', year: 'ليسانس 2', researchIndex: 2 }));
});

test('teacher cannot read another teacher roster', async () => {
  await assertSucceeds(getDoc(doc(T('t1'), 'users/t1/students/s1')));
  await assertFails(getDoc(doc(T('t2'), 'users/t1/students/s1')));
  await assertFails(getDocs(collection(T('t2'), 'users/t1/students')));
  await assertFails(getDoc(doc(T('t2'), 'users/t1/grades/s1')));
  await assertFails(setDoc(doc(T('t2'), 'users/t1/students/s9'), { regNo: '9' }));
  await assertFails(getDoc(doc(ctx('t1', 't1@univ-oran1.dz', false), 'users/t1/students/s1')));
});

test('teacher area needs a verified .dz mailbox and a teacher profile', async () => {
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

test('no record access without a claim; listing closed', async () => {
  await assertFails(getDoc(doc(S('stu1'), 'portals/code1/records/r1')));
  await assertFails(getDocs(collection(S('stu1'), 'portals/code1/records')));
  await assertFails(getDocs(collection(T('t1'), 'portals/code1/records')));
});

test('claim: needs verified student with matching bac; first wins', async () => {
  await assertFails(setDoc(doc(Su('stu1'), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a' })); // unverified
  await assertFails(setDoc(doc(S('stu3'), 'portals/code1/claims/r1'), { uid: 'stu3', name: 'a' }));   // bac mismatch
  await assertFails(setDoc(doc(S('stu5'), 'portals/code1/claims/r1'), { uid: 'stu5', name: 'a' }));   // wrong group
  await assertFails(setDoc(doc(S('stu6'), 'portals/code1/claims/r1'), { uid: 'stu6', name: 'a' }));   // other teacher's course
  await assertFails(setDoc(doc(T('t2'), 'portals/code1/claims/r1'), { uid: 't2', name: 'a' }));       // teacher
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/claims/r1'), { uid: 'someone', name: 'a' })); // other uid
  await assertSucceeds(setDoc(doc(S('stu1'), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'a' }));
  await assertSucceeds(getDoc(doc(S('stu1'), 'portals/code1/records/r1')));
  await assertFails(getDoc(doc(S('stu1'), 'portals/code1/records/r2')));          // not own record
  await assertFails(setDoc(doc(S('stu2'), 'portals/code1/claims/r1'), { uid: 'stu2', name: 'a' })); // second account refused
  await assertFails(getDoc(doc(S('stu2'), 'portals/code1/records/r1')));
  await assertFails(setDoc(doc(S('stu1'), 'portals/code1/claims/r1'), { uid: 'stu1', name: 'x' })); // no update
  await assertFails(setDoc(doc(S('stu3'), 'portals/code1/claims/r9'), { uid: 'stu3', name: 'a' })); // missing record
});

test('owner reads records and resets a claim; others cannot write', async () => {
  await assertSucceeds(getDoc(doc(T('t1'), 'portals/code1/records/r1')));
  await assertFails(getDoc(doc(T('t2'), 'portals/code1/records/r1')));
  await assertSucceeds(getDoc(doc(T('t1'), 'portals/code1/claims/r1')));
  await assertFails(deleteDoc(doc(T('t2'), 'portals/code1/claims/r1')));
  await assertFails(deleteDoc(doc(S('stu1'), 'portals/code1/claims/r1')));
  await assertSucceeds(deleteDoc(doc(T('t1'), 'portals/code1/claims/r1')));
  await assertSucceeds(setDoc(doc(S('stu4'), 'portals/code1/claims/r1'), { uid: 'stu4', name: 'real' })); // real student re-claims
  await assertFails(setDoc(doc(S('stu4'), 'portals/code1/records/r1'), { firstName: 'x' }));
  await assertFails(setDoc(doc(T('t2'), 'portals/code1'), { ownerUid: 't2' }) .then(()=>setDoc(doc(T('t2'),'portals/code1'),{ownerUid:'t2'})));
  await assertSucceeds(setDoc(doc(T('t2'), 'portals/code2'), { ownerUid: 't2' }));
  await assertFails(setDoc(doc(T('t2'), 'portals/code3'), { ownerUid: 't1' }));
});

test('catalog: public read, only the owning teacher writes own entry', async () => {
  const e = { module: 'M', specialty: 'S', year: 'Y', groups: ['1'], code: 'code1' };
  await assertSucceeds(setDoc(doc(T('t1'), 'catalog/t1'), e));
  await assertFails(setDoc(doc(T('t2'), 'catalog/t1'), e));          // other teacher
  await assertFails(setDoc(doc(S('stu1'), 'catalog/stu1'), e));      // student
  await assertFails(setDoc(doc(T('t1'), 'catalog/t1'), { ...e, extra: 1 }));
  await assertSucceeds(getDoc(doc(env.unauthenticatedContext().firestore(), 'catalog/t1')));
  await assertSucceeds(getDocs(collection(env.unauthenticatedContext().firestore(), 'catalog')));
  await assertFails(deleteDoc(doc(T('t2'), 'catalog/t1')));
});

test.after(() => env.cleanup());
