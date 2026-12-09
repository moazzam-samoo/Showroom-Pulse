# Spike S3: sync through Firestore

Date: 2026-12-04. Branch: `feature/multi-branch-sync`. Plan reference: [multi-branch-sync-mobile.md](multi-branch-sync-mobile.md), task A5.

## Decision D1 (owner, 2026-12-04)

Cloud data lives in **Firestore**, in the Firebase project the app already uses (`showroom-management-syst-6a941`). No PostgreSQL and no own server for now.

Why: the app is already connected to Firebase (licensing), there is nothing to install or run, the free tier covers a small number of showrooms, and one developer maintains it.

What Firestore does not give us, and how this design covers it:

| Need | Postgres plan | Firestore design |
|---|---|---|
| Re-check every command with the business rules | Dart server runs `showroom_domain` | The **branch PC is the authority** for its branch: it runs `showroom_domain`, as it does today, and publishes the result. Phones send commands; the PC applies them |
| Same command sent twice must not count twice | `UNIQUE` command uid | The command document id **is** the command uid, and commands are created with *create-only* writes: a second create fails with "already exists", which the client treats as "done" |
| Ordered change feed for pull | `changeSeq` column | A `changeSeq` counter on the workspace document, raised in the same transaction that writes the records |
| Who may write what | Server authorization | Firestore security rules + Firebase Auth (members per workspace) |
| Heavy reports | SQL | Computed on the PC from its local Isar copy, as today; only results that phones need are published |

If a server becomes necessary later (many branches, phone sales while the PC is offline), the same commands can be handled by a Dart worker on Cloud Run reading the Firestore command queue. That needs the Blaze plan. Business rules stay in `showroom_domain`, so nothing is written twice.

## Data layout

```text
workspaces/{wid}                         name, ownerUid, plan, branchAllowance, changeSeq
workspaces/{wid}/branches/{bid}          name, code (SDR), primaryDeviceId, archived
workspaces/{wid}/members/{uid}           role, branches[], status
workspaces/{wid}/devices/{deviceId}      memberUid, platform, branchId, primary?, revoked?
workspaces/{wid}/commands/{commandUid}   type, schemaVersion, branchId, deviceId, memberUid,
                                         payload, clientTime, status (pending|applied|rejected),
                                         reason, appliedSeq, appliedAt
workspaces/{wid}/records/{type}_{uid}    one document per synced record (bike, contract,
                                         payment, customer, ...): branchId, seq, deleted?, data
```

- **Records in one collection** (`records/`) so one query pulls every change: `where seq > lastSeq orderBy seq`, page by page. A branch-scoped device adds `branchId in [...]` (composite index).
- **Money** is integer paisa in every command and record (plan §5.2).
- **Deletes** are tombstones (`deleted: true`), never document deletes, so other devices learn about them.

## Flow

**Push (the device that made the change):**

1. A user action writes the local change and a `Command` row (`pending`) in one Isar transaction (plan §6.3, unchanged).
2. The sync worker creates `commands/{uid}` (create-only). "Already exists" counts as sent.
3. The **authority** for the command's branch applies it:
   - In R1 the PC is the only writer, so its own commands are already applied: it publishes the changed records and marks the command `applied` in **one Firestore transaction** that also raises `changeSeq`. Over REST an owner's login may not open a read-write transaction (403 under security rules, found by the live Go Online simulation on 2026-12-06), so this is one atomic **commit** with the workspace document's `updateTime` as precondition (`exists: false` for a new workspace); a failed precondition means another writer moved first and is a seq conflict.
   - From R2/R3, commands from phones or other branches arrive as `pending`. The branch PC listens, re-runs the handler from `showroom_domain` against its local state, and either publishes the result (`applied`) or marks it `rejected` with a reason code (`bikeNotAvailable`, `insufficientCash`, ...).

**Pull (every other device):** query `records` with `seq > lastSeq`, apply locally, save `lastSeq`. Live updates use a Firestore listener on the same query.

