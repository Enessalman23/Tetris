// Composes the game's background loop. Usage: node tool/make_music.mjs
// An original eight-bar tune: soft pads, a plucked melody, bass and shaker.
import fs from 'node:fs';

const RATE = 22050;
const BEAT = 60 / 92;
const BARS = 8;
const LENGTH = Math.round(RATE * BEAT * 4 * BARS);
const mix = new Float64Array(LENGTH);

const hz = (midi) => 440 * 2 ** ((midi - 69) / 12);

/** Adds a note; its tail wraps to the start so the loop has no seam. */
function note(start, seconds, midi, volume, shape) {
  const from = Math.round(start * RATE);
  const n = Math.round(seconds * RATE);
  const f = hz(midi);
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    mix[(from + i) % LENGTH] += volume * shape(f, t, t / seconds);
  }
}

const sine = (f, t) => Math.sin(2 * Math.PI * f * t);
const pad = (f, t, p) =>
  (sine(f, t) + 0.5 * sine(f * 1.004, t) + 0.2 * sine(f * 2, t)) *
  Math.min(1, t * 3) * Math.min(1, (1 - p) * 3);
const pluck = (f, t, p) =>
  (sine(f, t) + 0.4 * sine(2 * f, t) + 0.15 * sine(3 * f, t)) *
  Math.min(1, t * 200) * Math.exp(-t * 5) * Math.min(1, (1 - p) * 8);
const bass = (f, t, p) =>
  (sine(f, t) + 0.25 * sine(2 * f, t)) *
  Math.min(1, t * 80) * Math.exp(-t * 1.6) * Math.min(1, (1 - p) * 8);

let seed = 11;
const noise = () => ((seed = (seed * 16807) % 2147483647) / 2147483647) * 2 - 1;

// A minor, F, C, G, twice; the second time the melody climbs.
const chords = [
  [57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62],
];
// One entry per half beat; null rests.
const melody = [
  [69, null, 72, 76, null, 74, 72, null],
  [69, null, 72, 77, null, 76, 72, null],
  [67, null, 72, 76, null, 79, 76, 72],
  [74, null, 71, 67, null, 71, 74, null],
  [81, null, 76, 72, 76, null, 79, 81],
  [77, null, 72, 69, 72, null, 76, 77],
  [79, null, 76, 72, null, 76, 79, 84],
  [83, null, 79, 74, null, 71, 67, null],
];

for (let bar = 0; bar < BARS; bar++) {
  const at = bar * 4 * BEAT;
  const chord = chords[bar % 4];
  for (const midi of chord) note(at, 4 * BEAT + 0.3, midi, 0.055, pad);
  for (const [beat, midi] of [[0, chord[0]], [1.5, chord[0]], [2, chord[2]]]) {
    note(at + beat * BEAT, 1.2 * BEAT, midi - 12, 0.2, bass);
  }
  melody[bar].forEach((midi, i) => {
    if (midi !== null) note(at + i * BEAT / 2, 0.9, midi, 0.13, pluck);
  });
  for (let i = 0; i < 8; i++) {
    note(at + i * BEAT / 2, 0.08, 69, i % 2 ? 0.05 : 0.025,
      (_f, _t, p) => noise() * (1 - p) ** 3);
  }
}

const peak = mix.reduce((m, v) => Math.max(m, Math.abs(v)), 0);
const buf = Buffer.alloc(44 + LENGTH * 2);
buf.write('RIFF', 0);
buf.writeUInt32LE(36 + LENGTH * 2, 4);
buf.write('WAVEfmt ', 8);
buf.writeUInt32LE(16, 16);
buf.writeUInt16LE(1, 20);
buf.writeUInt16LE(1, 22);
buf.writeUInt32LE(RATE, 24);
buf.writeUInt32LE(RATE * 2, 28);
buf.writeUInt16LE(2, 32);
buf.writeUInt16LE(16, 34);
buf.write('data', 36);
buf.writeUInt32LE(LENGTH * 2, 40);
for (let i = 0; i < LENGTH; i++) {
  buf.writeInt16LE(Math.round((mix[i] / peak) * 26000), 44 + i * 2);
}
fs.mkdirSync('assets/music', { recursive: true });
fs.writeFileSync('assets/music/loop.wav', buf);
console.log(`loop.wav ${(LENGTH / RATE).toFixed(1)} s`);
