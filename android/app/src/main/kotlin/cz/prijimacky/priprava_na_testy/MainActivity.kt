package cz.prijimacky.priprava_na_testy

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.app.Notification
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "cz.prijimacky/system"
    private val notifChannelId = "test_alerts"

    // stav před zapnutím režimu Nerušit, aby šel obnovit
    private var savedFilter: Int? = null
    private var savedPolicy: NotificationManager.Policy? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            when (call.method) {
                "hasDndAccess" -> result.success(nm.isNotificationPolicyAccessGranted)
                "requestDndAccess" -> {
                    val i = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                    i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(i)
                    result.success(null)
                }
                "setDnd" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    if (!nm.isNotificationPolicyAccessGranted) {
                        result.success(false)
                    } else {
                        try {
                            if (on) {
                                if (savedFilter == null) {
                                    savedFilter = nm.currentInterruptionFilter
                                    savedPolicy = nm.notificationPolicy
                                }
                                // žádné kategorie neprojdou + potlačit všechny vizuální efekty
                                val effects = NotificationManager.Policy.SUPPRESSED_EFFECT_PEEK or
                                        NotificationManager.Policy.SUPPRESSED_EFFECT_FULL_SCREEN_INTENT or
                                        NotificationManager.Policy.SUPPRESSED_EFFECT_LIGHTS or
                                        NotificationManager.Policy.SUPPRESSED_EFFECT_STATUS_BAR or
                                        NotificationManager.Policy.SUPPRESSED_EFFECT_BADGE
                                nm.notificationPolicy = NotificationManager.Policy(0, 0, 0, effects)
                                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
                            } else {
                                savedPolicy?.let { nm.notificationPolicy = it }
                                savedFilter?.let { nm.setInterruptionFilter(it) }
                                savedFilter = null
                                savedPolicy = null
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                }
                "notify" -> {
                    val title = call.argument<String>("title") ?: ""
                    val body = call.argument<String>("body") ?: ""
                    nm.createNotificationChannel(
                        NotificationChannel(notifChannelId, "Upozornění během testu", NotificationManager.IMPORTANCE_HIGH)
                    )
                    val open = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    val pi = PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
                    val n = Notification.Builder(this, notifChannelId)
                        .setSmallIcon(applicationInfo.icon)
                        .setContentTitle(title)
                        .setContentText(body)
                        .setStyle(Notification.BigTextStyle().bigText(body))
                        .setContentIntent(pi)
                        .setAutoCancel(true)
                        .setCategory(Notification.CATEGORY_REMINDER)
                        .build()
                    try {
                        nm.notify(4711, n)
                        result.success(true)
                    } catch (e: SecurityException) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
