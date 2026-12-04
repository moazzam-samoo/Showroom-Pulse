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
| 4 | Code | Live run on real Firestore in a scratch area `sync_spike/`, with the service account; removed afterwards. Speed numbers | pending |
| 5 | Report | Results, cost estimate, auth and security-rules proposal | pending |
| 6 | Owner (later) | Publish the new security rules when sync goes into the app | later |

The Windows app and its data do not change during the spike.

## Results so far (in-memory store)

| # | Result |
|---|---|
| Q1 | A payment pushed by PC-A, applied by the branch authority and pulled by PC-B arrives once; a second pull brings nothing |
| Q2 | Lost reply on push: the retry gets "already exists" and marks the command sent; one command in the store. Lost reply or failure while applying: the authority remembers its decision per command uid, so the balance is counted once and the same records are published |
| Q3 | Offline push stops at the first failure and keeps the order; queued commands go out and are applied when the network returns. A pull cut off mid-way resumes after the last full page |
| Q4 | 20 concurrent applies (40 records) get seqs 1–40 with no gap or duplicate; transactions really overlapped and retried |

Found while writing the tests: the authority must remember its decision for a command **before** publishing it, or a failure between the local change and the publish would count a payment twice. In the app this is the local `Command` row written in the same Isar transaction as the change.
