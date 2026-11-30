import { describe, it, before, beforeEach, after } from 'node:test';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch } from 'firebase/firestore';
import { startEnv, reset, as, ok, no, ts, DAY, HOUR } from './helpers.js';

let env;
before(async () => { env = await startEnv(); });
after(async () => { await env.cleanup(); });

const booking = (extra = {}) => ({
  donorId: 'donor-1', centreId: 'pdn', dateTime: ts(5 * DAY), type: 'wholeBlood',
  status: 'confirmed', healthChecked: true, ...extra,
});

describe('appointments', () => {
  beforeEach(() => reset(env, {
    'appointments/far': booking(),
    'appointments/soon': booking({ dateTime: ts(24 * HOUR) }),
    'appointments/other': booking({ donorId: 'donor-2' }),
    'appointments/done': booking({ status: 'completed', dateTime: ts(-DAY) }),
    'appointments/demo-appt-1': booking({ status: 'completed', dateTime: ts(-30 * DAY) }),
  }));

  describe('booking', () => {
    // A booking comes with the donor's booking lock, in one batch.
    const book = (uid, data, id = 'new') => {
      const db = as(env, uid);
      const batch = writeBatch(db);
      batch.set(doc(db, 'appointments', id), data);
      batch.set(doc(db, 'bookingLocks', uid), { appointmentId: id });
      return batch.commit();
    };
    it('a donor can book for a future time', () => ok(book('donor-1', booking())));
    it('without the health check field too', () => {
      const data = booking();
      delete data.healthChecked;
      return ok(book('donor-1', data));
    });
    it('cannot book in the past', () =>
      no(book('donor-1', booking({ dateTime: ts(-HOUR) }))));
    it('cannot book for another donor', () =>
      no(book('donor-1', booking({ donorId: 'donor-2' }))));
    it('cannot start as already completed', () =>
      no(book('donor-1', booking({ status: 'completed' }))));
    it('the donation type must be one we know', () =>
      no(book('donor-1', booking({ type: 'magic' }))));
    it('cannot add extra fields', () =>
      no(book('donor-1', booking({ vip: true }))));
    it('a switched-off donor cannot book', () =>
      no(book('donor-off', booking({ donorId: 'donor-off' }))));
    it('hospital staff cannot book', () => no(book('staff-hkl', booking())));
    it('a donor cannot use a demo id to book in the past', () =>
      no(book('donor-1', booking({ dateTime: ts(-DAY) }), 'demo-appt-9')));
  });

  describe('reading', () => {
    it('a donor can read their own', () =>
      ok(getDoc(doc(as(env, 'donor-1'), 'appointments', 'far'))));
    it("a donor cannot read another donor's", () =>
      no(getDoc(doc(as(env, 'donor-1'), 'appointments', 'other'))));
    it('an admin can read any', () =>
      ok(getDoc(doc(as(env, 'admin-1'), 'appointments', 'other'))));
    it('hospital staff cannot', () =>
      no(getDoc(doc(as(env, 'staff-hkl'), 'appointments', 'far'))));
  });

  describe('a donor changing their own', () => {
    const edit = (uid, id, data) => updateDoc(doc(as(env, uid), 'appointments', id), data);
    it('can move it to a later time', () =>
      ok(edit('donor-1', 'far', { dateTime: ts(10 * DAY) })));
    it('cannot move it to less than 48 hours from now', () =>
      no(edit('donor-1', 'far', { dateTime: ts(24 * HOUR) })));
    it('cannot move one that is less than 48 hours away', () =>
      no(edit('donor-1', 'soon', { dateTime: ts(10 * DAY) })));
    it('can cancel it', () => ok(edit('donor-1', 'far', { status: 'cancelled' })));
    it('cannot cancel one that is less than 48 hours away', () =>
      no(edit('donor-1', 'soon', { status: 'cancelled' })));
    it('cannot mark it completed', () =>
      no(edit('donor-1', 'far', { status: 'completed' })));
    it('cannot change it to another donor', () =>
      no(edit('donor-1', 'far', { donorId: 'donor-2' })));
    it("cannot change another donor's", () =>
      no(edit('donor-1', 'other', { status: 'cancelled' })));
    it('cannot change one that is already completed', () =>
      no(edit('donor-1', 'done', { status: 'cancelled' })));
  });

  describe('an admin recording what happened', () => {
    const edit = (id, data) =>
      updateDoc(doc(as(env, 'admin-1'), 'appointments', id), data);
    it('can mark it completed', () => ok(edit('far', { status: 'completed' })));
    it('can mark it a no-show', () => ok(edit('far', { status: 'noShow' })));
    it('can cancel one that is less than 48 hours away', () =>
      ok(edit('soon', { status: 'cancelled' })));
    it('cannot change whose it is', () => no(edit('far', { donorId: 'donor-2' })));
    it('hospital staff cannot record anything', () =>
      no(updateDoc(doc(as(env, 'staff-hkl'), 'appointments', 'far'),
        { status: 'completed' })));
  });

  describe('demo appointments (made by an admin)', () => {
    const make = (uid, id, data) => setDoc(doc(as(env, uid), 'appointments', id), data);
    const past = (extra = {}) =>
      booking({ status: 'completed', dateTime: ts(-30 * DAY), ...extra });
    it('an admin can make a past completed one with a demo id', () =>
      ok(make('admin-1', 'demo-appt-2', past())));
    it('an admin can make a no-show one', () =>
      ok(make('admin-1', 'demo-appt-3', past({ status: 'noShow' }))));
    it('but not with an id that is not a demo id', () =>
      no(make('admin-1', 'real-appt', past())));
    it('and not with a status we do not know', () =>
      no(make('admin-1', 'demo-appt-4', past({ status: 'teleported' }))));
    it('and not with a missing field', () => {
      const data = past();
      delete data.healthChecked;
      return no(make('admin-1', 'demo-appt-5', data));
    });
    it('hospital staff cannot', () =>
      no(make('staff-hkl', 'demo-appt-6', past())));
  });

  describe('deleting', () => {
    it('a real appointment can never be deleted', async () => {
      await no(deleteDoc(doc(as(env, 'admin-1'), 'appointments', 'far')));
      await no(deleteDoc(doc(as(env, 'donor-1'), 'appointments', 'far')));
    });
    it('an admin can delete a pretend demo one', () =>
      ok(deleteDoc(doc(as(env, 'admin-1'), 'appointments', 'demo-appt-1'))));
    it('a donor cannot delete a demo one', () =>
      no(deleteDoc(doc(as(env, 'donor-1'), 'appointments', 'demo-appt-1'))));
  });
});
