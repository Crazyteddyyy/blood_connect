import { describe, it, before, beforeEach, after } from 'node:test';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp, increment } from 'firebase/firestore';
import { startEnv, reset, as, anon, ok, no } from './helpers.js';

let env;
before(async () => { env = await startEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(() => reset(env));

const signUp = (extra = {}) => ({
  name: 'New Donor', email: 'n@x.com', phone: '1', icNumber: '1',
  bloodGroup: 'O+', dateOfBirth: '2000-01-01', role: 'donor', isActive: true,
  createdAt: serverTimestamp(), ...extra,
});

describe('users: reading', () => {
  it('nobody logged out can read a profile', () =>
    no(getDoc(doc(anon(env), 'users', 'donor-1'))));
  it('you can read your own profile', () =>
    ok(getDoc(doc(as(env, 'donor-1'), 'users', 'donor-1'))));
  it("a donor cannot read another person's profile", () =>
    no(getDoc(doc(as(env, 'donor-1'), 'users', 'donor-2'))));
  it("hospital staff cannot read a donor's profile (IC and phone)", () =>
    no(getDoc(doc(as(env, 'staff-hkl'), 'users', 'donor-1'))));
  it('an admin can read any profile', () =>
    ok(getDoc(doc(as(env, 'admin-1'), 'users', 'donor-1'))));
  it('a switched-off admin can read nothing', () =>
    no(getDoc(doc(as(env, 'admin-off'), 'users', 'donor-1'))));
});

describe('users: signing up', () => {
  it('a new person can make their own donor profile', () =>
    ok(setDoc(doc(as(env, 'new-1'), 'users', 'new-1'), signUp())));
  it('but not a profile for someone else', () =>
    no(setDoc(doc(as(env, 'new-1'), 'users', 'new-2'), signUp())));
  it('cannot sign up as an admin', () =>
    no(setDoc(doc(as(env, 'new-1'), 'users', 'new-1'), signUp({ role: 'admin' }))));
  it('cannot sign up as hospital staff', () =>
    no(setDoc(doc(as(env, 'new-1'), 'users', 'new-1'), signUp({ role: 'healthcare' }))));
  it('cannot sign up already switched off', () =>
    no(setDoc(doc(as(env, 'new-1'), 'users', 'new-1'), signUp({ isActive: false }))));
  it('cannot add extra fields (like a donation count)', () =>
    no(setDoc(doc(as(env, 'new-1'), 'users', 'new-1'), signUp({ donationCount: 99 }))));
  it('must send every field', () => {
    const data = signUp();
    delete data.icNumber;
    return no(setDoc(doc(as(env, 'new-1'), 'users', 'new-1'), data));
  });
  it('someone logged out cannot sign up', () =>
    no(setDoc(doc(anon(env), 'users', 'new-1'), signUp())));
});

describe('users: admin makes hospital staff', () => {
  const staff = (extra = {}) => ({
    name: 'New Hospital', email: 'h@x.com', role: 'healthcare', hospitalId: 'h1',
    hospitalName: 'New Hospital', isActive: true, phone: '', icNumber: '',
    bloodGroup: '', dateOfBirth: '', createdAt: serverTimestamp(), ...extra,
  });
  it('an admin can make a hospital staff profile', () =>
    ok(setDoc(doc(as(env, 'admin-1'), 'users', 'st-new'), staff())));
  it('an admin cannot make another admin', () =>
    no(setDoc(doc(as(env, 'admin-1'), 'users', 'st-new'), staff({ role: 'admin' }))));
  it('hospital staff cannot make staff', () =>
    no(setDoc(doc(as(env, 'staff-hkl'), 'users', 'st-new'), staff())));
  it('a donor cannot make staff', () =>
    no(setDoc(doc(as(env, 'donor-1'), 'users', 'st-new'), staff())));
});

describe('users: changing a profile', () => {
  const mine = () => doc(as(env, 'donor-1'), 'users', 'donor-1');
  it('a donor can change their name and phone', () =>
    ok(updateDoc(mine(), { name: 'Ali W', phone: '999' })));
  it('a donor can save a small photo', () =>
    ok(updateDoc(mine(), { photoUrl: 'data:image/png;base64,AAAA' })));
  it('but not a web address as a photo', () =>
    no(updateDoc(mine(), { photoUrl: 'https://evil.example/x.png' })));
  it('and not a photo that is too big', () =>
    no(updateDoc(mine(), { photoUrl: 'data:image/png;base64,' + 'A'.repeat(350000) })));
  it('a donor cannot make themselves an admin', () =>
    no(updateDoc(mine(), { role: 'admin' })));
  it('a donor cannot switch their account back on', () =>
    no(updateDoc(doc(as(env, 'donor-off'), 'users', 'donor-off'), { isActive: true })));
  it('a donor cannot change their donation count', () =>
    no(updateDoc(mine(), { donationCount: 50 })));
  it('a donor cannot change their blood type', () =>
    no(updateDoc(mine(), { bloodGroup: 'AB-' })));
  it("a donor cannot change someone else's profile", () =>
    no(updateDoc(doc(as(env, 'donor-1'), 'users', 'donor-2'), { name: 'Hacked' })));
  it('an admin can change any field (switch an account off)', () =>
    ok(updateDoc(doc(as(env, 'admin-1'), 'users', 'donor-1'), { isActive: false })));
  it('hospital staff cannot change a donor', () =>
    no(updateDoc(doc(as(env, 'staff-hkl'), 'users', 'donor-1'), { isActive: false })));
});

describe('users: deleting', () => {
  it('an admin can delete a pretend demo donor', () =>
    ok(deleteDoc(doc(as(env, 'admin-1'), 'users', 'demo-donor'))));
  it('an admin can delete a donor', () =>
    ok(deleteDoc(doc(as(env, 'admin-1'), 'users', 'donor-1'))));
  it('an admin can delete a hospital staff profile', () =>
    ok(deleteDoc(doc(as(env, 'admin-1'), 'users', 'staff-hkl'))));
  it('an admin cannot delete an admin', () =>
    no(deleteDoc(doc(as(env, 'admin-1'), 'users', 'admin-off'))));
  it('a switched-off admin cannot delete anyone', () =>
    no(deleteDoc(doc(as(env, 'admin-off'), 'users', 'donor-1'))));
  it('hospital staff cannot delete a donor', () =>
    no(deleteDoc(doc(as(env, 'staff-hkl'), 'users', 'donor-1'))));
  it('a donor can delete their own account', () =>
    ok(deleteDoc(doc(as(env, 'donor-1'), 'users', 'donor-1'))));
  it('a donor cannot delete another donor', () =>
    no(deleteDoc(doc(as(env, 'donor-1'), 'users', 'donor-2'))));
  it('hospital staff cannot delete themselves', () =>
    no(deleteDoc(doc(as(env, 'staff-hkl'), 'users', 'staff-hkl'))));
  it('someone logged out cannot delete anyone', () =>
    no(deleteDoc(doc(anon(env), 'users', 'donor-1'))));
  it('a donor cannot delete a demo donor', () =>
    no(deleteDoc(doc(as(env, 'donor-1'), 'users', 'demo-donor'))));
});

describe('users: donation count', () => {
  it('an admin can add one with an increment', () =>
    ok(updateDoc(doc(as(env, 'admin-1'), 'users', 'donor-1'), { donationCount: increment(1) })));
  it('a donor cannot raise their own count', () =>
    no(updateDoc(doc(as(env, 'donor-1'), 'users', 'donor-1'), { donationCount: increment(1) })));
  it('hospital staff cannot change it', () =>
    no(updateDoc(doc(as(env, 'staff-hkl'), 'users', 'donor-1'), { donationCount: increment(1) })));
});

describe('users: Profile switches', () => {
  const mine = () => doc(as(env, 'donor-1'), 'users', 'donor-1');
  it('a donor can turn their two switches on or off', () =>
    ok(updateDoc(mine(), { alertsOn: false, remindersOn: false })));
  it('a switch must be true or false', () =>
    no(updateDoc(mine(), { alertsOn: 'maybe' })));
  it('a donor cannot add a switch that does not exist', () =>
    no(updateDoc(mine(), { alertsOff: true })));
  it("a donor cannot change another donor's switches", () =>
    no(updateDoc(doc(as(env, 'donor-1'), 'users', 'donor-2'), { alertsOn: false })));
});
