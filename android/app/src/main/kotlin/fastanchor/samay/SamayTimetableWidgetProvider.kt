package fastanchor.samay

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

class SamayTimetableWidgetProvider : AppWidgetProvider() {

    private data class PeriodEntry(
        val periodNumber: Int,
        val label: String,
        val startMinutes: Int,
        val endMinutes: Int,
        val timeRange: String,
        val isBreak: Boolean
    )

    private data class SlotEntry(
        val id: String,
        val dayOfWeek: Int,
        val startPeriod: Int,
        val endPeriod: Int,
        val periodSpan: Int,
        val batch: String,
        val slotKind: String,
        val courseCode: String,
        val title: String,
        val facultyName: String,
        val room: String,
        val startMinutes: Int,
        val endMinutes: Int,
        val startLabel: String,
        val timeRange: String,
        val attendancePct: Double?
    )

    companion object {
        const val ACTION_REFRESH_WIDGET = "fastanchor.samay.ACTION_TIMETABLE_WIDGET_REFRESH"
        private const val BOUNDARY_ALARM_REQUEST_CODE = 9420
        private val SHORT_DAYS = arrayOf("MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN")

        fun refreshAllWidgets(context: Context) {
            try {
                val manager = AppWidgetManager.getInstance(context) ?: return
                val component = ComponentName(context, SamayTimetableWidgetProvider::class.java)
                val ids = manager.getAppWidgetIds(component)
                if (ids != null && ids.isNotEmpty()) {
                    val prefs = context.getSharedPreferences(
                        SamayHomeWidgetProvider.PREFS_NAME,
                        Context.MODE_PRIVATE
                    )
                    val rawJson = prefs.getString(SamayHomeWidgetProvider.KEY_SNAPSHOT_JSON, null)
                    val nowMs = System.currentTimeMillis()
                    for (id in ids) {
                        updateSingleWidget(context, manager, id, rawJson, nowMs)
                    }
                    scheduleNextBoundaryRefresh(context, rawJson, nowMs)
                } else {
                    cancelBoundaryRefresh(context)
                }
            } catch (_: Exception) {}
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int,
            cachedJson: String? = null,
            nowMs: Long = System.currentTimeMillis()
        ) {
            try {
                val views = RemoteViews(context.packageName, R.layout.samay_timetable_widget)
                val rawJson = cachedJson ?: context
                    .getSharedPreferences(SamayHomeWidgetProvider.PREFS_NAME, Context.MODE_PRIVATE)
                    .getString(SamayHomeWidgetProvider.KEY_SNAPSHOT_JSON, null)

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

            val isSignedIn = root.optBoolean("signedIn", false)
            val tt = root.optJSONObject("timetable")
            val hasSchedule = tt?.optBoolean("hasSchedule", false) ?: false
            val preferredBatch = (tt?.optString("preferredBatch", "ALL") ?: "ALL")
                .trim()
                .uppercase(Locale.US)

            // Header batch pill & timestamp
            if (isSignedIn && preferredBatch.isNotEmpty() && preferredBatch != "ALL") {
                views.setTextViewText(R.id.widget_tt_batch_pill, "BATCH $preferredBatch")
                views.setViewVisibility(R.id.widget_tt_batch_pill, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_tt_batch_pill, View.GONE)
            }

            val timeFmt = SimpleDateFormat("HH:mm", Locale.getDefault())
            val updatedAt = root.optLong("updatedAt", 0L)
            val stamp = if (!rawJson.isNullOrBlank() && updatedAt > 0L) {
                "↻ ${timeFmt.format(Date(nowMs))}"
            } else {
                "↻ Sync"
            }
            views.setTextViewText(R.id.widget_tt_sync_pill, stamp)

            if (!isSignedIn && rawJson.isNullOrBlank()) {
                bindFallbackState(
                    views = views,
                    statusText = "SETUP",
                    heroTitle = "Open Samay",
                    heroTime = "Sign in to sync",
                    heroMeta = "Tap to load timetable",
                    listHeading = "TIMETABLE",
                    listBadge = "Sync",
                    emptyTitle = "Room schedule",
                    emptySub = "Open Samay once to sync periods"
                )
                return
            }

            if (!isSignedIn) {
                bindFallbackState(
                    views = views,
                    statusText = "SIGNED OUT",
                    heroTitle = "Sign In",
                    heroTime = "Samay Timetable",
                    heroMeta = "Tap to sign in",
                    listHeading = "TIMETABLE",
                    listBadge = "Locked",
                    emptyTitle = "No active session",
                    emptySub = "Sign in to see upcoming classes"
                )
                return
            }

            val slots = parseSlots(tt?.optJSONArray("slots"))
            if (!hasSchedule || slots.isEmpty()) {
                bindFallbackState(
                    views = views,
                    statusText = "NO CLASSES",
                    heroTitle = "No Schedule Yet",
                    heroTime = "Mon–Sat Timetable",
                    heroMeta = "Tap to view or configure",
                    listHeading = "UPCOMING",
                    listBadge = "Empty",
                    emptyTitle = "No periods added",
                    emptySub = "Tap to open room timetable"
                )
                return
            }

            val workingDays = parseWorkingDays(tt?.optJSONArray("workingDays"))
            val periods = parsePeriods(tt?.optJSONArray("periods"))

            val cal = Calendar.getInstance().apply { timeInMillis = nowMs }
            val calDow = cal.get(Calendar.DAY_OF_WEEK)
            val isoWeekday = if (calDow == Calendar.SUNDAY) 7 else (calDow - 1)
            val nowMinutes = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)

            var activeBreak: PeriodEntry? = null
            var currentSlot: SlotEntry? = null
            var currentMinsRem = 0
            var currentProgressPct = 0
            val upcomingToday = mutableListOf<SlotEntry>()

            if (workingDays.contains(isoWeekday)) {
                for (p in periods) {
                    if (p.isBreak && nowMinutes >= p.startMinutes && nowMinutes < p.endMinutes) {
                        activeBreak = p
                        break
                    }
                }

                val todaySlots = slots
                    .filter { it.dayOfWeek == isoWeekday }
                    .sortedWith(compareBy<SlotEntry> { it.startMinutes }.thenBy { it.startPeriod })

                var bestStart = -1
                var bestDuration = Int.MAX_VALUE

                for (slot in todaySlots) {
                    if (slot.endMinutes <= slot.startMinutes) continue
                    val duration = (slot.endMinutes - slot.startMinutes).coerceIn(1, 1440)
                    if (nowMinutes >= slot.startMinutes && nowMinutes < slot.endMinutes) {
                        val isBetter = currentSlot == null ||
                            slot.startMinutes > bestStart ||
                            (slot.startMinutes == bestStart && duration < bestDuration)
                        if (isBetter) {
                            currentSlot = slot
                            bestStart = slot.startMinutes
                            bestDuration = duration
                            currentMinsRem = (slot.endMinutes - nowMinutes).coerceIn(0, duration)
                            currentProgressPct =
                                (((nowMinutes - slot.startMinutes) * 100) / duration).coerceIn(0, 100)
                        }
                    } else if (slot.startMinutes > nowMinutes) {
                        upcomingToday.add(slot)
                    }
                }
            }

            // Look ahead up to 7 days for next working day with classes
            var nextDaySlots: List<SlotEntry> = emptyList()
            var nextDayLabel = ""
            for (offset in 1..7) {
                val candidateDay = ((isoWeekday - 1 + offset) % 7) + 1
                if (!workingDays.contains(candidateDay)) continue
                val dayList = slots
                    .filter { it.dayOfWeek == candidateDay }
                    .sortedWith(compareBy<SlotEntry> { it.startMinutes }.thenBy { it.startPeriod })
                if (dayList.isNotEmpty()) {
                    nextDaySlots = dayList
                    nextDayLabel = if (offset == 1) {
                        "Tomorrow"
                    } else {
                        SHORT_DAYS[(candidateDay - 1).coerceIn(0, 6)]
                    }
                    break
                }
            }

            // State 1: Currently in an active class period
            if (currentSlot != null) {
                views.setInt(
                    R.id.widget_tt_hero_card,
                    "setBackgroundResource",
                    R.drawable.widget_tile_active_bg
                )
                setPill(
                    views,
                    R.id.widget_tt_status_pill,
                    "NOW • ${currentMinsRem}m left",
                    "#047857",
                    R.drawable.widget_pill_green
                )
                views.setTextViewText(R.id.widget_tt_hero_title, currentSlot.title)
                views.setTextViewText(R.id.widget_tt_hero_time, currentSlot.timeRange)
                views.setTextColor(R.id.widget_tt_hero_time, Color.parseColor("#0061D5"))
                views.setTextViewText(R.id.widget_tt_hero_meta, buildHeroMeta(currentSlot))
                views.setProgressBar(R.id.widget_tt_progress, 100, currentProgressPct, false)
                views.setViewVisibility(R.id.widget_tt_progress, View.VISIBLE)

                when {
                    upcomingToday.isNotEmpty() -> {
                        views.setTextViewText(R.id.widget_tt_list_heading, "UP NEXT")
                        setPill(
                            views,
                            R.id.widget_tt_list_badge,
                            "${upcomingToday.size} left",
                            "#0061D5",
                            R.drawable.widget_pill_blue
                        )
                        bindLineupRows(views, upcomingToday)
                    }
                    nextDaySlots.isNotEmpty() -> {
                        views.setTextViewText(
                            R.id.widget_tt_list_heading,
                            nextDayLabel.uppercase(Locale.US)
                        )
                        setPill(
                            views,
                            R.id.widget_tt_list_badge,
                            "Last today",
                            "#047857",
                            R.drawable.widget_pill_green
                        )
                        bindLineupRows(views, nextDaySlots)
                    }
                    else -> {
                        views.setTextViewText(R.id.widget_tt_list_heading, "TODAY")
                        setPill(
                            views,
                            R.id.widget_tt_list_badge,
                            "Last class",
                            "#047857",
                            R.drawable.widget_pill_green
                        )
                        bindEmptyList(views, "Final class today", "No further classes scheduled")
                    }
                }
                return
            }

            // Reset non-live hero tile visual state
            views.setInt(
                R.id.widget_tt_hero_card,
                "setBackgroundResource",
                R.drawable.widget_tile_bg
            )
            views.setViewVisibility(R.id.widget_tt_progress, View.GONE)

            // State 2: Upcoming class later today (or currently in break)
            if (upcomingToday.isNotEmpty()) {
                val heroSlot = upcomingToday.first()
                val afterHero = upcomingToday.drop(1)

                if (activeBreak != null) {
                    val breakRem = (activeBreak.endMinutes - nowMinutes).coerceAtLeast(1)
                    val breakName = activeBreak.label.ifBlank { "BREAK" }.uppercase(Locale.US)
                    setPill(
                        views,
                        R.id.widget_tt_status_pill,
                        "$breakName • ${breakRem}m",
                        "#B45309",
                        R.drawable.widget_pill_amber
                    )
                } else {
                    val minsUntil = (heroSlot.startMinutes - nowMinutes).coerceAtLeast(1)
                    setPill(
                        views,
                        R.id.widget_tt_status_pill,
                        "NEXT • ${formatShortWait(minsUntil)}",
                        "#0061D5",
                        R.drawable.widget_pill_blue
                    )
                }

                views.setTextViewText(R.id.widget_tt_hero_title, heroSlot.title)
                views.setTextViewText(R.id.widget_tt_hero_time, heroSlot.timeRange)
                views.setTextColor(R.id.widget_tt_hero_time, Color.parseColor("#0061D5"))
                views.setTextViewText(R.id.widget_tt_hero_meta, buildHeroMeta(heroSlot))

                when {
                    afterHero.isNotEmpty() -> {
                        views.setTextViewText(R.id.widget_tt_list_heading, "LATER TODAY")
                        setPill(
                            views,
                            R.id.widget_tt_list_badge,
                            "${upcomingToday.size} left",
                            "#0061D5",
                            R.drawable.widget_pill_blue
                        )
                        bindLineupRows(views, afterHero)
                    }
                    nextDaySlots.isNotEmpty() -> {
                        views.setTextViewText(
                            R.id.widget_tt_list_heading,
                            "THEN ${nextDayLabel.uppercase(Locale.US)}"
                        )
                        setPill(
                            views,
                            R.id.widget_tt_list_badge,
                            "1 left today",
                            "#B45309",
                            R.drawable.widget_pill_amber
                        )
                        bindLineupRows(views, nextDaySlots)
                    }
                    else -> {
                        views.setTextViewText(R.id.widget_tt_list_heading, "TODAY")
                        setPill(
                            views,
                            R.id.widget_tt_list_badge,
                            "1 left",
                            "#0061D5",
                            R.drawable.widget_pill_blue
                        )
                        bindEmptyList(views, "Last period today", "Free after this class")
                    }
                }
                return
            }

            // State 3: Classes done for today (or non-working day), look ahead to next day
            if (nextDaySlots.isNotEmpty()) {
                val heroSlot = nextDaySlots.first()
                val afterHero = nextDaySlots.drop(1)
                val dayUpper = nextDayLabel.uppercase(Locale.US)

                setPill(
                    views,
                    R.id.widget_tt_status_pill,
                    "$dayUpper • ${formatPeriodTag(heroSlot)}",
                    "#0061D5",
                    R.drawable.widget_pill_blue
                )
                views.setTextViewText(R.id.widget_tt_hero_title, heroSlot.title)
                views.setTextViewText(R.id.widget_tt_hero_time, heroSlot.timeRange)
                views.setTextColor(R.id.widget_tt_hero_time, Color.parseColor("#0061D5"))
                views.setTextViewText(R.id.widget_tt_hero_meta, buildHeroMeta(heroSlot))

                views.setTextViewText(R.id.widget_tt_list_heading, "$dayUpper LINEUP")
                val countLabel = if (nextDaySlots.size == 1) "1 class" else "${nextDaySlots.size} classes"
                setPill(
                    views,
                    R.id.widget_tt_list_badge,
                    countLabel,
                    "#047857",
                    R.drawable.widget_pill_green
                )

                if (afterHero.isNotEmpty()) {
                    bindLineupRows(views, afterHero)
                } else {
                    bindEmptyList(views, "Done for today", "Only 1 class on $nextDayLabel")
                }
                return
            }

            // Fallback if slots existed but none matched any configured workingDays
            bindFallbackState(
                views = views,
                statusText = "FREE",
                heroTitle = "All Clear",
                heroTime = "No upcoming periods",
                heroMeta = "Tap to view full timetable",
                listHeading = "SCHEDULE",
                listBadge = "Clear",
                emptyTitle = "No classes ahead",
                emptySub = "Enjoy your break"
            )
        }

        private fun bindFallbackState(
            views: RemoteViews,
            statusText: String,
            heroTitle: String,
            heroTime: String,
            heroMeta: String,
            listHeading: String,
            listBadge: String,
            emptyTitle: String,
            emptySub: String
        ) {
            views.setInt(
                R.id.widget_tt_hero_card,
                "setBackgroundResource",
                R.drawable.widget_tile_bg
            )
            setPill(
                views,
                R.id.widget_tt_status_pill,
                statusText,
                "#0061D5",
                R.drawable.widget_pill_blue
            )
            views.setTextViewText(R.id.widget_tt_hero_title, heroTitle)
            views.setTextViewText(R.id.widget_tt_hero_time, heroTime)
            views.setTextColor(R.id.widget_tt_hero_time, Color.parseColor("#52525B"))
            views.setTextViewText(R.id.widget_tt_hero_meta, heroMeta)
            views.setViewVisibility(R.id.widget_tt_progress, View.GONE)

            views.setTextViewText(R.id.widget_tt_list_heading, listHeading)
            setPill(
                views,
                R.id.widget_tt_list_badge,
                listBadge,
                "#52525B",
                R.drawable.widget_pill_neutral
            )
            bindEmptyList(views, emptyTitle, emptySub)
        }

        private fun bindEmptyList(views: RemoteViews, title: String, subtitle: String) {
            views.setViewVisibility(R.id.widget_tt_row1, View.GONE)
            views.setViewVisibility(R.id.widget_tt_row2, View.GONE)
            views.setViewVisibility(R.id.widget_tt_row3, View.GONE)
            views.setTextViewText(R.id.widget_tt_empty_title, title)
            views.setTextViewText(R.id.widget_tt_empty_sub, subtitle)
            views.setViewVisibility(R.id.widget_tt_empty_container, View.VISIBLE)
        }

        private fun bindLineupRows(views: RemoteViews, items: List<SlotEntry>) {
            views.setViewVisibility(R.id.widget_tt_empty_container, View.GONE)

            val rowContainers = intArrayOf(
                R.id.widget_tt_row1,
                R.id.widget_tt_row2,
                R.id.widget_tt_row3
            )
            val rowTags = intArrayOf(
                R.id.widget_tt_row1_tag,
                R.id.widget_tt_row2_tag,
                R.id.widget_tt_row3_tag
            )
            val rowTitles = intArrayOf(
                R.id.widget_tt_row1_title,
                R.id.widget_tt_row2_title,
                R.id.widget_tt_row3_title
            )
            val rowMetas = intArrayOf(
                R.id.widget_tt_row1_meta,
                R.id.widget_tt_row2_meta,
                R.id.widget_tt_row3_meta
            )

            for (i in 0 until 3) {
                if (i < items.size) {
                    val slot = items[i]
                    views.setTextViewText(rowTags[i], formatPeriodTag(slot))
                    views.setTextViewText(rowTitles[i], slot.title)
                    views.setTextViewText(rowMetas[i], slot.startLabel)
                    views.setViewVisibility(rowContainers[i], View.VISIBLE)
                } else {
                    views.setViewVisibility(rowContainers[i], View.GONE)
                }
            }
        }

        private fun setPill(
            views: RemoteViews,
            viewId: Int,
            text: String,
            hexColor: String,
            bgRes: Int
        ) {
            views.setTextViewText(viewId, text)
            views.setTextColor(viewId, Color.parseColor(hexColor))
            views.setInt(viewId, "setBackgroundResource", bgRes)
        }

        private fun formatPeriodTag(slot: SlotEntry): String {
            return if (slot.periodSpan > 1 && slot.endPeriod > slot.startPeriod) {
                "P${slot.startPeriod}-${slot.endPeriod}"
            } else {
                "P${slot.startPeriod}"
            }
        }

        private fun formatShortWait(minsUntil: Int): String {
            if (minsUntil < 60) return "IN ${minsUntil}m"
            val hrs = minsUntil / 60
            val mins = minsUntil % 60
            return if (mins > 0) "IN ${hrs}h ${mins}m" else "IN ${hrs}h"
        }

        private fun buildHeroMeta(slot: SlotEntry): String {
            val parts = mutableListOf<String>()
            if (slot.courseCode.isNotEmpty()) {
                parts.add(slot.courseCode)
            } else if (slot.slotKind == "lab") {
                parts.add("Lab")
            }
            if (slot.room.isNotEmpty()) {
                parts.add(slot.room)
            } else if (slot.facultyName.isNotEmpty()) {
                parts.add(slot.facultyName)
            }
            if (slot.attendancePct != null) {
                parts.add(String.format(Locale.US, "%.0f%%", slot.attendancePct))
            }
            return if (parts.isNotEmpty()) {
                parts.joinToString(" • ")
            } else {
                "Period ${slot.startPeriod}"
            }
        }

        private fun parseWorkingDays(arr: JSONArray?): Set<Int> {
            if (arr == null || arr.length() == 0) return setOf(1, 2, 3, 4, 5, 6)
            val out = mutableSetOf<Int>()
            for (i in 0 until arr.length()) {
                val d = arr.optInt(i, -1)
                if (d in 1..6) out.add(d)
            }
            return if (out.isEmpty()) setOf(1, 2, 3, 4, 5, 6) else out
        }

        private fun parsePeriods(arr: JSONArray?): List<PeriodEntry> {
            if (arr == null) return emptyList()
            val list = mutableListOf<PeriodEntry>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                list.add(
                    PeriodEntry(
                        periodNumber = obj.optInt("periodNumber", 1),
                        label = obj.optString("label", "Period"),
                        startMinutes = obj.optInt("startMinutes", 540),
                        endMinutes = obj.optInt("endMinutes", 595),
                        timeRange = obj.optString("timeRange", ""),
                        isBreak = obj.optBoolean("isBreak", false)
                    )
                )
            }
            return list
        }

