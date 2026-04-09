package com.example.pushuplocker

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * Main Flutter activity.
 *
 * Bridges Flutter ↔ Android for:
 *  - Usage permission check / navigation to settings
 *  - Battery optimization exemption check / request
 *  - Starting / stopping the AppMonitorService
 *  - Persisting lock config to SharedPreferences (for BootReceiver)
 *  - Reporting unlock completion back to the service
 *  - Receiving lock-screen triggers from AppMonitorService and forwarding to Flutter
 */
class MainActivity : FlutterActivity() {

    private lateinit var channel: MethodChannel

    // ── Flutter Engine Setup ────────────────────────────────────────────────────

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME
        )

        channel.setMethodCallHandler { call, result ->
            when (call.method) {

                // ── Usage Permission ────────────────────────────────────────
                "hasUsagePermission" -> {
                    result.success(hasUsageStatsPermission())
                }
                "openUsageSettings" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(null)
                }

                // ── Battery Optimization ────────────────────────────────────
                "isBatteryOptimized" -> {
                    result.success(isBatteryOptimized())
                }
                "requestBatteryExemption" -> {
                    requestBatteryExemption()
                    result.success(null)
                }

                // ── Overlay Permission (System Alert Window) ────────────────
                "hasOverlayPermission" -> {
                    result.success(hasOverlayPermission())
                }
                "requestOverlayPermission" -> {
                    requestOverlayPermission()
                    result.success(null)
                }

                // ── Universal Background Permission ─────────────────────────
                "openAppInfoSettings" -> {
                    openAppInfoSettings()
                    result.success(null)
                }

                // ── Service Control ─────────────────────────────────────────
                "updateLockedApps" -> {
                    val configs = call.argument<Map<String, Int>>("configs") ?: emptyMap()
                    persistLockedApps(configs)
                    // Inform the service to reload configs
                    startMonitoringService()
                    result.success(null)
                }
                "startMonitoring" -> {
                    startMonitoringService()
                    result.success(null)
                }
                "stopMonitoring" -> {
                    clearPersistedPackage()         // clear from prefs
                    stopMonitoringService()
                    result.success(null)
                }

                // ── Post-Unlock Grace Period ────────────────────────────────
                "reportUnlocked" -> {
                    val pkg = call.argument<String>("packageName")
                    if (pkg != null) reportUnlocked(pkg)
                    result.success(null)
                }

                "sendToBackground" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }

                "sendToHomeScreen" -> {
                    val startMain = Intent(Intent.ACTION_MAIN)
                    startMain.addCategory(Intent.CATEGORY_HOME)
                    startMain.flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    startActivity(startMain)
                    result.success(null)
                }

                "getLockedApps" -> {
                    val prefs = getSharedPreferences(BootReceiver.PREFS_NAME, Context.MODE_PRIVATE)
                    val jsonStr = prefs.getString(BootReceiver.KEY_LOCKED_APPS_JSON, null)
                    
                    if (jsonStr != null) {
                        try {
                            val json = JSONObject(jsonStr)
                            val resultMap = mutableMapOf<String, Int>()
                            json.keys().forEach { key ->
                                resultMap[key] = json.getInt(key)
                            }
                            result.success(resultMap)
                        } catch (e: Exception) {
                            result.success(null)
                        }
                    } else {
                        // Compatibility with old single lock format if it exists
                        val oldPkg = prefs.getString(BootReceiver.KEY_LOCKED_PACKAGE, null)
                        val oldTarget = prefs.getInt(BootReceiver.KEY_TARGET_PUSHUPS, 10)
                        if (oldPkg != null) {
                            result.success(mapOf(oldPkg to oldTarget))
                        } else {
                            result.success(null)
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    // ── Activity Lifecycle ──────────────────────────────────────────────────────

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleLockIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleLockIntent(intent)
    }

    // ── Lock Intent Handling ────────────────────────────────────────────────────

    private fun handleLockIntent(intent: Intent?) {
        if (intent?.action != AppMonitorService.ACTION_SHOW_LOCK) return
        val pkg = intent.getStringExtra(AppMonitorService.EXTRA_LOCKED_PACKAGE) ?: return

        window.decorView.post {
            if (::channel.isInitialized) {
                channel.invokeMethod("onAppLocked", mapOf("packageName" to pkg))
            }
        }
    }

    // ── Permission Helpers ──────────────────────────────────────────────────────

    private fun hasUsageStatsPermission(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                android.os.Process.myUid(),
                packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                android.os.Process.myUid(),
                packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun isBatteryOptimized(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        // Returns true if we are STILL being optimized (i.e., NOT whitelisted)
        return !pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestBatteryExemption() {
        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
            data = Uri.parse("package:$packageName")
        }
        startActivity(intent)
    }

    // ── Overlay Permission Helpers ──────────────────────────────────────────────

    private fun hasOverlayPermission(): Boolean {
        return Settings.canDrawOverlays(this)
    }

    private fun requestOverlayPermission() {
        val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION).apply {
            data = Uri.parse("package:$packageName")
        }
        startActivity(intent)
    }

    private fun openAppInfoSettings() {
        try {
            // First try Xiaomi's hidden menu if applicable
            if (Build.MANUFACTURER.equals("xiaomi", ignoreCase = true)) {
                val intent = Intent("miui.intent.action.APP_PERM_EDITOR")
                intent.setClassName("com.miui.securitycenter", "com.miui.permcenter.permissions.PermissionsEditorActivity")
                intent.putExtra("extra_pkgname", packageName)
                startActivity(intent)
                return
            }
        } catch (e: Exception) {}

        // Fallback to standard Universal App Info Settings screen
        try {
            val intent = Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            intent.data = android.net.Uri.parse("package:$packageName")
            startActivity(intent)
        } catch (e: Exception) {}
    }

    // ── SharedPreferences Persistence ──────────────────────────────────────────

    private fun persistLockedApps(configs: Map<String, Int>) {
        val json = JSONObject()
        configs.forEach { (pkg, target) ->
            json.put(pkg, target)
        }
        getSharedPreferences(BootReceiver.PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(BootReceiver.KEY_LOCKED_APPS_JSON, json.toString())
            .apply()
    }

    private fun persistLockedPackage(pkg: String, targetPushUps: Int) {
        val json = JSONObject().apply { put(pkg, targetPushUps) }
        getSharedPreferences(BootReceiver.PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(BootReceiver.KEY_LOCKED_APPS_JSON, json.toString())
            .apply()
    }

    private fun clearPersistedPackage() {
        getSharedPreferences(BootReceiver.PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(BootReceiver.KEY_LOCKED_PACKAGE)
            .remove(BootReceiver.KEY_TARGET_PUSHUPS)
            .remove(BootReceiver.KEY_LOCKED_APPS_JSON)
            .apply()
    }

    // ── Service Control ─────────────────────────────────────────────────────────

    private fun startMonitoringService() {
        val intent = Intent(this, AppMonitorService::class.java).apply {
            action = AppMonitorService.ACTION_START
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun stopMonitoringService() {
        val intent = Intent(this, AppMonitorService::class.java).apply {
            action = AppMonitorService.ACTION_STOP
        }
        startService(intent)
    }

    private fun reportUnlocked(packageName: String) {
        val intent = Intent(this, AppMonitorService::class.java).apply {
            action = AppMonitorService.ACTION_REPORT_UNLOCKED
            putExtra(AppMonitorService.EXTRA_LOCKED_PACKAGE, packageName)
        }
        startService(intent)
    }

    // ── Constants ─────────────────────────────────────────────────────────────

    companion object {
        const val CHANNEL_NAME = "com.example.pushuplocker/lock_channel"
    }
}
