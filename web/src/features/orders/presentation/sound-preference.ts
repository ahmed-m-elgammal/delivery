/**
 * The vendor's sound choice, remembered across reloads and tabs. The ring is
 * only useful if it is still on tomorrow morning, so the toggle writes here on
 * every change. Storage can be unavailable (a browser with site data off), and
 * then the choice simply lasts this session.
 */
const SOUND_KEY = 'marketak.vendor.sound';

export function readSoundPreference(): boolean {
  try {
    return window.localStorage.getItem(SOUND_KEY) === 'on';
  } catch {
    return false;
  }
}

export function writeSoundPreference(enabled: boolean): void {
  try {
    window.localStorage.setItem(SOUND_KEY, enabled ? 'on' : 'off');
  } catch {
    // the ring still works this session; only the memory of it is lost
  }
}
