package com.pawanveg.driver.test

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FieldValue
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.ListenerRegistration

// ===========================================================================
//  DRIVER KI LOCATION — ONLINE RAHNE TAK, APP BAND HO TAB BHI (25 Oct 2026)
// ---------------------------------------------------------------------------
//  Sachin: "jab tak online hai location milni hi milni chahiye, chahe app
//  background mein band ho." Faisla: SIRF ONLINE rehne tak — offline hote hi
//  band (Play ki shart aur rider ka bharosa, dono ke liye).
//
//  Pehle location Dart ke geolocator stream se jaati thi. Rider ne app swipe
//  karke band ki, ya Samsung/Xiaomi ne app maari, to Flutter engine ke saath
//  stream bhi mar jaati thi. Ab ye NATIVE service hai — Flutter ke bina
//  chalti hai, aur seedha Firestore mein likhti hai (wahi FirebaseAuth login,
//  wahi `users/{uid}` ke teen field jo Dart likhta tha).
//
//  Kab rukti hai:
//    - Dart `band` bulaye (Offline switch / logout)
//    - users/{uid}.isActive false ho jaye (panel ya chaukidar ne offline kiya)
//    - login hi na ho
//  ACCESS_BACKGROUND_LOCATION NAHI hai (25 Oct, Play ka khatra) — isliye
//  service sirf app ke khule hote shuru hoti hai (Dart `chalu`). Swipe karke
//  band karne par bhi chalti rehti hai (Samsung par jaancha). Phone restart ya
//  system ne maara to rider ke app kholne par hi wapas.
// ===========================================================================
class LocationSeva : Service() {

    private val fused by lazy { LocationServices.getFusedLocationProviderClient(this) }
    private var chalRahi = false
    private var doori = 20
    private var aakhri: android.location.Location? = null
    private var aakhriKab = 0L
    private var userSun: ListenerRegistration? = null

    private val callback = object : LocationCallback() {
        override fun onLocationResult(r: LocationResult) {
            val l = r.lastLocation ?: return
            // Chal raha ho to har `doori` meter par; ruka ho to bhi har 1 minute —
            // server ka locationPehredaar 5 min purani location par "Location paused" bhejta hai
            val ab = System.currentTimeMillis()
            val pichhli = aakhri
            if (pichhli != null && l.distanceTo(pichhli) < doori && ab - aakhriKab < 60_000L) return
            aakhri = l
            aakhriKab = ab
            val uid = FirebaseAuth.getInstance().currentUser?.uid
            if (uid == null) {
                band("login nahi")
                return
            }
            FirebaseFirestore.getInstance().collection("users").document(uid).update(
                mapOf(
                    "location" to mapOf("latitude" to l.latitude, "longitude" to l.longitude),
                    "rotation" to l.bearing.toDouble(),
                    "locationUpdatedAt" to FieldValue.serverTimestamp(),
                )
            ).addOnFailureListener { Log.w(TAG, "Firestore mein nahi likh paye: ${it.message}") }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_BAND) {
            band("Dart ne kaha")
            return START_NOT_STICKY
        }
        // intent null = system ne maar kar dobara chalaya (START_STICKY)
        if (!onlineThi(this)) {
            band("rider online nahi tha")
            return START_NOT_STICKY
        }
        val doori = intent?.getIntExtra(EXTRA_DOORI, 0)?.takeIf { it > 0 } ?: doori(this)
        try {
            shuruKaro(doori)
        } catch (e: Exception) {
            // Background se location FGS ki ijaazat na mile (sirf "app chalate waqt"
            // wali permission) to Android SecurityException deta hai — chup-chaap ruko
            Log.w(TAG, "shuru nahi ho payi: ${e.message}")
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    private fun shuruKaro(doori: Int) {
        this.doori = doori
        val n = notification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
        } else {
            startForeground(NOTIF_ID, n)
        }
        if (chalRahi) return
        if (ContextCompat.checkSelfPermission(this, android.Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
            band("location ki permission nahi")
            return
        }
        val req = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, 10_000L)
            .setMinUpdateIntervalMillis(5_000L)
            .build()
        fused.requestLocationUpdates(req, callback, Looper.getMainLooper())
        chalRahi = true
        isActiveSuno()
        Log.i(TAG, "chalu (har $doori m / 10 sec)")
    }

    /** Panel ya server ne offline kiya to yahin ruk jao — Dart ka intezaar nahi */
    private fun isActiveSuno() {
        val uid = FirebaseAuth.getInstance().currentUser?.uid ?: return band("login nahi")
        userSun?.remove()
        userSun = FirebaseFirestore.getInstance().collection("users").document(uid)
            .addSnapshotListener { snap, _ ->
                if (snap != null && snap.exists() && snap.getBoolean("isActive") != true) {
                    band("isActive false")
                }
            }
    }

    private fun band(kyun: String) {
        Log.i(TAG, "band: $kyun")
        onlineLikho(this, false)
        try { fused.removeLocationUpdates(callback) } catch (_: Exception) {}
        userSun?.remove()
        userSun = null
        chalRahi = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) stopForeground(STOP_FOREGROUND_REMOVE) else @Suppress("DEPRECATION") stopForeground(true)
        stopSelf()
    }

    override fun onDestroy() {
        try { fused.removeLocationUpdates(callback) } catch (_: Exception) {}
        userSun?.remove()
        super.onDestroy()
    }

    private fun notification(): Notification {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, "Online — location", NotificationManager.IMPORTANCE_LOW).apply {
                    description = "Shown while you are online and your location is shared"
                    setShowBadge(false)
                }
            )
        }
        val khol = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(this, 0, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_order)
            .setContentTitle("You are online")
            .setContentText("Your location is shared until you go offline.")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(khol)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }

    companion object {
        private const val TAG = "LocationSeva"
        private const val CHANNEL = "pawanveg_online_location"
        private const val NOTIF_ID = 4711
        private const val PREFS = "location_seva"
        const val ACTION_BAND = "com.pawanveg.driver.LOCATION_BAND"
        const val EXTRA_DOORI = "doori"

        fun onlineThi(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean("online", false)
        private fun doori(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt("doori", 20)
        fun onlineLikho(c: Context, online: Boolean, doori: Int? = null) {
            val e = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean("online", online)
            if (doori != null) e.putInt("doori", doori)
            e.apply()
        }

        /** Dart se: Online hua. App saamne hai, isliye FGS shuru karna jaayaz hai. */
        fun chalu(c: Context, doori: Int): Boolean {
            return try {
                onlineLikho(c, true, doori)
                val i = Intent(c, LocationSeva::class.java).putExtra(EXTRA_DOORI, doori)
                ContextCompat.startForegroundService(c, i)
                true
            } catch (e: Exception) {
                Log.w(TAG, "chalu nahi hui: ${e.message}")
                false
            }
        }

        fun band(c: Context) {
            onlineLikho(c, false)
            try {
                c.startService(Intent(c, LocationSeva::class.java).setAction(ACTION_BAND))
            } catch (_: Exception) {
                // service chal hi nahi rahi thi — background se startService mana hai, koi baat nahi
            }
        }
    }
}
