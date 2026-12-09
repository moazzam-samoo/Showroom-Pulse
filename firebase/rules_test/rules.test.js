// Tests firebase/firestore.rules on the Firestore emulator (plan Task 1b).
// Run: npm test (see README.md). Never touches the live project.
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, writeBatch, serverTimestamp, Timestamp } = require('firebase/firestore');

const DAY = 24 * 60 * 60 * 1000;
let env;

// Tokens shaped like the real ones (custom claims set by the License Manager).
const pc = (ws = 'ws-1') =>
  env.authenticatedContext(`owner-${ws}`, {
    ws, role: 'authority', branch: 'branch-main', device: 'pc-1', email_verified: true,
  }).firestore();
const phone = (uid) => env.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } }).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-showroom',
    firestore: {
      host: '127.0.0.1',
      port: 8085,
      rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
    },
  });
});

after(async () => env && env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const future = Timestamp.fromMillis(Date.now() + 30 * DAY);
    const past = Timestamp.fromMillis(Date.now() - DAY);
    await setDoc(doc(db, 'subscriptions/ws-1'), { syncUntil: future });
    await setDoc(doc(db, 'subscriptions/ws-2'), { syncUntil: past }); // sync stopped
    await setDoc(doc(db, 'workspaces/ws-1'), {
      changeSeq: 10, publishedSeq: 8, pcSeenAt: Timestamp.fromMillis(Date.now() - 60000), pcCloudOn: true,
    });
    await setDoc(doc(db, 'workspaces/ws-2'), { changeSeq: 5 });
    const member = (status) => ({
      name: 'SM-A175F', role: 'ownerPhone', status, code: '123456', pairedAt: Timestamp.now(),
    });
    await setDoc(doc(db, 'workspaces/ws-1/members/phone-1'), member('active'));
    await setDoc(doc(db, 'workspaces/ws-1/members/phone-2'), member('active'));
    await setDoc(doc(db, 'workspaces/ws-1/members/phone-3'), member('revoked'));
  });
});

describe('workspace (a): sync heartbeat', () => {
  it('PC on the old build: changeSeq-only update still allowed when pcSeenAt already exists', async () => {
    await assertSucceeds(updateDoc(doc(pc(), 'workspaces/ws-1'), { changeSeq: 11 }));
  });

  it('heartbeat with pcSeenAt = request.time allowed', async () => {
    await assertSucceeds(updateDoc(doc(pc(), 'workspaces/ws-1'), {
      pcSeenAt: serverTimestamp(), pcCloudOn: true, publishedSeq: 10,
    }));
  });

  it('heartbeat together with a new changeSeq allowed', async () => {
    await assertSucceeds(updateDoc(doc(pc(), 'workspaces/ws-1'), {
      changeSeq: 12, pcSeenAt: serverTimestamp(), publishedSeq: 12,
    }));
  });

  it('pcSeenAt set to another time refused', async () => {
    await assertFails(updateDoc(doc(pc(), 'workspaces/ws-1'), {
      pcSeenAt: Timestamp.fromMillis(Date.now() + DAY),
    }));
  });

  it('changeSeq going down refused', async () => {
    await assertFails(updateDoc(doc(pc(), 'workspaces/ws-1'), { changeSeq: 9 }));
  });

  it('publishedSeq above changeSeq refused', async () => {
    await assertFails(updateDoc(doc(pc(), 'workspaces/ws-1'), { publishedSeq: 11 }));
  });

  it('publishedSeq going down refused', async () => {
    await assertFails(updateDoc(doc(pc(), 'workspaces/ws-1'), { publishedSeq: 7 }));
  });

  it("sync fields refused when the subscription's syncUntil has passed", async () => {
    await assertFails(updateDoc(doc(pc('ws-2'), 'workspaces/ws-2'), {
      pcSeenAt: serverTimestamp(), publishedSeq: 5,
    }));
    await assertFails(updateDoc(doc(pc('ws-2'), 'workspaces/ws-2'), { changeSeq: 6 }));
  });

  it('a phone (member) cannot write any field', async () => {
    const db = phone('phone-1');
    await assertFails(updateDoc(doc(db, 'workspaces/ws-1'), { pcCloudOn: false }));
    await assertFails(updateDoc(doc(db, 'workspaces/ws-1'), { changeSeq: 11 }));
    await assertFails(updateDoc(doc(db, 'workspaces/ws-1'), { proofState: 'none', proofAt: serverTimestamp() }));
  });

  it('an owner token of another workspace cannot write', async () => {
    await assertFails(updateDoc(doc(pc('ws-9'), 'workspaces/ws-1'), {
      pcSeenAt: serverTimestamp(), pcCloudOn: true,
    }));
    await assertFails(updateDoc(doc(pc('ws-9'), 'workspaces/ws-1'), { pcCloudOn: false }));
  });

  it('the PC can still create its workspace with changeSeq only', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'subscriptions/ws-3'), { syncUntil: Timestamp.fromMillis(Date.now() + DAY) });
    });
    await assertSucceeds(setDoc(doc(pc('ws-3'), 'workspaces/ws-3'), { changeSeq: 1 }));
  });
});

