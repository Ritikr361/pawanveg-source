var firebaseConfig = {
    apiKey: $.decrypt($.cookie('XSRF-TOKEN-AK')),
    authDomain: $.decrypt($.cookie('XSRF-TOKEN-AD')),
    databaseURL: $.decrypt($.cookie('XSRF-TOKEN-DU')),
    projectId: $.decrypt($.cookie('XSRF-TOKEN-PI')),
    storageBucket: $.decrypt($.cookie('XSRF-TOKEN-SB')),
    messagingSenderId: $.decrypt($.cookie('XSRF-TOKEN-MS')),
    appId: $.decrypt($.cookie('XSRF-TOKEN-AI')),
    measurementId: $.decrypt($.cookie('XSRF-TOKEN-MI'))
}

firebase.initializeApp(firebaseConfig);

// ---------------------------------------------------------------------------
// Firebase mein login
//
// Pehle panel Firebase mein kabhi login karta hi nahi tha - woh sirf Laravel
// (MySQL) mein login karta tha. Isliye browser Firestore ko ek anjaan aadmi
// ki tarah bulata tha, aur panel tabhi chalta tha jab Firestore poori duniya
// ke liye khula ho.
//
// Ab layout se ek custom token aata hai (server par service account se banaya
// gaya, jisme admin: true ka nishaan hai). Usse Firebase mein asli login hota
// hai, aur Firestore ke rules use pehchan lete hain.
//
// signInWithCustomToken se PEHLE hi call kar dete hain taaki Firestore ki
// pehli query se pehle login shuru ho jaye. Firestore SDK apni request bhejne
// se pehle auth ka intezaar karta hai, isliye kram sahi rehta hai.
// ---------------------------------------------------------------------------
if (typeof window.__FB_CUSTOM_TOKEN__ === 'string' && window.__FB_CUSTOM_TOKEN__.length > 0) {
    window.__FB_AUTH_READY__ = firebase.auth()
        .signInWithCustomToken(window.__FB_CUSTOM_TOKEN__)
        .then(function (cred) {
            console.log('[Pawanveg] Firebase login ho gaya, uid =', cred.user.uid);
            return cred.user;
        })
        .catch(function (err) {
            console.error('[Pawanveg] Firebase login nahi hua:', err.code, err.message);
            return null;
        });
} else {
    window.__FB_AUTH_READY__ = Promise.resolve(null);
}
