import { describe, it, before, beforeEach, after } from 'node:test';
import {
  doc, setDoc, updateDoc, deleteDoc, writeBatch, collection, getDocs, query, where, documentId,
} from 'firebase/firestore';
import { startEnv, reset, as, ok, no, ts, DAY } from './helpers.js';

let env;
before(async () => { env = await startEnv(); });
after(async () => { await env.cleanup(); });

// The slot for a booking is "{centre}_{milliseconds}".
const WHEN = Date.now() + 5 * DAY;
const at = (ms = WHEN) => ({ toMillis: () => ms });
const slotId = (centre = 'pdn', ms = WHEN) => `${centre}_${ms}`;
const stamp = (ms) => ts(ms - Date.now());

const booking = (extra = {}) => ({
  donorId: 'donor-1', centreId: 'pdn', dateTime: stamp(WHEN),
  type: 'wholeBlood', status: 'confirmed', healthChecked: true, ...extra,
});

describe('one booking at a time', () => {
  beforeEach(() => reset(env));

  const book = (uid, id, extra = {}, slot = { count: 1 }) => {
    const db = as(env, uid);
    const b = writeBatch(db);
    b.set(doc(db, 'appointments', id), booking({ donorId: uid, ...extra }));
    b.set(doc(db, 'bookingLocks', uid), { appointmentId: id });
    b.set(doc(db, 'appointmentSlots', slotId()), slot);
    return b.commit();
  };

  it('a donor can book with a lock and a slot count', () =>
    ok(book('donor-1', 'a1')));

  it('a booking with no lock is refused', () =>
    no(setDoc(doc(as(env, 'donor-1'), 'appointments', 'a1'), booking())));

  it('a lock that points at a different booking is refused', () => {
    const db = as(env, 'donor-1');
    const b = writeBatch(db);
    b.set(doc(db, 'appointments', 'a1'), booking());
    b.set(doc(db, 'bookingLocks', 'donor-1'), { appointmentId: 'other' });
    return no(b.commit());
  });

  it('a second booking while the first is still ahead is refused', async () => {
    await ok(book('donor-1', 'a1'));
    await no(book('donor-1', 'a2', {}, { count: 2 }));
  });

  it('a new booking is allowed once the first was cancelled', async () => {
    await ok(book('donor-1', 'a1'));
    const db = as(env, 'donor-1');
    const b = writeBatch(db);
    b.update(doc(db, 'appointments', 'a1'), { status: 'cancelled' });
    b.delete(doc(db, 'bookingLocks', 'donor-1'));
    b.update(doc(db, 'appointmentSlots', slotId()), { count: 0 });
    await ok(b.commit());
    await ok(book('donor-1', 'a2', {}, { count: 1 }));
  });

  it('a lock cannot be deleted while the booking is still confirmed', async () => {
    await ok(book('donor-1', 'a1'));
    await no(deleteDoc(doc(as(env, 'donor-1'), 'bookingLocks', 'donor-1')));
  });

  it('a lock for someone else is refused', () =>
    no(setDoc(doc(as(env, 'donor-1'), 'bookingLocks', 'donor-2'),
      { appointmentId: 'x' })));

  it('an old lock can be replaced when its booking time has passed', async () => {
    await reset(env, {
      'appointments/old': booking({ dateTime: ts(-DAY) }),
      'bookingLocks/donor-1': { appointmentId: 'old' },
    });
    await ok(book('donor-1', 'a2'));
  });

  it('an admin can free a lock', async () => {
    await ok(book('donor-1', 'a1'));
    await ok(deleteDoc(doc(as(env, 'admin-1'), 'bookingLocks', 'donor-1')));
  });

  it('hospital staff cannot read or make locks', () =>
    no(setDoc(doc(as(env, 'staff-hkl'), 'bookingLocks', 'staff-hkl'),
      { appointmentId: 'x' })));
});