describe('workspace (b): status', () => {
  it('proofState waiting allowed after syncUntil has passed', async () => {
    await assertSucceeds(updateDoc(doc(pc('ws-2'), 'workspaces/ws-2'), {
      proofState: 'waiting', proofAt: serverTimestamp(),
    }));
  });

  it('pcCloudOn false allowed after syncUntil has passed', async () => {
    await assertSucceeds(updateDoc(doc(pc('ws-2'), 'workspaces/ws-2'), { pcCloudOn: false }));
  });

  it('proofState with an unknown value refused', async () => {
    await assertFails(updateDoc(doc(pc(), 'workspaces/ws-1'), { proofState: 'paid', proofAt: serverTimestamp() }));
  });

  it('proofAt set to another time refused', async () => {
    await assertFails(updateDoc(doc(pc('ws-2'), 'workspaces/ws-2'), {
      proofState: 'waiting', proofAt: Timestamp.fromMillis(Date.now() - DAY),
    }));
  });

  it('(b) cannot touch changeSeq or publishedSeq', async () => {
    await assertFails(updateDoc(doc(pc('ws-2'), 'workspaces/ws-2'), { pcCloudOn: false, changeSeq: 6 }));
    await assertFails(updateDoc(doc(pc('ws-2'), 'workspaces/ws-2'), { pcCloudOn: false, publishedSeq: 5 }));
  });
});

describe('members', () => {
  const revokeSelf = { status: 'revoked', revokedBy: 'phone', revokedAt: serverTimestamp() };

  it('a phone revokes itself with revokedBy phone and revokedAt = request.time', async () => {
    await assertSucceeds(updateDoc(doc(phone('phone-1'), 'workspaces/ws-1/members/phone-1'), revokeSelf));
  });

  it('the self revoke works after sync stopped', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'workspaces/ws-2/members/phone-9'), {
        name: 'A', role: 'ownerPhone', status: 'active', code: '1', pairedAt: Timestamp.now(),
      });
    });
    await assertSucceeds(updateDoc(doc(phone('phone-9'), 'workspaces/ws-2/members/phone-9'), revokeSelf));
  });

  it('a self revoke with another time or another revokedBy is refused', async () => {
    const db = phone('phone-1');
    await assertFails(updateDoc(doc(db, 'workspaces/ws-1/members/phone-1'), {
      status: 'revoked', revokedBy: 'phone', revokedAt: Timestamp.fromMillis(Date.now() - DAY),
    }));
    await assertFails(updateDoc(doc(db, 'workspaces/ws-1/members/phone-1'), {
      status: 'revoked', revokedBy: 'pc', revokedAt: serverTimestamp(),
    }));
  });

  it('a phone cannot revoke another phone', async () => {
    await assertFails(updateDoc(doc(phone('phone-1'), 'workspaces/ws-1/members/phone-2'), revokeSelf));
  });

  it('cannot set itself active again', async () => {
    await assertFails(updateDoc(doc(phone('phone-3'), 'workspaces/ws-1/members/phone-3'), { status: 'active' }));
  });

  it('cannot change its name or role', async () => {
    const db = phone('phone-1');
    await assertFails(updateDoc(doc(db, 'workspaces/ws-1/members/phone-1'), { ...revokeSelf, name: 'Other' }));
    await assertFails(updateDoc(doc(db, 'workspaces/ws-1/members/phone-1'), { ...revokeSelf, role: 'authority' }));
    await assertFails(updateDoc(doc(db, 'workspaces/ws-1/members/phone-1'), { name: 'Other' }));
  });

  it("the PC's revoke still works", async () => {
    await assertSucceeds(updateDoc(doc(pc(), 'workspaces/ws-1/members/phone-2'), { status: 'revoked' }));
  });
});

