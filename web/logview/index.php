<?php
/**
 * LogView — uhm log viewer
 * FILE: logview/index.php
 *
 * Reads /var/log/uhm.log through ../api.php.
 * Polling is done by byte offset, so the page never holds a file open.
 */

header('Cache-Control: no-cache, no-store, must-revalidate, max-age=0');
header('Pragma: no-cache');
?>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>LogView</title>
<style>
/* -- Variables -- Light (default) ----------------------------- */
#uhmod{
  --bg: #ffffff;
  --bg2: #f8f9fa;
  --bg3: #f1f3f5;
  --border: #dee2e6;
  --border2: #e9ecef;
  --text: #212529;
  --text2: #495057;
  --text3: #868e96;
  --ts-color: #6c757d;
  --msg-color:#212529;
  --mc-color: #1565c0;
  --ip-color: #6a1b9a;
  --kw-color: #1b5e20;
  --hl-bg: #fff176;
  --hl-color: #333;
  --row-hover:#f1f3f5;
  --row-new: #d4edda;
  --th-bg: #f1f3f5;
  --th-color: #495057;
  --scroll-track:#f1f3f5;
  --scroll-thumb:#ced4da;
  --sb-text: #6c757d;
  --cb-bg: #f8f9fa;
  --stats-bg: #f1f3f5;
  --grep-bg: #e8f4fd;
  --grep-border:#90caf9;
  --grep-text:#0d47a1;
  --cap-color:#e65100;
  --st-color: #2e7d32;
}
/* -- Variables -- Dark ----------------------------------------- */
#uhmod.dark{
  --bg: #0d1117;
  --bg2: #161b22;
  --bg3: #1c2128;
  --border: #21262d;
  --border2: #30363d;
  --text: #e6edf3;
  --text2: #c9d1d9;
  --text3: #8b949e;
  --ts-color: #4a6880;
  --msg-color:#c9d1d9;
  --mc-color: #79c0ff;
  --ip-color: #d2a8ff;
  --kw-color: #7ee787;
  --hl-bg: #3d2e00;
  --hl-color: #ffd700;
  --row-hover:#161b22;
  --row-new: #1a3a1a;
  --th-bg: #161b22;
  --th-color: #8b949e;
  --scroll-track:#0d1117;
  --scroll-thumb:#30363d;
  --sb-text: #8b949e;
  --cb-bg: #111827;
  --stats-bg: #111827;
  --grep-bg: #0d2137;
  --grep-border:#1565c0;
  --grep-text:#90caf9;
  --cap-color:#ffb74d;
  --st-color: #66bb6a;
}

