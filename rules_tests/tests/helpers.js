// Shared setup for the rules tests.
//
// The tests start the Firestore emulator on this computer, load
// ../firestore.rules into it, and try reads and writes as different people.
// Nothing here ever touches the real database.
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';
import { doc, setDoc, Timestamp } from 'firebase/firestore';

export { assertSucceeds as ok, assertFails as no };

// RULES_FILE lets a test run try another copy of the rules (to check that the
// tests really catch a broken rule). Normally it is the real file.
const RULES = readFileSync(
  process.env.RULES_FILE ?? new URL('../../firestore.rules', import.meta.url),
  'utf8',
);

/** Starts a test environment with the real rules. Call once per file. */
export function startEnv() {
  return initializeTestEnvironment({
    projectId: 'demo-bloodconnect',
    firestore: { rules: RULES },
  });
}

/** A moment, `ms` from now (negative is the past). */
export const ts = (ms = 0) => Timestamp.fromMillis(Date.now() + ms);
export const HOUR = 3600 * 1000;
export const DAY = 24 * HOUR;

/** The people who exist in every test. Document id = login id. */
export const people = {
  'admin-1': { name: 'Admin', email: 'admin@x.com', role: 'admin', isActive: true },
  'admin-off': { name: 'Old Admin', email: 'old@x.com', role: 'admin', isActive: false },
  'staff-hkl': {
    name: 'HKL Staff', email: 's1@x.com', role: 'healthcare',
    hospitalId: 'hkl', hospitalName: 'HKL', isActive: true,
  },
  'staff-sel': {
    name: 'Selayang Staff', email: 's2@x.com', role: 'healthcare',
    hospitalId: 'sel', hospitalName: 'Selayang', isActive: true,
  },
  'donor-1': {
    name: 'Ali Wong', email: 'd1@x.com', phone: '1', icNumber: '1',
    bloodGroup: 'O+', dateOfBirth: '1999-01-01', role: 'donor', isActive: true,
  },
  'donor-2': {
    name: 'Siti Aminah', email: 'd2@x.com', phone: '2', icNumber: '2',
    bloodGroup: 'A+', dateOfBirth: '1998-01-01', role: 'donor', isActive: true,
  },
  'donor-off': {
    name: 'Off Donor', email: 'd3@x.com', phone: '3', icNumber: '3',
    bloodGroup: 'B+', dateOfBirth: '1997-01-01', role: 'donor', isActive: false,
  },
  'demo-donor': {
    name: 'Demo Donor', email: 'demo.donor1@bloodconnect.demo', phone: '4',
    icNumber: '4', bloodGroup: 'O-', dateOfBirth: '1996-01-01', role: 'donor',
    isActive: true,
  },
};

/** Clears everything, then writes [people] and any extra documents. */
export async function reset(env, extra = {}) {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const [id, data] of Object.entries(people)) {
      await setDoc(doc(db, 'users', id), data);
    }
    for (const [path, data] of Object.entries(extra)) {
      await setDoc(doc(db, ...path.split('/')), data);
    }
  });
}

/** The database as seen by the logged-in person [uid]. */
export const as = (env, uid) => env.authenticatedContext(uid).firestore();

/** The database as seen by someone not logged in. */
export const anon = (env) => env.unauthenticatedContext().firestore();
