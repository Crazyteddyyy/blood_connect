import { describe, it, before, beforeEach, after } from 'node:test';
import { doc, getDoc, setDoc, updateDoc, deleteDoc } from 'firebase/firestore';
import { startEnv, reset, as, anon, ok, no, ts, HOUR } from './helpers.js';

let env;
before(async () => { env = await startEnv(); });
after(async () => { await env.cleanup(); });

const request = (extra = {}) => ({
  hospitalId: 'hkl', hospitalName: 'HKL', bloodGroup: 'O+', donorsNeeded: 3,
  urgency: 'high', note: 'Surgery today', postedAt: ts(-HOUR),
  alertedDonorIds: [], bankAsked: false, ...extra,
});

const response = (extra = {}) => ({
  requestId: 'req-1', hospitalId: 'hkl', donorId: 'donor-1', donorName: 'Ali Wong',
  bloodGroup: 'O+', distanceKm: 2.5, respondedAt: ts(), status: 'onTheWay', ...extra,
});

describe('requests', () => {
  beforeEach(() => reset(env, {
    'requests/req-1': request(),
    'requests/req-closed': request({ closedAt: ts(-HOUR) }),
    'requests/demo-req-1': request(),
  }));

  describe('reading', () => {
    it('an admin can read any request', () =>
      ok(getDoc(doc(as(env, 'admin-1'), 'requests', 'req-1'))));
    it("a hospital can read its own hospital's request", () =>
      ok(getDoc(doc(as(env, 'staff-hkl'), 'requests', 'req-1'))));
    it("a hospital cannot read another hospital's request", () =>
      no(getDoc(doc(as(env, 'staff-sel'), 'requests', 'req-1'))));
    it('an active donor can read requests, to answer them', () =>
      ok(getDoc(doc(as(env, 'donor-1'), 'requests', 'req-1'))));
    it('a switched-off donor cannot', () =>
      no(getDoc(doc(as(env, 'donor-off'), 'requests', 'req-1'))));
    it('nobody logged out can', () =>
      no(getDoc(doc(anon(env), 'requests', 'req-1'))));
  });

  describe('posting', () => {
    const post = (uid, data) => setDoc(doc(as(env, uid), 'requests', 'new'), data);
    it('hospital staff can post for their hospital', () =>
      ok(post('staff-hkl', request())));
    it('an admin can post', () => ok(post('admin-1', request())));
    it('hospital staff cannot post for another hospital', () =>
      no(post('staff-sel', request())));
    it('a donor cannot post', () => no(post('donor-1', request())));
    it('needs at least 1 donor', () =>
      no(post('staff-hkl', request({ donorsNeeded: 0 }))));
    it('cannot ask for more than 20 donors', () =>
      no(post('staff-hkl', request({ donorsNeeded: 21 }))));
    it('the blood type must be real', () =>
      no(post('staff-hkl', request({ bloodGroup: 'Z+' }))));
    it('the urgency must be one we know', () =>
      no(post('staff-hkl', request({ urgency: 'whenever' }))));
    it('cannot start with the blood bank already asked', () =>
      no(post('staff-hkl', request({ bankAsked: true }))));
    it('the note cannot be longer than 300 letters', () =>
      no(post('staff-hkl', request({ note: 'x'.repeat(301) }))));
    it('cannot add extra fields', () =>
      no(post('staff-hkl', request({ secret: 1 }))));
  });

  describe('changing', () => {
    const change = (uid, data) =>
      updateDoc(doc(as(env, uid), 'requests', 'req-1'), data);
    it('staff can close their own request', () =>
      ok(change('staff-hkl', { closedAt: ts() })));
    it('staff can say who was alerted', () =>
      ok(change('staff-hkl', { alertedDonorIds: ['donor-1'] })));
    it('an admin can answer for the blood bank', () =>
      ok(change('admin-1', { bankAsked: true, bankUnitsOffered: 2 })));
    it('staff cannot change what blood is needed', () =>
      no(change('staff-hkl', { bloodGroup: 'A+' })));
    it('staff of another hospital cannot close it', () =>
      no(change('staff-sel', { closedAt: ts() })));
    it('a donor cannot close it', () =>
      no(change('donor-1', { closedAt: ts() })));
  });

  describe('deleting', () => {
    it('nobody can delete a real request', async () => {
      await no(deleteDoc(doc(as(env, 'admin-1'), 'requests', 'req-1')));
      await no(deleteDoc(doc(as(env, 'staff-hkl'), 'requests', 'req-1')));
    });
    it('an admin can delete a pretend demo request', () =>
      ok(deleteDoc(doc(as(env, 'admin-1'), 'requests', 'demo-req-1'))));
    it('a staff member cannot delete even a demo one', () =>
      no(deleteDoc(doc(as(env, 'staff-hkl'), 'requests', 'demo-req-1'))));
  });
});

