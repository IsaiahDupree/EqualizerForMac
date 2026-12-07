#!/usr/bin/env node

// Preliminary exact-title screen for working names in US storefront search.
// This is not trademark clearance or a complete catalog lookup.
import fs from 'node:fs/promises';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const sourceRoot = process.env.STOREBRIDGE_SOURCE ?? '/Users/isaiahdupree/Documents/Software/storebridge-api/src';
const outputPath = process.argv[2] ?? path.join(process.cwd(), 'iOS/MarketMap/data/working-name-screen-2026-12-06.json');
const apple = await import(pathToFileURL(path.join(sourceRoot, 'apple.js')));
const google = await import(pathToFileURL(path.join(sourceRoot, 'google.js')));
const names = [
  { project: 'ScreenshotScout', name: 'Screenshot Scout' },
  { project: 'MeetingNotes', name: 'ConsentTape' },
  { project: 'TrackStudy', name: 'Track Study' },
  { project: 'MusicFileDiscovery', name: 'TuneIndex' },
  { project: 'SpokenStudy', name: 'Spoken Study' },
  { project: 'VideoStudy', name: 'Video Study' },
  { project: 'ZoneCoach', name: 'ZoneTrace' },
  { project: 'LifeStageJournal', name: 'Meno Notes' },
  { project: 'ReceiptVault', name: 'Gear Archive' },
  { project: 'CreatorCapture', name: 'Creator Capture' },
  { project: 'PersonalInventory', name: 'Item Cabinet' },
  { project: 'PocketBrief', name: 'BriefStack' },
  { project: 'RAWStudio', name: 'DNG Desk' },
];

const records = [];
for (const item of names) {
  const [appleRows, googleRows] = await Promise.all([
    apple.search(item.name, { country: 'us', num: 10 }),
    google.search(item.name, { country: 'us', lang: 'en', num: 10 }),
  ]);
  const exact = (rows) => rows.some((row) => row.title?.trim().toLowerCase() === item.name.toLowerCase());
  records.push({
    ...item,
    locale: 'en-US',
    apple: { exactTitleInTop10: exact(appleRows), topResults: appleRows.slice(0, 5).map((row) => ({ title: row.title, developer: row.developer, url: row.url })) },
    google: { exactTitleInTop10: exact(googleRows), topResults: googleRows.slice(0, 5).map((row) => ({ title: row.title, developer: row.developer, url: row.url })) },
    capturedAt: new Date().toISOString(),
  });
  console.log(`${records.length}/${names.length} ${item.name}`);
}

const payload = {
  schemaVersion: 1,
  capturedAt: new Date().toISOString(),
  method: 'Top 10 result title exact-match check using direct public Apple search and local google-play-scraper search',
  paidProvidersUsed: false,
  limitation: 'A negative match means only that no exact title appeared in these US top-10 result sets at capture time. This is not a full catalog lookup, domain check, company-name check, or legal/trademark clearance.',
  records,
};
await fs.mkdir(path.dirname(outputPath), { recursive: true });
await fs.writeFile(outputPath, `${JSON.stringify(payload, null, 2)}\n`);
console.log(`Wrote ${records.length} working-name screens to ${outputPath}`);
