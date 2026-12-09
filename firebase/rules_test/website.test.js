// Tests the website and Website Admin rules (plan docs/plans/website-admin-windows-updates.md
// §4, §9, §12.3, §12.5; Phase 3.1). Runs on the emulator with rules.test.js (npm test).
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, Timestamp,
} = require('firebase/firestore');

let env;

const visitor = () => env.unauthenticatedContext().firestore();
const anon = (uid = 'anon-1') =>
  env.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } }).firestore();
const publisher = (uid = 'dev-1') =>
  env.authenticatedContext(uid, { websitePublisher: true, email_verified: true }).firestore();
const editor = (uid = 'ed-1') =>
  env.authenticatedContext(uid, { websiteEditor: true, email_verified: true }).firestore();
const owner = () =>
  env.authenticatedContext('owner-ws-1', {
    ws: 'ws-1', role: 'authority', branch: 'branch-main', email_verified: true,
  }).firestore();

const PC = '4C4C4544-0042-3510-8050-B4C04F4E4B32';
const ARTIFACT = {
  version: '1.0.7', build: 7, arch: 'x64', url: 'https://github.com/example/releases/download/v1.0.7/ShowroomPulse_Setup_1.0.7.exe',
  sizeBytes: 29000000, sha256: 'a'.repeat(64), manifest: 'm', signature: 's', minSupportedBuild: 1,
};

function release(extra = {}) {
  return {
    ...ARTIFACT, status: 'published', title: 'Showroom Pulse 1.0.7', summary: 'Fixes',
    notes: { whatsNew: ['x'], fixes: [], beforeUpdating: [] }, releasedAt: serverTimestamp(), auditId: 'ev-1', ...extra,
  };
}
function audit(actor, target, action = 'release.publish', extra = {}) {
  return { actor, at: serverTimestamp(), action, target, ...extra };
}

