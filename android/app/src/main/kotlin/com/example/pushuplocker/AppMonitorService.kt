package com.example.pushuplocker

import android.app.*
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import org.json.JSONObject
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat

/**
 * Foreground service that monitors which app is currently in the foreground
 * using UsageStatsManager, and triggers the lock screen when a locked app
 * is detected.
 *
 * Communication with Flutter happens via [MainActivity] using MethodChannel.
 */
class AppMonitorService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var isMonitoring = false

    // Grace Period Inactivity Session State (now per-package)
    private val unlockedApps = mutableMapOf<String, Long>() // pkg -> leaveTime
    private val INACTIVITY_GRACE_PERIOD_MS = 60_000L // 1 minute allowed away

    // Cooldown: minimum ms between two consecutive lock triggers (prevents spam)
    private var lastTriggerTime: Long = 0L
    private val triggerCooldownMs: Long = 5_000L // 5 seconds

    // Polling interval
    private val pollIntervalMs: Long = 1_000L

    // ── Polling Runnable ────────────────────────────────────────────────────────

    private val pollRunnable = object : Runnable {
        override fun run() {
            if (isMonitoring) {
                checkForegroundApp()
                handler.postDelayed(this, pollIntervalMs)
            }
        }
    }

    // ── Lifecycle ───────────────────────────────────────────────────────────────

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildPersistentNotification())
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                loadLockedAppsFromPrefs()
                startMonitoring()
            }
            ACTION_STOP -> {
                stopMonitoringLoop()
                lockedApps.clear()
                stopSelf()
            }
            ACTION_REPORT_UNLOCKED -> {
                val pkg = intent.getStringExtra(EXTRA_LOCKED_PACKAGE)
                if (pkg != null) {
                    unlockedApps[pkg] = 0L // 0 means actively being used after unlock
                }
                return START_STICKY
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        stopMonitoringLoop()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    // ── Monitoring Logic ────────────────────────────────────────────────────────

    private fun startMonitoring() {
        if (isMonitoring) return
        isMonitoring = true
        handler.post(pollRunnable)
    }

    private fun stopMonitoringLoop() {
        isMonitoring = false
        handler.removeCallbacks(pollRunnable)
    }

    private fun checkForegroundApp() {
        if (lockedApps.isEmpty()) return
        val currentApp = getForegroundApp() ?: return

        // Ignore if it's our own app (lock screen is showing or user is in our app)
        if (currentApp == packageName) return

        val now = System.currentTimeMillis()

        // 1. Manage Grace Periods for all currently "unlocked" apps
        val iterator = unlockedApps.entries.iterator()
        while (iterator.hasNext()) {
            val entry = iterator.next()
            val pkgName = entry.key
            val leaveTime = entry.value

            if (currentApp == pkgName) {
                // User is in the unlocked app, reset leave timer
                unlockedApps[pkgName] = 0L
            } else {
                // User is NOT in this unlocked app
                if (leaveTime == 0L) {
                    // Just left
                    unlockedApps[pkgName] = now
                } else {
                    // Has been away for some time
                    if (now - leaveTime > INACTIVITY_GRACE_PERIOD_MS) {
                        iterator.remove() // Grace period expired!
                    }
                }
            }
        }

        // 2. Check if current foreground app needs to be locked
        if (lockedApps.containsKey(currentApp)) {
            // It's a locked app. Is it currently in grace period (unlocked)?
            if (unlockedApps.containsKey(currentApp)) {
                return // Allowed!
            }

            // Not unlocked. Trigger lock!
            if (now - lastTriggerTime < triggerCooldownMs) return

            lastTriggerTime = now
            triggerLockScreen(currentApp)
        }
    }

    private fun loadLockedAppsFromPrefs() {
        val prefs = getSharedPreferences(BootReceiver.PREFS_NAME, Context.MODE_PRIVATE)
        val jsonStr = prefs.getString(BootReceiver.KEY_LOCKED_APPS_JSON, null) ?: return
        
        try {
            val json = JSONObject(jsonStr)
            val newMap = mutableMapOf<String, Int>()
            json.keys().forEach { pkg ->
                newMap[pkg] = json.getInt(pkg)
            }
            lockedApps = newMap
        } catch (e: Exception) {
            // fallback for old single-package migration if needed
        }
    }

    /**
     * Gets the most recently foregrounded app package name in the last [QUERY_WINDOW_MS].
     * Returns null if UsageStatsManager is unavailable or no event was found.
     */
    private fun getForegroundApp(): String? {
        return try {
            val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
                ?: return null
            val now = System.currentTimeMillis()
            val usageEvents = usm.queryEvents(now - QUERY_WINDOW_MS, now)
            var lastForegroundPackage: String? = null
            val event = UsageEvents.Event()
            while (usageEvents.hasNextEvent()) {
                usageEvents.getNextEvent(event)
                if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) {
                    lastForegroundPackage = event.packageName
                }
            }
            lastForegroundPackage
        } catch (e: Exception) {
            null
        }
    }

    // ── Lock Trigger ──────────────────────────────────────────────────────────

    /**
     * Brings our MainActivity to foreground with a lock intent, and shows a
     * high-priority notification as a reliable fallback.
     */
    private fun triggerLockScreen(packageName: String) {
        // Attempt to bring our activity to foreground
        val activityIntent = Intent(this, MainActivity::class.java).apply {
            action = ACTION_SHOW_LOCK
            putExtra(EXTRA_LOCKED_PACKAGE, packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        }

        try {
            startActivity(activityIntent)
        } catch (e: Exception) {
            // Unlikely to happen now since we request SYSTEM_ALERT_WINDOW
        }

        // Always show a notification as reliable fallback
        showLockNotification(packageName)
    }

    // ── Notifications ──────────────────────────────────────────────────────────

    private fun createNotificationChannel() {
        val channel = NotificationChannel(
            CHANNEL_ID,
            "PushUpLocker Monitor",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Running in background to monitor locked apps"
            setShowBadge(false)
        }

        val lockChannel = NotificationChannel(
            LOCK_CHANNEL_ID,
            "PushUpLocker Alerts",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Notifies you when a locked app is opened"
            enableVibration(true)
        }

        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(channel)
        nm.createNotificationChannel(lockChannel)
    }

    private fun buildPersistentNotification(): Notification {
        val pi = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("PushUpLocker aktif")
            .setContentText("Memantau aplikasi yang dikunci...")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(pi)
            .setOngoing(true)
            .setSilent(true)
            .build()
    }

    private fun showLockNotification(packageName: String) {
        val lockIntent = Intent(this, MainActivity::class.java).apply {
            action = ACTION_SHOW_LOCK
            putExtra(EXTRA_LOCKED_PACKAGE, packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val pi = PendingIntent.getActivity(
            this, packageName.hashCode(),
            lockIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, LOCK_CHANNEL_ID)
            .setContentTitle("🔒 Aplikasi Terkunci!")
            .setContentText("Selesaikan push up untuk membuka $packageName")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .build()

        val nm = getSystemService(NotificationManager::class.java)
        nm.notify(LOCK_NOTIFICATION_ID, notification)
    }

    // ── Companion ────────────────────────────────────────────────────────────

    companion object {
        // Intent actions
        const val ACTION_START = "com.example.pushuplocker.ACTION_START"
        const val ACTION_STOP = "com.example.pushuplocker.ACTION_STOP"
        const val ACTION_REPORT_UNLOCKED = "com.example.pushuplocker.ACTION_UNLOCK"
        // Sent to MainActivity when a locked app is detected
        const val ACTION_SHOW_LOCK = "com.example.pushuplocker.SHOW_LOCK"

        // Intent extras
        const val EXTRA_LOCKED_PACKAGE = "extra_locked_package"
        const val EXTRA_GRACE_MS = "extra_grace_ms"

        // Notification
        const val CHANNEL_ID = "pushuplocker_bg"
        const val LOCK_CHANNEL_ID = "pushuplocker_lock"
        const val NOTIFICATION_ID = 1001
        const val LOCK_NOTIFICATION_ID = 1002

        // Configuration
        const val DEFAULT_GRACE_MS: Long = 5 * 60 * 1_000L // 5 minutes
        const val QUERY_WINDOW_MS: Long = 30_000L // 30-second lookback window

        // Shared state (accessed by MainActivity for MethodChannel responses)
        // Shared state (accessed by MainActivity for MethodChannel responses)
        @Volatile var lockedApps: MutableMap<String, Int> = mutableMapOf()
    }
}
