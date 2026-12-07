# Firestore rules tests (emulator)

These tests check `firebase/firestore.rules` on the local Firestore emulator. They never touch the live project (the project id is `demo-showroom`).

Run the tests:

```bash
cd firebase/rules_test
npm install            # first time only
export JAVA_HOME="/c/Program Files/Android/Android Studio/jbr" PATH="/c/Program Files/Android/Android Studio/jbr/bin:$PATH"
npm test
```

The emulator needs Java 11 or later. The Java that ships with Android Studio works.

`npm test` does three things:

1. It starts the emulator on port 8085 (`../firebase.emulator.json`).
2. It runs `rules.test.js` with mocha.
3. It stops the emulator.

The sync store tests (`tools/sync_spike`) can also run on the emulator, so they never touch the real project:

```bash
SYNC_SPIKE_LIVE=1 npm run test:sync
```

After the tests pass, the owner publishes the rules in the Firebase console: Firestore → Rules → paste → Publish.