## What the spike proves

| # | Question | How it is tested |
|---|---|---|
| Q1 | A `RecordPayment` from PC-A reaches PC-B exactly once | Two simulated devices on an in-memory store (unit tests), then on real Firestore |
| Q2 | Sending the same command again (lost reply, retry) does not double the payment | Push twice, kill the "network" between create and reply |
| Q3 | Offline: commands queue and go out in order when the network returns | Outbox test with a failing store |
| Q4 | Two devices at once never get the same `changeSeq` | Concurrent transactions on real Firestore |
| Q5 | Speed | Time from push to pull on real Firestore, 20 runs |
| Q6 | Cost | Reads and writes per payment, projected for 1 showroom × 30 payments/day and 20 showrooms |
| Q7 | Firebase Auth works on Windows desktop | Sign-in check from the Windows build (or note the gap) |

## Steps

| # | Who | What | Status |
|---|---|---|---|
| 1 | Design | D1 decided (Firestore); data layout and flow (this document) | done |
| 2 | Code | Pure-Dart sync client in `packages/showroom_sync`: outbox, push (create-only), apply-and-publish with `changeSeq`, pull; tests first on an in-memory store | done: `SyncStore` interface, `MemorySyncStore` (Firestore-like optimistic transactions, failure injection), `SyncClient` (push/pull), `BranchAuthority` |
| 3 | Code | Two-device tests: retry, lost reply, offline queue, concurrent pushes | done: 25 tests (`cd packages/showroom_sync && dart test`), Q1–Q4 pass on the in-memory store |
| 4 | Code | Live run on real Firestore in a scratch area `sync_spike/`, with the service account; removed afterwards. Speed numbers | done: `tools/sync_spike` (`FirestoreSyncStore` over REST, 6 offline tests, 5 live tests, `bin/bench.dart`); scratch deleted and checked empty after every run |
| 5 | Code + report | Q7 (Firebase Auth in the Windows build) and the security-rules proposal | done: Windows sign-in, claims and session after restart pass (owner turned on Email/Password on 2026-12-04); rules drafted, not published |
| 6 | Owner (later) | Publish the new security rules when sync goes into the app | later |

The Windows app and its data do not change during the spike.

## Results: in-memory store (steps 2–3)

| # | Result |
|---|---|
| Q1 | A payment pushed by PC-A, applied by the branch authority and pulled by PC-B arrives once; a second pull brings nothing |
| Q2 | Lost reply on push: the retry gets "already exists" and marks the command sent; one command in the store. Lost reply or failure while applying: the authority remembers its decision per command uid, so the balance is counted once and the same records are published |
| Q3 | Offline push stops at the first failure and keeps the order; queued commands go out and are applied when the network returns. A pull cut off mid-way resumes after the last full page |
| Q4 | 20 concurrent applies (40 records) get seqs 1–40 with no gap or duplicate; transactions really overlapped and retried |

Found while writing the tests: the authority must remember its decision for a command **before** publishing it, or a failure between the local change and the publish would count a payment twice. In the app this is the local `Command` row written in the same Isar transaction as the change.

## Results: real Firestore (step 4, 2026-12-04)

`tools/sync_spike` holds `FirestoreSyncStore`, the same `SyncStore` over the Firestore REST API, and a live run that writes only to `sync_spike/run-<time>/workspaces/...` and deletes it afterwards (the run fails if a document is left). License data is never touched.

```bash
cd tools/sync_spike
dart test                                   # offline tests; live tests skipped
$env:SYNC_SPIKE_LIVE='1'; dart test         # + live tests on the real project
dart run bin/bench.dart 20                  # Q5/Q6 numbers
```

