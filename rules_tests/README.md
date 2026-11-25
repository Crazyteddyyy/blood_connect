# Rules tests

These tests check `../firestore.rules`: who may read or write what. They run
on the Firebase **emulator** on your computer. They never touch the real
database, and they cost nothing.

## Run them

```
cd rules_tests
npm test
```

You need Java 21 and Node.js installed (one time). The first run downloads the
emulator (about 60 MB). About 240 checks run in under a minute.

A pass means every rule still works as written. A failure names the check, for
example "a donor cannot make themselves an admin".

## When to run them

Every time you change `firestore.rules`, before you publish it in the Firebase
console.

## How it works

- `../firebase.json` tells the emulator which rules file to load.
- `tests/helpers.js` makes the people (admin, hospital staff, donors) and
  logs in as each one.
- Each `tests/*.test.js` file covers one area: users, requests and answers,
  campaigns, appointments, then the donor directory, blood stock, blood bank
  orders, recent activity and hospitals.
- Every "cannot" check has a "can" check next to it, so a rule that is broken
  and blocks everyone is noticed too.

To check that the tests catch a broken rule, point them at a changed copy:

```
$env:RULES_FILE = "C:\path\to\changed.rules"; npm test
```
