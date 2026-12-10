// Helpers shared by the Kuyy/Reclub functions. Not a route: it exports no request handler.

export const UA = 'Mozilla/5.0 (compatible; 10nis/1.0; +https://10nis.win)';
export const json = (body, status = 200) => new Response(JSON.stringify(body), {
  status, headers: {'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store'}
});
export const isHost = (host, domain) => host === domain || host.endsWith('.' + domain);

// ---------- levels (app scale 1–10) ----------
// Kuyy activities only say the level in the title, in English or Indonesian, often abbreviated
// ("UPPER BEG - LOWER INTER"). Most specific patterns first; each match is blanked so "upper beginner"
// is not also counted as "beginner".
const TITLE_LEVELS = [
  [/\bupper\s*beg(inner)?s?\b/g, 4, 5.5],
  [/\b(low|lower)\s*inter(mediate)?s?\b/g, 5, 6.5],
  [/\bupper\s*inter(mediate)?s?\b/g, 7, 8.5],
  [/\binter(mediate)?s?\b|\bmenengah\b/g, 6, 8],
  [/\bnewbies?\b|\bpemula banget\b/g, 1, 2],
  [/\bbeg(inner)?s?\b|\bpemula\b/g, 2, 4],
  [/\badv(anced?)?\b|\bmahir\b|\blanjutan\b/g, 8, 10],
  [/\bpro\b/g, 9, 10],
];
export function levelFromTitle(title) {
  let t = String(title || '').toLowerCase();
  const up = /(&|\band\b|\+)\s*up\b|\bke atas\b/.test(t);
  let lo = Infinity, hi = -Infinity;
  for (const [re, a, b] of TITLE_LEVELS) {
    if (!re.test(t)) { re.lastIndex = 0; continue; }
    re.lastIndex = 0;
    t = t.replace(re, ' ');
    lo = Math.min(lo, a); hi = Math.max(hi, b);
  }
  if (lo === Infinity) return null;
  return {min: lo, max: up ? 10 : hi};
}
// Reclub's tennis levels: 1 Newbie (NTRP 2.5), 2 Beginner (3.0), 3 Intermediate (3.5),
// 4 Upper Intermediate (4.0), 5 Advanced (4.5), 6 Expert (5.0). Each maps to a band on the app's 1–10 scale.
const RECLUB_BANDS = {1: [1, 2.5], 2: [2.5, 5.5], 3: [5.5, 7], 4: [7, 8.5], 5: [8, 9.5], 6: [9.5, 10]};
export function reclubRange(min, max) {
  const lo = RECLUB_BANDS[Math.round(min ?? max)], hi = RECLUB_BANDS[Math.round(max ?? min)];
  return lo && hi ? {min: lo[0], max: hi[1]} : null;
}

// ---------- activity dedupe key ----------
// The same session is often listed on both Kuyy and Reclub. date|hour (WIB) plus the first two
// meaningful words of the venue is enough to match them without fuzzy logic.
const VENUE_STOP = new Set(['court', 'courts', 'tennis', 'indoor', 'outdoor', 'lapangan', 'lap', 'the', 'club',
  'arena', 'sport', 'sports', 'center', 'centre', 'private', 'hall', 'stadium', 'stadion', 'gor']);
export function activityKey(startMs, venue) {
  if (!startMs || isNaN(startMs)) return null;
  const wib = new Date(startMs + 7 * 3600e3).toISOString(); // Asia/Jakarta is UTC+7, no DST
  const token = String(venue || '').toLowerCase().replace(/[^a-z0-9\s]/g, ' ').split(/\s+/)
    .filter(w => w && !VENUE_STOP.has(w)).slice(0, 2).join('-') || 'unknown';
  return `${wib.slice(0, 10)}|${wib.slice(11, 13)}|${token}`;
}
export const wibDate = startMs => startMs && !isNaN(startMs) ? new Date(startMs + 7 * 3600e3).toISOString().slice(0, 10) : null;

// ---------- coaching or mabar? ----------
// Guesses what kind of activity a Kuyy/Reclub link is, so "Mulai main" can open the right form. Each distinct
// word counts once: 3 points in the title, 2 in the host's tags, 1 in the description. Reclub's sport format 2
// was set on 9 of 10 sampled coaching classes and on none of 11 mabar sessions, and only mabar sessions had a
// match setup, so those count 5. A lead of 3 or more is "sure"; anything closer, the app asks.
const COACH_WORDS = /\b(coach(es|ing)?|pelatih|kelas|class(es)?|les|lessons?|clinic|klinik|drill(s|ing)?|training|teknik|private|asisten|assistant|privat)\b/g;
const MABAR_WORDS = /\b(mabar|main bareng|games?|sparring|fun match|match(es)?|open play|round robin|americano|turnamen|tournament|fun play|doubles?)\b/g;
const COACH_TAG = /coach|kelas|class|lesson|clinic|drill|latihan/, MABAR_TAG = /mabar|game|match|sparring/;
const distinct = (text, re) => new Set((String(text || '').toLowerCase().match(re) || []).map(w => w.slice(0, 5))).size;
export function guessKind({title, notes, tags, reclubFormat, matchSetup}) {
  let coach = 3 * distinct(title, COACH_WORDS) + Math.min(4, distinct(notes, COACH_WORDS));
  let mabar = 3 * distinct(title, MABAR_WORDS) + Math.min(4, distinct(notes, MABAR_WORDS));
  for (const t of tags || []) {
    const s = String(t).toLowerCase();
    if (COACH_TAG.test(s)) coach += 2; else if (MABAR_TAG.test(s)) mabar += 2;
  }
  if (reclubFormat === 2) coach += 5;
  else if (reclubFormat === 1 || reclubFormat === 4) mabar += 1;
  if (matchSetup) mabar += 5;
  if (!coach && !mabar) return null;
  return {kind: coach >= mabar ? 'coaching' : 'mabar', sure: Math.abs(coach - mabar) >= 3, coach, mabar};
}
