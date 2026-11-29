import { describe, it, before, beforeEach, after } from 'node:test';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, increment,
} from 'firebase/firestore';
import { startEnv, reset, as, anon, ok, no, ts, DAY, HOUR } from './helpers.js';

let env;
before(async () => { env = await startEnv(); });
after(async () => { await env.cleanup(); });

// ── donorDirectory ──────────────────────────────────────────────────────────

describe('donor directory (what hospitals can search)', () => {
  beforeEach(() => reset(env, {
    'donorDirectory/donor-1': { name: 'Ali W.', bloodGroup: 'O+', isActive: true },
    'donorDirectory/donor-2': { name: 'Siti A.', bloodGroup: 'A+', isActive: true },
    'donorDirectory/demo-donor': { name: 'Demo D.', bloodGroup: 'O-', isActive: true },
  }));

  describe('reading', () => {
    it('hospital staff can read it', () =>
      ok(getDoc(doc(as(env, 'staff-hkl'), 'donorDirectory', 'donor-1'))));
    it('an admin can', () =>
      ok(getDoc(doc(as(env, 'admin-1'), 'donorDirectory', 'donor-1'))));
    it('a donor can read their own', () =>
      ok(getDoc(doc(as(env, 'donor-1'), 'donorDirectory', 'donor-1'))));
    it("a donor cannot read another donor's", () =>
      no(getDoc(doc(as(env, 'donor-1'), 'donorDirectory', 'donor-2'))));
    it('nobody logged out can', () =>
      no(getDoc(doc(anon(env), 'donorDirectory', 'donor-1'))));
  });

  describe('sign-up (made together with the profile)', () => {
    const profile = {
      name: 'New Donor', email: 'n@x.com', phone: '1', icNumber: '1',
      bloodGroup: 'O+', dateOfBirth: '2000-01-01', role: 'donor', isActive: true,
      createdAt: serverTimestamp(),
    };
    const entry = (extra = {}) =>
      ({ name: 'New D.', bloodGroup: 'O+', isActive: true, ...extra });
    const signUp = (data) => {
      const db = as(env, 'new-1');
      const batch = writeBatch(db);
      batch.set(doc(db, 'users', 'new-1'), profile);
      batch.set(doc(db, 'donorDirectory', 'new-1'), data);
      return batch.commit();
    };
    it('works with the profile', () => ok(signUp(entry())));
    it('fails if it carries a phone number', () => no(signUp(entry({ phone: '1' }))));
    it('fails if it already has a location', () => no(signUp(entry({ lat: 3.1, lng: 101.6 }))));
    it('fails if made without a profile', () =>
      no(setDoc(doc(as(env, 'new-1'), 'donorDirectory', 'new-1'), entry())));
  });

  describe('changing', () => {
    const mine = () => doc(as(env, 'donor-1'), 'donorDirectory', 'donor-1');
    it('a donor can share their area', () =>
      ok(updateDoc(mine(), { lat: 3.14, lng: 101.69, locationAt: ts() })));
    it('but only on Earth', () =>
      no(updateDoc(mine(), { lat: 91, lng: 101.69, locationAt: ts() })));
    it('and both numbers, not one', () =>
      no(updateDoc(mine(), { lat: 3.14 })));
    it('a donor cannot change their blood type', () =>
      no(updateDoc(mine(), { bloodGroup: 'AB-' })));
    it('a donor cannot switch themselves back on', () =>
      no(updateDoc(mine(), { isActive: true, lastDonation: ts() })));
    it("a donor cannot change another donor's", () =>
      no(updateDoc(doc(as(env, 'donor-1'), 'donorDirectory', 'donor-2'),
        { lat: 3.14, lng: 101.69 })));
    it('an admin can set the last donation', () =>
      ok(updateDoc(doc(as(env, 'admin-1'), 'donorDirectory', 'donor-1'),
        { lastDonation: ts(), lastDonationType: 'wholeBlood' })));
    it('an admin cannot set a location for a donor', () =>
      no(updateDoc(doc(as(env, 'admin-1'), 'donorDirectory', 'donor-1'),
        { lat: 3.14, lng: 101.69 })));
    it('hospital staff cannot change anything', () =>
      no(updateDoc(doc(as(env, 'staff-hkl'), 'donorDirectory', 'donor-1'),
        { isActive: false })));
  });

  describe('deleting', () => {
    it('cannot be deleted while the donor profile stays', () =>
      no(deleteDoc(doc(as(env, 'admin-1'), 'donorDirectory', 'donor-1'))));
    it('an admin can delete it together with a demo donor profile', async () => {
      const db = as(env, 'admin-1');
      const batch = writeBatch(db);
      batch.delete(doc(db, 'users', 'demo-donor'));
      batch.delete(doc(db, 'donorDirectory', 'demo-donor'));
      await ok(batch.commit());
    });
    it('an admin can delete it together with a real donor profile', async () => {
      const db = as(env, 'admin-1');
      const batch = writeBatch(db);
      batch.delete(doc(db, 'users', 'donor-1'));
      batch.delete(doc(db, 'donorDirectory', 'donor-1'));
      await ok(batch.commit());
    });
    it('a donor can delete their own, together with their profile', async () => {
      const db = as(env, 'donor-1');
      const batch = writeBatch(db);
      batch.delete(doc(db, 'users', 'donor-1'));
      batch.delete(doc(db, 'donorDirectory', 'donor-1'));
      await ok(batch.commit());
    });
    it('a donor cannot delete their own while the profile stays', () =>
      no(deleteDoc(doc(as(env, 'donor-1'), 'donorDirectory', 'donor-1'))));
    it('a donor cannot delete another donor, even with the profile', async () => {
      const db = as(env, 'donor-1');
      const batch = writeBatch(db);
      batch.delete(doc(db, 'users', 'donor-2'));
      batch.delete(doc(db, 'donorDirectory', 'donor-2'));
      await no(batch.commit());
    });
  });
});

