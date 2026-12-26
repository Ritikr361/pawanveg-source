package com.pawanveg.driver.test

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// ===========================================================================
//  ORDER ALERT — 30 Sep 2026 ko "call jaisa" alert WAPAS aaya (halka roop)
//
//  17 Aug ko poora alert hataya gaya tha (teen Play declaration ki wajah se).
//  Sachin ne 30 Sep ko wapas maanga. Is baar sirf WAHI rakha hai jo zaroori
//  hai — ek hi permission `USE_FULL_SCREEN_INTENT`:
//
//    - NAHI: SYSTEM_ALERT_WINDOW (OrderAlertReceiver wala rasta — phone
//      unlock ho tab bhi app khud saamne aana). Us haalat mein ab heads-up
//      notification FLAG_INSISTENT se bajta rehta hai, wahi kaafi hai.
//    - NAHI: DukaanKhuliService / BootReceiver / battery ki chhoot.
//
//  Yahan kya hai:
//    1. Full-screen notification se activity khule to lock screen ke UPAR
//       dikhana aur screen jagana (sirf us waqt — hamesha nahi).
//    2. "pawanveg/order_alert" channel: full-screen ki ijaazat hai ya nahi,
//       uski setting kholna, aur alert band hone par lock-screen wale flag
//       wapas hatana.
//
//  Ghanti yahan NAHI bajti — notification khud FLAG_INSISTENT se baar-baar
//  bajta hai (res/raw/new_order.mp3). Alert screen use band/chup karti hai.
// ===========================================================================
class MainActivity : FlutterFragmentActivity() {
    private val ALERT_CHANNEL = "pawanveg/order_alert"
    private val BATTERY_CHANNEL = "pawanveg/battery"
    private val LOCATION_CHANNEL = "pawanveg/location_seva"

    override fun onCreate(savedInstanceState: Bundle?) {
        // super se PEHLE — taaki pehla frame hi lock screen ke upar bane
        if (isOrderAlertIntent(intent)) lockScreenPar(true)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        if (isOrderAlertIntent(intent)) lockScreenPar(true)
        super.onNewIntent(intent)
    }

    /**
     * Ye intent naye order ke notification (ya uske full-screen) se aaya hai?
     * flutter_local_notifications apne notification par action
     * "SELECT_NOTIFICATION" aur "payload" (JSON) lagata hai.
     */
    private fun isOrderAlertIntent(i: Intent?): Boolean {
        if (i == null || i.action != "SELECT_NOTIFICATION") return false
        val payload = i.getStringExtra("payload") ?: return false
        return ORDER_TYPES.any { payload.contains("\"type\":\"$it\"") }
    }

    /**
     * Lock screen ke upar dikhana + screen jagaye rakhna — sirf alert ke
     * waqt. Alert band hote hi Flutter `lockScreenChhodo` bulata hai, warna
     * poora app hamesha lock screen ke upar khulta rehta.
     */
    private fun lockScreenPar(chalu: Boolean) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(chalu)
                setTurnScreenOn(chalu)
            } else {
                @Suppress("DEPRECATION")
                val f = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                if (chalu) window.addFlags(f) else window.clearFlags(f)
            }
            if (chalu) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        } catch (e: Exception) {
            // kabhi crash nahi — notification to bajta hi rahega
        }
    }

    companion object {
        /** Dart ke `_isOrderNotification` se milta-julta */
        private val ORDER_TYPES = listOf("new_order_driver", "order_placed", "schedule_order")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ALERT_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                // Android 14+ par ye ijaazat food app ko apne aap nahi milti
                "canUseFullScreenIntent" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        result.success(nm.canUseFullScreenIntent())
                    } else {
                        result.success(true)
                    }
                }
                "openFullScreenIntentSettings" -> {
                    result.success(fullScreenSettingKholo())
                }
                // Alert band — lock screen wale flag hatao
                "lockScreenChhodo" -> {
                    lockScreenPar(false)
                    result.success(true)
                }
                // "View Order" dabaya — PIN/pattern ho to wo maango
                "unlockMaango" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                            km.requestDismissKeyguard(this, null)
                        }
                    } catch (e: Exception) {
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // =======================================================================
        //  BATTERY / AUTO-START — 4 Oct 2026
        //  Oppo/Vivo/Realme/OnePlus/Xiaomi ka battery system ("Osense" jaisa)
        //  background app ko FREEZE kar deta hai — location ki foreground service
        //  chalti rehti hai par Flutter jam jaata hai aur location Firestore tak
        //  nahi pahunchti (4 Oct ko test phone CPH2613 par pakda). Rider ko ek
        //  baar setting chalu karni padti hai — ye channel wo setting kholta hai.
        //  REQUEST_IGNORE_BATTERY_OPTIMIZATIONS permission JAAN-BOOJH KAR nahi
        //  (Play ki shart) — sirf setting ka parda kholte hain, rider khud chunta hai.
        // =======================================================================
        // 25 Oct 2026: online rehne tak location — LocationSeva.kt dekho
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCATION_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "chalu" -> result.success(LocationSeva.chalu(this, call.argument<Int>("doori") ?: 20))
                "band" -> {
                    LocationSeva.band(this)
                    result.success(true)
                }
                // 25 Oct 2026: "Display over other apps" — OrderUparReceiver.kt
                "overlayHai" -> result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this))
                "overlayMaango" -> {
                    try {
                        val i = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(i)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(appSettingKholo())
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BATTERY_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "kampani" -> result.success(Build.MANUFACTURER ?: "")
                "batteryChhootHai" -> {
                    try {
                        val pm = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "batterySettingKholo" -> result.success(appSettingKholo())
                "autoStartKholo" -> result.success(autoStartKholo())
                else -> result.notImplemented()
            }
        }
    }

    /** App ki apni setting — wahin "Battery" milti hai (har kampani mein) */
    private fun appSettingKholo(): Boolean {
        return try {
            val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            i.data = Uri.parse("package:$packageName")
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
            true
        } catch (e: Exception) {
            false
        }
    }

    /** Kampani ka "Auto-start" wala parda — jo pehla khul jaye. Na mile to false. */
    private fun autoStartKholo(): Boolean {
        val parde = listOf(
            "com.miui.securitycenter" to "com.miui.permcenter.autostart.AutoStartManagementActivity",
            "com.coloros.safecenter" to "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            "com.coloros.safecenter" to "com.coloros.safecenter.startupapp.StartupAppListActivity",
            "com.oplus.safecenter" to "com.oplus.safecenter.permission.startup.StartupAppListActivity",
            "com.oppo.safe" to "com.oppo.safe.permission.startup.StartupAppListActivity",
            "com.vivo.permissionmanager" to "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
            "com.iqoo.secure" to "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity",
            "com.huawei.systemmanager" to "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
            "com.oneplus.security" to "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity",
            "com.letv.android.letvsafe" to "com.letv.android.letvsafe.AutobootManageActivity",
            "com.asus.mobilemanager" to "com.asus.mobilemanager.powersaver.PowerSaverSettings"
        )
        for ((pkg, cls) in parde) {
            try {
                val i = Intent()
                i.component = android.content.ComponentName(pkg, cls)
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(i)   // na ho to ActivityNotFound/Security — agla try
                return true
            } catch (e: Exception) {
            }
        }
        return false
    }

    private fun fullScreenSettingKholo(): Boolean {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val i = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT)
                i.data = Uri.parse("package:$packageName")
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(i)
                return true
            }
        } catch (e: Exception) {
        }
        // Wo parda na ho to app ki notification settings hi sahi
        return try {
            val i = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            i.putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
            true
        } catch (e: Exception) {
            false
        }
    }

}
