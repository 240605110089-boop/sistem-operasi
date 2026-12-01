const { onSchedule } = require("firebase-functions/v2/scheduler");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");

initializeApp();
const db = getFirestore();

// Ambang aging (menit): Q2 naik ke Q1 setelah 15, Q1 naik ke Q0 setelah 10
const AGING = { 2: 15, 1: 10 };

function levelAwal(d) {
  if (Number.isInteger(d.level)) return d.level;
  const n = parseInt(String(d.priority || "Q2").replace("Q", ""), 10);
  return Number.isNaN(n) ? 2 : n;
}

// Aturan yang sama dengan _efektif() pada operator_page.dart
function hitungEfektif(d, now) {
  let lv = levelAwal(d);
  let sejak = (d.levelSejak || d.createdAt).toDate();
  while (lv > 0) {
    const naik = new Date(sejak.getTime() + AGING[lv] * 60000);
    if (now < naik) break;
    sejak = naik;
    lv--;
  }
  return { level: lv, sejak };
}

exports.hitungEfektif = hitungEfektif; // untuk pengujian lokal
exports.levelAwal = levelAwal;

exports.agingMLFQ = onSchedule(
  { schedule: "every 1 minutes", timeZone: "Asia/Jakarta", region: "asia-southeast2" },
  async () => {
    const now = new Date();
    const snap = await db
      .collection("reports")
      .where("status", "in", ["Menunggu", "menunggu"])
      .get();

    let batch = db.batch();
    let antre = 0, naik = 0;
    for (const doc of snap.docs) {
      const d = doc.data();
      if (!d.levelSejak && !d.createdAt) continue;
      const e = hitungEfektif(d, now);
      if (e.level === levelAwal(d)) continue;
      batch.update(doc.ref, {
        level: e.level,
        priority: `Q${e.level}`,
        levelSejak: Timestamp.fromDate(e.sejak),
      });
      naik++;
      if (++antre === 450) { await batch.commit(); batch = db.batch(); antre = 0; }
    }
    if (antre > 0) await batch.commit();
    console.log(`Aging: ${snap.size} laporan diperiksa, ${naik} dinaikkan.`);
  }
);