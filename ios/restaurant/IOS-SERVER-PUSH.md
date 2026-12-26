# iPhone dukaan ko order ka push — server ke liye namoona

21 Dec 2026. **Ye sirf namoona hai — kuch deploy nahi kiya.** Android ka payload bilkul mat badlo.

## Kyun

Android par server DATA-ONLY message bhejta hai, app khud notification banata hai aur
`res/raw/new_order.mp3` (FLAG_INSISTENT) bajata hai.

iPhone par app background/band ho to Dart code chalne ki guarantee nahi (data-only push ko iOS
dabata/der se deta hai). Isliye iPhone ke token par push mein **`apns` hissa** chahiye — iOS khud
banner dikhayega aur app ke andar judi ghanti `new_order.caf` (~27 sec) bajayega.

## FCM HTTP v1 — naya order (sirf iOS token ke liye `apns` jodo)

```json
{
  "message": {
    "token": "<dukaan ka FCM token>",
    "notification": {
      "title": "New order",
      "body": "Order #1234 - Rs 450"
    },
    "data": {
      "type": "order_placed",
      "orderId": "<orderId>",
      "title": "New order",
      "body": "Order #1234 - Rs 450"
    },
    "apns": {
      "headers": {
        "apns-priority": "10",
        "apns-push-type": "alert"
      },
      "payload": {
        "aps": {
          "alert": { "title": "New order", "body": "Order #1234 - Rs 450" },
          "sound": "new_order.caf",
          "interruption-level": "time-sensitive",
          "thread-id": "naya_order",
          "content-available": 1
        }
      }
    }
  }
}
```

- `sound` ka naam bilkul `new_order.caf` (Runner mein yahi file hai). Galat naam = default "ting".
- `interruption-level: time-sensitive` — Focus/DND mein bhi aata hai. Iske liye app mein
  entitlement `com.apple.developer.usernotifications.time-sensitive` laga hai; Apple Developer
  par App ID mein "Time Sensitive Notifications" capability chalu karni hogi.
- `notification` + `apns.aps.alert` hone par app ka background handler iPhone par **dobara
  notification nahi banata** (notification_service.dart mein rok hai), to do ghanti nahi bajengi.
- `content-available: 1` se app thoda jaagti hai (badge/data ke liye); iske bharose ghanti mat rakho.

## Android aur iPhone token alag kaise pehchanein

Abhi user doc mein token ke saath platform nahi likha jaata. Do raaste:
1. **Asaan**: har message mein `apns` hissa jod do — Android device `apns` ko andekha karta hai.
   PAR `notification` hissa jodne se Android par system notification banega aur app ka apna
   (insistent ghanti wala) notification nahi banega jab app background mein ho. Isliye Android
   ke liye `notification` mat jodo.
2. **Sahi**: app login par `fcmPlatform: "ios" | "android"` save kare (ye abhi code mein NAHI
   hai — jab server ka kaam ho tab saath mein jodna), server iOS ke liye upar wala payload aur
   Android ke liye purana data-only payload bheje.

Topic `restaurant` par jaane wale message bhi isi tarah `apns` ke saath.

## Seema (iOS ki)

- Ghanti max ~30 sec ek baar. Android jaisa "jab tak koi dekhe tab tak" loop iPhone par
  background mein mumkin nahi. App khuli ho to app khud loop mein bajati hai (audioplayers).
- Critical Alert (silent switch todne wala) ke liye Apple se alag entitlement maangna padta hai —
  food dukaan ko milna mushkil, isliye nahi lagaya.
