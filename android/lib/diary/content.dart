// Fixed diary content, copied from the web app (index.html): praise per tag, coaching per weakness, levels.
// Each text exists in Indonesian and in English; the getters give the one for the chosen language. The keys
// ('servis', 'posisi', …) are stored in the database and are the same in both.
import '../l10n.dart';

/// Praise for what went well, by tag.
Map<String, String> get goodLine => isId ? _goodLineId : _goodLineEn;

const _goodLineId = <String, String>{
  'servis': 'Servis kamu jalan hari ini',
  'return': 'Return kamu bikin lawan susah',
  'forehand': 'Forehand kamu lagi enak',
  'backhand': 'Backhand kamu solid',
  'volley': 'Main di net kamu berani',
  'footwork': 'Kaki kamu rajin gerak',
  'posisi': 'Posisi kamu rapi',
  'error': 'Kamu jarang bikin error',
  'mental': 'Kamu fokus terus',
  'fisik': 'Stamina kamu kuat',
};

const _goodLineEn = <String, String>{
  'servis': 'Your serve worked today',
  'return': 'Your return gave them trouble',
  'forehand': 'Your forehand felt good',
  'backhand': 'Your backhand was solid',
  'volley': 'You were brave at the net',
  'footwork': 'Your feet kept moving',
  'posisi': 'Your positioning was tidy',
  'error': 'You made few errors',
  'mental': 'You stayed focused',
  'fisik': 'Your stamina was strong',
};

typedef _Coach = ({String why, String cue, String drill, String? slug});

/// Simple coaching per weakness: why it happens, a cue to remember, one drill, and the /latihan topic.
Map<String, ({String why, String cue, String drill, String? slug})> get coach => isId ? _coachId : _coachEn;

const _coachId = <String, _Coach>{
  'servis': (
    why: 'Servis kacau seringnya karena lemparan bola, bukan ayunan.',
    cue: 'Lengan lurus, lepas setinggi mata, arah jam 1.',
    drill: '20 lemparan tanpa dipukul. Lemparan jelek? Tangkap dan ulang, itu legal.',
    slug: 'lemparan-servis'
  ),
  'return': (
    why: 'Return gagal biasanya karena ayunan kepanjangan untuk bola yang datang cepat.',
    cue: 'Split step, ayunan pendek kayak blok, ke tengah.',
    drill: 'Minta teman servis pelan, kamu return 20× ke tengah.',
    slug: 'return-servis'
  ),
  'forehand': (
    why: 'Forehand kurang tenaga atau nyasar biasanya karena cuma pakai tangan.',
    cue: 'Putar bahu dulu, ayun dari bawah ke atas.',
    drill: 'Shadow swing 3×10, fokus putaran bahu.',
    slug: 'unit-turn'
  ),
  'backhand': (
    why: 'Backhand lemah biasanya karena tangan kanan kerja sendirian.',
    cue: 'Tangan kiri yang mimpin, kaki menyamping.',
    drill: 'Backhand pakai tangan kiri saja, 20 bola pelan.',
    slug: 'backhand-dua-tangan'
  ),
  'volley': (
    why: 'Volley nyasar biasanya karena raket diayun kayak forehand.',
    cue: 'Raket di depan, dorong pendek, langkah maju.',
    drill: 'Teman lempar pelan, kamu volley 20× tanpa ayunan.',
    slug: 'volley-dasar'
  ),
  'footwork': (
    why: 'Sering telat ke bola biasanya karena telat split step.',
    cue: 'Lompat kecil pas raket lawan kena bola.',
    drill: 'Shadow split step 3×10, lalu geser ke kiri atau kanan.',
    slug: 'split-step'
  ),
  'posisi': (
    why: 'Lapangan kosong biasanya karena habis mukul diam nonton bola.',
    cue: 'Habis mukul, side step balik ke tengah.',
    drill: 'Rally 10 bola, tiap habis mukul sentuh tanda tengah.',
    slug: 'recovery'
  ),
  'error': (
    why: 'Error sendiri sering datang dari memaksa pukulan yang susah.',
    cue: 'Ragu? Crosscourt, ±1 m di atas net.',
    drill: 'Game berikutnya, hitung error kamu. Targetnya lebih sedikit dari hari ini.',
    slug: 'crosscourt'
  ),
  'mental': (
    why: 'Setelah poin jelek, pikiran sering masih nyangkut di poin itu.',
    cue: 'Antar poin: tarik napas, lihat senar, pilih 1 rencana.',
    drill: 'Sebelum tiap poin di game berikutnya, lakukan rutinitas 10 detik itu.',
    slug: null
  ),
  'fisik': (
    why: 'Capek bikin kaki telat, lalu pukulan jadi pakai tangan.',
    cue: 'Minum tiap ganti sisi, tetap langkah kecil.',
    drill: 'Sebelum main: 5 menit pemanasan (lari kecil, side step, ayunan pelan). Tidur cukup sebelum sesi berikutnya.',
    slug: null
  ),
};