// ── bloodBank/stock ─────────────────────────────────────────────────────────

describe('blood stock', () => {
  beforeEach(() => reset(env, { 'bloodBank/stock': { units: { 'O+': 10 } } }));
  const stock = (uid, units, id = 'stock') =>
    setDoc(doc(as(env, uid), 'bloodBank', id), { units });

  it('an admin can read it', () =>
    ok(getDoc(doc(as(env, 'admin-1'), 'bloodBank', 'stock'))));
  it('hospital staff can read it', () =>
    ok(getDoc(doc(as(env, 'staff-hkl'), 'bloodBank', 'stock'))));
  it('a donor cannot', () =>
    no(getDoc(doc(as(env, 'donor-1'), 'bloodBank', 'stock'))));
  it('an admin can set the units', () => ok(stock('admin-1', { 'O+': 20, 'A-': 4 })));
  it('units cannot be below 0', () => no(stock('admin-1', { 'O+': -1 })));
  it('units cannot be more than 9999', () => no(stock('admin-1', { 'O+': 10000 })));
  it('units must be whole numbers', () => no(stock('admin-1', { 'O+': 2.5 })));
  it('only real blood types', () => no(stock('admin-1', { 'Z+': 3 })));
  it('only the stock document', () => no(stock('admin-1', { 'O+': 1 }, 'other')));
  it('hospital staff cannot change it', () => no(stock('staff-hkl', { 'O+': 1 })));
  it('an admin can add units with an increment', () =>
    ok(updateDoc(doc(as(env, 'admin-1'), 'bloodBank', 'stock'), { 'units.O+': increment(1) })));
  it('an increment cannot take the units below 0', () =>
    no(updateDoc(doc(as(env, 'admin-1'), 'bloodBank', 'stock'), { 'units.O+': increment(-11) })));
  it('an increment cannot pass 9999', () =>
    no(updateDoc(doc(as(env, 'admin-1'), 'bloodBank', 'stock'), { 'units.O+': increment(9999) })));
  it('hospital staff cannot use an increment', () =>
    no(updateDoc(doc(as(env, 'staff-hkl'), 'bloodBank', 'stock'), { 'units.O+': increment(1) })));
  it('it cannot be deleted', () =>
    no(deleteDoc(doc(as(env, 'admin-1'), 'bloodBank', 'stock'))));
});

