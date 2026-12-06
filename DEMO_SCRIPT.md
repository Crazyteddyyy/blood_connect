# Blood Connect: 5-minute demo script

**One sentence to start with:** "Blood Connect connects hospitals that need blood
with donors who can give it, and helps the blood bank run its stock, bookings and
campaigns."

## Before you start (do this the day before)

| # | Check | How |
|---|---|---|
| 1 | Firestore rules are published | Firebase console, Firestore, Rules, paste `firestore.rules`, Publish |
| 2 | Demo data is loaded | Run the staff site on Chrome (`flutter run -d chrome --web-port 5000 -t lib/main_web.dart`), log in as admin, Donors, Demo data, Load demo data |
| 3 | Newest staff and donor sites are on Netlify | Drop `build\web` and `build\web_donor`. Press Ctrl + Shift + R |
| 4 | Newest APK is on the phone | `build\app\outputs\flutter-apk\app-release.apk` |
| 5 | Three logins work | See the table below. Log in once on each |
| 6 | Dark mode is OFF for the demo start | Profile, Appearance, Light |
| 7 | Internet is on, phone brightness is high | |

**Open these before you start**
- Browser window 1 (normal): staff site, logged in as **admin**.
- Browser window 2 (private window): staff site, logged in as **hospital**.
- Phone or emulator: donor app, logged in as the **donor**.

| Role | Login |
|---|---|
| Admin | `jayson.wong750+admin@gmail.com` |
| Hospital | `jayson.wong750+hospital@gmail.com` |
| Donor | `jayson.wong750+donor@gmail.com` (blood type should match the request you post) |
| Spare donors | `demo.donor1@bloodconnect.demo` up to `demo.donor25@...`, password `Demo@12345` |

Staff site: https://blood-connect-staff.netlify.app

## The story

A patient needs blood. The hospital posts a request, a donor answers on the phone,
and the blood bank sees it all.

| Time | Part | Who |
|---|---|---|
| 0:00 to 0:30 | 1. Why | You |
| 0:30 to 2:00 | 2. The emergency | Hospital, then phone |
| 2:00 to 3:30 | 3. A normal donation | Phone |
| 3:30 to 4:30 | 4. The blood bank | Admin |
| 4:30 to 5:00 | 5. Close | You |

---

## 1. Why (0:00 to 0:30)

**Say:** "When a hospital runs short of one blood type, it rings around. That is
slow. Blood Connect finds matching donors in seconds. Donors get one app. Hospitals
and the blood bank get one website."

**Show:** the donor app Home screen, then say "three kinds of users: donors,
hospital staff, and the blood bank admin."

---

## 2. The emergency (0:30 to 2:00)

**Hospital window**
1. Click **Requests**, then **New Emergency Request**.
2. Pick **A+**, donors needed **2**, urgency **High**.
3. Type a note: "Patient going into surgery."
4. Click **Post and Alert Donors**.

**Say:** "The hospital picks the blood type and how urgent it is. The note says how
many hours donors will see it. Only donors whose blood can help are alerted."

**Phone**
5. The bell on Home turns red with a count. Tap the bell.
6. The drop-down shows the alert. Tap it. The Emergency tab opens.
7. Point at the green "You're a match!" checks: blood type, rest period, age.
8. Tap **I Will Donate**.

**Say:** "The app checks the donor can give: right blood, rested, right age. Donors
only see their own answer. Other donors' answers stay private."

**Hospital window**
9. The donor appears under the request as **On the way**.
10. Click **Arrived**, then **Donated**.

**Say:** "The hospital follows each donor. When enough have given, the request
closes for other donors by itself."

---

## 3. A normal donation (2:00 to 3:30)

**Phone**
1. Home. Point at the Eligibility card: days left, or "You can donate now".
2. Tap **Am I eligible? Take the quick quiz**. Type a weight, switch one health
   question to Yes, tap **Check my eligibility**.
3. It says **Not right now** with the date to try again. Tap **Change my answers**,
   switch it off, check again: **You can donate!**
4. Tap **Book an appointment**. Pick the centre, a day and a time.
5. Point at times marked **Full** and **2 left**. Tap **Confirm Booking**.
6. The booking shows a **check-in code**.

**Say:** "The quiz tells the donor if they can give, and why not. It remembers
the answer, so booking does not ask the same questions again. Each time slot holds
five donors, and a donor can hold one booking at a time."

**Optional (10 seconds):** Profile, Donation History, tap the award icon to show the
**Certificate PDF**. Profile, Appearance, **Dark** to show dark mode.

---

## 4. The blood bank (3:30 to 4:30)

**Admin window**
1. **Appointments.** The new booking is in **Confirmed**. Click the check-in icon,
   type the code from the phone, click **Check in**, then record the donation.
2. **Blood Stock.** Press **+** on one type. Point at the hospital asks waiting:
   **Send all**, **Send some**, **Decline**.
3. **Campaigns.** Show the blood drives with pictures.
4. **Reports.** Show the three charts and the numbers.

**Say:** "The blood bank sees every booking, records the donation, and keeps the
stock. Stock changes are done by the server, so two admins at once cannot
miscount. Reports update live."

---

## 5. Close (4:30 to 5:00)

**Say:** "To keep donor data safe: each role sees only what it needs. Hospitals
never see phone numbers or IC numbers. The rules are tested automatically with 295
checks. Everything runs on Firebase's free plan."

**Future work (say it before they ask):** push alerts to a closed phone (needs the
paid plan), a real iPhone app, a Bahasa Malaysia switch, and a privacy consent
screen.

---

## If something goes wrong

| Problem | Do this |
|---|---|
| Phone shows no alert | Pull to refresh: switch to another tab and back. Check the donor's blood type matches. Use the Emergency tab instead of the bell |
| Login says permission denied | You are on a preview address. Use `https://blood-connect-staff.netlify.app` |
| Internet is down | Show the screens you have open, and say what happens. Keep a few screenshots on the phone as backup |
| The time list is empty | That day is full or past. Pick another day |
| Booking says "already have an appointment" | The donor already has one. Cancel it first, or log in as another demo donor |
| Site looks old | Ctrl + Shift + R |

## Questions the examiner may ask

| Question | Answer |
|---|---|
| Why Firebase? | Free plan, real-time updates, built-in login. No server to run |
| Is it secure? | Rules decide who can read or write each record. 295 automatic tests check them. Hospitals see no phone or IC numbers |
| What if two people click at once? | Stock, counts and booking slots are changed by server transactions, so nothing is lost or counted twice |
| Why no push alerts? | A closed phone needs Cloud Functions, which is a paid feature. Alerts show while the app is open. Listed as future work |
| How do donors get a login? | They sign up in the app. Hospital staff accounts are made by the admin |
| What about deleting data? | A donor can delete their own account. An admin can delete donors and disabled hospitals |
| Is the check-in code safe? | It is a simple code for the demo. A real release would use a random code saved with the booking |
| Is the health check medical advice? | No. It is a first check. Centre staff make the final decision |
| Does it work on iPhone? | Yes, as a website saved to the Home Screen. A store app needs a Mac and a developer account |

## Last check, 5 minutes before

- [ ] Three logins open and working
- [ ] Phone brightness high, Do Not Disturb on
- [ ] No old requests left open that could confuse the demo
- [ ] Practised once from start to end with a timer
