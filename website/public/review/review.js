"use strict";

const invite = location.hash.slice(1);
const project = "showroom-management-syst-6a941";
const workspace = "ws-dp39d1e581";
const showroom = "Showroom Pulse Review Motors";
const email = "showroom-pulse-review-coordinator@example.com";
const issue = document.querySelector("#get-code");
const approve = document.querySelector("#approve");
const status = document.querySelector("#status");
const result = document.querySelector("#result");
const codeOutput = document.querySelector("#code");
const savedCodeKey = "showroom-pulse-review-code";

let code = "";
let authConfig;

async function readJson(response) {
  const data = await response.json();
  if (!response.ok) throw new Error(data.error?.status || data.error?.message || "unavailable");
  return data;
}

async function signIn() {
  authConfig ||= await readJson(await fetch("/__/firebase/init.json", { cache: "no-store" }));
  if (authConfig.projectId !== project || !authConfig.apiKey) throw new Error("unavailable");
  const url = new URL("https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword");
  url.searchParams.set("key", authConfig.apiKey);
  const data = await readJson(await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email, password: invite, returnSecureToken: true })
  }));
  return data.idToken;
}

function firestore(token) {
  const root = `projects/${project}/databases/(default)/documents`;
  const base = `https://firestore.googleapis.com/v1/${root}`;
  return {
    name: (path) => `${root}/${path}`,
    get: async (path) => readJson(await fetch(`${base}/${path}`, {
      cache: "no-store",
      headers: { Authorization: `Bearer ${token}` }
    })),
    commit: async (writes) => readJson(await fetch(`${base}:commit`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
      body: JSON.stringify({ writes })
    }))
  };
}

function markCode(value) {
  code = value;
  codeOutput.textContent = value;
  result.hidden = !value;
  approve.disabled = !value;
  try { sessionStorage.setItem(savedCodeKey, value); } catch { /* Code remains in memory. */ }
}

function writeTime(fieldPath) {
  return { fieldPath, setToServerValue: "REQUEST_TIME" };
}

function randomCode() {
  // Rejection sampling keeps all one million codes equally likely.
  const number = new Uint32Array(1);
  const bound = 4_294_000_000;
  do { crypto.getRandomValues(number); } while (number[0] >= bound);
  return String(number[0] % 1_000_000).padStart(6, "0");
}

if (/^[0-9a-f]{64}$/.test(invite)) {
  issue.disabled = false;
  status.textContent = "Get a new code each time you pair a fresh install.";
  try {
    const saved = sessionStorage.getItem(savedCodeKey);
    if (/^[0-9]{6}$/.test(saved || "")) markCode(saved);
  } catch { /* The page still works without session storage. */ }
}

issue.addEventListener("click", async () => {
  issue.disabled = true;
  approve.disabled = true;
  status.textContent = "Getting a pairing code…";
  try {
    const db = firestore(await signIn());
    const nextCode = randomCode();
    await db.commit([
      {
        update: {
          name: db.name(`pairings/${nextCode}`),
          fields: {
            ws: { stringValue: workspace },
            showroom: { stringValue: showroom },
            status: { stringValue: "waiting" },
            reviewPairing: { booleanValue: true }
          }
        },
        currentDocument: { exists: false },
        updateTransforms: [writeTime("createdAt")]
      },
      {
        update: {
          name: db.name("review_access/pairing"),
          fields: { code: { stringValue: nextCode } }
        },
        updateTransforms: [writeTime("issuedAt")]
      }
    ]);
    markCode(nextCode);
    status.textContent = "Enter this code in the app, then return here to approve the phone.";
  } catch (error) {
    status.textContent = error.message === "PERMISSION_DENIED"
      ? "Please wait 30 seconds before requesting another code. If this continues, the review access may be inactive."
      : "Could not get a code. Use the current invitation and try again.";
  } finally {
    issue.disabled = false;
    approve.disabled = !code;
  }
});

approve.addEventListener("click", async () => {
  issue.disabled = true;
  approve.disabled = true;
  status.textContent = "Checking the phone request…";
  try {
    const db = firestore(await signIn());
    const path = `pairings/${code}`;
    const request = await db.get(path);
    const fields = request.fields;
    const state = fields.status.stringValue;
    if (state === "waiting") {
      status.textContent = "Enter the code in the app first. Then return here and select Approve test phone.";
      return;
    }
    if (state === "requested") {
      const phoneUid = fields.phoneUid?.stringValue;
      if (!/^[A-Za-z0-9_-]{1,128}$/.test(phoneUid || "")) throw new Error("invalid-request");
      await db.commit([
        {
          update: {
            name: db.name(`workspaces/${workspace}/members/${phoneUid}`),
            fields: {
              name: { stringValue: "App reviewer" },
              status: { stringValue: "active" },
              role: { stringValue: "ownerPhone" },
              code: { stringValue: code }
            }
          },
          currentDocument: { exists: false },
          updateTransforms: [writeTime("pairedAt")]
        },
        {
          update: { name: request.name, fields: { status: { stringValue: "paired" } } },
          updateMask: { fieldPaths: ["status"] },
          currentDocument: { updateTime: request.updateTime }
        }
      ]);
    } else if (state !== "paired") {
      throw new Error("invalid-request");
    }
    status.textContent = "Phone approved. Return to Showroom Pulse and select Check status if needed.";
  } catch (error) {
    status.textContent = error.message === "PERMISSION_DENIED" || error.message === "NOT_FOUND"
      ? "This request can no longer be approved. Get a new code and try again."
      : "Could not approve the phone. Wait a moment and try again.";
  } finally {
    issue.disabled = false;
    approve.disabled = !code;
  }
});

document.querySelector("#copy").addEventListener("click", async () => {
  try {
    await navigator.clipboard.writeText(code);
    status.textContent = "Pairing code copied.";
  } catch {
    status.textContent = "Enter the displayed pairing code in the app.";
  }
});