describe('responses (donor answers)', () => {
  beforeEach(() => reset(env, {
    'requests/req-1': request(),
    'requests/req-closed': request({ closedAt: ts(-HOUR) }),
    'responses/req-1_donor-2': response({ donorId: 'donor-2', donorName: 'Siti' }),
    'responses/demo-req-1_donor-2': response({ requestId: 'demo-req-1', donorId: 'donor-2' }),
  }));

  const answer = (uid, id, data) => setDoc(doc(as(env, uid), 'responses', id), data);

  describe('answering', () => {
    it('a donor can answer an open request, once, as themselves', () =>
      ok(answer('donor-1', 'req-1_donor-1', response())));
    it('but not twice', async () => {
      await ok(answer('donor-1', 'req-1_donor-1', response()));
      await no(answer('donor-1', 'req-1_donor-1', response()));
    });
    it('not as another donor', () =>
      no(answer('donor-1', 'req-1_donor-2', response({ donorId: 'donor-2' }))));
    it('the document must be named requestId_donorId', () =>
      no(answer('donor-1', 'whatever', response())));
    it('cannot start already donated', () =>
      no(answer('donor-1', 'req-1_donor-1', response({ status: 'donated' }))));
    it('cannot answer a closed request', () =>
      no(answer('donor-1', 'req-closed_donor-1',
        response({ requestId: 'req-closed' }))));
    it('cannot answer a request that does not exist', () =>
      no(answer('donor-1', 'nope_donor-1', response({ requestId: 'nope' }))));
    it("the hospital must be the request's hospital", () =>
      no(answer('donor-1', 'req-1_donor-1', response({ hospitalId: 'sel' }))));
    it('a switched-off donor cannot answer', () =>
      no(answer('donor-off', 'req-1_donor-off', response({ donorId: 'donor-off' }))));
    it('staff cannot answer for a donor', () =>
      no(answer('staff-hkl', 'req-1_donor-1', response())));
    it('cannot add extra fields', () =>
      no(answer('donor-1', 'req-1_donor-1', response({ vip: true }))));
  });

  describe('reading', () => {
    it('a donor can read their own answer', () =>
      ok(getDoc(doc(as(env, 'donor-2'), 'responses', 'req-1_donor-2'))));
    it("a donor cannot read another donor's answer", () =>
      no(getDoc(doc(as(env, 'donor-1'), 'responses', 'req-1_donor-2'))));
    it('the hospital can read answers to its request', () =>
      ok(getDoc(doc(as(env, 'staff-hkl'), 'responses', 'req-1_donor-2'))));
    it('another hospital cannot', () =>
      no(getDoc(doc(as(env, 'staff-sel'), 'responses', 'req-1_donor-2'))));
    it('an admin can', () =>
      ok(getDoc(doc(as(env, 'admin-1'), 'responses', 'req-1_donor-2'))));
  });

  describe('moving a donor along', () => {
    const set = (uid, status) =>
      updateDoc(doc(as(env, uid), 'responses', 'req-1_donor-2'), { status });
    it('the hospital can mark a donor arrived', () => ok(set('staff-hkl', 'arrived')));
    it('and donated', () => ok(set('staff-hkl', 'donated')));
    it('an admin can too', () => ok(set('admin-1', 'donated')));
    it('another hospital cannot', () => no(set('staff-sel', 'arrived')));
    it('only known states are allowed', () => no(set('staff-hkl', 'teleported')));
    it('a donor can pull out', () => ok(set('donor-2', 'cancelled')));
    it('but a donor cannot mark themselves donated', () =>
      no(set('donor-2', 'donated')));
    it("a donor cannot change another donor's answer", () =>
      no(set('donor-1', 'cancelled')));
    it('staff cannot change who the answer is from', () =>
      no(updateDoc(doc(as(env, 'staff-hkl'), 'responses', 'req-1_donor-2'),
        { donorId: 'donor-1' })));
  });

  describe('deleting', () => {
    it('a real answer can never be deleted', async () => {
      await no(deleteDoc(doc(as(env, 'admin-1'), 'responses', 'req-1_donor-2')));
      await no(deleteDoc(doc(as(env, 'donor-2'), 'responses', 'req-1_donor-2')));
    });
    it('an admin can delete a pretend demo answer', () =>
      ok(deleteDoc(doc(as(env, 'admin-1'), 'responses', 'demo-req-1_donor-2'))));
  });
});

describe('requests: filled', () => {
  beforeEach(() => reset(env, {
    'requests/req-1': request(),
    'requests/req-full': request({ filledAt: ts(-HOUR) }),
  }));

  const mark = (uid, data) =>
    updateDoc(doc(as(env, uid), 'requests', 'req-1'), data);

  it('the hospital can mark its own request filled', () =>
    ok(mark('staff-hkl', { filledAt: ts() })));
  it('an admin can mark it filled', () =>
    ok(mark('admin-1', { filledAt: ts() })));
  it('another hospital cannot', () =>
    no(mark('staff-sel', { filledAt: ts() })));
  it('a donor cannot', () =>
    no(mark('donor-1', { filledAt: ts() })));
  it('the mark must be a time', () =>
    no(mark('staff-hkl', { filledAt: 'yes' })));
  it('a donor can still answer an open request', () =>
    ok(setDoc(doc(as(env, 'donor-1'), 'responses', 'req-1_donor-1'), response())));
  it('but cannot answer one that is already filled', () =>
    no(setDoc(doc(as(env, 'donor-1'), 'responses', 'req-full_donor-1'),
      response({ requestId: 'req-full' }))));
});