describe('slot limit', () => {
  beforeEach(() => reset(env));

  const book = (uid, id, count) => {
    const db = as(env, uid);
    const b = writeBatch(db);
    b.set(doc(db, 'appointments', id), booking({ donorId: uid }));
    b.set(doc(db, 'bookingLocks', uid), { appointmentId: id });
    b.set(doc(db, 'appointmentSlots', slotId()), { count });
    return b.commit();
  };

  it('the first booking makes the slot with a count of 1', () =>
    ok(book('donor-1', 'a1', 1)));

  it('the first booking cannot start the count at 3', () =>
    no(book('donor-1', 'a1', 3)));

  it('the count goes up by 1 for each booking, to 5', async () => {
    await reset(env, { [`appointmentSlots/${slotId()}`]: { count: 4 } });
    await ok(book('donor-1', 'a1', 5));
  });

  it('a 6th booking in a full slot is refused', async () => {
    await reset(env, { [`appointmentSlots/${slotId()}`]: { count: 5 } });
    await no(book('donor-1', 'a1', 6));
  });

  it('the count cannot jump by 2', async () => {
    await reset(env, { [`appointmentSlots/${slotId()}`]: { count: 1 } });
    await no(book('donor-1', 'a1', 3));
  });

  it('a donor cannot change a slot with no booking of their own', async () => {
    await reset(env, { [`appointmentSlots/${slotId()}`]: { count: 1 } });
    await no(updateDoc(doc(as(env, 'donor-1'), 'appointmentSlots', slotId()),
      { count: 2 }));
    await no(updateDoc(doc(as(env, 'donor-1'), 'appointmentSlots', slotId()),
      { count: 0 }));
  });

  it('a booking cannot count in a slot it does not sit in', async () => {
    await reset(env, { [`appointmentSlots/${slotId('klcc')}`]: { count: 1 } });
    const db = as(env, 'donor-1');
    const b = writeBatch(db);
    b.set(doc(db, 'appointments', 'a1'), booking());
    b.set(doc(db, 'bookingLocks', 'donor-1'), { appointmentId: 'a1' });
    b.set(doc(db, 'appointmentSlots', slotId('klcc')), { count: 2 });
    await no(b.commit());
  });

  it('cancelling gives the place back', async () => {
    await ok(book('donor-1', 'a1', 1));
    const db = as(env, 'donor-1');
    const b = writeBatch(db);
    b.update(doc(db, 'appointments', 'a1'), { status: 'cancelled' });
    b.delete(doc(db, 'bookingLocks', 'donor-1'));
    b.update(doc(db, 'appointmentSlots', slotId()), { count: 0 });
    await ok(b.commit());
  });

  it('a place cannot be given back without cancelling', async () => {
    await ok(book('donor-1', 'a1', 1));
    await no(updateDoc(doc(as(env, 'donor-1'), 'appointmentSlots', slotId()),
      { count: 0 }));
  });

  it('moving a booking frees the old slot and takes the new one', async () => {
    await ok(book('donor-1', 'a1', 1));
    const later = WHEN + 2 * DAY;
    const db = as(env, 'donor-1');
    const b = writeBatch(db);
    b.update(doc(db, 'appointments', 'a1'), { dateTime: stamp(later) });
    b.update(doc(db, 'appointmentSlots', slotId()), { count: 0 });
    b.set(doc(db, 'appointmentSlots', slotId('pdn', later)), { count: 1 });
    await ok(b.commit());
  });

  it('donors can read a slot, staff cannot', async () => {
    await reset(env, { [`appointmentSlots/${slotId()}`]: { count: 2 } });
    const { getDoc } = await import('firebase/firestore');
    await ok(getDoc(doc(as(env, 'donor-1'), 'appointmentSlots', slotId())));
    await no(getDoc(doc(as(env, 'staff-hkl'), 'appointmentSlots', slotId())));
  });

  it('a donor can list one centre and one day of slots', async () => {
    await reset(env, { [`appointmentSlots/${slotId()}`]: { count: 2 } });
    const q = query(collection(as(env, 'donor-1'), 'appointmentSlots'),
      where(documentId(), '>=', `pdn_${WHEN - DAY}`),
      where(documentId(), '<', `pdn_${WHEN + DAY}`));
    await ok(getDocs(q));
  });
  it('hospital staff cannot list slots', async () => {
    const q = query(collection(as(env, 'staff-hkl'), 'appointmentSlots'),
      where(documentId(), '>=', 'pdn_0'));
    await no(getDocs(q));
  });

  it('a slot is never deleted', async () => {
    await reset(env, { [`appointmentSlots/${slotId()}`]: { count: 2 } });
    await no(deleteDoc(doc(as(env, 'admin-1'), 'appointmentSlots', slotId())));
  });

  it('an admin can lower a slot when cancelling a booking', async () => {
    await reset(env, { [`appointmentSlots/${slotId()}`]: { count: 2 } });
    await ok(updateDoc(doc(as(env, 'admin-1'), 'appointmentSlots', slotId()),
      { count: 1 }));
    await no(updateDoc(doc(as(env, 'admin-1'), 'appointmentSlots', slotId()),
      { count: 6 }));
  });
});

void at;
