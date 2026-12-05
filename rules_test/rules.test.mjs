import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import { doc, getDoc, setDoc, getDocs, collection, deleteDoc } from 'firebase/firestore';
import test from 'node:test';

const env = await initializeTestEnvironment({
  projectId: 'demo-rafiq',
  firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8085 },
});
const as = (uid) => env.authenticatedContext(uid, { email: uid + '@x.dz', email_verified: true }).firestore();
const unverified = env.authenticatedContext('t1', { email: 't1@x.dz', email_verified: false }).firestore();

await env.withSecurityRulesDisabled(async (c) => {
  const d = c.firestore();
  await setDoc(doc(d, 'users/t1/students/s1'), { regNo: '1', firstName: 'a', lastName: 'b', group: 'g' });
  await setDoc(doc(d, 'users/t1/grades/s1'), { research: 5 });
  await setDoc(doc(d, 'portals/code1'), { ownerUid: 't1', courseName: 'c' });
  await setDoc(doc(d, 'portals/code1/records/r1'), { firstName: 'a' });
  await setDoc(doc(d, 'portals/code1/records/r2'), { firstName: 'b' });
});

test('teacher cannot read another teacher roster', async () => {
  await assertSucceeds(getDoc(doc(as('t1'), 'users/t1/students/s1')));
  await assertFails(getDoc(doc(as('t2'), 'users/t1/students/s1')));
  await assertFails(getDocs(collection(as('t2'), 'users/t1/students')));
  await assertFails(getDoc(doc(as('t2'), 'users/t1/grades/s1')));
  await assertFails(setDoc(doc(as('t2'), 'users/t1/students/s9'), { regNo: '9' }));
  await assertFails(getDoc(doc(unverified, 'users/t1/students/s1')));
});

test('grades must be 0..20', async () => {
  await assertSucceeds(setDoc(doc(as('t1'), 'users/t1/grades/s2'), { research: 20, exam1: 0 }));
  await assertFails(setDoc(doc(as('t1'), 'users/t1/grades/s3'), { research: 21 }));
  await assertFails(setDoc(doc(as('t1'), 'users/t1/grades/s3'), { exam1: -1 }));
});

test('student cannot read a record before or without claiming', async () => {
  await assertFails(getDoc(doc(as('stu1'), 'portals/code1/records/r1')));
  await assertFails(getDocs(collection(as('stu1'), 'portals/code1/records')));
});

test('claim then read own record only; second account locked out', async () => {
  await assertSucceeds(setDoc(doc(as('stu1'), 'portals/code1/claims/r1'), { uid: 'stu1' }));
  await assertSucceeds(getDoc(doc(as('stu1'), 'portals/code1/records/r1')));
  await assertFails(getDoc(doc(as('stu1'), 'portals/code1/records/r2')));
  await assertFails(setDoc(doc(as('stu2'), 'portals/code1/claims/r1'), { uid: 'stu2' }));
  await assertFails(getDoc(doc(as('stu2'), 'portals/code1/records/r1')));
  await assertFails(setDoc(doc(as('stu1'), 'portals/code1/claims/r1'), { uid: 'stu1' })); // no update
});

test('cannot claim for someone else or for a missing record', async () => {
  await assertFails(setDoc(doc(as('stu3'), 'portals/code1/claims/r2'), { uid: 'other' }));
  await assertFails(setDoc(doc(as('stu3'), 'portals/code1/claims/nope'), { uid: 'stu3' }));
});

test('owner reads records, resets a claim; others cannot write', async () => {
  await assertSucceeds(getDoc(doc(as('t1'), 'portals/code1/records/r1')));
  await assertSucceeds(deleteDoc(doc(as('t1'), 'portals/code1/claims/r1')));
  await assertSucceeds(setDoc(doc(as('stu2'), 'portals/code1/claims/r1'), { uid: 'stu2' }));
  await assertFails(setDoc(doc(as('stu2'), 'portals/code1/records/r1'), { firstName: 'x' }));
  await assertFails(deleteDoc(doc(as('stu2'), 'portals/code1/claims/r1')));
  await assertFails(setDoc(doc(as('t2'), 'portals/code1'), { ownerUid: 't2' }));
  await assertSucceeds(setDoc(doc(as('t2'), 'portals/code2'), { ownerUid: 't2' }));
  await assertFails(setDoc(doc(as('t2'), 'portals/code3'), { ownerUid: 't1' }));
});

test.after(() => env.cleanup());
