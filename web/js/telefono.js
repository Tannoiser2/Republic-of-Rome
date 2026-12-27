// Il telefono del giocatore: entra nella stanza col QR code e prende da qui tutte le decisioni della sua fazione.
// Il Senato e il Foro restano sullo schermo grande (TV, iPad o computer).
import { creaRete, RADICE, unisci } from './rete.js';

const q = new URLSearchParams(location.search);
const vera = document.getElementById('app');
let app = vera;
let ditoGiu = false;
let daRifare = false;
const COLORI = ['#b8291f', '#2e61a8', '#338047', '#cc991a', '#7a3894', '#dcd6c6'];
const FASI = { mortalita: 'Mortalità', rendite: 'Rendite', foro: 'Foro', popolazione: 'Popolazione', senato: 'Senato', combattimento: 'Combattimento', rivoluzione: 'Rivoluzione' };
const UFF = { dittatore: 'Dittatore', console_roma: 'Console di Roma', console_campo: 'Console sul campo', censore: 'Censore', magister: 'Magister equitum' };

let rete = null;
let uid = '';
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let nome = '';
try { nome = localStorage.getItem('roma_nome') || ''; } catch (e) { /* ok */ }
let stato = null;
let dentro = false;
let sel = [];
let nd = -1;
let inviata = -1;
let errore = '';
let grande = '';
let scheda = 'decidi';
let numero = 0;
let tesoro = null;

function el(tag, attr, figli) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attr || {})) {
    if (v === undefined || v === null || v === false) continue;
    if (k === 'testo') e.textContent = v;
    else if (k === 'tocca') e.addEventListener('click', v);
    else if (k === 'classe') e.className = v;
    else e.setAttribute(k, v === true ? '' : v);
  }
  for (const f of figli || []) if (f) e.appendChild(f);
  return e;
}
const img = (c) => `img/carte/${c}.webp`;

async function entra() {
  errore = '';
  try {
    if (!rete) { const r = creaRete(); uid = await r.init(); rete = r; }
    const h = await rete.get(`${RADICE}/${codice}/host`);
    if (!h) { errore = 'La stanza ' + codice + ' non esiste. Controlla il codice sullo schermo.'; disegna(); return; }
    try { localStorage.setItem('roma_nome', nome); } catch (e) { /* ok */ }
    await rete.set(`${RADICE}/${codice}/seats/${uid}`, { uid, name: nome.trim().slice(0, 16) || 'Senatore' });
    dentro = true;
    try { if ('wakeLock' in navigator) await navigator.wakeLock.request('screen'); } catch (e) { /* ok */ }
    rete.on(`${RADICE}/${codice}/game`, (v) => {
      const j = unisci(v);
      if (!j) return;
      try { stato = JSON.parse(j); } catch (e) { return; }
      if (stato.attesa) { stato = null; disegna(); return; }
      const p = stato.mani?.[uid]?.pend;
      if ((p ? p.nd : -1) !== nd) {
        nd = p ? p.nd : -1;
        sel = [];
        tesoro = null;
        if (p) {
          numero = p.min || 0;
          scheda = 'decidi';
          try { navigator.vibrate?.(60); } catch (e) { /* ok */ }
        }
      }
      disegna();
    });
  } catch (e) {
    errore = 'Non riesco a collegarmi: ' + (e?.message || e);
  }
  disegna();
}
document.addEventListener('visibilitychange', async () => {
  if (dentro && document.visibilityState === 'visible') { try { await navigator.wakeLock.request('screen'); } catch (e) { /* ok */ } }
});

const manda = (k, v) => rete.push(`${RADICE}/${codice}/acts`, { s: uid, k, v: JSON.stringify(v) });
function invia(d, v) {
  if (inviata === d.nd) return;
  inviata = d.nd;
  manda('a', { nd: d.nd, v });
  setTimeout(() => { if (inviata === d.nd && nd === d.nd) { inviata = -1; disegna(); } }, 8000);
  disegna();
}