// Owner, 2026-12-08: a phone sends its hashed id, so the PC's Allow can
// revoke the same phone's old entry after an uninstall (no double entry).
describe('pairing with phoneId', () => {
  const ask = (extra = {}) => ({
    status: 'requested', phoneUid: 'phone-new', phoneName: 'SM-A175F', requestedAt: serverTimestamp(), ...extra,
  });
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'pairings/654321'), {
        ws: 'ws-1', showroom: 'Parity Motors', status: 'waiting', createdAt: Timestamp.now(),
      });
    });
  });

  it('a phone asks with its phoneId', async () => {
    await assertSucceeds(updateDoc(doc(phone('phone-new'), 'pairings/654321'), ask({ phoneId: 'a'.repeat(32) })));
  });

  it('a phone still asks without a phoneId (older app)', async () => {
    await assertSucceeds(updateDoc(doc(phone('phone-new'), 'pairings/654321'), ask()));
  });

  it('a phoneId that is not a short string is refused', async () => {
    await assertFails(updateDoc(doc(phone('phone-new'), 'pairings/654321'), ask({ phoneId: 12 })));
    await assertFails(updateDoc(doc(phone('phone-new'), 'pairings/654321'), ask({ phoneId: 'a'.repeat(65) })));
  });

  describe('Allow', () => {
    beforeEach(async () => {
      await updateDoc(doc(phone('phone-new'), 'pairings/654321'), ask({ phoneId: 'abc' }));
    });
    const member = (extra = {}) => ({
      name: 'SM-A175F', role: 'ownerPhone', status: 'active', code: '654321', pairedAt: serverTimestamp(), ...extra,
    });

    it('the PC adds the member with the phoneId the phone sent', async () => {
      await assertSucceeds(setDoc(doc(pc(), 'workspaces/ws-1/members/phone-new'), member({ phoneId: 'abc' })));
    });

    it('a phoneId other than the one the phone sent is refused', async () => {
      await assertFails(setDoc(doc(pc(), 'workspaces/ws-1/members/phone-new'), member({ phoneId: 'zzz' })));
    });

    it('the PC can still add the member without a phoneId', async () => {
      await assertSucceeds(setDoc(doc(pc(), 'workspaces/ws-1/members/phone-new'), member()));
    });
  });
});

