#!/bin/bash
# Bouwt M-drumtuner.apk met de Ubuntu-pakketten aapt, apksigner, zipalign, dalvik-exchange en libandroid-23-java
set -euo pipefail
cd "$(dirname "$0")"; unset JAVA_TOOL_OPTIONS
J=/usr/lib/android-sdk/platforms/android-23/android.jar; rm -rf build; mkdir -p build/{assets,classes}
[ -f font.woff2 ] || { u=$(curl -sf -A 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36' 'https://fonts.googleapis.com/css2?family=Archivo:wdth,wght@100..125,400..800&display=swap'|grep -o 'https://[^)]*woff2'|tail -1); curl -sf "$u" -o font.woff2; }
cp font.woff2 build/assets/
python3 - <<'P'
import re
s=open('../index.html').read()
def r(p,b):
    global s
    s,n=re.subn(p,lambda m:b,s); assert n==1,p
r(r'<link rel="stylesheet"[^>]*>','<style>@font-face{font-family:Archivo;src:url(font.woff2) format("woff2");font-weight:400 800;font-stretch:100% 125%}</style>')
r(r"framed\?'De microfoon is hier geblokkeerd.*?herlaad de pagina\.'","'De microfoon is geweigerd. Sta hem toe bij Instellingen, Apps, M-drumtuner, Rechten en druk opnieuw op Start.'")
r(r"let began=0,heard=false;","let began=0,heard=false;\nself.stopMic=()=>{if(stream)stop('De microfoon is uitgezet omdat je de app verliet.')};")
open('build/assets/index.html','w').write(s)
P
javac -nowarn -source 8 -target 8 -bootclasspath $J -d build/classes $(find src -name '*.java') 2>&1 | grep -v '^warning\|^Note\|warnings$' || true
dalvik-exchange --dex --min-sdk-version=24 --output=build/classes.dex build/classes
aapt package -f -M AndroidManifest.xml -S res -A build/assets -I $J -0 arsc -F build/a.apk
(cd build && aapt add a.apk classes.dex >/dev/null)
zipalign -f 4 build/a.apk build/b.apk
[ -f sleutel.jks ] || { head -c 18 /dev/urandom|base64|tr -d '\n' > sleutel.txt; keytool -genkeypair -keystore sleutel.jks -storepass:file sleutel.txt -alias app -keyalg RSA -keysize 2048 -validity 10950 -dname CN=M-drumtuner 2>/dev/null; chmod 600 sleutel.*; }
apksigner sign --ks sleutel.jks --ks-pass file:sleutel.txt --out ../M-drumtuner.apk build/b.apk
rm -f ../M-drumtuner.apk.idsig
