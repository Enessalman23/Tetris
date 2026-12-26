// Synthesises the game's sound effects as small WAV files.
// Usage: node tool/make_sfx.mjs
import fs from 'node:fs';

const RATE = 22050;
let seed = 7;
const noise = () => ((seed = (seed * 16807) % 2147483647) / 2147483647) * 2 - 1;

function wav(name, seconds, sample) {
  const n = Math.floor(RATE * seconds);
  const buf = Buffer.alloc(44 + n * 2);
  buf.write('RIFF', 0);
  buf.writeUInt32LE(36 + n * 2, 4);
  buf.write('WAVEfmt ', 8);
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(1, 22);
  buf.writeUInt32LE(RATE, 24);
  buf.writeUInt32LE(RATE * 2, 28);
  buf.writeUInt16LE(2, 32);
  buf.writeUInt16LE(16, 34);
  buf.write('data', 36);
  buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const fade = Math.min(1, (seconds - t) * 40, t * 200);
    const v = Math.max(-1, Math.min(1, sample(t, t / seconds) * fade));
    buf.writeInt16LE(Math.round(v * 30000), 44 + i * 2);
  }
  fs.writeFileSync(`assets/sfx/${name}.wav`, buf);
}

const sine = (f, t) => Math.sin(2 * Math.PI * f * t);
let low = 0;
const sand = (amount) => (low += (noise() - low) * amount);

// Sand pouring.
wav('drop', 0.35, (t, p) => sand(0.45) * 0.55 * (1 - p) ** 2);
// Short chime when a group lights up.
wav('match', 0.25, (t, p) => (sine(660, t) + sine(990, t)) * 0.25 * (1 - p));
// Explosion: low boom, hiss and a rising sparkle.
wav('explode', 0.6, (t, p) =>
  sand(0.3) * 0.8 * (1 - p) ** 3 +
  sine(110 - 60 * p, t) * 0.5 * (1 - p) ** 2 +
  sine(520 + 900 * p, t) * 0.18 * (1 - p));
const notes = (list, step) => (t) => {
  const i = Math.min(list.length - 1, Math.floor(t / step));
  const local = t - i * step;
  return (Math.sign(sine(list[i], t)) * 0.12 + sine(list[i], t) * 0.3) * Math.exp(-local * 6);
};
wav('combo', 0.45, notes([784, 988, 1175, 1568], 0.07));
// Fire: a low roar with random crackles.
wav('burn', 2.2, (t, p) =>
  sand(0.08) * 1.4 * Math.sin(Math.PI * Math.min(1, p * 1.2)) +
  (noise() > 0.985 ? noise() * 0.6 * (1 - p) : 0));
wav('win', 0.9, notes([523, 659, 784, 1047], 0.16));
wav('lose', 0.8, notes([392, 330, 262, 196], 0.18));
wav('click', 0.06, (t, p) => sine(880, t) * 0.3 * (1 - p));
// Bomb: a sharp crack and a deep, long rumble.
wav('boom', 0.9, (t, p) =>
  noise() * 0.7 * Math.exp(-t * 30) +
  sand(0.12) * 1.3 * (1 - p) ** 2 +
  sine(75 - 40 * p, t) * 0.8 * (1 - p) ** 2);
// Water: a soft splash with a few bubbles.
wav('splash', 0.5, (t, p) =>
  sand(0.7) * 0.3 * (1 - p) ** 2 +
  sine(380 + 500 * ((t * 11) % 1), t) * 0.22 * (1 - p) * Math.abs(sine(5.5, t)));
// Wood: two dry snaps.
wav('crack', 0.3, (t) =>
  noise() * 0.6 * (Math.exp(-t * 40) + Math.exp(-Math.abs(t - 0.09) * 70)) +
  sine(180, t) * 0.4 * Math.exp(-t * 22));
// Acid: a short hiss with popping bubbles.
wav('fizz', 0.45, (t, p) =>
  (noise() - sand(0.6)) * 0.14 * (1 - p) +
  sine(900 + 600 * ((t * 17) % 1), t) * 0.12 * (1 - p) *
    (sine(13, t) > 0.3 ? 1 : 0));
// Rising sand: a low grinding rumble.
wav('rise', 0.7, (t, p) =>
  sand(0.05) * 2.2 * Math.sin(Math.PI * p) + sine(55, t) * 0.35 * (1 - p));
