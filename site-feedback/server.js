// Feedback endpoint for wow-bff.com. Zero dependencies (Node 22). Listens on 127.0.0.1 only; nginx proxies
// /feedback/ to it. Each message is one JSON line in DATA_DIR/feedback.jsonl. No IP address is stored.
// Optional: DISCORD_WEBHOOK (a Discord webhook URL) to also post each message to a channel.
'use strict';
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');

const PORT = Number(process.env.PORT || 8094);
const DATA_DIR = process.env.DATA_DIR || '/var/lib/wow-bff-feedback';
const WEBHOOK = process.env.DISCORD_WEBHOOK || '';
const FILE = path.join(DATA_DIR, 'feedback.jsonl');
const MAX_BODY = 24 * 1024, MAX_MESSAGE = 6000, PER_HOUR = 6, MAX_FILE = 50 * 1024 * 1024;

const hits = new Map(); // ip -> [timestamps], in memory only
function allowed(ip) {
  const now = Date.now(), list = (hits.get(ip) || []).filter((t) => now - t < 3600e3);
  if (list.length >= PER_HOUR) { hits.set(ip, list); return false; }
  list.push(now); hits.set(ip, list);
  if (hits.size > 5000) for (const [k, v] of hits) if (!v.some((t) => now - t < 3600e3)) hits.delete(k);
  return true;
}
const clean = (s, max) => String(s || '').replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g, '').trim().slice(0, max);
const esc = (s) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

const TEXT = {
  en: { title: 'Feedback not sent', back: 'Back to the form', empty: 'The message was empty. Please write what happened.',
    busy: 'Too many messages from this connection in the last hour. Please try again later.', big: 'The message is too long. Please shorten it.',
    fail: 'The message could not be saved. Please try again in a few minutes.' },
  fr: { title: 'Retour non envoyé', back: 'Revenir au formulaire', empty: 'Le message était vide. Écrivez ce qui s\'est passé.',
    busy: 'Trop de messages depuis cette connexion dans la dernière heure. Réessayez plus tard.', big: 'Le message est trop long. Raccourcissez-le.',
    fail: 'Le message n\'a pas pu être enregistré. Réessayez dans quelques minutes.' },
};
function problem(res, status, lang, key) {
  const t = TEXT[lang] || TEXT.en, home = lang === 'fr' ? '/fr/feedback.html' : '/feedback.html';
  res.writeHead(status, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(`<!DOCTYPE html><html lang="${lang}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>${esc(t.title)}</title><link rel="stylesheet" href="/css/site.css"></head><body><main><div class="wrap center"><h1>${esc(t.title)}</h1><p class="lead">${esc(t[key])}</p><div class="actions"><a class="btn" href="${home}#contact">${esc(t.back)}</a></div></div></main></body></html>`);
}
async function toDiscord(entry) {
  if (!WEBHOOK) return;
  const head = `**${entry.kind}** · ${entry.lang} · v${entry.version || '?'}${entry.contact ? ' · ' + entry.contact : ''}`;
  const content = (head + '\n' + entry.message).slice(0, 1900);
  try {
    await fetch(WEBHOOK, { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ content, allowed_mentions: { parse: [] } }), signal: AbortSignal.timeout(8000) });
  } catch (e) { console.error('discord:', e.message); }
}

http.createServer((req, res) => {
  if (req.method === 'GET' && req.url === '/feedback/health') { res.writeHead(200, { 'Content-Type': 'text/plain' }); return res.end('ok'); }
  if (req.method !== 'POST' || req.url !== '/feedback/send') { res.writeHead(404, { 'Content-Type': 'text/plain' }); return res.end('not found'); }
  let size = 0; const chunks = [];
  req.on('data', (c) => { size += c.length; if (size > MAX_BODY) { req.destroy(); } else chunks.push(c); });
  req.on('end', () => {
    const p = new URLSearchParams(Buffer.concat(chunks).toString('utf8'));
    const lang = p.get('lang') === 'fr' ? 'fr' : 'en';
    if (clean(p.get('website'), 200) !== '') { res.writeHead(303, { Location: lang === 'fr' ? '/fr/feedback-sent.html' : '/feedback-sent.html' }); return res.end(); } // a bot filled the hidden field
    const message = clean(p.get('message'), MAX_MESSAGE + 1);
    if (message.length < 3) return problem(res, 400, lang, 'empty');
    if (message.length > MAX_MESSAGE) return problem(res, 413, lang, 'big');
    const ip = String(req.headers['x-real-ip'] || req.socket.remoteAddress || '');
    if (!allowed(ip)) return problem(res, 429, lang, 'busy');
    const kind = ['bug', 'idea', 'other'].includes(p.get('kind')) ? p.get('kind') : 'other';
    const entry = { at: new Date().toISOString(), kind, lang, version: clean(p.get('version'), 20), game: clean(p.get('game'), 80),
      contact: clean(p.get('contact'), 120), message };
    try {
      if (fs.existsSync(FILE) && fs.statSync(FILE).size > MAX_FILE) throw new Error('feedback file is full');
      fs.appendFileSync(FILE, JSON.stringify(entry) + '\n', { mode: 0o640 });
    } catch (e) { console.error('save:', e.message); return problem(res, 500, lang, 'fail'); }
    toDiscord(entry);
    res.writeHead(303, { Location: lang === 'fr' ? '/fr/feedback-sent.html' : '/feedback-sent.html' });
    res.end();
  });
  req.on('error', () => {});
}).listen(PORT, '127.0.0.1', () => console.log(`wow-bff feedback on 127.0.0.1:${PORT}, data in ${DATA_DIR}`));