| # | Result on real Firestore |
|---|---|
| Q1–Q2 | Create is create-only (`currentDocument.exists=false`): the second create of the same uid returns "already exists". Applying an applied command returns its seq and writes nothing. A rejected command keeps its reason |
| Q4 | 8 applies started at once got seqs 1–8 with no gap or duplicate. Firestore aborted 19 transactions on the way (contention on the workspace `changeSeq` document) and the retries settled them. In the app only one authority per branch applies, so this contention is rare |
| Q5 | 20 payments PC-A → Firestore → branch PC → PC-B, from Pakistan: push median 351 ms (p90 1.0 s); authority decide-and-publish median 1.3 s (p90 2.7 s, four round trips: query, begin, read, commit); pull median 311 ms. **End to end median 2.5 s, p90 3.9 s**, plus however long the devices wait between polls. An empty poll takes 269 ms and costs 1 read |
| Q6 | Per payment (one pulling device): 4.5 reads, 5 writes. Each extra device adds about 2 reads (the payment and the contract record) |

### Q6: cost projection

Polling costs more than the payments. Assumptions: 3 devices per showroom (branch PC as authority + 2 others), the app open 12 hours a day, every device polls every 30 s (1 read per empty poll), the authority also polls its pending commands every 30 s.

| | Reads/day | Writes/day |
|---|---|---|
| Payments: 30 × (4.5 + 2 × 1 extra device) | about 200 | 150 |
| Polling: 4 polls × 1,440 per day | 5,760 | 0 |
| **1 showroom** | **about 6,000** | **150** |
| **20 showrooms** | **about 120,000** | **3,000** |

Firestore's free quota is 50,000 reads and 20,000 writes per day per project. So:

- Up to about 8 showrooms at this poll rate fit in the free quota.
- 20 showrooms need the paid (Blaze) plan: about 70,000 billed reads a day, about 2 million a month, which costs around one US dollar a month at current read prices. Writes stay free.
- Ways to cut reads: poll every 60 s (halves polling), poll only while the app is in front, or use Firestore real-time listeners in the app (`cloud_firestore` on Windows), which bill only changed documents.

### Q7: Firebase Auth in the Windows build (step 5)

`tools/auth_spike` is a small Windows Flutter app with the main app's Firebase options and `firebase_auth` 5.7 (same `firebase_core` 3.15.2 as the app). Its integration test signs in, checks the custom claims in the ID token, restarts and checks the session survived, then signs out.

```bash
# uses the Firebase C++ SDK the main app build already extracted (saves 5 GB of disk)
$env:FIREBASE_CPP_SDK_DIR='D:/Tahir Showroom/build/windows/x64/extracted_fixed/firebase_cpp_sdk_windows'
cd tools/sync_spike; dart run bin/auth_user.dart create      # temporary test user + claims
cd tools/auth_spike; flutter test integration_test -d windows --dart-define=EMAIL=... --dart-define=PASSWORD=...
flutter test integration_test -d windows --dart-define=EMAIL=... --dart-define=PASSWORD=... --dart-define=PHASE=2
cd tools/sync_spike; dart run bin/auth_user.dart delete
```

Found so far:

- `firebase_auth` builds and runs in the Windows build, and its calls reach Firebase. The spike needs the same CMake line as the main app (`CMAKE_POLICY_VERSION_MINIMUM 3.5`).
- Authentication was never started in this Firebase project: the admin API answers `CONFIGURATION_NOT_FOUND`, and the Windows plugin only says `unknown-error / An internal error has occurred`. The app must show that message as "sync sign-in is not available" and never treat it as a wrong password.
- The first Windows build downloads an 800 MB SDK zip and extracts about 5 GB. Point `FIREBASE_CPP_SDK_DIR` at an extracted copy to avoid it.

The owner turned on **Authentication → Email/Password** on 2026-12-04. Then, with a temporary test user (deleted afterwards):