html,body{height:100%;margin:0;background:var(--bg,#fff)}
#uhmod *{box-sizing:border-box}
#uhmod{font-family:'Segoe UI',system-ui,sans-serif;display:flex;flex-direction:column;height:100vh;background:var(--bg)}

/* -- Toolbar (always dark) ------------------------------------ */
.uh-toolbar{background:#1e2a35;padding:10px 14px;display:flex;align-items:center;gap:8px;flex-wrap:wrap;flex-shrink:0;border-bottom:3px solid #3498db}
.uh-toolbar .title{font-size:13px;font-weight:700;color:#fff;display:flex;align-items:center;gap:6px;white-space:nowrap}
.uh-toolbar .title .icon{background:rgba(255,255,255,.1);border-radius:5px;padding:3px 6px;font-size:12px}
.uh-search{position:relative;flex:1;min-width:200px;display:flex;gap:5px;align-items:center}
.uh-search input{flex:1;background:#253545;border:1px solid #3a4f63;color:#e6eef8;padding:7px 10px 7px 10px;border-radius:6px;font-size:12px;outline:none}
.uh-search input::placeholder{color:#607d8b}
.uh-search input:focus{border-color:#3498db}
.uh-bgrep{background:#1565c0;color:#fff;padding:6px 12px;border-radius:6px;font-size:11px;font-weight:600;cursor:pointer;border:none;white-space:nowrap}
.uh-bgrep:hover{background:#1976d2}
.uh-bgrep.grep-on{background:#e65100;animation:uhP 2s infinite}
.uh-bgrep.grep-on:hover{background:#bf360c}
.uh-bgrep[disabled]{background:#37474f;color:#78909c;cursor:default}
.uh-bgrep[disabled]:hover{background:#37474f}
@keyframes uhP{0%,100%{box-shadow:0 0 0 2px #ffb74d}50%{box-shadow:0 0 0 4px rgba(230,81,0,.3)}}
.uh-toolbar select{background:#253545;border:1px solid #3a4f63;color:#e6eef8;padding:7px 8px;border-radius:6px;font-size:11px;outline:none;cursor:pointer}
.uh-toolbar select option{background:#1e2a35}
.uh-btn{padding:6px 12px;border-radius:6px;font-size:11px;font-weight:600;cursor:pointer;border:none;white-space:nowrap;background:#37474f;color:#e6eef8}
.uh-btn:hover{background:#455a64}
.uh-live{display:flex;align-items:center;gap:5px;background:#1a3a1a;border:1px solid #2e7d32;padding:4px 10px;border-radius:99px;font-size:10px;font-weight:700;color:#66bb6a;white-space:nowrap;cursor:pointer;user-select:none}
.uh-live.paused{background:#3a1a1a;border-color:#7d2e2e;color:#ef9a9a}
.uh-live .dot{width:6px;height:6px;border-radius:50%;background:#66bb6a}
.uh-live .dot.pulse{animation:uhD 1.2s infinite}
.uh-live.paused .dot{background:#ef9a9a;animation:none}
@keyframes uhD{0%,100%{opacity:1}50%{opacity:.25}}

/* -- Grep banner ---------------------------------------------- */
.uh-grepbar{background:var(--grep-bg);border-bottom:2px solid var(--grep-border);padding:5px 14px;font-size:11px;color:var(--grep-text);display:none;align-items:center;gap:8px;flex-shrink:0}
.uh-grepbar b{color:var(--grep-text)}
.uh-grepbar .cg{margin-left:auto;cursor:pointer;font-size:13px;color:var(--grep-text);background:none;border:none;font-weight:700}

/* -- Stats bar ------------------------------------------------ */
.uh-stats{background:var(--stats-bg);padding:5px 14px;display:flex;gap:14px;align-items:center;font-size:10px;color:var(--sb-text);flex-shrink:0;flex-wrap:wrap;border-bottom:1px solid var(--border)}
.uh-stats b{color:var(--text2)}
.uh-stats .sd{width:7px;height:7px;border-radius:50%;display:inline-block;margin-right:3px;vertical-align:middle}
.uh-stats .sd.on{background:#28a745}
.uh-stats .sd.off{background:#dc3545}
.uh-stats .cap{color:var(--cap-color)}
.uh-stats .st{color:var(--st-color);font-weight:700}
.uh-stats .lp{color:var(--text3);margin-left:auto;font-size:10px}

/* -- Cycle pills bar ------------------------------------------ */
.uh-cbar{background:var(--cb-bg);padding:5px 14px;display:flex;gap:6px;align-items:center;font-size:11px;flex-shrink:0;flex-wrap:wrap;border-bottom:1px solid var(--border)}
.uh-cbar:empty{display:none;padding:0}
.uh-cp{padding:3px 10px;border-radius:12px;font-weight:600;font-size:11px}
.uh-cp-ok{background:#d4edda;color:#155724;border:1px solid #c3e6cb}
.uh-cp-w{background:#fff3cd;color:#856404;border:1px solid #ffeeba}
.uh-cp-i{background:#d1ecf1;color:#0c5460;border:1px solid #bee5eb}
.uh-cp-d{background:#e2e3e5;color:#383d41;border:1px solid #d6d8db}
#uhmod.dark .uh-cp-ok{background:#1a3a1a;color:#66bb6a;border-color:#2e7d32}
#uhmod.dark .uh-cp-w{background:#3a2a00;color:#ffb74d;border-color:#f57f17}
#uhmod.dark .uh-cp-i{background:#1a2a3a;color:#90caf9;border-color:#1565c0}
#uhmod.dark .uh-cp-d{background:#1a1d2e;color:#8b949e;border-color:#30363d}

/* -- Table ---------------------------------------------------- */
.uh-tw{flex:1;overflow:auto;background:var(--bg)}
.uh-tw table{width:100%;border-collapse:collapse;font-size:12.5px}
.uh-tw thead{position:sticky;top:0;z-index:5}
.uh-tw thead th{background:var(--th-bg);color:var(--th-color);font-weight:600;padding:9px 12px;text-align:left;border-bottom:2px solid var(--border);white-space:nowrap;font-size:11px;text-transform:uppercase;letter-spacing:.5px}
.uh-tw tbody tr{border-bottom:1px solid var(--border2);transition:background .1s}
.uh-tw tbody tr:hover{background:var(--row-hover)}
.uh-tw tbody tr.nr{animation:uhS .4s ease}
@keyframes uhS{from{background:var(--row-new);opacity:0;transform:translateX(-3px)}to{background:transparent;opacity:1;transform:translateX(0)}}
.uh-tw td{padding:7px 12px;white-space:nowrap;color:var(--text)}
.uh-tw td.cm{white-space:normal;word-break:break-all;max-width:700px;color:var(--msg-color)}

/* -- Cell styles ---------------------------------------------- */
.ct{color:var(--ts-color);font-size:11px;font-family:'Consolas','Liberation Mono',monospace}

/* Level badges -- one distinctive color per level:
   lI INFO blue, lW WARNING amber, lE ERROR red */
.cl{display:inline-block;padding:2px 8px;border-radius:10px;font-weight:700;font-size:10px;text-transform:uppercase;letter-spacing:.4px;min-width:60px;text-align:center}
.cl.lI{background:#d1ecf1;color:#0c5460;border:1px solid #bee5eb}
.cl.lW{background:#fff3cd;color:#856404;border:1px solid #ffeeba}
.cl.lE{background:#f8d7da;color:#721c24;border:1px solid #f5c6cb}
#uhmod.dark .cl.lI{background:#1a2a3a;color:#90caf9;border-color:#1565c0}
#uhmod.dark .cl.lW{background:#3a2a00;color:#ffc107;border-color:#d29922}
#uhmod.dark .cl.lE{background:#3a1a1a;color:#f85149;border-color:#6e1a1a}

.hl{background:var(--hl-bg);border-radius:2px;color:var(--hl-color)}
.mc{color:var(--mc-color);font-weight:600}
.ip{color:var(--ip-color)}
/* Colorblind-safe palette: blue = positive, amber = negative, grey = neutral -- never green/red. */
.kw-ok{color:var(--mc-color);font-weight:600}
.kw-w{color:var(--cap-color);font-weight:600}
.kw-n{color:var(--ts-color);font-weight:600}
.fld-ok{color:var(--kw-color);font-weight:600}
.fld-w{color:var(--cap-color);font-weight:600}
.fld-i{color:var(--mc-color);font-weight:600}
.uh-empty{text-align:center;padding:50px 20px;color:var(--text3);background:var(--bg)}

/* -- New rows banner ------------------------------------------ */
.uh-nb{position:fixed;bottom:14px;right:14px;background:#28a745;color:#fff;padding:7px 14px;border-radius:7px;font-size:11px;font-weight:600;box-shadow:0 2px 12px rgba(0,0,0,.2);cursor:pointer;display:none;z-index:100;border:1px solid #218838}
.uh-nb:hover{background:#218838}
.uh-sp{display:inline-block;width:10px;height:10px;border:2px solid rgba(255,255,255,.3);border-top-color:#fff;border-radius:50%;animation:uhSp .6s linear infinite;vertical-align:middle}
@keyframes uhSp{to{transform:rotate(360deg)}}
.uh-tw::-webkit-scrollbar{width:6px;height:6px}
.uh-tw::-webkit-scrollbar-track{background:var(--scroll-track)}
.uh-tw::-webkit-scrollbar-thumb{background:var(--scroll-thumb);border-radius:3px}
</style>
</head>
<body>

<div id="uhmod">
<div class="uh-toolbar">
  <div class="title"><span class="icon">&#9685;</span> uhmd</div>
  <div class="uh-search">
    <span class="sicon">&#128269;</span>
    <input id="uhQ" type="text" placeholder="Filter by MAC, IP, message..." oninput="uhBS()" onkeydown="if(event.key==='Enter')uhGS()">
    <button class="uh-bgrep" id="uhBG" onclick="uhTG()" title="Type a term first, then search the log and all its rotations" disabled>Full log</button>
  </div>
  <select id="uhLv" onchange="uhAF()"><option value="">All levels</option><option value="INFO">INFO</option><option value="WARNING">WARNING</option><option value="ERROR">ERROR</option></select>
  <select id="uhLn" onchange="uhRL()"><option value="200" selected>Last 200</option><option value="500">Last 500</option><option value="1000">Last 1000</option><option value="2000">Last 2000</option></select>
  <select id="uhIv" onchange="uhCI()"><option value="1000" selected>1s</option><option value="3000">3s</option><option value="5000">5s</option><option value="10000">10s</option><option value="30000">30s</option></select>
  <button class="uh-btn" onclick="uhRL()" title="Reload log">Reload</button>
  <div class="uh-live" id="uhLB" onclick="uhTL()" title="Click to pause/resume"><span class="dot pulse" id="uhDt"></span><span id="uhLL">LIVE</span></div>
</div>
<div class="uh-grepbar" id="uhGB">Full-log search: <b id="uhGT"></b> -- <span id="uhGC">0</span> results <button class="cg" onclick="uhCG()">&#10005; Back to live</button></div>
<div class="uh-stats">
  <span><span class="sd" id="uhSD"></span><span id="uhSL">...</span></span>
  <span style="color:#37474f">|</span>
  Showing <b id="uhSh">0</b> of <b id="uhTo">0</b>
  <span id="uhCN" class="cap" style="display:none"> (max 1000)</span>
  <span style="color:#37474f">|</span>
  <span class="st" id="uhST">--</span>
  <span class="lp" id="uhLP">/var/log/uhm.log</span>
</div>
<div class="uh-cbar" id="uhER" role="alert"></div>
<div class="uh-cbar" id="uhCB"></div>
<div class="uh-tw" id="uhTW">
  <table><thead><tr><th style="width:145px">Timestamp</th><th style="width:70px">Level</th><th>Message</th></tr></thead><tbody id="uhTB"></tbody></table>
  <div id="uhEM" class="uh-empty" style="display:none">No log entries match</div>
</div>
<div class="uh-nb" id="uhNB" onclick="uhJT()">^ <span id="uhNC">0</span> new rows -- click to view</div>
</div>

<script>
// Spanish when the main browser language is Spanish, English otherwise.
// Keys are the English texts; a text without an entry is shown as written.
var ES=/^es\b/i.test((navigator.languages&&navigator.languages[0])||navigator.language||'')?{
  "Filter by MAC, IP, message...": "Filtrar por MAC, IP, mensaje...",
  "Type a term first, then search the log and all its rotations": "Escriba un término para buscar en el registro y todas sus rotaciones",
  "Full log": "Todo el registro",
  "All levels": "Todos los niveles",
  "Last 200": "Últimas 200",
  "Last 500": "Últimas 500",
  "Last 1000": "Últimas 1000",
  "Last 2000": "Últimas 2000",
  "Reload": "Recargar",
  "Reload log": "Recargar el registro",
  "Click to pause/resume": "Clic para pausar o reanudar",
  "LIVE": "EN VIVO",
  "PAUSED": "EN PAUSA",
  "Full-log search:": "Búsqueda en todo el registro:",
  "results": "resultados",
  "✕ Back to live": "✕ Volver a en vivo",
  "Showing": "Mostrando",
  "of": "de",
  "(max 1000)": "(máx. 1000)",
  "Timestamp": "Fecha y hora",
  "Level": "Nivel",
  "Message": "Mensaje",
  "No log entries match": "Ninguna entrada coincide",
  "new rows -- click to view": "filas nuevas -- clic para verlas",
  "Vouchers": "Vales",
  "Authorized": "Autorizados",
  "Grace": "Gracia",
  "New Auth": "Nuevos",
  "Revoked": "Revocados",
  "Loading...": "Cargando...",
  "Could not load the log.": "No se pudo cargar el registro.",
  "Searching...": "Buscando...",
  "Searching entire log...": "Buscando en todo el registro...",
  "Could not search the log.": "No se pudo buscar en el registro.",
  "Back to live mode": "Volver al modo en vivo",
  "Live mode": "Modo en vivo",
  "stopped": "detenido"
}:null;
function tx(text,values){
  var out=(ES&&ES[text])||String(text);
  return values?out.replace(/\{(\w+)\}/g,function(mark,key){return key in values?values[key]:mark}):out;
}
if(ES){
  document.documentElement.lang='es';
  var uiNodes=document.createTreeWalker(document.documentElement,NodeFilter.SHOW_TEXT);
  while(uiNodes.nextNode()){
    var uiText=uiNodes.currentNode.data.trim();
    if(ES[uiText])uiNodes.currentNode.data=uiNodes.currentNode.data.replace(uiText,ES[uiText]);
  }
  ['title','placeholder','aria-label','label'].forEach(function(name){
    document.querySelectorAll('['+name+']').forEach(function(node){
      if(ES[node.getAttribute(name)])node.setAttribute(name,ES[node.getAttribute(name)]);
    });
  });
}
</script>

<script>
(function(){
var API='../api.php';
var ALL=[],CUR=[],fOff=0,fId='',live=true,pTmr=null,grep=false,loading=false,nrc=0;
var PI=1000,MR=5000,RC=1000;
var ctrl=null;
var pCtrl=null,pTo=null,pGen=0,PT=15000;
function fj(url){if(ctrl)ctrl.abort();ctrl=new AbortController();return fetch(url,{signal:ctrl.signal}).then(function(r){return r.json()})}

// Theme follows the panel shell: the stored key on load, a postMessage
// afterwards, so switching theme never reloads the module.
function setDark(on){
  var mod=document.getElementById('uhmod');
  if(on)mod.classList.add('dark');else mod.classList.remove('dark');
}
try{setDark(localStorage.getItem('uh_dm')==='1')}catch(e){}
window.addEventListener('message',function(ev){
  if(ev.data&&typeof ev.data.uhDark==='boolean')setDark(ev.data.uhDark);
});

function esc(s){return String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;')}
function hl(s,q){if(!q)return s;try{var r=new RegExp('('+q.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')+')','gi');return s.split(/(<[^>]+>|&(?:#\d+|#x[\da-fA-F]+|[A-Za-z][A-Za-z0-9]*);)/).map(function(part){return /^(<|&)/.test(part)?part:part.replace(r,'<span class="hl">$1</span>')}).join('')}catch(e){return s}}
var UH_MAC_RE=/([0-9a-f]{2}(?::[0-9a-f]{2}){5})/gi;
function cm(m,q){var s=esc(m);s=s.replace(UH_MAC_RE,'<span class="mc">$1</span>');s=s.replace(/(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})/g,'<span class="ip">$1</span>');s=s.replace(/\b(authorized|voucher|guest|sta|managed)\b/gi,'<span class="kw-ok">$1</span>');s=s.replace(/\b(unauthorized|expired|evicting)\b/gi,'<span class="kw-w">$1</span>');s=s.replace(/\b(pending|skipping|reload)\b/gi,'<span class="kw-n">$1</span>');s=s.replace(/(^|\|)(auth|newauth|unlimited)=/gi,'$1<span class="fld-ok">$2</span>=');s=s.replace(/(^|\|)(grace|revoked|blockdhcp)=/gi,'$1<span class="fld-w">$2</span>=');s=s.replace(/(^|\|)(vouchers|limited|hotspot)=/gi,'$1<span class="fld-i">$2</span>=');return q?hl(s,q):s}
function bi(rows){return rows.map(function(r){r._i=(r.ts+' '+r.level+' '+r.msg).toLowerCase();return r})}
function mf(r){var lv=document.getElementById('uhLv').value;if(lv&&r.level!==lv)return false;var q=(document.getElementById('uhQ').value||'').toLowerCase().trim();if(!grep&&q&&r._i.indexOf(q)===-1)return false;return true}

window.uhAF=function(an){
  var q=(document.getElementById('uhQ').value||'').toLowerCase().trim();
  var t0=performance.now();CUR=ALL.filter(mf);
  document.getElementById('uhST').textContent=(performance.now()-t0).toFixed(1)+' ms';
  var sh=Math.min(CUR.length,RC);
  document.getElementById('uhSh').textContent=sh;
  document.getElementById('uhTo').textContent=ALL.length;
  document.getElementById('uhCN').style.display=CUR.length>RC?'':'none';
  rt(grep?q:q,an||0);
};

function rt(q,an){
  var tb=document.getElementById('uhTB'),em=document.getElementById('uhEM');q=q||'';an=an||0;
  if(!CUR.length){tb.innerHTML='';em.style.display='block';return}
  em.style.display='none';
  var sl=CUR.slice(0,RC);
  tb.innerHTML=sl.map(function(r,i){
    var c=i<an?'nr':'';
    var lc=r.level==='INFO'?'lI':r.level==='WARNING'?'lW':r.level==='ERROR'?'lE':'lI';
    return '<tr class="'+c+'"><td class="ct">'+esc(r.ts)+'</td><td class="cl '+lc+'">'+esc(r.level)+'</td><td class="cm">'+cm(r.msg,q)+'</td></tr>'
  }).join('');
}

function ucs(){
  var bar=document.getElementById('uhCB');
  for(var i=0;i<ALL.length;i++){
    var m=ALL[i].msg.match(/vouchers=(\d+)\|auth=(\d+)\|grace=(\d+)\|newauth=(\d+)\|revoked=(\d+)/);
    if(m){bar.innerHTML='<span class="uh-cp uh-cp-i">'+tx('Vouchers')+' '+m[1]+'</span><span class="uh-cp uh-cp-ok">'+tx('Authorized')+' '+m[2]+'</span><span class="uh-cp uh-cp-w">'+tx('Grace')+' '+m[3]+'</span><span class="uh-cp uh-cp-ok">'+tx('New Auth')+' '+m[4]+'</span><span class="uh-cp '+(parseInt(m[5])>0?'uh-cp-w':'uh-cp-d')+'">'+tx('Revoked')+' '+m[5]+'</span>';return}
  }
}

window.uhRL=function(){
  if(loading)return;uhCG(true);loading=true;document.getElementById('uhER').innerHTML='';cP();ALL=[];CUR=[];fOff=0;nrc=0;
  document.getElementById('uhTB').innerHTML='<tr><td colspan="3" style="text-align:center;padding:40px;color:#90a4ae">'+tx('Loading...')+'</td></tr>';
  var ln=document.getElementById('uhLn').value;
  function showLoadError(message){
    loading=false;
    document.getElementById('uhEM').style.display='none';
    document.getElementById('uhTB').innerHTML='<tr><td colspan="3" class="lE">'+esc(message)+'</td></tr>';
    document.getElementById('uhLL').textContent='ERROR';
  }
  fj(API+'?g=log&a=tail&pos=0&lines='+ln).then(function(d){
    if(d.error){showLoadError(d.error);return}
    ALL=bi(d.rows||[]).reverse();fOff=d.pos||0;fId=d.id||'';uhAF();ucs();loading=false;
    document.getElementById('uhLL').textContent=tx(live?'LIVE':'PAUSED');
    if(live)sP();
  }).catch(function(e){
    if(e&&e.name==='AbortError'){loading=false;return}
    showLoadError(tx('Could not load the log.'));
  });
};

function pRel(){if(pTo){clearTimeout(pTo);pTo=null}pCtrl=null}
// False while the browser is hidden or the panel hides this module's frame.
function shown(){var f=window.frameElement;return !document.hidden&&(!f||getComputedStyle(f).visibility!=='hidden')}
function poll(){
  if(!live||grep||pCtrl||!shown())return;
  var tw=document.getElementById('uhTW'),sp=tw.scrollTop;
  var c=new AbortController(),g=pGen;pCtrl=c;
  pTo=setTimeout(function(){c.abort()},PT);
  fetch(API+'?g=log&a=tail&pos='+fOff+'&lines='+document.getElementById('uhLn').value+'&id='+fId,{signal:c.signal}).then(function(r){return r.json()}).then(function(d){
    if(g!==pGen)return;
    pRel();
    if(d.error)return;
    fId=d.id||'';
    var indicator=document.getElementById('uhLL'),recovering=indicator.textContent==='ERROR';
    indicator.textContent=tx('LIVE');
    if(recovering&&!d.rotated)uhAF(0);
    if(d.rotated&&!d.pos&&!recovering){fOff=0;return}
    if(d.rotated){ALL=[];nrc=0;fOff=d.pos;uhAF(0);ucs()}
    if(!d.rows||!d.rows.length)return;
    var nr=bi(d.rows.reverse());fOff=d.pos;
    if(!nr.length)return;
    ALL=nr.concat(ALL);if(ALL.length>MR)ALL=ALL.slice(0,MR);nrc+=nr.length;
    if(sp>50&&!recovering&&!d.rotated){document.getElementById('uhNC').textContent=nrc;document.getElementById('uhNB').style.display='block'}
    else{uhAF(nr.length);ucs()}
  }).catch(function(){if(pCtrl===c)pRel()});
}
function sP(){cP();pTmr=setInterval(poll,PI)}
function cP(){if(pTmr){clearInterval(pTmr);pTmr=null}pGen++;if(pCtrl)pCtrl.abort();pRel()}

window.uhTL=function(){
  live=!live;var el=document.getElementById('uhLB'),dt=document.getElementById('uhDt'),ll=document.getElementById('uhLL');
  if(live){el.className='uh-live';dt.className='dot pulse';ll.textContent=tx('LIVE');if(!grep)sP()}
  else{el.className='uh-live paused';dt.className='dot';ll.textContent=tx('PAUSED');cP()}
};
window.uhCI=function(){PI=parseInt(document.getElementById('uhIv').value);if(live&&!grep)sP()};

window.uhTG=function(){if(grep)uhCG(false);else uhGS()};
window.uhGS=function(){
  var q=document.getElementById('uhQ').value.trim();if(!q){uhRL();return}
  if(loading)return;loading=true;cP();ALL=[];CUR=[];nrc=0;grep=true;document.getElementById('uhER').innerHTML='';
  var btn=document.getElementById('uhBG');btn.disabled=true;btn.innerHTML='<span class="uh-sp"></span> '+tx('Searching...');
  document.getElementById('uhTB').innerHTML='<tr><td colspan="3" style="text-align:center;padding:40px;color:#90a4ae">'+tx('Searching entire log...')+'</td></tr>';
  fj(API+'?g=log&a=grep&q='+encodeURIComponent(q)).then(function(d){
    if(d.error){searchError(d.error);return}ALL=bi(d.rows||[]).reverse();fOff=d.offset||0;
    document.getElementById('uhGT').textContent=q;document.getElementById('uhGC').textContent=ALL.length;
    document.getElementById('uhGB').style.display='flex';uhAF();ucs();loading=false;sgB();
  }).catch(function(e){if(e&&e.name==='AbortError')return;searchError(tx('Could not search the log.'))});
};
function searchError(message){
  loading=false;uhCG(false);
  document.getElementById('uhER').innerHTML='<span class="uh-cp uh-cp-w">'+esc(message)+'</span>';
}
function sgB(){var b=document.getElementById('uhBG');b.classList.add('grep-on');b.disabled=false;b.title=tx('Back to live mode');b.innerHTML='&#10005; '+tx('Live mode')}
function rgB(){var b=document.getElementById('uhBG');b.classList.remove('grep-on');b.innerHTML=tx('Full log');b.title=tx('Type a term first, then search the log and all its rotations');uhBS()}

// The button only works with a search term, so it stays disabled while the
// box is empty instead of looking active and doing nothing.
window.uhBS=function(){var b=document.getElementById('uhBG');if(grep)return;b.disabled=document.getElementById('uhQ').value.trim()===''};
window.uhCG=function(s){grep=false;document.getElementById('uhGB').style.display='none';rgB();if(!s)uhRL()};
window.uhJT=function(){nrc=0;uhAF(0);requestAnimationFrame(function(){document.getElementById('uhTW').scrollTop=0;document.getElementById('uhNB').style.display='none'})};

function pS(){
  fetch(API+'?g=log&a=status').then(function(r){return r.json()}).then(function(d){
    var dt=document.getElementById('uhSD'),lb=document.getElementById('uhSL');
    if(d.log)document.getElementById('uhLP').textContent=d.log;
    if(d.active){dt.className='sd on';lb.innerHTML='PID '+d.pid+(d.uptime?' . '+d.uptime:'')+(d.mem?' . '+d.mem:'')}
    else{dt.className='sd off';lb.textContent=tx('stopped')}
  }).catch(function(){});
}

document.getElementById('uhQ').addEventListener('input',function(){if(!grep)uhAF()});
document.getElementById('uhQ').addEventListener('keydown',function(e){
  if(e.key==='Escape'){this.value='';if(grep){uhCG(false)}else{uhBS();uhAF()}}
});
document.getElementById('uhLv').addEventListener('change',function(){uhAF()});
document.addEventListener('visibilitychange',function(){
  if(document.hidden)cP();else if(live&&!grep)sP();
});

pS();setInterval(function(){if(shown())pS()},30000);uhBS();uhRL();
})();
</script>
</body>
</html>
