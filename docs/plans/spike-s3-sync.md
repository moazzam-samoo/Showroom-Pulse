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
   - In R1 the PC is the only writer, so its own commands are already applied: it publishes the changed records and marks the command `applied` in **one Firestore transaction** that also raises `changeSeq`.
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
| 5 | Report | Results, cost estimate, auth and security-rules proposal | pending |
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

### Q7 and security rules

Not tested in this step: the spike used the service account (server access, rules do not apply). Before sync goes into the app (step 5):

- Each device signs in with Firebase Auth. Q7 is whether email/password or a custom token works in the Windows build (`firebase_auth` desktop support).
- Rules give a member read access to `workspaces/{wid}/records` and create-only access to `commands`; only the branch authority may update commands and write records. These rules go to the owner to publish (step 6).
