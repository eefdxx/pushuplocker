package com.example.pushuplocker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Receives BOOT_COMPLETED broadcast and restarts [AppMonitorService]
 * if a locked package was previously configured.
 *
 * NOTE: SharedPreferences is used to persist the locked package across reboots.
 */
class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val intentAction = intent.action ?: return
        if (intentAction != Intent.ACTION_BOOT_COMPLETED &&
            intentAction != "android.intent.action.QUICKBOOT_POWERON"
        ) return

        // Read persisted lock config
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val lockedPackage = prefs.getString(KEY_LOCKED_PACKAGE, null) ?: return

        // Restart monitoring service
        val serviceIntent = Intent(context, AppMonitorService::class.java).apply {
            action = AppMonitorService.ACTION_START
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(serviceIntent)
        } else {
            context.startService(serviceIntent)
        }
    }

    companion object {
        const val PREFS_NAME = "pushuplocker_prefs"
        const val KEY_LOCKED_PACKAGE = "locked_package"
        const val KEY_TARGET_PUSHUPS = "target_pushups"
        const val KEY_LOCKED_APPS_JSON = "locked_apps_json"
    }
}
