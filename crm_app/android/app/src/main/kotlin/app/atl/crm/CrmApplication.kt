package app.atl.crm

import android.app.Activity
import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import java.util.concurrent.atomic.AtomicInteger

/**
 * Creates the default FCM notification channel as soon as the process starts.
 *
 * When the app is killed, Firebase may post a tray notification using
 * [com.google.firebase.messaging.default_notification_channel_id] **before** Flutter runs.
 * If the channel does not exist yet (e.g. first install, data cleared), Android 8+ may drop
 * or downgrade those notifications.
 */
class CrmApplication : Application() {
    companion object {
        private val startedActivities = AtomicInteger(0)
        val isInForeground: Boolean get() = startedActivities.get() > 0
    }

    override fun onCreate() {
        super.onCreate()
        ensureFcmDefaultChannel()
        registerActivityLifecycleCallbacks(
            object : ActivityLifecycleCallbacks {
                override fun onActivityStarted(activity: Activity) {
                    startedActivities.incrementAndGet()
                }

                override fun onActivityStopped(activity: Activity) {
                    startedActivities.updateAndGet { (it - 1).coerceAtLeast(0) }
                }

                override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {}
                override fun onActivityResumed(activity: Activity) {}
                override fun onActivityPaused(activity: Activity) {}
                override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {}
                override fun onActivityDestroyed(activity: Activity) {}
            },
        )
    }

    private fun ensureFcmDefaultChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val id = getString(R.string.default_notification_channel_id)
        val name = getString(R.string.default_notification_channel_name)
        val description = getString(R.string.default_notification_channel_description)
        val channel = NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH).apply {
            this.description = description
            enableVibration(true)
            setShowBadge(true)
            enableLights(true)
            setSound(
                Settings.System.DEFAULT_NOTIFICATION_URI,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
        }
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(channel)
        val keepAlive = NotificationChannel(
            "crm_fcm_keepalive",
            getString(R.string.fcm_keep_alive_channel),
            NotificationManager.IMPORTANCE_MIN,
        )
        keepAlive.setDescription(getString(R.string.fcm_keep_alive_text))
        keepAlive.setShowBadge(false)
        keepAlive.setSound(null, null)
        nm.createNotificationChannel(keepAlive)
    }
}
