#!/usr/bin/env node

// Bounded, read-only screening of public Apple App Store and Google Play
// search results. Uses the owner's local StoreBridge source modules directly;
// it does not call the metered API, RapidAPI, Apify, or the SerpApi chart path.

import fs from 'node:fs/promises';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const sourceRoot = process.env.STOREBRIDGE_SOURCE ?? '/Users/isaiahdupree/Documents/Software/storebridge-api/src';
const outputPath = process.argv[2] ?? path.join(process.cwd(), 'iOS/MarketMap/data/store-search-snapshot.json');
const apple = await import(pathToFileURL(path.join(sourceRoot, 'apple.js')));
const google = await import(pathToFileURL(path.join(sourceRoot, 'google.js')));

const families = [
  { id: 'photo-library', terms: { 'en-US': 'photo organizer', 'en-GB': 'photo organiser', 'es-MX': 'organizador de fotos', 'es-ES': 'organizador de fotos', 'pt-BR': 'organizador de fotos', 'de-DE': 'Foto Organizer', 'ja-JP': '写真整理', 'ko-KR': '사진 정리' } },
  { id: 'receipt-warranty', terms: { 'en-US': 'receipt scanner', 'en-GB': 'receipt scanner', 'es-MX': 'scanner de recibos', 'es-ES': 'escáner de recibos', 'pt-BR': 'scanner de recibos', 'de-DE': 'Beleg Scanner', 'ja-JP': 'レシート スキャン', 'ko-KR': '영수증 스캔' } },
  { id: 'music-practice', terms: { 'en-US': 'music practice', 'en-GB': 'music practice', 'es-MX': 'práctica de música', 'es-ES': 'práctica musical', 'pt-BR': 'prática de música', 'de-DE': 'Musik üben', 'ja-JP': '音楽 練習', 'ko-KR': '음악 연습' } },
  { id: 'video-study-captions', terms: { 'en-US': 'video subtitles', 'en-GB': 'video subtitles', 'es-MX': 'subtítulos para videos', 'es-ES': 'subtítulos de vídeo', 'pt-BR': 'legendas para vídeos', 'de-DE': 'Video Untertitel', 'ja-JP': '動画 字幕', 'ko-KR': '동영상 자막' } },
  { id: 'cycling-zones', terms: { 'en-US': 'cycling training', 'en-GB': 'cycling training', 'es-MX': 'entrenamiento de ciclismo', 'es-ES': 'entrenamiento de ciclismo', 'pt-BR': 'treino de ciclismo', 'de-DE': 'Radsport Training', 'ja-JP': 'サイクリング トレーニング', 'ko-KR': '사이클링 훈련' } },
  { id: 'menopause-journal', terms: { 'en-US': 'menopause tracker', 'en-GB': 'menopause tracker', 'es-MX': 'menopausia', 'es-ES': 'menopausia', 'pt-BR': 'menopausa', 'de-DE': 'Menopause Tagebuch', 'ja-JP': '更年期 記録', 'ko-KR': '폐경 기록' } },
  { id: 'raw-photo', terms: { 'en-US': 'RAW photo editor', 'en-GB': 'RAW photo editor', 'es-MX': 'editor de fotos RAW', 'es-ES': 'editor de fotos RAW', 'pt-BR': 'editor de fotos RAW', 'de-DE': 'RAW Foto Editor', 'ja-JP': 'RAW 写真 編集', 'ko-KR': 'RAW 사진 편집' } },
  { id: 'spoken-study', terms: { 'en-US': 'podcast notes', 'en-GB': 'podcast notes', 'es-MX': 'notas de podcast', 'es-ES': 'notas de podcast', 'pt-BR': 'notas de podcast', 'de-DE': 'Podcast Notizen', 'ja-JP': 'ポッドキャスト 学習', 'ko-KR': '팟캐스트 학습' } },
  { id: 'pdf-brief', terms: { 'en-US': 'AI PDF summarizer', 'en-GB': 'AI PDF summariser', 'es-MX': 'resumir PDF con IA', 'es-ES': 'resumir PDF con IA', 'pt-BR': 'resumir PDF com IA', 'de-DE': 'PDF mit KI zusammenfassen', 'ja-JP': 'AI PDF 要約', 'ko-KR': 'AI PDF 요약' } },
];

const locales = [
  { id: 'en-US', country: 'us', lang: 'en' },
  { id: 'en-GB', country: 'gb', lang: 'en' },
  { id: 'es-MX', country: 'mx', lang: 'es' },
  { id: 'es-ES', country: 'es', lang: 'es' },
  { id: 'pt-BR', country: 'br', lang: 'pt' },
  { id: 'de-DE', country: 'de', lang: 'de' },
  { id: 'ja-JP', country: 'jp', lang: 'ja' },
  { id: 'ko-KR', country: 'kr', lang: 'ko' },
];

const take = (row) => ({
  id: row.id,
  title: row.title,
  developer: row.developer,
  score: row.score,
  ratings: row.ratings,
  genre: row.genre,
  price: row.price,
  url: row.url,
});

const records = [];
for (const family of families) {
  for (const locale of locales) {
    const query = family.terms[locale.id];
    const record = {
      family: family.id,
      locale: locale.id,
      country: locale.country,
      language: locale.lang,
      query,
      capturedAt: new Date().toISOString(),
    };

    try {
      const rows = await apple.search(query, { country: locale.country, num: 10 });
      record.apple = { status: 'ok', resultCount: rows.length, results: rows.slice(0, 10).map(take) };
    } catch (error) {
      record.apple = { status: 'error', message: String(error?.message ?? error) };
    }

    try {
      const rows = await google.search(query, { country: locale.country, lang: locale.lang, num: 10 });
      record.google = { status: 'ok', resultCount: rows.length, results: rows.slice(0, 10).map(take) };
      const first = rows[0];
      if (first?.id) {
        try {
          const details = await google.app(first.id, { country: locale.country, lang: locale.lang });
          record.google.topResultAdoption = {
            id: first.id,
            title: details.title,
            installs: details.installs ?? null,
            minInstalls: details.minInstalls ?? null,
            maxInstalls: details.maxInstalls ?? null,
            ratings: details.ratings ?? null,
            reviews: details.reviews ?? null,
            updated: details.updated ?? null,
            url: details.url ?? first.url,
          };
        } catch (error) {
          record.google.topResultAdoption = { id: first.id, status: 'error', message: String(error?.message ?? error) };
        }
      }
    } catch (error) {
      record.google = { status: 'error', message: String(error?.message ?? error) };
    }

    records.push(record);
    console.log(`${records.length}/${families.length * locales.length} ${family.id} ${locale.id}`);
  }
}

const payload = {
  schemaVersion: 1,
  capturedAt: new Date().toISOString(),
  method: 'direct public store search via local StoreBridge Apple Search API and google-play-scraper modules',
  paidProvidersUsed: false,
  note: 'Search-result visibility and top-result adoption are directional proxies, not keyword volume, unique demand, or install forecasts.',
  families,
  locales,
  records,
};

await fs.mkdir(path.dirname(outputPath), { recursive: true });
await fs.writeFile(outputPath, `${JSON.stringify(payload, null, 2)}\n`);
console.log(`Wrote ${records.length} locale-family records to ${outputPath}`);