const _coachEn = <String, _Coach>{
  'servis': (
    why: 'A messy serve usually comes from the toss, not the swing.',
    cue: "Arm straight, release at eye level, toward 1 o'clock.",
    drill: '20 tosses without hitting. Bad toss? Catch it and go again, that is allowed.',
    slug: 'lemparan-servis'
  ),
  'return': (
    why: 'Returns usually fail because the swing is too long for a fast ball.',
    cue: 'Split step, short swing like a block, to the middle.',
    drill: 'Ask a friend to serve slowly, and return 20× to the middle.',
    slug: 'return-servis'
  ),
  'forehand': (
    why: 'A weak or wild forehand usually means you only use your arm.',
    cue: 'Turn your shoulders first, swing from low to high.',
    drill: 'Shadow swing 3×10, focus on the shoulder turn.',
    slug: 'unit-turn'
  ),
  'backhand': (
    why: 'A weak backhand usually means the right hand works alone.',
    cue: 'The left hand leads, feet sideways.',
    drill: 'Backhand with the left hand only, 20 slow balls.',
    slug: 'backhand-dua-tangan'
  ),
  'volley': (
    why: 'Volleys usually go wild because you swing the racket like a forehand.',
    cue: 'Racket in front, short push, step forward.',
    drill: 'A friend tosses slowly, you volley 20× with no swing.',
    slug: 'volley-dasar'
  ),
  'footwork': (
    why: 'Being late to the ball usually comes from a late split step.',
    cue: "A small hop as your opponent's racket meets the ball.",
    drill: 'Shadow split step 3×10, then move left or right.',
    slug: 'split-step'
  ),
  'posisi': (
    why: 'An open court usually comes from standing still and watching your shot.',
    cue: 'After you hit, side step back to the middle.',
    drill: 'Rally 10 balls, and touch the center mark after every shot.',
    slug: 'recovery'
  ),
  'error': (
    why: 'Unforced errors often come from forcing a difficult shot.',
    cue: 'Not sure? Crosscourt, ±1 m over the net.',
    drill: 'Next game, count your errors. Aim for fewer than today.',
    slug: 'crosscourt'
  ),
  'mental': (
    why: 'After a bad point, your mind often stays stuck on that point.',
    cue: 'Between points: breathe, look at your strings, pick 1 plan.',
    drill: 'Before each point in your next game, do that 10-second routine.',
    slug: null
  ),
  'fisik': (
    why: 'When you are tired your feet are late, and then you hit with just your arm.',
    cue: 'Drink at every changeover, keep taking small steps.',
    drill: 'Before you play: a 5-minute warm-up (light jog, side steps, slow swings). Sleep well before your next session.',
    slug: null
  ),
};

/// Self-rating levels 1–10: the band's name and what a player at that level can do.
Map<int, (String, String)> get levels => isId ? _levelsId : _levelsEn;

const _levelsId = <int, (String, String)>{
  1: ('Pemula', 'Baru kenal tenis. Belajar grip dan cara kena bola.'),
  2: ('Pemula', 'Bisa rally pelan beberapa pukulan. Servis masih belajar.'),
  3: ('Pemula', 'Rally 4–6 pukulan santai. Servis pelan kebanyakan masuk.'),
  4: ('Pemula atas', 'Forehand stabil, backhand belum. Tahu posisi main ganda.'),
  5: ('Pemula atas', 'Konsisten di tempo sedang, mulai bisa mengarahkan bola. Bisa volley.'),
  6: ('Menengah bawah', 'Rally dengan arah dan kedalaman. Servis bisa diandalkan.'),
  7: ('Menengah', 'Pakai spin dan tenaga, bisa menggerakkan lawan, jarang kebobol servis.'),
  8: ('Mahir', 'Kuat di dua sisi, menyerang bola pendek, solid di net.'),
  9: ('Mahir', 'Pemain turnamen. Servis bervariasi, jarang error di bawah tekanan.'),
  10: ('Mahir', 'Level kompetisi tinggi, sekitar NTRP 5.0 ke atas.'),
};

