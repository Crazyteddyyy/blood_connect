import { describe, it, before, beforeEach, after } from 'node:test';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch } from 'firebase/firestore';
import { startEnv, reset, as, anon, ok, no, ts, DAY, HOUR } from './helpers.js';

let env;
before(async () => { env = await startEnv(); });
after(async () => { await env.cleanup(); });

const campaign = (extra = {}) => ({
  title: 'Blood Drive', description: 'Come and give', location: 'KLCC',
  startDate: ts(-DAY), endDate: ts(3 * DAY), bloodGroups: ['O+'], ...extra,
});

describe('campaigns', () => {
  beforeEach(() => reset(env, {
    'campaigns/running': campaign(),
    'campaigns/closed': campaign({ closedAt: ts(-HOUR) }),
    'campaigns/over': campaign({ startDate: ts(-6 * DAY), endDate: ts(-3 * DAY) }),
    'campaigns/justOver': campaign({ startDate: ts(-3 * DAY), endDate: ts(-12 * HOUR) }),
    'campaigns/demo-camp-1': campaign(),
  }));

  describe('reading', () => {
    it('an active donor can read campaigns', () =>
      ok(getDoc(doc(as(env, 'donor-1'), 'campaigns', 'running'))));
    it('an admin can', () =>
      ok(getDoc(doc(as(env, 'admin-1'), 'campaigns', 'running'))));
    it('hospital staff cannot', () =>
      no(getDoc(doc(as(env, 'staff-hkl'), 'campaigns', 'running'))));
    it('a switched-off donor cannot', () =>
      no(getDoc(doc(as(env, 'donor-off'), 'campaigns', 'running'))));
    it('nobody logged out can', () =>
      no(getDoc(doc(anon(env), 'campaigns', 'running'))));
  });

  describe('publishing', () => {
    const publish = (uid, data) => setDoc(doc(as(env, uid), 'campaigns', 'new'), data);
    it('an admin can publish', () => ok(publish('admin-1', campaign())));
    it('an admin can publish with a cover photo', () =>
      ok(publish('admin-1', campaign({ coverPhoto: 'A'.repeat(1000) }))));
    it('a donor cannot', () => no(publish('donor-1', campaign())));
    it('hospital staff cannot', () => no(publish('staff-hkl', campaign())));
    it('the title cannot be longer than 80 letters', () =>
      no(publish('admin-1', campaign({ title: 'x'.repeat(81) }))));
    it('the place cannot be longer than 80 letters', () =>
      no(publish('admin-1', campaign({ location: 'x'.repeat(81) }))));
    it('the description cannot be longer than 500 letters', () =>
      no(publish('admin-1', campaign({ description: 'x'.repeat(501) }))));
    it('the cover photo cannot be bigger than 600000 characters', () =>
      no(publish('admin-1', campaign({ coverPhoto: 'A'.repeat(600001) }))));
    it('cannot add extra fields', () =>
      no(publish('admin-1', campaign({ secret: 1 }))));
    it('needs a title', () => {
      const data = campaign();
      delete data.title;
      return no(publish('admin-1', data));
    });
  });

  describe('closing', () => {
    it('an admin can close a campaign', () =>
      ok(updateDoc(doc(as(env, 'admin-1'), 'campaigns', 'running'), { closedAt: ts() })));
    it('but cannot change its title', () =>
      no(updateDoc(doc(as(env, 'admin-1'), 'campaigns', 'running'), { title: 'New' })));
    it('a donor cannot close it', () =>
      no(updateDoc(doc(as(env, 'donor-1'), 'campaigns', 'running'), { closedAt: ts() })));
  });

  describe('removing', () => {
    const remove = (uid, id) => deleteDoc(doc(as(env, uid), 'campaigns', id));
    it('an admin can remove a closed campaign', () => ok(remove('admin-1', 'closed')));
    it('an admin can remove a campaign that is over', () =>
      ok(remove('admin-1', 'over')));
    it('an admin can remove a pretend demo campaign', () =>
      ok(remove('admin-1', 'demo-camp-1')));
    it('an admin cannot remove a running campaign', () =>
      no(remove('admin-1', 'running')));
    it('nor one that ended only hours ago (it is still its last day)', () =>
      no(remove('admin-1', 'justOver')));
    it('a donor cannot remove one', () => no(remove('donor-1', 'over')));
    it('hospital staff cannot remove one', () => no(remove('staff-hkl', 'over')));
  });
});