function disegna() {
  if (ditoGiu) { daRifare = true; return; }
  daRifare = false;
  app = document.createElement('div');
  if (!dentro) paginaIngresso();
  else if (!stato) paginaAttesa();
  else paginaGioco();
  if (grande) app.appendChild(el('div', { id: 'grande', tocca: () => { grande = ''; disegna(); } }, [el('img', { src: img(grande) })]));
  const nuovi = [...app.children];
  const vecchi = [...vera.children];
  nuovi.forEach((n, i) => {
    if (!vecchi[i]) vera.appendChild(n);
    else if (vecchi[i].outerHTML !== n.outerHTML) vera.replaceChild(n, vecchi[i]);
  });
  for (const x of vecchi.slice(nuovi.length)) x.remove();
}
document.addEventListener('pointerdown', () => { ditoGiu = true; }, true);
const alza = () => setTimeout(() => { ditoGiu = false; if (daRifare) disegna(); }, 30);
document.addEventListener('pointerup', alza, true);
document.addEventListener('pointercancel', alza, true);

function paginaIngresso() {
  const b = el('div', { classe: 'ingresso' });
  b.appendChild(el('img', { classe: 'logo', src: 'logo.webp', alt: 'La Repubblica di Roma' }));
  const ic = el('input', { placeholder: 'Codice di 4 lettere', maxlength: '4', value: codice, autocapitalize: 'characters', autocomplete: 'off' });
  ic.addEventListener('input', () => { codice = ic.value.toUpperCase().trim(); });
  const inn = el('input', { placeholder: 'Il nome della tua fazione', maxlength: '16', value: nome, autocomplete: 'off' });
  inn.addEventListener('input', () => { nome = inn.value; });
  b.appendChild(ic);
  b.appendChild(inn);
  if (errore) b.appendChild(el('div', { classe: 'errore', testo: errore }));
  b.appendChild(el('button', { classe: 'ok', testo: 'Entra in Senato', style: 'flex:none', tocca: () => {
    if (codice.length !== 4) { errore = 'Scrivi le 4 lettere che vedi sullo schermo'; disegna(); return; }
    if (!nome.trim()) { errore = 'Scrivi il nome della tua fazione'; disegna(); return; }
    entra();
  } }));
  app.appendChild(b);
}
function paginaAttesa() {
  app.appendChild(el('div', { classe: 'ingresso' }, [
    el('img', { classe: 'logo', src: 'logo.webp', alt: '' }),
    el('div', { classe: 'nota' }, [el('div', { classe: 'titoletto', testo: 'Ave, ' + (nome.trim() || 'senatore') + '!' }), el('div', { testo: 'Stanza ' + codice + '. La seduta comincia quando chi ospita dà il via: le tue decisioni arriveranno qui.' })])]));
}