        private fun parseSlots(arr: JSONArray?): List<SlotEntry> {
            if (arr == null) return emptyList()
            val list = mutableListOf<SlotEntry>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val pct = if (obj.has("attendancePct") && !obj.isNull("attendancePct")) {
                    obj.optDouble("attendancePct")
                } else {
                    null
                }
                list.add(
                    SlotEntry(
                        id = obj.optString("id", ""),
                        dayOfWeek = obj.optInt("dayOfWeek", 1),
                        startPeriod = obj.optInt("startPeriod", 1),
                        endPeriod = obj.optInt("endPeriod", obj.optInt("startPeriod", 1)),
                        periodSpan = obj.optInt("periodSpan", 1),
                        batch = obj.optString("batch", "ALL"),
                        slotKind = obj.optString("slotKind", "lecture"),
                        courseCode = obj.optString("courseCode", "").trim(),
                        title = obj.optString("title", "Class").trim(),
                        facultyName = obj.optString("facultyName", "").trim(),
                        room = obj.optString("room", "").trim(),
                        startMinutes = obj.optInt("startMinutes", 540),
                        endMinutes = obj.optInt("endMinutes", 595),
                        startLabel = obj.optString("startLabel", "P1").trim(),
                        timeRange = obj.optString("timeRange", "").trim(),
                        attendancePct = pct
                    )
                )
            }
            return list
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

