import { loadAndroid } from './data-source.js';
import { getAndroidLineText, renderShell } from './shell.js';

renderShell();

const note = document.getElementById('guide-android-note');
if (note) {
  loadAndroid().then(({ status }) => {
    note.textContent = getAndroidLineText(status);
  });
}

const tabs = Array.from(document.querySelectorAll('.sp-guide-tab'));
function syncActiveTab() {
  const hash = window.location.hash || '#install-windows';
  tabs.forEach((t) => {
    t.classList.toggle('is-active', t.getAttribute('href') === hash);
  });
}
tabs.forEach((t) => {
  t.addEventListener('click', () => {
    tabs.forEach((other) => other.classList.toggle('is-active', other === t));
  });
});
window.addEventListener('hashchange', syncActiveTab);
syncActiveTab();