| Check | Result on Windows |
|---|---|
| Sign in with email and password | works, about 1 s |
| Custom claims (`ws`, `branch`, `role`, `device`) in the ID token | present in the token. **`IdTokenResult.claims` is always null on Windows**, so the app reads them from the token itself (`tokenClaims` in `tools/auth_spike/lib/main.dart`). The rules are not affected: they read the token on the server |
| Session after the app is closed and opened again (PHASE=2, a new process) | still signed in, new ID token works; sign-out ends it |
| Badly formed email | `invalid-email` |
| Wrong password, unknown user, Auth not set up | all three give **`unknown-error / An internal error has occurred`** on Windows (Firebase hides which accounts exist). The app shows one message: "Sync sign-in failed. Check the email and password." |

**Q7 answer: yes.** Firebase Auth email/password works in the Windows build, keeps the session, and carries the claims the rules need.

### Proposal: who signs in, and how

No Cloud Function and no paid plan are needed:

1. The License Manager (developer tool, service account) creates one Firebase Auth user per device when a showroom gets sync, and puts **custom claims** on it: `ws` (workspace), `branch`, `role` (`authority` for the branch PC, `member` for the others) and `device`. `tools/sync_spike/lib/auth_admin.dart` does this over the Identity Toolkit REST API (5 tests).
2. The owner types the device's sync sign-in once in the app. Firebase keeps the session (refresh token) on the PC, so it is not asked again.
3. The rules read the claims from the ID token; they never read a document to decide, so a check costs no reads.
4. Disabling a device = disabling its Auth user (and its claims change on the next token refresh, within an hour).

### Proposed security rules (draft, not published)

The live `allowed_devices` and `licenses` rules stay as they are. The owner publishes this only when sync goes into the app (step 6), after it has been tested.

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /allowed_devices/{deviceId} { allow read: if true; allow write: if false; }
    match /licenses/{deviceId}        { allow read: if true; allow write: if false; }

    function signedIn()        { return request.auth != null; }
    function inWs(wid)         { return signedIn() && request.auth.token.ws == wid; }
    function authority(wid)    { return inWs(wid) && request.auth.token.role == 'authority'; }
    function authorityOf(wid, branch) { return authority(wid) && request.auth.token.branch == branch; }

    match /workspaces/{wid} {
      allow read: if inWs(wid);
      // changeSeq only, only upward, only by a branch PC
      allow create: if authority(wid) && request.resource.data.keys().hasOnly(['changeSeq']);
      allow update: if authority(wid)
        && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['changeSeq'])
        && request.resource.data.changeSeq > resource.data.changeSeq;

      match /commands/{uid} {
        allow read: if inWs(wid);
        // any device of the workspace, as itself, new and pending only
        allow create: if inWs(wid)
          && request.resource.data.deviceId == request.auth.token.device
          && request.resource.data.status == 'pending'
          && request.resource.data.createdAt == request.time
          && request.resource.data.keys().hasOnly(['type', 'schemaVersion', 'branchId', 'deviceId',
                                                   'payload', 'clientTime', 'status', 'createdAt']);
        // only that branch's PC decides, once
        allow update: if authorityOf(wid, resource.data.branchId)
          && resource.data.status == 'pending'
          && request.resource.data.status in ['applied', 'rejected']
          && request.resource.data.diff(resource.data).affectedKeys()
               .hasOnly(['status', 'appliedSeq', 'appliedAt', 'reason']);
        allow delete: if false;
      }

      match /records/{rid} {
        allow read: if inWs(wid);
        // a branch PC publishes its own branch's records; deletes are tombstones
        allow create: if authorityOf(wid, request.resource.data.branchId);
        allow update: if authorityOf(wid, resource.data.branchId)
          && request.resource.data.branchId == resource.data.branchId;
        allow delete: if false;
      }
    }

    match /{document=**} { allow read, write: if false; }
  }
}
```

What the rules cannot check: that a branch PC's `seq` values are right or that its business decision is correct. The branch PC is trusted for its own branch; that is the D1 design. A device of one showroom can never read or write another showroom's workspace.

Testing the rules themselves needs them published (or the emulator, which needs Java). That happens in step 6, against a test workspace, before any showroom uses sync.
