import { getAndroidStatus } from './fixtures.js';
import { getAndroidLineText, renderShell } from './shell.js';

renderShell();

const note = document.getElementById('guide-android-note');
if (note) {
  note.textContent = getAndroidLineText(getAndroidStatus());
}