// ── bankOrders ──────────────────────────────────────────────────────────────

describe('blood bank orders', () => {
  const order = (extra = {}) => ({
    hospitalId: 'hkl', hospitalName: 'HKL', bloodGroup: 'O-', unitsAsked: 5,
    status: 'waiting', askedAt: ts(), ...extra,
  });
  beforeEach(() => reset(env, {
    'bankOrders/ord-1': order(),
    'bankOrders/ord-done': order({ status: 'sent', unitsOffered: 3, answeredAt: ts() }),
  }));
  const ask = (uid, data) => setDoc(doc(as(env, uid), 'bankOrders', 'new'), data);
  const answer = (uid, id, data) => updateDoc(doc(as(env, uid), 'bankOrders', id), data);

  it('hospital staff can ask for blood for their hospital', () =>
    ok(ask('staff-hkl', order())));
  it('but not for another hospital', () => no(ask('staff-sel', order())));
  it('an admin cannot ask (only hospitals ask)', () => no(ask('admin-1', order())));
  it('cannot start already answered', () =>
    no(ask('staff-hkl', order({ status: 'sent' }))));
  it('cannot ask for more than 20 units', () =>
    no(ask('staff-hkl', order({ unitsAsked: 21 }))));
  it('the blood type must be real', () =>
    no(ask('staff-hkl', order({ bloodGroup: 'Z+' }))));

  it('the hospital can read its own order', () =>
    ok(getDoc(doc(as(env, 'staff-hkl'), 'bankOrders', 'ord-1'))));
  it("another hospital cannot read it", () =>
    no(getDoc(doc(as(env, 'staff-sel'), 'bankOrders', 'ord-1'))));
  it('a donor cannot read it', () =>
    no(getDoc(doc(as(env, 'donor-1'), 'bankOrders', 'ord-1'))));

  it('an admin can send units', () =>
    ok(answer('admin-1', 'ord-1', { status: 'sent', unitsOffered: 3, answeredAt: ts() })));
  it('an admin can decline', () =>
    ok(answer('admin-1', 'ord-1', { status: 'declined', unitsOffered: 0, answeredAt: ts() })));
  it('never more units than were asked', () =>
    no(answer('admin-1', 'ord-1', { status: 'sent', unitsOffered: 6, answeredAt: ts() })));
  it('an answered order cannot be answered again', () =>
    no(answer('admin-1', 'ord-done', { status: 'declined', unitsOffered: 0, answeredAt: ts() })));
  it('hospital staff cannot answer their own order', () =>
    no(answer('staff-hkl', 'ord-1', { status: 'sent', unitsOffered: 1, answeredAt: ts() })));
  it('an order cannot be deleted', () =>
    no(deleteDoc(doc(as(env, 'admin-1'), 'bankOrders', 'ord-1'))));
});

// ── auditLog ────────────────────────────────────────────────────────────────