function paginaGioco() {
  const mia = stato.mani?.[uid];
  if (!mia) { paginaPosto(); return; }
  const f = stato.f[mia.i];
  const d = mia.pend && inviata !== mia.pend.nd ? mia.pend : null;
  app.appendChild(el('div', { classe: 'testa' }, [el('div', { classe: 'pallino', style: `background:${COLORI[f.col % 6]}` }), el('div', { classe: 'nome', testo: f.nome }), el('div', { classe: 'turno', testo: stato.fine ? 'Fine' : `Anno ${stato.turno} · ${FASI[stato.fase] || ''}` })]));
  let t = 'Attendi: decidono gli altri senatori';
  if (d) t = d.t;
  else if (stato.proposta) t = 'In votazione: ' + stato.proposta.t;
  else { const chi = stato.f.find((g) => g.pensa); if (chi) t = chi.nome + ': ' + chi.cosa; }
  if (stato.fine) t = stato.esito;
  app.appendChild(el('div', { classe: 'cosa' + (d ? '' : ' fermo'), testo: t }));
  app.appendChild(el('div', { classe: 'stato' }, [el('span', { testo: `Tesoro ${stato.tesoro}` }), el('span', { testo: `Disordini ${stato.disordini}` }), el('span', { testo: `Cassa ${mia.cassa}` }), el('span', { testo: `${f.voti} voti` })]));
  const c = el('div', { classe: 'corpo' });
  if (scheda === 'decidi') corpoDecidi(c, mia, d);
  else if (scheda === 'fazione') corpoFazione(c, mia);
  else if (scheda === 'roma') corpoRoma(c);
  else corpoDiario(c);
  app.appendChild(c);
  if (scheda === 'decidi' && d) piede(d, mia);
  app.appendChild(el('div', { classe: 'schede' }, [['decidi', 'Decidi'], ['fazione', 'Fazione'], ['roma', 'Roma'], ['diario', 'Annali']].map(([k, n]) => el('div', { classe: k === scheda ? 'qui' : '', testo: n, tocca: () => { scheda = k; disegna(); } }))));
}
function corpoDecidi(c, mia, d) {
  if (!d) {
    c.appendChild(el('div', { classe: 'nota', testo: inviata >= 0 && mia.pend && inviata === mia.pend.nd ? 'Scelta inviata, guarda lo schermo grande.' : 'Quando tocca a te, qui compare la decisione da prendere. Intanto guarda il Senato sullo schermo grande.' }));
    if (stato.log?.length) c.appendChild(el('div', { classe: 'nota' }, stato.log.slice(-5).map((l) => el('div', { classe: 'log', testo: l[1] }))));
    return;
  }
  if (d.s) c.appendChild(el('div', { classe: 'nota', testo: d.s }));
  if (d.k === 'scelta' || d.k === 'multi') {
    d.o.forEach((o, i) => {
      const s = sel.includes(i);
      c.appendChild(el('div', { classe: 'opz' + (s ? ' sel' : ''), tocca: () => {
        if (d.k === 'scelta') { invia(d, i); return; }
        if (s) sel = sel.filter((z) => z !== i); else { sel.push(i); while (sel.length > (d.max ?? 99)) sel.shift(); }
        disegna();
      } }, [o.c ? el('img', { src: img(o.c), alt: '' }) : null, el('div', {}, [el('div', { classe: 't', testo: o.t }), o.d ? el('div', { classe: 'd', testo: o.d }) : null])]));
    });
  } else if (d.k === 'numero') {
    numero = Math.max(d.min, Math.min(d.max, numero));
    c.appendChild(el('div', { classe: 'numero', testo: String(numero) }));
    c.appendChild(el('div', { classe: 'riga' }, [-10, -1, 1, 10].map((x) => el('button', { testo: (x > 0 ? '+' : '') + x, tocca: () => { numero = Math.max(d.min, Math.min(d.max, numero + x)); disegna(); } }))));
    c.appendChild(el('div', { classe: 'nota', testo: `da ${d.min} a ${d.max}` }));
  } else if (d.k === 'tesoro') {
    const L = stato.sen.filter((s) => s.f === mia.i && s.dove !== 'ribelle' && s.dove !== 'prigione');
    if (!tesoro) { tesoro = { tes: {}, cassa: mia.cassa, dona: {} }; for (const s of L) tesoro.tes[s.k] = s.tes; }
    for (const s of L) {
      c.appendChild(el('div', { classe: 'riga' }, [el('div', { classe: 'n', testo: s.n }), el('div', { classe: 'v', testo: String(tesoro.tes[s.k]) }),
        ...[-5, -1, 1, 5].map((x) => el('button', { classe: 'pic', testo: (x > 0 ? '+' : '') + x, tocca: () => {
          if (x > 0) { const y = Math.min(x, tesoro.cassa); tesoro.cassa -= y; tesoro.tes[s.k] += y; } else { const y = Math.min(-x, tesoro.tes[s.k] - (tesoro.dona[s.k] || 0)); tesoro.tes[s.k] -= y; tesoro.cassa += y; }
          disegna();
        } }))]));
      const don = tesoro.dona[s.k] || 0;
      c.appendChild(el('button', { classe: don ? 'ok' : '', style: 'flex:none', testo: don ? `${s.n} dona ${don} allo Stato` : `${s.n}: dona allo Stato`, tocca: () => {
        let n = { 0: 10, 10: 25, 25: 50, 50: 0 }[don];
        if (n > tesoro.tes[s.k]) n = 0;
        tesoro.dona[s.k] = n;
        disegna();
      } }));
    }
    c.appendChild(el('div', { classe: 'riga' }, [el('div', { classe: 'n', testo: 'Cassa della fazione (segreta)' }), el('div', { classe: 'v', testo: String(tesoro.cassa) })]));
  }
}
function piede(d, mia) {
  const B = [];
  if (d.k === 'multi') B.push(el('button', { classe: 'ok', testo: `Conferma (${sel.length})`, disabled: sel.length < (d.min || 0) || sel.length > (d.max ?? 99), tocca: () => invia(d, sel.slice()) }));
  if (d.k === 'numero') B.push(el('button', { classe: 'ok', testo: `Conferma ${numero}`, tocca: () => invia(d, numero) }));
  if (d.k === 'tesoro') B.push(el('button', { classe: 'ok', testo: 'Fatto', tocca: () => invia(d, tesoro) }));
  if (B.length) app.appendChild(el('div', { classe: 'piede' }, B));
}
function corpoFazione(c, mia) {
  const L = stato.sen.filter((s) => s.f === mia.i).sort((a, b) => b.inf - a.inf);
  const righe = [el('tr', {}, ['', 'MIL', 'ORA', 'LEA', 'INF', 'POP', 'CAV', 'TAL'].map((h) => el('th', { testo: h })))];
  for (const s of L) {
    righe.push(el('tr', { tocca: () => { grande = s.carta; disegna(); } }, [el('td', { classe: 'n', testo: (stato.f[mia.i].capo === s.k ? '• ' : '') + s.n }), ...[s.mil, s.ora, s.lea, s.inf, s.pop, s.cav, s.tes].map((x) => el('td', { testo: String(x) }))]));
    if (s.uff || s.luogo) righe.push(el('tr', {}, [el('td', { classe: 'u', colspan: '8', testo: (UFF[s.uff] || '') + (s.uff && s.luogo ? ' · ' : '') + (s.luogo || '') }, [])]));
  }
  c.appendChild(el('table', {}, righe));
  c.appendChild(el('div', { classe: 'titoletto', testo: `La tua mano (${mia.mano.length} carte)` }));
  c.appendChild(el('div', { classe: 'carte' }, mia.mano.map((k) => el('img', { src: img(k), tocca: () => { grande = k; disegna(); } }))));
}
function corpoRoma(c) {
  c.appendChild(el('div', { classe: 'nota', testo: `Legioni a Roma ${stato.leg_roma}, flotte ${stato.flo_roma}. Siccità ${stato.siccita}. Arruolare costa ${stato.costo}. Mazzo: ${stato.mazzo} carte.` }));
  c.appendChild(el('div', { classe: 'titoletto', testo: 'Guerre' }));
  if (!stato.guerre.length) c.appendChild(el('div', { classe: 'nota', testo: 'Roma è in pace.' }));
  for (const g of stato.guerre) {
    c.appendChild(el('div', { classe: 'opz', tocca: () => { grande = g.c; disegna(); } }, [el('img', { src: img(g.c) }), el('div', {}, [el('div', { classe: 't', testo: `${g.n} (${{ attiva: 'attiva', nonpers: 'non combattuta', imminente: 'imminente', inattiva: 'inattiva' }[g.stato]})` }), el('div', { classe: 'd', testo: `terra ${g.terra}${g.mare ? ', mare ' + g.mare : ''}${g.app ? ', servono ' + g.app + ' flotte' : ''}${g.cmd.length ? ' · ' + g.cmd.join(', ') : ''}` })])]));
  }
  c.appendChild(el('div', { classe: 'titoletto', testo: 'Le fazioni' }));
  for (const f of stato.f) c.appendChild(el('div', { classe: 'riga' }, [el('div', { classe: 'pallino', style: `background:${COLORI[f.col % 6]}` }), el('div', { classe: 'n', testo: f.nome + (f.ia ? ' (IA)' : '') }), el('div', { testo: `${f.voti} voti · ${f.inf} INF` })]));
}
function corpoDiario(c) {
  for (const l of (stato.log || []).slice(-40).reverse()) c.appendChild(el('div', { classe: 'log', testo: `${l[0]} · ${l[1]}` }));
}
function paginaPosto() {
  const c = el('div', { classe: 'ingresso' });
  const L = stato.f.map((g, i) => [g, i]).filter(([g]) => g.ia);
  c.appendChild(el('div', { classe: 'nota' }, [el('div', { classe: 'titoletto', testo: 'La seduta è già cominciata' }), el('div', { testo: L.length && !stato.fine ? 'Puoi prendere il posto di una fazione guidata dalla IA:' : 'Segui la partita sullo schermo grande.' })]));
  if (!stato.fine) for (const [g, i] of L) c.appendChild(el('button', { style: 'flex:none', testo: `${g.nome} · ${g.inf} Influenza`, tocca: () => manda('posto', { i }) }));
  app.appendChild(c);
}
disegna();
if (codice.length === 4 && nome.trim()) entra();