describe('campaign joins', () => {
  beforeEach(() => reset(env, {
    'campaigns/running': campaign(),
    'campaigns/closed': campaign({ closedAt: ts(-HOUR) }),
    'campaigns/over': campaign({ startDate: ts(-6 * DAY), endDate: ts(-3 * DAY) }),
    'campaignJoins/running_donor-2_joined':
      { campaignId: 'running', donorId: 'donor-2', kind: 'joined' },
    'campaignJoins/gone_donor-2_joined':
      { campaignId: 'gone', donorId: 'donor-2', kind: 'joined' },
    'campaignJoins/over_donor-2_joined':
      { campaignId: 'over', donorId: 'donor-2', kind: 'joined' },
    'campaignJoins/over_donor-1_reminder':
      { campaignId: 'over', donorId: 'donor-1', kind: 'reminder' },
  }));

  const join = (uid, id, data) => setDoc(doc(as(env, uid), 'campaignJoins', id), data);
  const mine = (extra = {}) =>
    ({ campaignId: 'running', donorId: 'donor-1', kind: 'joined', ...extra });

  describe('joining', () => {
    it('a donor can join a running campaign', () =>
      ok(join('donor-1', 'running_donor-1_joined', mine())));
    it('a donor can set a reminder', () =>
      ok(join('donor-1', 'running_donor-1_reminder', mine({ kind: 'reminder' }))));
    it('not as another donor', () =>
      no(join('donor-1', 'running_donor-2_joined', mine({ donorId: 'donor-2' }))));
    it('the document must be named campaign_donor_kind', () =>
      no(join('donor-1', 'anything', mine())));
    it('only joined or reminder', () =>
      no(join('donor-1', 'running_donor-1_vip', mine({ kind: 'vip' }))));
    it('cannot join a closed campaign', () =>
      no(join('donor-1', 'closed_donor-1_joined', mine({ campaignId: 'closed' }))));
    it('cannot join a campaign that does not exist', () =>
      no(join('donor-1', 'nope_donor-1_joined', mine({ campaignId: 'nope' }))));
    it('a switched-off donor cannot join', () =>
      no(join('donor-off', 'running_donor-off_joined',
        mine({ donorId: 'donor-off' }))));
  });

  describe('reading', () => {
    it('a donor can read their own join', () =>
      ok(getDoc(doc(as(env, 'donor-2'), 'campaignJoins', 'running_donor-2_joined'))));
    it("a donor cannot read another donor's join", () =>
      no(getDoc(doc(as(env, 'donor-1'), 'campaignJoins', 'running_donor-2_joined'))));
    it('an admin can read any join (to count them)', () =>
      ok(getDoc(doc(as(env, 'admin-1'), 'campaignJoins', 'running_donor-2_joined'))));
    it('hospital staff cannot', () =>
      no(getDoc(doc(as(env, 'staff-hkl'), 'campaignJoins', 'running_donor-2_joined'))));
  });

  describe('changing and leaving', () => {
    it('a join cannot be edited', () =>
      no(updateDoc(doc(as(env, 'donor-2'), 'campaignJoins', 'running_donor-2_joined'),
        { kind: 'reminder' })));
    it('a donor can leave a campaign', () =>
      ok(deleteDoc(doc(as(env, 'donor-2'), 'campaignJoins', 'running_donor-2_joined'))));
    it("a donor cannot remove another donor's join", () =>
      no(deleteDoc(doc(as(env, 'donor-1'), 'campaignJoins', 'running_donor-2_joined'))));
  });

  describe('clearing up after a removed campaign', () => {
    it('an admin can clear the joins of a campaign that is gone', () =>
      ok(deleteDoc(doc(as(env, 'admin-1'), 'campaignJoins', 'gone_donor-2_joined'))));
    it('but not the joins of a campaign that still exists', () =>
      no(deleteDoc(doc(as(env, 'admin-1'), 'campaignJoins', 'running_donor-2_joined'))));
    it('removing a finished campaign and its joins in one go works', async () => {
      const db = as(env, 'admin-1');
      const batch = writeBatch(db);
      batch.delete(doc(db, 'campaignJoins', 'over_donor-2_joined'));
      batch.delete(doc(db, 'campaignJoins', 'over_donor-1_reminder'));
      batch.delete(doc(db, 'campaigns', 'over'));
      await ok(batch.commit());
    });
    it('the same batch fails for a campaign that is still running', async () => {
      const db = as(env, 'admin-1');
      const batch = writeBatch(db);
      batch.delete(doc(db, 'campaignJoins', 'running_donor-2_joined'));
      batch.delete(doc(db, 'campaigns', 'running'));
      await no(batch.commit());
    });
  });
});

describe('joins of a deleted donor', () => {
  beforeEach(() => reset(env, {
    'campaigns/running': campaign(),
    'campaignJoins/running_donor-2_joined':
      { campaignId: 'running', donorId: 'donor-2', kind: 'joined' },
  }));

  it('an admin can clear them together with the donor profile', async () => {
    const db = as(env, 'admin-1');
    const batch = writeBatch(db);
    batch.delete(doc(db, 'users', 'donor-2'));
    batch.delete(doc(db, 'campaignJoins', 'running_donor-2_joined'));
    await ok(batch.commit());
  });
  it('but not while the donor profile stays', () =>
    no(deleteDoc(doc(as(env, 'admin-1'), 'campaignJoins', 'running_donor-2_joined'))));
  it('a donor can clear their own when deleting their account', async () => {
    const db = as(env, 'donor-2');
    const batch = writeBatch(db);
    batch.delete(doc(db, 'users', 'donor-2'));
    batch.delete(doc(db, 'campaignJoins', 'running_donor-2_joined'));
    await ok(batch.commit());
  });
});
