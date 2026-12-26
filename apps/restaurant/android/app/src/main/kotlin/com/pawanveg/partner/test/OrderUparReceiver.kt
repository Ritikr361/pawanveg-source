package com.pawanveg.partner.test

import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.util.Log
import org.json.JSONObject

// ===========================================================================
//  NAYA ORDER — APP KHUD SAAMNE (driver app jaisa) — 27 Oct 2026
// ---------------------------------------------------------------------------
//  Sachin: "top screen order alert wala kaam dukaan app mein bhi, jaisa
//  driver app mein kiya". Driver wala OrderUparReceiver.kt (6a80d89) hi hai.
//
//  Poori-screen alert (orderAlertData) pehle se hai, par sirf app SAAMNE ho
//  tab khulta tha. Dukaandar YouTube/WhatsApp chala raha ho ya phone lock ho
//  to sirf notification bajta tha.
//
//  Ab: FCM ka naya-order message aate hi ye receiver MainActivity ko wahi
//  intent bhejta hai jo notification tap karne par jaata hai
//  (SELECT_NOTIFICATION + payload). Isse:
//    - MainActivity lock screen ke upar khulta hai (isOrderAlertIntent)
//    - flutter_local_notifications payload Dart ko deta hai -> openOrderAlert
//
//  Background se activity kholna Android tabhi deta hai jab app ke paas
//  "Display over other apps" (SYSTEM_ALERT_WINDOW) ho — dukaandar ek baar
//  setting mein chalu karta hai. Na ho to kuch nahi, notification pehle jaisa
//  bajta hai. USE_FULL_SCREEN_INTENT JAAN-BOOJH KAR NAHI (8 Oct: Play sirf
//  calling/alarm app ko deta hai).
//
//  Firebase ka apna receiver bhi isi broadcast ko leta hai (notification wahi
//  banata hai) — ye uske SAATH chalta hai, uski jagah nahi.
// ===========================================================================
class OrderUparReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, intent: Intent) {
        try {
            val ex = intent.extras ?: return
            val type = ex.getString("type") ?: return
            if (type !in ORDER_TYPES) return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(c)) return
            // App pehle se saamne hai — Dart ka onMessage khud alert kholta hai
            val m = ActivityManager.RunningAppProcessInfo()
            ActivityManager.getMyMemoryState(m)
            if (m.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND) return

            val data = JSONObject()
            for (k in ex.keySet()) {
                if (k.startsWith("google.") || k.startsWith("gcm.") || k == "from" || k == "collapse_key") continue
                ex.getString(k)?.let { data.put(k, it) }
            }
            val khol = Intent(c, MainActivity::class.java).apply {
                action = "SELECT_NOTIFICATION"
                putExtra("payload", data.toString())
                putExtra("notificationId", (ex.getString("orderId") ?: "").hashCode() and 0x7fffffff)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            }
            c.startActivity(khol)
            Log.i("OrderUpar", "naya order — app saamne laaya (${ex.getString("orderId")})")
        } catch (e: Exception) {
            Log.w("OrderUpar", "app saamne nahi la paye: ${e.message}")
        }
    }

    companion object {
        /** MainActivity.ORDER_TYPES jaisa */
        private val ORDER_TYPES = listOf("order_placed", "new_order_placed", "schedule_order")
    }
}