const _levelsEn = <int, (String, String)>{
  1: ('Beginner', 'New to tennis. Learning the grip and how to meet the ball.'),
  2: ('Beginner', 'Can rally slowly for a few shots. Still learning to serve.'),
  3: ('Beginner', 'Relaxed rallies of 4–6 shots. Slow serves mostly go in.'),
  4: ('Upper beginner', 'Steady forehand, backhand not yet. Knows where to stand in doubles.'),
  5: ('Upper beginner', 'Consistent at medium pace, starting to direct the ball. Can volley.'),
  6: ('Lower intermediate', 'Rallies with direction and depth. A serve you can rely on.'),
  7: ('Intermediate', 'Uses spin and power, can move the opponent, rarely broken on serve.'),
  8: ('Advanced', 'Strong on both sides, attacks short balls, solid at the net.'),
  9: ('Advanced', 'Tournament player. Varied serves, few errors under pressure.'),
  10: ('Advanced', 'High competition level, around NTRP 5.0 and up.'),
};

/// The colour band (1–6) of a level score.
int levelBand(num score) => score < 2.5 ? 1 : score < 4 ? 2 : score < 5.5 ? 3 : score < 6.5 ? 4 : score < 8 ? 5 : 6;

List<String> get winToast => isId ? _winToastId : _winToastEn;
List<String> get lossToast => isId ? _lossToastId : _lossToastEn;
List<String> get drawToast => isId ? _drawToastId : _drawToastEn;

const _winToastId = ['Mantap! 🔥', 'Game kamu! 💪', 'Keren, lanjut! 🎾', 'Gas terus! 🚀'];
const _winToastEn = ['Nice! 🔥', 'Your game! 💪', 'Great, keep going! 🎾', 'Keep it up! 🚀'];
const _drawToastId = ['Imbang! 🤝', 'Sama kuat! ⚖️', 'Seri, lanjut game berikutnya! 🎾'];
const _drawToastEn = ['A draw! 🤝', 'Evenly matched! ⚖️', 'A draw, on to the next game! 🎾'];
const _lossToastId = ['Gapapa, game berikutnya! 💪', 'Tarik napas, reset. 🙌', 'Belajar dari yang ini, lanjut! 🎾'];
const _lossToastEn = ['No worries, next game! 💪', 'Breathe, reset. 🙌', 'Learn from this one, move on! 🎾'];

/// A quiet line of encouragement under the score while playing.
List<String> get hype => isId ? _hypeId : _hypeEn;

const _hypeId = [
  'Setiap pukulan adalah latihan 🎾', 'Juara juga pernah double fault 😄', 'Fokus satu poin, bukan satu set',
  'Tarik napas, senyum, servis lagi', 'Kalah hari ini = data buat menang besok', 'Kaki gerak, pikiran tenang',
  'Nikmati rally-nya!', 'Bola terakhir belum tentu bola terakhir 💪', 'Main tenang, pukul tegas',
];
const _hypeEn = [
  'Every shot is practice 🎾', 'Champions double fault too 😄', 'Focus on one point, not one set',
  'Breathe, smile, serve again', 'A loss today = data to win tomorrow', 'Feet moving, mind calm',
  'Enjoy the rally!', 'The last ball may not be the last ball 💪', 'Play calm, hit firm',
];

List<String> get tips => isId ? _tipsId : _tipsEn;

const _tipsId = [
  'Split step tiap lawan mukul, biar kaki siap ke mana pun.', 'Ragu mau ke mana? Crosscourt, ±1 m di atas net.',
  'Lihat bola sampai kena senar.', 'Minum tiap ganti sisi, jangan tunggu haus.', 'Habis mukul, side step balik ke tengah.',
  'Antar poin: putar badan, lihat senar, tarik napas.', 'Servis kedua: tambah spin, bukan tambah pelan.',
  'Return servis cepat? Ayunan pendek kayak blok.', 'Volley itu ditahan, bukan diayun.',
  'Lemparan servis jelek? Tangkap dan ulang, itu legal.',
];
const _tipsEn = [
  'Split step each time your opponent hits, so your feet are ready to go anywhere.', 'Not sure where to hit? Crosscourt, ±1 m over the net.',
  'Watch the ball until it meets the strings.', 'Drink at every changeover, do not wait until you are thirsty.', 'After you hit, side step back to the middle.',
  'Between points: turn around, look at your strings, breathe.', 'Second serve: add spin, do not just hit slower.',
  'Returning a fast serve? Short swing like a block.', 'A volley is a block, not a swing.',
  'Bad serve toss? Catch it and go again, that is allowed.',
];

Map<String, String> get formatName => isId ? _formatNameId : _formatNameEn;

const _formatNameId = {'single': 'Single', 'double': 'Double'};
const _formatNameEn = {'single': 'Singles', 'double': 'Doubles'};
