package fastanchor.samay

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class SamayHomeWidgetProvider : AppWidgetProvider() {

    companion object {
        const val PREFS_NAME = "samay_home_widget_prefs"
        const val KEY_SNAPSHOT_JSON = "snapshot_json"
        const val ACTION_REFRESH_WIDGET = "fastanchor.samay.ACTION_WIDGET_REFRESH"
        const val EXTRA_LAUNCH_ROUTE = "samay_launch_route"

        fun saveSnapshotAndRefresh(context: Context, snapshotJson: String) {
            try {
                context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit()
                    .putString(KEY_SNAPSHOT_JSON, snapshotJson)
                    .apply()
                refreshAllWidgets(context)
                SamayTimetableWidgetProvider.refreshAllWidgets(context)
            } catch (_: Exception) {}
        }

        fun refreshAllWidgets(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context) ?: return
                val component = ComponentName(context, SamayHomeWidgetProvider::class.java)
                val ids = manager.getAppWidgetIds(component)
                if (ids != null && ids.isNotEmpty()) {
                    for (id in ids) {
                        updateSingleWidget(context, manager, id)
                    }
                }
            } catch (_: Exception) {}
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int
        ) {
            try {
                val views = RemoteViews(context.packageName, R.layout.samay_home_widget)
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val rawJson = prefs.getString(KEY_SNAPSHOT_JSON, null)
                val nowMs = System.currentTimeMillis()

                bindDataToViews(views, rawJson, nowMs)
                bindClickIntents(context, views, appWidgetId)

                manager.updateAppWidget(appWidgetId, views)
            } catch (_: Exception) {}
        }

        private fun bindDataToViews(views: RemoteViews, rawJson: String?, nowMs: Long) {
            val root = try {
                if (rawJson.isNullOrBlank()) JSONObject() else JSONObject(rawJson)
            } catch (_: Exception) {
                JSONObject()
            }

            // 1. Attendance Summary
            val attSynced = root.optBoolean("attendanceSynced", false)
            val attPct = root.optDouble("overallPct", 0.0)
            val attAttended = root.optInt("overallAttended", 0)
            val attConducted = root.optInt("overallConducted", 0)
            val below75Count = root.optInt("below75Count", 0)
            val isSignedIn = root.optBoolean("signedIn", false)

            if (attSynced && attConducted > 0) {
                val pctStr = String.format(Locale.US, "%.1f%%", attPct)
                views.setTextViewText(R.id.widget_att_pct, pctStr)
                views.setTextViewText(R.id.widget_att_ratio, "$attAttended / $attConducted hrs")

                when {
                    attPct >= 85.0 && below75Count == 0 -> {
                        views.setTextViewText(R.id.widget_att_status, "Eligible ≥85%")
                        views.setTextColor(R.id.widget_att_status, Color.parseColor("#047857"))
                        views.setInt(R.id.widget_att_status, "setBackgroundResource", R.drawable.widget_pill_green)
                        views.setTextColor(R.id.widget_att_pct, Color.parseColor("#047857"))
                    }
                    attPct < 75.0 || below75Count > 0 -> {
                        val badge = if (below75Count > 0) "$below75Count <75% risk" else "Below 75%"
                        views.setTextViewText(R.id.widget_att_status, badge)
                        views.setTextColor(R.id.widget_att_status, Color.parseColor("#B91C1C"))
                        views.setInt(R.id.widget_att_status, "setBackgroundResource", R.drawable.widget_pill_red)
                        views.setTextColor(R.id.widget_att_pct, Color.parseColor("#B91C1C"))
                    }
                    else -> {
                        views.setTextViewText(R.id.widget_att_status, "Below 85%")
                        views.setTextColor(R.id.widget_att_status, Color.parseColor("#B45309"))
                        views.setInt(R.id.widget_att_status, "setBackgroundResource", R.drawable.widget_pill_amber)
                        views.setTextColor(R.id.widget_att_pct, Color.parseColor("#B45309"))
                    }
                }
            } else {
                views.setTextViewText(R.id.widget_att_pct, "--%")
                views.setTextColor(R.id.widget_att_pct, Color.parseColor("#141414"))
                views.setTextViewText(
                    R.id.widget_att_ratio,
                    if (isSignedIn) "CUE not synced" else "Sign in to sync"
                )
                views.setTextViewText(R.id.widget_att_status, "Tap to sync")
                views.setTextColor(R.id.widget_att_status, Color.parseColor("#0061D5"))
                views.setInt(R.id.widget_att_status, "setBackgroundResource", R.drawable.widget_pill_blue)
            }

            // 2. Active Upcoming Deadlines (dynamically filter out past items on every refresh)
            val activeItems = mutableListOf<JSONObject>()
            val arr = root.optJSONArray("deadlines") ?: JSONArray()
            for (i in 0 until arr.length()) {
                val item = arr.optJSONObject(i) ?: continue
                val dueAt = item.optLong("dueAt", 0L)
                val completed = item.optBoolean("completed", false)
                if (!completed && dueAt > nowMs) {
                    activeItems.add(item)
                }
            }
            activeItems.sortBy { it.optLong("dueAt", Long.MAX_VALUE) }

            val urgentCount = activeItems.count { (it.optLong("dueAt", 0L) - nowMs) <= 24L * 3600_000L }
            val totalUpcoming = activeItems.size

            when {
                urgentCount > 0 -> {
                    views.setTextViewText(R.id.widget_dl_badge, "$urgentCount urgent")
                    views.setTextColor(R.id.widget_dl_badge, Color.parseColor("#B91C1C"))
                    views.setInt(R.id.widget_dl_badge, "setBackgroundResource", R.drawable.widget_pill_red)
                }
                totalUpcoming > 0 -> {
                    views.setTextViewText(R.id.widget_dl_badge, "$totalUpcoming due")
                    views.setTextColor(R.id.widget_dl_badge, Color.parseColor("#0061D5"))
                    views.setInt(R.id.widget_dl_badge, "setBackgroundResource", R.drawable.widget_pill_blue)
                }
                else -> {
                    views.setTextViewText(R.id.widget_dl_badge, "Clear")
                    views.setTextColor(R.id.widget_dl_badge, Color.parseColor("#047857"))
                    views.setInt(R.id.widget_dl_badge, "setBackgroundResource", R.drawable.widget_pill_green)
                }
            }

            if (activeItems.isEmpty()) {
                views.setTextViewText(
                    R.id.widget_dl1_title,
                    if (isSignedIn || rawJson != null) "All caught up" else "Open Samay"
                )
                views.setTextViewText(
                    R.id.widget_dl1_meta,
                    if (isSignedIn || rawJson != null) "No pending deadlines" else "Sign in to load tasks"
                )
                views.setTextColor(R.id.widget_dl1_meta, Color.parseColor("#047857"))
                views.setViewVisibility(R.id.widget_dl2_container, View.GONE)
            } else {
                val first = activeItems[0]
                val title1 = first.optString("title", "Deadline")
                val code1 = first.optString("courseCode", "").trim()
                val due1 = first.optLong("dueAt", 0L)
                val diff1 = due1 - nowMs
                val countdown1 = formatShortCountdown(due1, nowMs)
                val meta1 = if (code1.isNotEmpty()) "$code1 • $countdown1" else countdown1

                views.setTextViewText(R.id.widget_dl1_title, title1)
                views.setTextViewText(R.id.widget_dl1_meta, meta1)
                views.setTextColor(
                    R.id.widget_dl1_meta,
                    when {
                        diff1 <= 6L * 3600_000L -> Color.parseColor("#B91C1C")
                        diff1 <= 48L * 3600_000L -> Color.parseColor("#B45309")
                        else -> Color.parseColor("#0061D5")
                    }
                )

                if (activeItems.size >= 2) {
                    val second = activeItems[1]
                    val title2 = second.optString("title", "")
                    val code2 = second.optString("courseCode", "").trim()
                    val due2 = second.optLong("dueAt", 0L)
                    val countdown2 = formatShortCountdown(due2, nowMs)
                    val meta2 = if (code2.isNotEmpty()) "$code2 • $countdown2" else countdown2

                    views.setTextViewText(R.id.widget_dl2_title, title2)
                    views.setTextViewText(R.id.widget_dl2_meta, meta2)
                    views.setViewVisibility(R.id.widget_dl2_container, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.widget_dl2_container, View.GONE)
                }
            }

            // 3. Header sync timestamp
            val timeFmt = SimpleDateFormat("HH:mm", Locale.getDefault())
            val updatedAt = root.optLong("updatedAt", 0L)
            val stamp = if (updatedAt > 0L) "↻ ${timeFmt.format(Date(updatedAt))}" else "↻ Sync"
            views.setTextViewText(R.id.widget_sync_pill, stamp)
        }

        private fun formatShortCountdown(dueAtMs: Long, nowMs: Long): String {
            val diff = dueAtMs - nowMs
            if (diff <= 0L) return "Due now"
            val totalMin = diff / 60_000L
            val days = totalMin / (60L * 24L)
            val hours = (totalMin % (60L * 24L)) / 60L
            val mins = totalMin % 60L
            return when {
                days >= 2 -> "Due in ${days}d"
                days == 1L -> if (hours > 0) "Due in 1d ${hours}h" else "Due in 1d"
                hours > 0 -> if (mins > 0) "Due in ${hours}h ${mins}m" else "Due in ${hours}h"
                else -> "Due in ${maxOf(1L, mins)}m"
            }
        }

        private fun pendingFlags(): Int {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
        }

        private fun bindClickIntents(
            context: Context,
            views: RemoteViews,
            appWidgetId: Int
        ) {
            val flags = pendingFlags()

            // Tap Deadlines / card body -> Open Samay Home (Deadlines)
            val openHomeIntent = Intent(context, MainActivity::class.java).apply {
                action = "fastanchor.samay.WIDGET_OPEN_HOME"
                putExtra(EXTRA_LAUNCH_ROUTE, "/")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            val openHomePending = PendingIntent.getActivity(
                context,
                appWidgetId * 10 + 1,
                openHomeIntent,
                flags
            )
            views.setOnClickPendingIntent(R.id.widget_root, openHomePending)
            views.setOnClickPendingIntent(R.id.widget_deadlines_card, openHomePending)

            // Tap Attendance card -> Open Samay directly to Attendance Tracker
            val openAttIntent = Intent(context, MainActivity::class.java).apply {
                action = "fastanchor.samay.WIDGET_OPEN_ATTENDANCE"
                putExtra(EXTRA_LAUNCH_ROUTE, "/attendance")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            val openAttPending = PendingIntent.getActivity(
                context,
                appWidgetId * 10 + 2,
                openAttIntent,
                flags
            )
            views.setOnClickPendingIntent(R.id.widget_attendance_card, openAttPending)

            // Tap Sync pill -> Instant widget countdown refresh broadcast
            val refreshIntent = Intent(context, SamayHomeWidgetProvider::class.java).apply {
                action = ACTION_REFRESH_WIDGET
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            }
            val refreshPending = PendingIntent.getBroadcast(
                context,
                appWidgetId * 10 + 3,
                refreshIntent,
                flags
            )
            views.setOnClickPendingIntent(R.id.widget_sync_pill, refreshPending)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle?
    ) {
        updateSingleWidget(context, appWidgetManager, appWidgetId)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val act = intent.action ?: return
        if (act == ACTION_REFRESH_WIDGET ||
            act == AppWidgetManager.ACTION_APPWIDGET_UPDATE ||
            act == Intent.ACTION_BOOT_COMPLETED ||
            act == Intent.ACTION_MY_PACKAGE_REPLACED ||
            act == Intent.ACTION_TIME_CHANGED ||
            act == Intent.ACTION_TIMEZONE_CHANGED ||
            act == Intent.ACTION_DATE_CHANGED
        ) {
            refreshAllWidgets(context)
        }
    }
}