describe('recent activity (audit log)', () => {
  beforeEach(() => reset(env, {
    'auditLog/a1': { message: 'Did a thing', by: 'Admin', byId: 'admin-1', at: ts() },
  }));
  const entry = (extra = {}) =>
    ({ message: 'Closed a campaign', by: 'Admin', byId: 'admin-1', at: ts(), ...extra });
  const add = (uid, data) => setDoc(doc(as(env, uid), 'auditLog', 'new'), data);

  it('an admin can add an entry', () => ok(add('admin-1', entry())));
  it('with the donor it was about', () =>
    ok(add('admin-1', entry({ donorId: 'donor-1' }))));
  it('the entry must carry the id of the admin who is logged in', () =>
    no(add('admin-1', entry({ byId: 'someone-else' }))));
  it('cannot be back-dated by more than a day', () =>
    no(add('admin-1', entry({ at: ts(-2 * DAY) }))));
  it('cannot be dated in the future by more than a day', () =>
    no(add('admin-1', entry({ at: ts(2 * DAY) }))));
  it('a message cannot be longer than 200 letters', () =>
    no(add('admin-1', entry({ message: 'x'.repeat(201) }))));
  it('cannot add extra fields', () => no(add('admin-1', entry({ extra: 1 }))));
  it('hospital staff cannot add an entry', () =>
    no(add('staff-hkl', entry({ byId: 'staff-hkl' }))));
  it('an admin can read the log', () =>
    ok(getDoc(doc(as(env, 'admin-1'), 'auditLog', 'a1'))));
  it('hospital staff cannot read it', () =>
    no(getDoc(doc(as(env, 'staff-hkl'), 'auditLog', 'a1'))));
  it('an entry can never be changed', () =>
    no(updateDoc(doc(as(env, 'admin-1'), 'auditLog', 'a1'), { message: 'Edited' })));
  it('an entry can never be deleted', () =>
    no(deleteDoc(doc(as(env, 'admin-1'), 'auditLog', 'a1'))));
});

// ── hospitals ───────────────────────────────────────────────────────────────

describe('hospitals', () => {
  const hospital = (extra = {}) =>
    ({ name: 'HKL', email: 'h@x.com', staffCount: 1, isActive: true, ...extra });
  beforeEach(() => reset(env, {
    'hospitals/h1': hospital(),
    'hospitals/demo-hkl': hospital(),
    'hospitals/off': hospital({ isActive: false }),
  }));

  it('an admin can read hospitals', () =>
    ok(getDoc(doc(as(env, 'admin-1'), 'hospitals', 'h1'))));
  it('hospital staff cannot', () =>
    no(getDoc(doc(as(env, 'staff-hkl'), 'hospitals', 'h1'))));
  it('an admin can add one', () =>
    ok(setDoc(doc(as(env, 'admin-1'), 'hospitals', 'new'), hospital())));
  it('with no extra fields', () =>
    no(setDoc(doc(as(env, 'admin-1'), 'hospitals', 'new'), hospital({ x: 1 }))));
  it('hospital staff cannot add one', () =>
    no(setDoc(doc(as(env, 'staff-hkl'), 'hospitals', 'new'), hospital())));
  it('an admin can switch one off', () =>
    ok(updateDoc(doc(as(env, 'admin-1'), 'hospitals', 'h1'), { isActive: false })));
  it('but cannot rename it', () =>
    no(updateDoc(doc(as(env, 'admin-1'), 'hospitals', 'h1'), { name: 'New' })));
  it('a working hospital cannot be deleted', () =>
    no(deleteDoc(doc(as(env, 'admin-1'), 'hospitals', 'h1'))));
  it('a disabled hospital can be deleted by an admin', () =>
    ok(deleteDoc(doc(as(env, 'admin-1'), 'hospitals', 'off'))));
  it('but not by hospital staff', () =>
    no(deleteDoc(doc(as(env, 'staff-hkl'), 'hospitals', 'off'))));
  it('an admin can delete a pretend demo hospital', () =>
    ok(deleteDoc(doc(as(env, 'admin-1'), 'hospitals', 'demo-hkl'))));
});

// ── everything else ─────────────────────────────────────────────────────────

describe('anything not listed in the rules', () => {
  beforeEach(() => reset(env, { 'secrets/x': { a: 1 } }));
  it('cannot be read, even by an admin', () =>
    no(getDoc(doc(as(env, 'admin-1'), 'secrets', 'x'))));
  it('cannot be written, even by an admin', () =>
    no(setDoc(doc(as(env, 'admin-1'), 'secrets', 'y'), { a: 1 })));
});
