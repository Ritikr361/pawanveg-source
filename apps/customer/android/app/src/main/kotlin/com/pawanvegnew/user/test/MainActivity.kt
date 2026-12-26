package com.pawanvegnew.user.test

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    // =======================================================================
    //  PLAY STORE SEEDHA KHOLNE KE LIYE (1 Sep 2026)
    //
    //  Home ke "Order Non-Veg" (Kukdukoo) aur "Book a Ride" (Papto) button
    //  isse chalte hain.
    //
    //  Pehle ye kaam `url_launcher` se `market://details?id=...` bhej kar
    //  hota tha. Phone par jaanchne par pata chala ki us par Android
    //  **"Open with" ka chooser** khol deta hai — kyunki `market:` ko ek se
    //  zyada store handle karte hain. Test wale Samsung (Korean model) par
    //  teen aa gaye: One Store, Galaxy Store aur Google Play. Grahak ko
    //  chunna padta, aur galat store chun le to kuch milta hi nahi.
    //
    //  Isliye ab Intent par `setPackage("com.android.vending")` lagta hai —
    //  seedha Play Store, koi chooser nahi. Play na ho (kuch phone par sach
    //  mein nahi hota) to browser wala link, jise Android khud sambhal leta
    //  hai.
    // =======================================================================
    private val PLAY_CHANNEL = "pawanveg/play_store"
    private val PLAY_PACKAGE = "com.android.vending"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PLAY_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "kholo") {
                val pkg = call.argument<String>("package")
                if (pkg.isNullOrBlank()) {
                    result.error("NO_PACKAGE", "package nahi mila", null)
                } else {
                    result.success(playStoreKholo(pkg))
                }
            } else {
                result.notImplemented()
            }
        }
    }

    /** Seedha Play Store par us app ka page. Na khule to browser. */
    private fun playStoreKholo(pkg: String): Boolean {
        try {
            val i = Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$pkg"))
            i.setPackage(PLAY_PACKAGE)          // <- chooser isi se nahi aata
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
            return true
        } catch (e: Exception) {
            try {
                val i = Intent(
                    Intent.ACTION_VIEW,
                    Uri.parse("https://play.google.com/store/apps/details?id=$pkg")
                )
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(i)
                return true
            } catch (e2: Exception) {
                return false
            }
        }
    }
}
