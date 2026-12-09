"use strict";

// Monitored public support email for Showroom Pulse.
const supportEmail = "moazzamsamoo819@gmail.com";

const validEmail = /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(supportEmail);

function buildDeletionBody(showroomName, cloudEmail, extraNotes) {
  const showroom = (showroomName || "").trim();
  const email = (cloudEmail || "").trim();
  const notes = (extraNotes || "").trim();
  const lines = [
    `Showroom name: ${showroom}`,
    `Registered Cloud email: ${email}`,
  ];
  if (notes) {
    lines.push(`Additional notes: ${notes}`);
  }
  lines.push(
    "",
    "I request permanent deletion of my Showroom Pulse Cloud account and its online showroom copy."
  );
  return lines.join("\n");
}

function buildMailto(subject, body) {
  const address = encodeURIComponent(supportEmail).replace("%40", "@");
  return `mailto:${address}?subject=${encodeURIComponent(subject)}` +
    (body ? `&body=${encodeURIComponent(body)}` : "");
}

async function copyText(text) {
  if (navigator.clipboard && window.isSecureContext) {
    try {
      await navigator.clipboard.writeText(text);
      return true;
    } catch (_) {
      // Fallback below
    }
  }
  try {
    const area = document.createElement("textarea");
    area.value = text;
    area.setAttribute("readonly", "");
    area.style.position = "fixed";
    area.style.left = "-9999px";
    document.body.appendChild(area);
    area.select();
    const ok = document.execCommand("copy");
    document.body.removeChild(area);
    return ok;
  } catch (_) {
    return false;
  }
}

function showFeedback(el, message) {
  if (!el) return;
  el.textContent = message;
  el.hidden = false;
}

if (validEmail) {
  const messages = {
    privacy: { subject: "Showroom Pulse privacy inquiry" },
    support: { subject: "Showroom Pulse support inquiry" },
    deletion: {
      subject: "Showroom Pulse Cloud account deletion request",
      body: buildDeletionBody("", "", ""),
    },
  };

  for (const link of document.querySelectorAll("[data-policy-contact]")) {
    const kind = link.dataset.policyContact;
    const cfg = messages[kind] || messages.support;
    link.href = buildMailto(cfg.subject, cfg.body);
    link.hidden = false;
    const container = link.closest("section") || document;
    const status = container.querySelector("[data-contact-status]");
    if (status) {
      status.textContent = `Support email: ${supportEmail}`;
    }
  }

  for (const btn of document.querySelectorAll("[data-copy-email]")) {
    btn.hidden = false;
    btn.addEventListener("click", async () => {
      const container = btn.closest("section") || document;
      const feedback = container.querySelector("[data-copy-feedback]");
      const ok = await copyText(supportEmail);
      showFeedback(
        feedback,
        ok
          ? `Copied email: ${supportEmail}`
          : `Email address: ${supportEmail}`
      );
    });
  }

  const form = document.querySelector("[data-deletion-form]");
  if (form) {
    // Request fields stay in this page until the owner opens or copies the draft.
    form.addEventListener("submit", (event) => event.preventDefault());
    const showroomInput = form.querySelector("[name='showroomName']");
    const emailInput = form.querySelector("[name='cloudEmail']");
    const notesInput = form.querySelector("[name='extraNotes']");
    const deletionLink = document.querySelector("[data-policy-contact='deletion']");
    const copyRequestBtn = document.querySelector("[data-copy-deletion]");
    const feedback = form.closest("section").querySelector("[data-copy-feedback]");

    const currentBody = () =>
      buildDeletionBody(
        showroomInput ? showroomInput.value : "",
        emailInput ? emailInput.value : "",
        notesInput ? notesInput.value : ""
      );

    const syncDeletionMailto = () => {
      if (deletionLink) {
        deletionLink.href = buildMailto(messages.deletion.subject, currentBody());
      }
    };

    for (const input of [showroomInput, emailInput, notesInput]) {
      if (input) input.addEventListener("input", syncDeletionMailto);
    }
    syncDeletionMailto();

    if (copyRequestBtn) {
      copyRequestBtn.hidden = false;
      copyRequestBtn.addEventListener("click", async () => {
        const draft = `To: ${supportEmail}\nSubject: ${messages.deletion.subject}\n\n${currentBody()}`;
        const ok = await copyText(draft);
        showFeedback(
          feedback,
          ok
            ? "Request email text copied. Paste it into an email from your registered Cloud address."
            : `Please email ${supportEmail} with subject "${messages.deletion.subject}".`
        );
      });
    }
  }
}