            val openTimetableIntent = Intent(context, MainActivity::class.java).apply {
                action = "fastanchor.samay.WIDGET_OPEN_TIMETABLE"
                putExtra(SamayHomeWidgetProvider.EXTRA_LAUNCH_ROUTE, "/timetable")
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
            }
            val openTimetablePending = PendingIntent.getActivity(
                context,
                appWidgetId * 10 + 5,
                openTimetableIntent,
                flags
            )
            views.setOnClickPendingIntent(R.id.widget_tt_root, openTimetablePending)
            views.setOnClickPendingIntent(R.id.widget_tt_hero_card, openTimetablePending)
            views.setOnClickPendingIntent(R.id.widget_tt_list_card, openTimetablePending)

            val refreshIntent = Intent(context, SamayTimetableWidgetProvider::class.java).apply {
                action = ACTION_REFRESH_WIDGET
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            }
            val refreshPending = PendingIntent.getBroadcast(
                context,
                appWidgetId * 10 + 6,
                refreshIntent,
                flags
            )
            views.setOnClickPendingIntent(R.id.widget_tt_sync_pill, refreshPending)
        }

        private fun scheduleNextBoundaryRefresh(
            context: Context,
            rawJson: String?,
            nowMs: Long
        ) {
            try {
                if (rawJson.isNullOrBlank()) return
                val root = JSONObject(rawJson)
                if (!root.optBoolean("signedIn", false)) return
                val tt = root.optJSONObject("timetable") ?: return
                if (!tt.optBoolean("hasSchedule", false)) return

                val periods = parsePeriods(tt.optJSONArray("periods"))
                val slots = parseSlots(tt.optJSONArray("slots"))
                if (slots.isEmpty()) return

                val cal = Calendar.getInstance().apply { timeInMillis = nowMs }
                val calDow = cal.get(Calendar.DAY_OF_WEEK)
                val isoWeekday = if (calDow == Calendar.SUNDAY) 7 else (calDow - 1)
                val nowMinutes = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)

                val candidateMinutes = mutableSetOf<Int>()
                candidateMinutes.add(1440) // Midnight day rollover
                for (p in periods) {
                    if (p.startMinutes > nowMinutes) candidateMinutes.add(p.startMinutes)
                    if (p.endMinutes > nowMinutes) candidateMinutes.add(p.endMinutes)
                }
                for (s in slots) {
                    if (s.dayOfWeek == isoWeekday) {
                        if (s.startMinutes > nowMinutes) candidateMinutes.add(s.startMinutes)
                        if (s.endMinutes > nowMinutes) candidateMinutes.add(s.endMinutes)
                    }
                }

                val nextMinute = candidateMinutes.minOrNull() ?: return
                val targetCal = (cal.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 2)
                    set(Calendar.MILLISECOND, 0)
                    add(Calendar.MINUTE, nextMinute)
                }
                val triggerAt = maxOf(nowMs + 30_000L, targetCal.timeInMillis)

                val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
                val intent = Intent(context, SamayTimetableWidgetProvider::class.java).apply {
                    action = ACTION_REFRESH_WIDGET
                }
                val pending = PendingIntent.getBroadcast(
                    context,
                    BOUNDARY_ALARM_REQUEST_CODE,
                    intent,
                    pendingFlags()
                )
                am.setWindow(AlarmManager.RTC, triggerAt, 45_000L, pending)
            } catch (_: Exception) {}
        }

        private fun cancelBoundaryRefresh(context: Context) {
            try {
                val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
                val intent = Intent(context, SamayTimetableWidgetProvider::class.java).apply {
                    action = ACTION_REFRESH_WIDGET
                }
                val pending = PendingIntent.getBroadcast(
                    context,
                    BOUNDARY_ALARM_REQUEST_CODE,
                    intent,
                    pendingFlags()
                )
                am.cancel(pending)
            } catch (_: Exception) {}
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences(
            SamayHomeWidgetProvider.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        val rawJson = prefs.getString(SamayHomeWidgetProvider.KEY_SNAPSHOT_JSON, null)
        val nowMs = System.currentTimeMillis()
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId, rawJson, nowMs)
        }
        scheduleNextBoundaryRefresh(context, rawJson, nowMs)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?
    ) {
        updateSingleWidget(context, appWidgetManager, appWidgetId)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        cancelBoundaryRefresh(context)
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
