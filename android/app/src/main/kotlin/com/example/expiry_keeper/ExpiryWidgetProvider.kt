package com.example.expiry_keeper

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import java.util.Calendar

class ExpiryWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context, appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray, widgetData: SharedPreferences
    ) {
        val (title, body) = buildText(widgetData.getString("items_json", "[]") ?: "[]")
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.expiry_widget).apply {
                setTextViewText(R.id.widget_title, title)
                setTextViewText(R.id.widget_body, body)
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    // คำนวณ D-x ใหม่ทุกครั้งที่วิดเจ็ตรีเฟรช ตัวเลขจึงตรงแม้ไม่ได้เปิดแอป
    private fun buildText(json: String): Pair<String, String> {
        val arr = JSONArray(json)
        val today = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val lines = mutableListOf<String>()
        var urgent = 0
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            val days = Math.round((o.getLong("e") - today) / 86_400_000.0)
            if (days <= 7) urgent++
            val (dot, label) = when {
                days < 0 -> "🔴" to "เลย ${-days} วัน"
                days == 0L -> "🔴" to "หมดวันนี้"
                days <= 3 -> "🟠" to "D-$days"
                days <= 7 -> "🟡" to "D-$days"
                else -> "🟢" to "D-$days"
            }
            lines += "$dot $label  ${o.getString("n")}"
        }
        val title = if (urgent > 0) "⏰ ใกล้หมดอายุ $urgent รายการ" else "✅ ไม่มีของเร่งด่วน"
        val body = if (lines.isEmpty()) "ยังไม่มีรายการ แตะเพื่อเพิ่มของ" else lines.take(5).joinToString("\n")
        return title to body
    }
}
