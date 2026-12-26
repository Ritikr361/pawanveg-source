# iPhone driver ko naye order ka push — server ke liye namoona

21 Dec 2026. **Sirf namoona hai, kuch deploy nahi kiya.** Server/Cloud Function
badalna owner ki ijaazat se.

## Dikkat

Abhi driver ka order alert **data-only** FCM (`data.type = new_order_driver`)
se jaata hai. Android par app khud notification banata hai. iPhone par:

- App band/peeche ho to data-only message iOS app ko bharose se **nahi jagata**
  (content-available bhi throttle hota hai, app swipe karke band kiya ho to
  bilkul nahi). Yaani notification aayega hi nahi.
- Isliye iPhone ke liye message mein `apns` ka **alert + sound** hona zaroori
  hai. Tab iOS khud notification dikhata hai aur `new_order.caf` (~27 sec)
  bajata hai.

App ki taraf ka kaam ho chuka hai:
- `ios/Runner/new_order.caf` bundle mein hai (Android wali `new_order.mp3` ka
  ~27 sec loop).
- `Runner.entitlements` mein `com.apple.developer.usernotifications.time-sensitive`.
- `notification_service.dart`: iOS par `message.notification` aaya ho to
  background handler dobara notification nahi banata (dohra nahi bajega).
- App khuli ho to poori screen wala alert khud loop mein ghanti bajata hai.

## Namoona (FCM HTTP v1, firebase-admin `messaging.send`)

Android ke liye abhi jo `data` jaata hai wahi rakho; `android` hissa mat
badlo (wahan data-only hi chahiye, warna Android system khud notification bana
dega aur FLAG_INSISTENT wali ghanti nahi bajegi). Sirf `apns` jodo:

```js
const message = {
  token: driverFcmToken,
  data: {
    type: 'new_order_driver',
    orderId: order.id,
    title: 'New order',
    body: `${dukaanNaam} → ${grahakArea} · ₹${kamai}`,
  },
  android: { priority: 'high' },        // jaisa pehle tha, badla nahi
  apns: {
    headers: {
      'apns-priority': '10',             // turant
      'apns-push-type': 'alert',
      'apns-expiration': String(Math.floor(Date.now() / 1000) + 120),
      'apns-collapse-id': order.id,      // ek order = ek notification
    },
    payload: {
      aps: {
        alert: { title: 'New order', body: `${dukaanNaam} → ${grahakArea} · ₹${kamai}` },
        sound: 'new_order.caf',
        'interruption-level': 'time-sensitive',
        'content-available': 1,          // app peeche zinda ho to data bhi mile
        'thread-id': 'orders',
      },
    },
  },
};
await admin.messaging().send(message);
```

### Dhyaan

- Android aur iPhone token alag pehchanne ka tarika abhi nahi hai — upar wala
  ek hi message dono par chal jaata hai: Android `apns` ko anadekha karta hai,
  iPhone `android` ko. Isliye `data` + `apns` ek saath bhejna surakshit hai.
- `topic: 'driver'` wale broadcast par bhi yahi `apns` hissa jodna.
- Chat (`orderChat`, `admin_chat`) ke liye `sound: 'default'`,
  `interruption-level` mat do (`active` default).
- **APNs key (.p8)** Firebase → Project settings → Cloud Messaging → Apple app
  configuration mein daalni padegi (`pawanveg-test` mein abhi, live mein baad
  mein). Iske bina iPhone par koi push nahi aayega.
- `time-sensitive` tabhi kaam karega jab Apple Developer mein App ID par
  "Time Sensitive Notifications" capability chalu ho (Xcode → Signing &
  Capabilities apne aap kar deta hai entitlement dekh kar).