// Hooks stay inside this describe so they never run for rules.test.js.
describe('website rules', () => {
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
      await setDoc(doc(db, 'windows_release_artifacts/r-107'), { ...ARTIFACT, verified: true });
      await setDoc(doc(db, 'windows_release_artifacts/r-bad'), { ...ARTIFACT, version: '1.0.8', verified: false });
      await setDoc(doc(db, 'windows_releases/r-106'), {
        ...ARTIFACT, version: '1.0.6', status: 'published', auditId: 'old',
      });
      await setDoc(doc(db, 'windows_release_channels/stable-x64'), {
        activeReleaseId: 'r-106', revision: 3, auditId: 'old',
      });
      await setDoc(doc(db, 'site_public/home'), { headline: 'Your showroom, in one place.', auditId: 'old' });
    });
  });

  function contactRequest(uid, extra = {}) {
    return {
      uid, topic: 'help', name: 'Ali', showroom: 'Ali Motors', phone: '923001234567',
      message: 'Setup does not open', status: 'new', createdAt: serverTimestamp(), ...extra,
    };
  }
  function licenseRequest(uid, extra = {}) {
    return {
      uid, kind: 'trial', pcId: PC, pcSource: 'app', name: 'Ali', showroom: 'Ali Motors', phone: '923001234567',
      status: 'pending', createdAt: serverTimestamp(), ...extra,
    };
  }

  describe('website: public reads', () => {
    it('anyone reads the release channel, releases, site pages, plans and billing config', async () => {
      await assertSucceeds(getDoc(doc(visitor(), 'windows_release_channels/stable-x64')));
      await assertSucceeds(getDoc(doc(visitor(), 'windows_releases/r-106')));
      await assertSucceeds(getDoc(doc(visitor(), 'site_public/home')));
      await assertSucceeds(getDoc(doc(visitor(), 'billing/config')));
    });

    it('drafts, artifacts, audit and requests are not public', async () => {
      await assertFails(getDoc(doc(visitor(), 'windows_release_drafts/r-107')));
      await assertFails(getDoc(doc(visitor(), 'windows_release_artifacts/r-107')));
      await assertFails(getDoc(doc(visitor(), 'site_drafts/home')));
      await assertFails(getDoc(doc(visitor(), 'site_publish_audit/old')));
      await assertFails(getDoc(doc(anon(), 'site_drafts/home')));
    });

    it('a showroom owner has no website rights', async () => {
      await assertFails(getDoc(doc(owner(), 'site_drafts/home')));
      await assertFails(setDoc(doc(owner(), 'site_public/home'), { headline: 'x' }));
    });
  });

  describe('website admin: drafts', () => {
    it('editor and publisher read and write drafts', async () => {
      await assertSucceeds(setDoc(doc(editor(), 'site_drafts/home'), {
        fields: { headline: 'New' }, updatedBy: 'ed-1', updatedAt: serverTimestamp(), revision: 1,
      }));
      await assertSucceeds(getDoc(doc(publisher(), 'site_drafts/home')));
      await assertSucceeds(setDoc(doc(publisher(), 'windows_release_drafts/r-107'), {
        title: 'Showroom Pulse 1.0.7', artifactId: 'r-107', updatedBy: 'dev-1', updatedAt: serverTimestamp(), revision: 1,
      }));
    });

    it('a draft must name its real author and the server time', async () => {
      await assertFails(setDoc(doc(editor(), 'site_drafts/home'), {
        fields: {}, updatedBy: 'someone-else', updatedAt: serverTimestamp(), revision: 1,
      }));
      await assertFails(setDoc(doc(editor(), 'site_drafts/home'), {
        fields: {}, updatedBy: 'ed-1', updatedAt: Timestamp.fromMillis(0), revision: 1,
      }));
    });

    it('editor and publisher read verified artifacts; nobody writes them from the browser', async () => {
      await assertSucceeds(getDoc(doc(editor(), 'windows_release_artifacts/r-107')));
      await assertFails(setDoc(doc(publisher(), 'windows_release_artifacts/r-109'), { ...ARTIFACT, verified: true }));
    });
  });

  describe('website admin: publish a release', () => {
    function publishBatch(db, uid, { releaseId = 'r-107', rel = release(), revision = 4, auditDoc } = {}) {
      const b = writeBatch(db);
      b.set(doc(db, `windows_releases/${releaseId}`), rel);
      b.update(doc(db, 'windows_release_channels/stable-x64'), {
        activeReleaseId: releaseId, revision, publishedAt: serverTimestamp(), auditId: 'ev-1',
      });
      b.set(doc(db, 'site_publish_audit/ev-1'), auditDoc || audit(uid, releaseId));
      return b.commit();
    }

    it('publisher publishes release + channel + audit in one batch', async () => {
      await assertSucceeds(publishBatch(publisher(), 'dev-1'));
    });

    it('editor cannot publish', async () => {
      await assertFails(publishBatch(editor(), 'ed-1'));
    });

    it('channel revision must go up by exactly one', async () => {
      await assertFails(publishBatch(publisher(), 'dev-1', { revision: 3 }));
      await assertFails(publishBatch(publisher(), 'dev-1', { revision: 6 }));
    });

    it('release fields must match the verified artifact', async () => {
      await assertFails(publishBatch(publisher(), 'dev-1', { rel: release({ sha256: 'b'.repeat(64) }) }));
      await assertFails(publishBatch(publisher(), 'dev-1', { rel: release({ url: 'https://evil.example/setup.exe' }) }));
    });

    it('an unverified artifact cannot be published', async () => {
      await assertFails(publishBatch(publisher(), 'dev-1', {
        releaseId: 'r-bad', rel: release({ version: '1.0.8' }), auditDoc: audit('dev-1', 'r-bad'),
      }));
    });

    it('publish without its audit record is refused', async () => {
      const db = publisher();
      const b = writeBatch(db);
      b.set(doc(db, 'windows_releases/r-107'), release());
      b.update(doc(db, 'windows_release_channels/stable-x64'), {
        activeReleaseId: 'r-107', revision: 4, publishedAt: serverTimestamp(), auditId: 'ev-1',
      });
      await assertFails(b.commit());
    });

    it('audit must name the publisher and cannot be changed later', async () => {
      await assertFails(publishBatch(publisher(), 'dev-1', { auditDoc: audit('someone-else', 'r-107') }));
      await assertSucceeds(publishBatch(publisher(), 'dev-1'));
      await assertFails(updateDoc(doc(publisher(), 'site_publish_audit/ev-1'), { action: 'nothing' }));
      await assertFails(deleteDoc(doc(publisher(), 'site_publish_audit/ev-1')));
    });

    it('withdraw: release marked withdrawn, channel cleared with a reason', async () => {
      const db = publisher();
      const b = writeBatch(db);
      b.update(doc(db, 'windows_releases/r-106'), { status: 'withdrawn', auditId: 'ev-2' });
      b.update(doc(db, 'windows_release_channels/stable-x64'), {
        activeReleaseId: null, revision: 4, withdrawalReason: 'Setup fails on Windows 10', auditId: 'ev-2',
      });
      b.set(doc(db, 'site_publish_audit/ev-2'), audit('dev-1', 'r-106', 'release.withdraw', { reason: 'Setup fails on Windows 10' }));
      await assertSucceeds(b.commit());
    });

    it('channel cannot point at a withdrawn release', async () => {
      await env.withSecurityRulesDisabled(async (ctx) => {
        await updateDoc(doc(ctx.firestore(), 'windows_releases/r-106'), { status: 'withdrawn' });
      });
      const db = publisher();
      const b = writeBatch(db);
      b.update(doc(db, 'windows_release_channels/stable-x64'), { activeReleaseId: 'r-106', revision: 4, auditId: 'ev-3' });
      b.set(doc(db, 'site_publish_audit/ev-3'), audit('dev-1', 'stable-x64', 'channel.fallback'));
      await assertFails(b.commit());
    });
  });

  describe('website admin: publish a page', () => {
    it('publisher publishes a page with its audit record', async () => {
      const db = publisher();
      const b = writeBatch(db);
      b.set(doc(db, 'site_public/home'), { headline: 'New headline', auditId: 'ev-4' });
      b.set(doc(db, 'site_publish_audit/ev-4'), audit('dev-1', 'home', 'page.publish'));
      await assertSucceeds(b.commit());
    });

    it('page publish without audit, or by an editor, is refused', async () => {
      await assertFails(setDoc(doc(publisher(), 'site_public/home'), { headline: 'x', auditId: 'ev-5' }));
      const db = editor();
      const b = writeBatch(db);
      b.set(doc(db, 'site_public/home'), { headline: 'x', auditId: 'ev-6' });
      b.set(doc(db, 'site_publish_audit/ev-6'), audit('ed-1', 'home', 'page.publish'));
      await assertFails(b.commit());
    });
  });

  describe('contact flow: contact_requests', () => {
    function send(db, uid, id = 'c-1', req = contactRequest(uid), phone = '923001234567') {
      const b = writeBatch(db);
      b.set(doc(db, `contact_requests/${id}`), req);
      b.set(doc(db, `contact_request_locks/${phone}`), { requestId: id, uid });
      return b.commit();
    }

    it('a visitor signed in anonymously sends a request with its lock', async () => {
      await assertSucceeds(send(anon('anon-1'), 'anon-1'));
    });

    it('not signed in, or without the lock, is refused', async () => {
      await assertFails(send(visitor(), 'anon-1'));
      await assertFails(setDoc(doc(anon('anon-1'), 'contact_requests/c-1'), contactRequest('anon-1')));
    });

    it('a second open request for the same WhatsApp number is refused', async () => {
      await assertSucceeds(send(anon('anon-1'), 'anon-1'));
      await assertFails(send(anon('anon-2'), 'anon-2', 'c-2', contactRequest('anon-2')));
    });

    it('bad fields are refused: phone format, extra field, long text, wrong status, honeypot', async () => {
      const u = 'anon-1';
      await assertFails(send(anon(u), u, 'c-1', contactRequest(u, { phone: '03001234567' }), '03001234567'));
      await assertFails(send(anon(u), u, 'c-1', contactRequest(u, { admin: true })));
      await assertFails(send(anon(u), u, 'c-1', contactRequest(u, { message: 'x'.repeat(501) })));
      await assertFails(send(anon(u), u, 'c-1', contactRequest(u, { status: 'closed' })));
      await assertFails(send(anon(u), u, 'c-1', contactRequest(u, { website: 'spam' })));
      await assertFails(send(anon(u), u, 'c-1', contactRequest(u, { topic: 'free money' })));
      await assertFails(send(anon(u), u, 'c-1', contactRequest('anon-9')));
    });

    it('the sender reads its own request; others cannot', async () => {
      await send(anon('anon-1'), 'anon-1');
      await assertSucceeds(getDoc(doc(anon('anon-1'), 'contact_requests/c-1')));
      await assertFails(getDoc(doc(anon('anon-2'), 'contact_requests/c-1')));
      await assertFails(getDoc(doc(anon('anon-2'), 'contact_request_locks/923001234567')));
    });

    it('admin reads, closes the request and frees the number', async () => {
      await send(anon('anon-1'), 'anon-1');
      await assertSucceeds(getDoc(doc(editor(), 'contact_requests/c-1')));
      await assertSucceeds(getDoc(doc(editor(), 'contact_request_locks/923001234567')));
      const db = editor();
      const b = writeBatch(db);
      b.update(doc(db, 'contact_requests/c-1'), { status: 'closed', closedBy: 'ed-1', closedAt: serverTimestamp() });
      b.delete(doc(db, 'contact_request_locks/923001234567'));
      await assertSucceeds(b.commit());
    });

    it('the sender cannot change its request; admin cannot rewrite what was sent', async () => {
      await send(anon('anon-1'), 'anon-1');
      await assertFails(updateDoc(doc(anon('anon-1'), 'contact_requests/c-1'), { status: 'closed' }));
      await assertFails(updateDoc(doc(editor(), 'contact_requests/c-1'), { phone: '923009999999' }));
    });
  });

  describe('contact flow: license_requests (§12.3)', () => {
    function ask(db, uid, id = 'l-1', req = licenseRequest(uid), pcId = PC) {
      const b = writeBatch(db);
      b.set(doc(db, `license_requests/${id}`), req);
      b.set(doc(db, `license_request_locks/${pcId}`), { requestId: id, uid });
      return b.commit();
    }

    it('website (anonymous) sends a trial request for a PC with its lock', async () => {
      await assertSucceeds(ask(anon('anon-1'), 'anon-1'));
    });

    it('one pending request per PC', async () => {
      await assertSucceeds(ask(anon('anon-1'), 'anon-1'));
      await assertFails(ask(anon('anon-2'), 'anon-2', 'l-2', licenseRequest('anon-2')));
    });

    it('bad PC ID, kind or source is refused', async () => {
      const u = 'anon-1';
      await assertFails(ask(anon(u), u, 'l-1', licenseRequest(u, { pcId: 'not-a-pc' }), 'not-a-pc'));
      await assertFails(ask(anon(u), u, 'l-1', licenseRequest(u, { kind: 'free-forever' })));
      await assertFails(ask(anon(u), u, 'l-1', licenseRequest(u, { pcSource: 'admin' })));
      await assertFails(ask(anon(u), u, 'l-1', licenseRequest(u, { status: 'approved' })));
      await assertFails(ask(visitor(), u));
    });

    it('the creator and the Website Admin read it, other visitors do not', async () => {
      await ask(anon('anon-1'), 'anon-1');
      await assertSucceeds(getDoc(doc(anon('anon-1'), 'license_requests/l-1')));
      await assertFails(getDoc(doc(anon('anon-2'), 'license_requests/l-1')));
      await assertSucceeds(getDoc(doc(editor(), 'license_requests/l-1')));
      await assertFails(getDoc(doc(owner(), 'license_requests/l-1')));
    });

    it('the admin only moves status (open, closed) and frees the PC lock; approval stays in the License Manager', async () => {
      await ask(anon('anon-1'), 'anon-1');
      await assertSucceeds(updateDoc(doc(editor(), 'license_requests/l-1'), { status: 'open' }));
      await assertSucceeds(updateDoc(doc(publisher(), 'license_requests/l-1'), { status: 'closed', note: 'called back' }));
      await assertFails(updateDoc(doc(publisher(), 'license_requests/l-1'), { status: 'approved' }));
      await assertFails(updateDoc(doc(publisher(), 'license_requests/l-1'), { pcId: 'E5B8A756-64CE-40C9-9846-745D225D9E8C' }));
      await assertFails(updateDoc(doc(anon('anon-1'), 'license_requests/l-1'), { status: 'closed' }));
      await assertSucceeds(getDoc(doc(editor(), `license_request_locks/${PC}`)));
      await assertSucceeds(deleteDoc(doc(publisher(), `license_request_locks/${PC}`)));
    });

    it('private admin data is closed; visitors never free a lock', async () => {
      await ask(anon('anon-1'), 'anon-1');
      await assertFails(getDoc(doc(anon('anon-1'), 'license_requests/l-1/private/admin')));
      await assertFails(getDoc(doc(publisher(), 'license_requests/l-1/private/admin')));
      await assertFails(deleteDoc(doc(anon('anon-1'), `license_request_locks/${PC}`)));
    });
  });
});

// Authored by: Moazzam Samoo
