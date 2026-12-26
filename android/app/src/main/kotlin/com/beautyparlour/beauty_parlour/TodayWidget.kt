package com.beautyparlour.beauty_parlour

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteException
import android.text.format.DateFormat
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/// Home screen widget with today's appointments that are still to come or not
/// completed. It reads the app's database itself, so it is right even when the
/// app isn't running. Customers' names are left out unless the user turned them
/// on, because anyone near the phone can see it.
///
/// MainActivity refreshes it whenever the user leaves the app, and Android
/// every half hour, which also moves it on to the next day.
class TodayWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, views(context)) }
    }

    companion object {
        private val ROWS = intArrayOf(R.id.row1, R.id.row2, R.id.row3, R.id.row4)

        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = manager.getAppWidgetIds(ComponentName(context, TodayWidget::class.java))
            if (ids.isNotEmpty()) manager.updateAppWidget(ids, views(context))
        }

        private fun views(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.today_widget)
            val today = SimpleDateFormat("EEE, d MMM", Locale.ENGLISH).format(Date())
            views.setTextViewText(R.id.date, today)
            val lines = appointments(context)
            val message = when {
                lines == null -> "Open the app to see appointments"
                lines.isEmpty() -> "No more appointments today"
                lines.size > ROWS.size -> "and ${lines.size - ROWS.size} more"
                else -> ""
            }
            ROWS.forEachIndexed { i, row -> views.show(row, lines?.getOrNull(i) ?: "") }
            views.show(R.id.message, message)
            val open = Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            views.setOnClickPendingIntent(
                R.id.widget,
                PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE),
            )
            return views
        }

        private fun RemoteViews.show(view: Int, text: String) {
            setTextViewText(view, text)
            setViewVisibility(view, if (text.isEmpty()) View.GONE else View.VISIBLE)
        }

        /// One line for each appointment, or null when they can't be read, such
        /// as before the app was first opened.
        private fun appointments(context: Context): List<String>? {
            val file = context.getDatabasePath("beauty_parlour.db")
            if (!file.exists()) return null
            return try {
                SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READONLY).use(::read)
                    .map { (start, services, name) ->
                        listOf(time(context, start), name, services)
                            .filter { it.isNotEmpty() }
                            .joinToString("  ")
                    }
            } catch (e: SQLiteException) {
                Log.w("TodayWidget", "Appointments could not be read", e)
                null
            }
        }

        private fun read(db: SQLiteDatabase): List<Triple<String, String, String>> {
            val showNames = db.rawQuery(
                "SELECT 1 FROM settings WHERE key = 'widget_show_names' AND value = 'true'", null
            ).use { it.moveToFirst() }
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            val query = """
                SELECT a.start_time,
                  COALESCE((SELECT GROUP_CONCAT(service_name_snapshot, ', ')
                    FROM appointment_services WHERE appointment_id = a.id),
                    a.service_name_snapshot, ''),
                  ${if (showNames) "c.name" else "''"}
                FROM appointments a JOIN customers c ON c.id = a.customer_id
                WHERE a.appointment_date = ? AND a.status = 'PENDING'
                ORDER BY a.start_time, a.id
            """
            return db.rawQuery(query, arrayOf(today)).use { row ->
                buildList {
                    while (row.moveToNext()) {
                        add(Triple(row.getString(0), row.getString(1), row.getString(2)))
                    }
                }
            }
        }

        /// "15:30" as the phone shows times, such as "3:30 PM".
        private fun time(context: Context, start: String): String {
            val parts = start.split(":").mapNotNull { it.toIntOrNull() }
            if (parts.size < 2) return start
            val at = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, parts[0])
                set(Calendar.MINUTE, parts[1])
            }
            return DateFormat.getTimeFormat(context).format(at.time)
        }
    }
}
