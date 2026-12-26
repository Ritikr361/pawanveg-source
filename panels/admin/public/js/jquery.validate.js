/*
 * DHYAN DIJIYE: is file ka naam jhootha hai.
 *
 * Naam se jQuery Validate ki library lagti hai, par ismein poora browser-side
 * Firebase config hai, aur poora panel isi par chalta hai (layouts/app.blade.php
 * aur auth/login.blade.php dono ise load karte hain).
 *
 * Pehle ismein jo values thi wo kharab thi:
 *   apiKey            "...St_official" par khatam hoti thi (45 char, asli 39 ka hota hai)
 *   messagingSenderId 214445160798 (kisi aur project ka), asli 996903830655 hai
 *   appId             usi galat project ka
 *
 * Isi wajah se panel ka browser-side Firebase kaam nahi karta tha aur dashboard
 * loading par atak jaata tha. Neeche wali values Firebase Console (Project
 * settings -> Your apps -> web) se li gayi hain.
 *
 * (Firebase ka web apiKey chhupane wali cheez nahi hoti - wo har web page mein
 * khula rehta hai. Suraksha Firestore ke rules se aati hai, key chhupane se nahi.)
 */
var firebaseConfig = {
    apiKey: "YOUR_FIREBASE_API_KEY",
    authDomain: "pawanveg-official.firebaseapp.com",
    databaseURL: "https://pawanveg-official-default-rtdb.firebaseio.com",
    projectId: "pawanveg-official",
    storageBucket: "pawanveg-official.firebasestorage.app",
    messagingSenderId: "996903830655",
    appId: "1:996903830655:web:5804e2dd8a1c53b9a06b4a",
    measurementId: "G-CH51X1SSV2"
};

firebase.initializeApp(firebaseConfig);

// Local ya test panel galti se live database se jud jaye to saaf dikhna chahiye.
if (location.hostname === "localhost" || location.hostname === "127.0.0.1") {
    console.warn("%c[PawanVeg] Ye LOCAL panel hai par LIVE Firebase (pawanveg-official) se juda hua hai.",
                 "background:#c00;color:#fff;padding:2px 6px;font-weight:bold");
}

/* ------------------------------------------------------------------
 * Panel ka Firebase LOGIN (20 Aug 2026 ko joda gaya)
 *
 * Pehle panel Firestore se ek AJNABI ki tarah baat karta tha - kahin bhi
 * sign in hota hi nahi tha. Isliye Firestore par taala lagate hi panel
 * band ho jaata. Ab Laravel har page ke saath ek custom token bhejta hai
 * (sirf logged-in admin ko), aur yahan usse Firebase mein sign in kiya
 * jaata hai.
 *
 * jQuery ka `ready` jaan-boojh kar rok kar rakha jaata hai jab tak login
 * poora na ho. Panel ke 137 page apna Firestore ka kaam `$(document).ready`
 * ke andar karte hain, isliye un sab par ye ek jagah ka gate kaam kar jaata hai.
 * Jo 18 page ready ke bahar kaam karte hain, wo `window.pvFirebaseReady`
 * ka intezaar karte hain (neeche wala promise).
 *
 * PEHREDAAR: agar login kisi wajah se atak jaye to 8 second baad gate khud
 * khol diya jaata hai - panel kabhi khaali screen par nahi atkega.
 * ------------------------------------------------------------------ */
(function () {
    var token = window.PV_FIREBASE_TOKEN;

    if (!token) {
        // Login page par (ya token na ban paane par) kuch nahi karna.
        window.pvFirebaseReady = Promise.resolve(null);
        return;
    }

    var hold = !!(window.jQuery && jQuery.holdReady);
    if (hold) { jQuery.holdReady(true); }

    var released = false;
    function release() {
        if (released) { return; }
        released = true;
        if (hold) { jQuery.holdReady(false); }
    }

    window.pvFirebaseReady = firebase.auth().signInWithCustomToken(token)
        .then(function (cred) {
            console.info('[PawanVeg] Firebase login ho gaya:', cred.user.uid);
            return cred.user;
        })
        .catch(function (err) {
            console.error('[PawanVeg] Firebase login FAIL:', err && err.code, err && err.message);
            return null;
        })
        .then(function (user) { release(); return user; });

    // Pehredaar - login atak jaye to bhi panel khulna chahiye.
    setTimeout(function () {
        if (!released) {
            console.warn('[PawanVeg] Firebase login 8 second mein poora nahi hua - panel bina login ke aage badh raha hai.');
            release();
        }
    }, 8000);
})();

/* ------------------------------------------------------------------
 * Firestore ka PEHREDAAR (20 Aug 2026)
 *
 * Upar wala gate jQuery ke `ready` ko rokta hai, jisse panel ke 137 page
 * apne aap sambhal jaate hain. Par 15 page aise hain jo page khulte hi
 * (ready se pehle) Firestore chala dete hain - reports, chat, orders/print,
 * advertisements, aur khud layouts/app. Un par gate kaam nahi karta.
 *
 * 18 file alag-alag chhedne ke bajaye yahan ek hi jagah ilaaj kiya hai:
 * Firestore ke `.get()` / `.onSnapshot()` waghairah ko lapet diya gaya hai
 * taaki wo khud login ka intezaar kar lein.
 *
 * Ye poori tarah paardarshi hai:
 *   - `.get()` pehle bhi promise deta tha, ab bhi promise hi deta hai
 *   - natija aur error dono waise ke waise aate hain
 *   - `.onSnapshot()` ka unsubscribe pehle jaisa hi chalta hai
 *   - dobara chal jaye to double-wrap nahi hota
 *
 * Fayda: aaj ke 15 page to theek hue hi, aage jo naya page banega wo bhi
 * apne aap sahi rahega - kisi ko yaad rakhne ki zaroorat nahi.
 * ------------------------------------------------------------------ */
(function () {
    if (!window.firebase || !firebase.firestore) { return; }

    var ready = window.pvFirebaseReady || Promise.resolve(null);

    function apnaHai(proto, naam) {
        return Object.prototype.hasOwnProperty.call(proto, naam);
    }

    var classes = [
        firebase.firestore.Query,
        firebase.firestore.CollectionReference,
        firebase.firestore.DocumentReference
    ];

    classes.forEach(function (Ctor) {
        if (!Ctor || !Ctor.prototype) { return; }
        var proto = Ctor.prototype;

        // Promise lautane wale tareeke - seedha lapet do
        ['get', 'set', 'update', 'delete', 'add'].forEach(function (naam) {
            if (!apnaHai(proto, naam) || proto['__pv_' + naam]) { return; }
            var asli = proto[naam];
            proto[naam] = function () {
                var self = this, args = arguments;
                return ready.then(function () { return asli.apply(self, args); });
            };
            proto['__pv_' + naam] = true;
        });

        // onSnapshot promise nahi, unsubscribe wala function lautata hai
        if (apnaHai(proto, 'onSnapshot') && !proto.__pv_onSnapshot) {
            var asliOn = proto.onSnapshot;
            proto.onSnapshot = function () {
                var self = this, args = arguments;
                var unsub = null, band = false;
                ready.then(function () {
                    if (!band) { unsub = asliOn.apply(self, args); }
                });
                return function () {
                    band = true;
                    if (unsub) { unsub(); }
                };
            };
            proto.__pv_onSnapshot = true;
        }
    });
})();
