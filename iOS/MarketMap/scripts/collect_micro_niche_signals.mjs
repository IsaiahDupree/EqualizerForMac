#!/usr/bin/env node

// Bounded, read-only, direct public storefront search for localized micro-niches.
// Does not call paid ASO, trend, chart, or scraper APIs.

import fs from 'node:fs/promises';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const sourceRoot = process.env.STOREBRIDGE_SOURCE ?? '/Users/isaiahdupree/Documents/Software/storebridge-api/src';
const outputPath = process.argv[2] ?? path.join(process.cwd(), 'iOS/MarketMap/data/micro-niche-search-snapshot-2026-12-06.json');
const apple = await import(pathToFileURL(path.join(sourceRoot, 'apple.js')));
const google = await import(pathToFileURL(path.join(sourceRoot, 'google.js')));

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

const niches = [
  { id: 'home-inventory', terms: { 'en-US':'home inventory app','en-GB':'home inventory app','es-MX':'inventario del hogar','es-ES':'inventario del hogar','pt-BR':'inventário residencial','de-DE':'Hausrat Inventar','ja-JP':'家財 管理','ko-KR':'가정 물품 목록' } },
  { id: 'gear-warranty', terms: { 'en-US':'gear warranty tracker','en-GB':'equipment warranty tracker','es-MX':'garantía de equipos','es-ES':'garantía de equipos','pt-BR':'garantia de equipamentos','de-DE':'Geräte Garantie verwalten','ja-JP':'製品 保証 管理','ko-KR':'제품 보증 관리' } },
  { id: 'product-photo-library', terms: { 'en-US':'product photo organizer','en-GB':'product photo organiser','es-MX':'organizador de fotos de productos','es-ES':'organizador de fotos de productos','pt-BR':'organizador de fotos de produtos','de-DE':'Produktfotos organisieren','ja-JP':'商品写真 整理','ko-KR':'상품 사진 정리' } },
  { id: 'pdf-action-list', terms: { 'en-US':'PDF action items','en-GB':'PDF action items','es-MX':'tareas de un PDF','es-ES':'tareas de un PDF','pt-BR':'tarefas de PDF','de-DE':'Aufgaben aus PDF','ja-JP':'PDF タスク 抽出','ko-KR':'PDF 할 일 추출' } },
  { id: 'lecture-study-notes', terms: { 'en-US':'lecture video notes','en-GB':'lecture video notes','es-MX':'notas de video de clase','es-ES':'apuntes de vídeo de clase','pt-BR':'resumo de aula em vídeo','de-DE':'Vorlesung Video Notizen','ja-JP':'講義動画 ノート','ko-KR':'강의 영상 노트' } },
  { id: 'music-key-tempo-practice', terms: { 'en-US':'song key BPM practice app','en-GB':'song key BPM practice app','es-MX':'detectar tono y BPM canción','es-ES':'detectar tono y BPM canción','pt-BR':'detectar tom e BPM música','de-DE':'Song Tonart BPM Üben','ja-JP':'曲 キー BPM 練習','ko-KR':'노래 키 BPM 연습' } },
  { id: 'cycling-heart-rate-zones', terms: { 'en-US':'cycling heart rate zones app','en-GB':'cycling heart rate zones app','es-MX':'zonas de frecuencia cardíaca ciclismo','es-ES':'zonas de frecuencia cardíaca ciclismo','pt-BR':'zonas de frequência cardíaca ciclismo','de-DE':'Radfahren Herzfrequenzzonen','ja-JP':'サイクリング 心拍ゾーン','ko-KR':'사이클링 심박수 존' } },
  { id: 'menopause-symptom-journal', terms: { 'en-US':'menopause symptom journal','en-GB':'menopause symptom diary','es-MX':'diario síntomas menopausia','es-ES':'diario síntomas menopausia','pt-BR':'diário sintomas menopausa','de-DE':'Wechseljahre Symptomtagebuch','ja-JP':'更年期 症状 日記','ko-KR':'갱년기 증상 일기' } },
  { id: 'podcast-transcript-search', terms: { 'en-US':'search podcast transcripts','en-GB':'search podcast transcripts','es-MX':'buscar transcripción de podcast','es-ES':'buscar transcripción de podcast','pt-BR':'buscar transcrição de podcast','de-DE':'Podcast Transkript durchsuchen','ja-JP':'ポッドキャスト 文字起こし 検索','ko-KR':'팟캐스트 녹취록 검색' } },
  { id: 'consented-meeting-notes', terms: { 'en-US':'meeting recorder notes','en-GB':'meeting recorder notes','es-MX':'grabar reunión y notas','es-ES':'grabar reunión y notas','pt-BR':'gravar reunião e notas','de-DE':'Besprechung aufnehmen Notizen','ja-JP':'会議 録音 メモ','ko-KR':'회의 녹음 메모' } },
  { id: 'creator-shot-planner', terms: { 'en-US':'shot list app for creators','en-GB':'shot list app for creators','es-MX':'lista de tomas para video','es-ES':'lista de planos para vídeo','pt-BR':'lista de cenas para vídeo','de-DE':'Shotliste App Filmdreh','ja-JP':'撮影 ショットリスト','ko-KR':'촬영 샷리스트' } },
];

const take = (row) => ({ id: row.id, title: row.title, developer: row.developer, score: row.score, ratings: row.ratings, genre: row.genre, price: row.price, url: row.url });
const records = [];
for (const niche of niches) {
  for (const locale of locales) {
    const query = niche.terms[locale.id];
    const record = { niche: niche.id, locale: locale.id, country: locale.country, language: locale.lang, query, capturedAt: new Date().toISOString() };
    try {
      const rows = await apple.search(query, { country: locale.country, num: 10 });
      record.apple = { status: 'ok', resultCount: rows.length, results: rows.slice(0, 10).map(take) };
    } catch (error) { record.apple = { status: 'error', message: String(error?.message ?? error) }; }
    try {
      const rows = await google.search(query, { country: locale.country, lang: locale.lang, num: 10 });
      record.google = { status: 'ok', resultCount: rows.length, results: rows.slice(0, 10).map(take) };
      const first = rows[0];
      if (first?.id) {
        try {
          const details = await google.app(first.id, { country: locale.country, lang: locale.lang });
          record.google.topResultAdoption = { id: first.id, title: details.title, installs: details.installs ?? null, minInstalls: details.minInstalls ?? null, maxInstalls: details.maxInstalls ?? null, ratings: details.ratings ?? null, reviews: details.reviews ?? null, updated: details.updated ?? null, url: details.url ?? first.url };
        } catch (error) { record.google.topResultAdoption = { id: first.id, status: 'error', message: String(error?.message ?? error) }; }
      }
    } catch (error) { record.google = { status: 'error', message: String(error?.message ?? error) }; }
    records.push(record);
    console.log(`${records.length}/${niches.length * locales.length} ${niche.id} ${locale.id}`);
  }
}

const payload = { schemaVersion: 1, capturedAt: new Date().toISOString(), method: 'direct public storefront queries through local StoreBridge Apple Search API and google-play-scraper modules', paidProvidersUsed: false, note: 'Search-result visibility and top-result adoption are weak directional proxies, not query volume, keyword-attributed installs, or forecasts. Queries were translated manually and require native-speaker review before ASO use.', niches, locales, records };
await fs.mkdir(path.dirname(outputPath), { recursive: true });
await fs.writeFile(outputPath, `${JSON.stringify(payload, null, 2)}\n`);
console.log(`Wrote ${records.length} localized micro-niche records to ${outputPath}`);