describe('private review pairing', () => {
  const review = 'ws-dp39d1e581';
  const showroom = 'Showroom Pulse Review Motors';
  const coordinator = () => env.authenticatedContext('review-coordinator', {
    reviewCoordinator: true,
  }).firestore();
  const issueCode = (db, code, ws = review) => {
    const batch = writeBatch(db);
    batch.set(doc(db, `pairings/${code}`), {
      ws, showroom, status: 'waiting', createdAt: serverTimestamp(), reviewPairing: true,
    });
    batch.set(doc(db, 'review_access/pairing'), { code, issuedAt: serverTimestamp() });
    return batch.commit();
  };
  const requestPhone = (uid, code) => updateDoc(doc(phone(uid), `pairings/${code}`), {
    status: 'requested', phoneUid: uid, phoneName: 'Test phone', requestedAt: serverTimestamp(),
  });
  const approvePhone = (db, code, uid, ws = review) => {
    const batch = writeBatch(db);
    batch.set(doc(db, `workspaces/${ws}/members/${uid}`), {
      name: 'App reviewer', role: 'ownerPhone', status: 'active', code, pairedAt: serverTimestamp(),
    });
    batch.update(doc(db, `pairings/${code}`), { status: 'paired' });
    return batch.commit();
  };

  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, `subscriptions/${review}`), { syncUntil: Timestamp.fromMillis(Date.now() + DAY) });
      await setDoc(doc(db, `workspaces/${review}`), { changeSeq: 1, publishedSeq: 1 });
      await setDoc(doc(db, `workspaces/${review}/records/settings_test`), { seq: 1, type: 'settings' });
    });
  });

  it('approves two separate anonymous phones using fresh codes; each can read only the review showroom', async () => {
    const db = coordinator();
    for (const [uid, code] of [['review-phone-a', '918342'], ['review-phone-b', '918343']]) {
      await assertSucceeds(issueCode(db, code));
      await assertFails(getDoc(doc(phone(uid), `workspaces/${review}/records/settings_test`)));
      await assertSucceeds(requestPhone(uid, code));
      await assertSucceeds(getDoc(doc(db, `pairings/${code}`)));
      await assertSucceeds(approvePhone(db, code, uid));
      await assertSucceeds(getDoc(doc(phone(uid), `pairings/${code}`)));
      await assertSucceeds(getDoc(doc(phone(uid), `workspaces/${review}/records/settings_test`)));
      await assertFails(setDoc(doc(phone(uid), `workspaces/${review}/records/settings_test`), { seq: 2 }));
      await assertFails(getDoc(doc(phone(uid), 'workspaces/ws-1')));
      await env.withSecurityRulesDisabled(async (ctx) => {
        await updateDoc(doc(ctx.firestore(), 'review_access/pairing'), {
          issuedAt: Timestamp.fromMillis(Date.now() - 31_000),
        });
      });
    }
  });

  it('blocks ordinary clients, unrequested phones, rapid issuance and access to owner records', async () => {
    const db = coordinator();
    await assertFails(issueCode(phone('stranger'), '918340'));
    await assertFails(issueCode(db, '918340', 'ws-1'));
    await assertSucceeds(issueCode(db, '918340'));
    await assertFails(issueCode(db, '918341'));
    await assertFails(approvePhone(db, '918340', 'unrequested'));
    await assertSucceeds(requestPhone('expected-phone', '918340'));
    await assertFails(approvePhone(db, '918340', 'unrequested'));
    await assertFails(approvePhone(db, '918340', 'expected-phone', 'ws-1'));
    await assertFails(getDoc(doc(db, `workspaces/${review}/records/settings_test`)));
    await assertFails(getDoc(doc(db, 'workspaces/ws-1')));
    await assertFails(setDoc(doc(db, `workspaces/${review}/records/settings_test`), { seq: 2 }));
  });

  it('refuses expired codes and ends issuance with the review subscription', async () => {
    const db = coordinator();
    await assertSucceeds(issueCode(db, '918346'));
    await assertSucceeds(requestPhone('waiting-phone', '918346'));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), 'pairings/918346'), {
        createdAt: Timestamp.fromMillis(Date.now() - 11 * 60_000),
      });
    });
    await assertFails(approvePhone(db, '918346', 'waiting-phone'));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), 'review_access/pairing'), {
        issuedAt: Timestamp.fromMillis(Date.now() - 31_000),
      });
      await updateDoc(doc(ctx.firestore(), `subscriptions/${review}`), {
        syncUntil: Timestamp.fromMillis(Date.now() - 60_000),
      });
    });
    await assertFails(issueCode(db, '918347'));
  });
});
