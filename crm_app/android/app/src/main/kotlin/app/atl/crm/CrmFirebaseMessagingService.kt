package app.atl.crm

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

/**
 * Data-only FCM: Play Services will not create a tray item. Post one while this
 * process is alive (background). Notification-payload messages are left to the
 * OS so killed/background delivery is not duplicated and not tied to Dart.
 */
class CrmFirebaseMessagingService : FlutterFirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        if (!CrmApplication.isInForeground && message.notification == null) {
            showTray(message)
        }
        super.onMessageReceived(message)
    }

    private fun showTray(message: RemoteMessage) {
        if (CrmApplication.isInForeground) return
        if (message.notification != null) return
        val d = message.data
        val title = d["title"]?.trim().orEmpty()
            .ifEmpty { d["notification_title"]?.trim().orEmpty() }
            .ifEmpty { getString(R.string.app_name) }
        val body = d["body"]?.trim().orEmpty()
            .ifEmpty { d["notification_body"]?.trim().orEmpty() }
        if (title.isEmpty() && body.isEmpty()) return

        val channelId = getString(R.string.default_notification_channel_id)
        val tap = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                action = "FLUTTER_NOTIFICATION_CLICK"
            },
            PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_IMMUTABLE
                } else {
                    0
                },
        )
        val notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.drawable.ic_stat_notify)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(tap)
            .build()
        val id = (d["notificationId"] ?: d["notification_id"] ?: d["id"]
            ?: System.currentTimeMillis().toString())
            .hashCode()
        runCatching {
            NotificationManagerCompat.from(this).notify(id, notification)
        }
    }
}
