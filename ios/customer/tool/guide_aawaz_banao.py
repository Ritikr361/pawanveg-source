# -*- coding: utf-8 -*-
r"""
guide_aawaz_banao.py — grahak app ke Hindi guide ki saari aawaz banata hai.

  python tool\guide_aawaz_banao.py            # sirf nayi / badli line
  python tool\guide_aawaz_banao.py --sab      # sab dobara

`lib/guide/guides.dart` padhta hai — har GuideStep ki `hi:` line aur `audio:`
naam — aur `assets/guide/<audio>.mp3` banata hai (Gemini TTS, aawaz "Kore").

Line badli ya nahi, ye `assets/guide/_hash.json` se pata chalta hai: text
badla to wahi file dobara banti hai, baaki chhoot jaati hain (free tier par
ek line ~20-30 sec leti hai).

Aawaz: Google Cloud TTS "hi-IN-Chirp3-HD-Kore" (pawanveg-official ki billing).
"""
import hashlib, json, os, re, subprocess, sys, tempfile, time

import base64, urllib.request, urllib.error

# Google Cloud Text-to-Speech, aawaz "hi-IN-Chirp3-HD-Kore" (wahi Kore jo Gemini mein).
# Gemini ki free key din mein sirf 10 line deti thi (7 Oct 2026) — Cloud TTS
# pawanveg-official project ki billing (GCP credit) par chalta hai.
SA = r"D:/Pawanveg Food With Claude/SECRETS/pawanveg-official-write.json"
NODE_MODS = r"D:/Pawanveg Food With Claude/firebase/functions/node_modules"
_token = None

def token():
    global _token
    if _token is None:
        js = ("module.paths.push(process.argv[1]);const a=require('firebase-admin');"
              "a.credential.cert(require(process.argv[2])).getAccessToken().then(t=>process.stdout.write(t.access_token))")
        _token = subprocess.run(["node", "-e", js, NODE_MODS, SA], capture_output=True, text=True, check=True).stdout.strip()
    return _token

def bolo(text, out_mp3):
    body = {"input": {"text": text},
            "voice": {"languageCode": "hi-IN", "name": "hi-IN-Chirp3-HD-" + VOICE},
            "audioConfig": {"audioEncoding": "MP3", "speakingRate": 0.92}}
    req = urllib.request.Request("https://texttospeech.googleapis.com/v1/text:synthesize",
                                 json.dumps(body).encode("utf-8"),
                                 {"Content-Type": "application/json", "Authorization": "Bearer " + token(),
                                  "x-goog-user-project": "pawanveg-official"})
    try:
        d = json.load(urllib.request.urlopen(req, timeout=60))
    except urllib.error.HTTPError as e:
        print("  HTTP", e.code, e.read().decode()[:200]); return False
    open(out_mp3, "wb").write(base64.b64decode(d["audioContent"]))
    return True

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "lib", "guide", "guides.dart")
OUT = os.path.join(ROOT, "assets", "guide")
HASH = os.path.join(OUT, "_hash.json")
VOICE = "Kore"
STYLE = ("Ek madad karne wali didi ki tarah, pyaar se, dheere aur saaf Hindi mein bolo — "
         "jaise kisi chhote dukaanwale ko phone chalana sikha rahi ho. Shabd saaf, jaldi mat karo.")

def lines():
    src = open(SRC, encoding="utf-8").read()
    # GuideStep(... hi: '...', ... audio: '...') — ek kadam ke andar dono
    parts = src.split("GuideStep(")[1:]
    for body in parts:
        hi = re.search(r"hi:\s*'((?:[^'\\]|\\.)*)'", body)
        au = re.search(r"audio:\s*'([a-z0-9_]+)'", body)
        if hi and au:
            yield au.group(1), hi.group(1).replace("\\'", "'")

def main():
    sab = "--sab" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    purana = json.load(open(HASH, encoding="utf-8")) if os.path.exists(HASH) else {}
    naya, kaam = {}, []
    for audio, hi in lines():
        h = hashlib.sha1(("cloud-" + VOICE + hi).encode("utf-8")).hexdigest()[:12]
        naya[audio] = h
        mp3 = os.path.join(OUT, audio + ".mp3")
        if sab or purana.get(audio) != h or not os.path.exists(mp3):
            kaam.append((audio, hi, mp3))
    print(f"{len(naya)} line, {len(kaam)} banani hain")
    for n, (audio, hi, mp3) in enumerate(kaam, 1):
        wav = os.path.join(tempfile.gettempdir(), f"guide_{audio}_kachcha.mp3")
        for koshish in range(4):
            if bolo(hi, wav):
                break
            time.sleep(5 * (koshish + 1))
        else:
            print(f"  ❌ {audio} nahi bani — baad mein dobara chalao"); naya.pop(audio, None); continue
        # 0.25 sec shuru mein chuppi, mono 24k, chhoti mp3 (~10-20 KB)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav,
                        "-af", "adelay=250,loudnorm=I=-16:TP=-1.5",
                        "-ac", "1", "-ar", "24000", "-b:a", "40k", mp3], check=True)
        os.remove(wav)
        print(f"  [{n}/{len(kaam)}] {audio}.mp3")
        json.dump({**purana, **{k: v for k, v in naya.items() if os.path.exists(os.path.join(OUT, k + '.mp3'))}},
                  open(HASH, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    # Jo line ab guide mein nahi rahi, uski purani mp3 hatao
    for f in os.listdir(OUT):
        if f.endswith(".mp3") and f[:-4] not in naya:
            os.remove(os.path.join(OUT, f)); print("  hataya:", f)
    json.dump(naya, open(HASH, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    print("ho gaya")

if __name__ == "__main__":
    main()
