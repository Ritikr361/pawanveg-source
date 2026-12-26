package com.pawanveg.partner.test

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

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
    private val CHANNEL = "image_saver"

    // =======================================================================
    //  NOTIFICATION SETTINGS SEEDHA KHOLNE KE LIYE (1 Sep 2026)
    //
    //  `permission_handler` ka `openAppSettings()` "App info" wala parda
    //  kholta hai. Stock Android par wahan "Notifications" ki line hoti hai,
    //  par XIAOMI/HyperOS par HOTI HI NAHI — 1 Sep ko Momo Street ke phone
    //  (Redmi 2406ERN9CI, Android 16) par khud dekha. Dukaandar wahan pahunch
    //  kar bhi atak jaata hai.
    //
    //  Isliye ye channel seedha us parde par le jaata hai jahan sabse upar
    //  "Show notifications" ka toggle hota hai.
    // =======================================================================
    private val NOTIF_CHANNEL = "pawanveg/notification_settings"
    private val ALERT_CHANNEL = "pawanveg/order_alert"

    // 16 Oct 2026: order bolte waqt media ki awaaz poori (Sachin: "voice bahut low").
    // Pehle ka volume yaad rakhte hain aur bolna band hote hi wapas.
    private val AWAAZ_CHANNEL = "pawanveg/awaaz"
    private var puranaVolume: Int = -1
    private var puranaAlarm: Int = -1
    private var ghanti: MediaPlayer? = null

    // Order ki ghanti: app ke andar ki file, alarm ki awaaz, audio focus nahi.
    // Doosre app ka notification ise nahi kaat-ta (3 Nov 2026).
    private fun ghantiChalu() {
        if (ghanti?.isPlaying == true) return
        ghanti?.release()
        val id = resources.getIdentifier("new_order", "raw", packageName)
        val fd = resources.openRawResourceFd(id)
        ghanti = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            setDataSource(fd.fileDescriptor, fd.startOffset, fd.length)
            fd.close()
            isLooping = true
            prepare()
            start()
        }
    }

    private fun ghantiBand() {
        ghanti?.release()
        ghanti = null
    }

    override fun onDestroy() {
        ghantiBand()
        super.onDestroy()
    }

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
        private val ORDER_TYPES = listOf("order_placed", "new_order_placed", "schedule_order")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "saveImage") {
                val filePath = call.argument<String>("filePath")
                if (filePath != null) {
                    val success = saveImageToGallery(filePath)
                    result.success(success)
                } else {
                    result.error("INVALID_PATH", "File path is null", null)
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AWAAZ_CHANNEL).setMethodCallHandler { call, result ->
            try {
                val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                when (call.method) {
                    "ghantiChalu" -> {
                        ghantiChalu()
                        result.success(true)
                    }
                    "ghantiBand" -> {
                        ghantiBand()
                        result.success(true)
                    }
                    "full" -> {
                        if (puranaVolume < 0) puranaVolume = am.getStreamVolume(AudioManager.STREAM_MUSIC)
                        // Ghanti ab alarm ki awaaz par bajti hai, wo bhi poori
                        if (puranaAlarm < 0) puranaAlarm = am.getStreamVolume(AudioManager.STREAM_ALARM)
                        am.setStreamVolume(AudioManager.STREAM_ALARM, am.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0)
                        am.setStreamVolume(AudioManager.STREAM_MUSIC, am.getStreamMaxVolume(AudioManager.STREAM_MUSIC), 0)
                        result.success(true)
                    }
                    "wapas" -> {
                        if (puranaVolume >= 0) am.setStreamVolume(AudioManager.STREAM_MUSIC, puranaVolume, 0)
                        if (puranaAlarm >= 0) am.setStreamVolume(AudioManager.STREAM_ALARM, puranaAlarm, 0)
                        puranaAlarm = -1
                        puranaVolume = -1
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.success(false) // DND/silent policy — kabhi crash nahi
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIF_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "kholo") {
                result.success(notificationSettingsKholo())
            } else {
                result.notImplemented()
            }
        }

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
                // 27 Oct 2026: "Display over other apps" — OrderUparReceiver.kt
                "overlayHai" -> result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this))
                "overlayMaango" -> {
                    try {
                        val i = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
                        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(i)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(notificationSettingsKholo())
                    }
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
        // Wo parda na ho to notification settings hi sahi
        return notificationSettingsKholo()
    }

    /// Seedha app ki notification settings. Na khule to "App info" par le
    /// jaate hain — kuch na hone se wo phir bhi behtar hai.
    private fun notificationSettingsKholo(): Boolean {
        try {
            val i = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            i.putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
            return true
        } catch (e: Exception) {
            try {
                val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                i.data = Uri.fromParts("package", packageName, null)
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(i)
                return true
            } catch (e2: Exception) {
                return false
            }
        }
    }

    private fun saveImageToGallery(filePath: String): Boolean {
        val file = File(filePath)
        if (!file.exists()) return false

        val bitmap = BitmapFactory.decodeFile(file.absolutePath)
        val contentValues = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, file.name)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Pawanveg")
        }

        val resolver = this.contentResolver
        return resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, contentValues)?.let {
            resolver.openOutputStream(it)?.use { stream ->
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
            }
            true
        } ?: false
    }
}
