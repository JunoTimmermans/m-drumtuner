#!/bin/bash
# Maakt de map docs/ (web-app voor GitHub Pages) uit index.html
set -euo pipefail
cd "$(dirname "$0")"; rm -rf docs; mkdir docs
cp android/font.woff2 docs/; touch docs/.nojekyll
cat > docs/manifest.webmanifest <<'M'
{"name":"M-drumtuner","short_name":"M-drumtuner","lang":"nl","start_url":"./","scope":"./","display":"standalone","background_color":"#0a0c0b","theme_color":"#0a0c0b","icons":[{"src":"icon-192.png","sizes":"192x192","type":"image/png"},{"src":"icon-512.png","sizes":"512x512","type":"image/png"},{"src":"icon-512.png","sizes":"512x512","type":"image/png","purpose":"maskable"}]}
M
python3 - <<'P'
import re,hashlib
s=open('index.html').read()
def r(p,b):
    global s
    s,n=re.subn(p,lambda m:b,s); assert n==1,p
r(r'<link rel="stylesheet"[^>]*>','''<link rel="manifest" href="manifest.webmanifest"><link rel="icon" href="icon-192.png"><link rel="apple-touch-icon" href="icon-180.png">
<meta name="theme-color" content="#0a0c0b"><meta name="apple-mobile-web-app-capable" content="yes"><meta name="apple-mobile-web-app-title" content="M-drumtuner"><meta name="apple-mobile-web-app-status-bar-style" content="black">
<style>@font-face{font-family:Archivo;src:url(font.woff2) format("woff2");font-weight:400 800;font-stretch:100% 125%}</style>''')
r(r'</body>',"<script>if('serviceWorker'in navigator)navigator.serviceWorker.register('sw.js').catch(()=>{})</script></body>")
open('docs/index.html','w').write(s)
v=hashlib.sha256(s.encode()).hexdigest()[:10]
open('docs/sw.js','w').write('''// Bewaart de app voor gebruik zonder internet; online wordt altijd eerst de nieuwste versie gehaald
const C='mdt-%s',F=['./','font.woff2','manifest.webmanifest','icon-180.png','icon-192.png','icon-512.png'];
self.addEventListener('install',e=>e.waitUntil(caches.open(C).then(c=>c.addAll(F)).then(()=>self.skipWaiting())));
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x.startsWith('mdt-')&&x!==C).map(x=>caches.delete(x)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{if(e.request.method!=='GET'||new URL(e.request.url).origin!==location.origin)return;
 e.respondWith(fetch(e.request).then(r=>{if(r.ok){const k=r.clone();e.waitUntil(caches.open(C).then(c=>c.put(e.request,k)))}return r}).catch(()=>caches.match(e.request,{ignoreSearch:true}).then(r=>r||(e.request.mode==='navigate'?caches.match('./'):Response.error()))))});
'''%v)
P
node - <<'N'
const{chromium}=require('playwright'),fs=require('fs');(async()=>{const b=await chromium.launch(),p=await b.newPage();const fg='data:image/png;base64,'+fs.readFileSync('android/res/mipmap-xxxhdpi/fg.png','base64');
for(const n of [180,192,512]){await p.setViewportSize({width:n,height:n});await p.setContent(`<body style="margin:0;background:#0a0c0b;overflow:hidden"><img src="${fg}" style="width:122%;margin:-11%;display:block">`);await p.waitForTimeout(100);await p.screenshot({path:`docs/icon-${n}.png`})}await b.close()})()
N
