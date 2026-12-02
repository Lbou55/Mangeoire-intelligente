package com.example.admin_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/** Home screen widget implemented with Android RemoteViews for broad launcher support. */
class AdminWidgetReceiver : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { updateOne(context, manager, it) }
    }

    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = android.content.ComponentName(context, AdminWidgetReceiver::class.java)
            manager.getAppWidgetIds(component).forEach { updateOne(context, manager, it) }
        }

        private fun updateOne(context: Context, manager: AppWidgetManager, id: Int) {
            val data = context.getSharedPreferences("admin_widget", Context.MODE_PRIVATE)
            val cows = data.getInt("cows", 0)
            val alerts = data.getInt("alerts", 0)
            val views = RemoteViews(context.packageName, R.layout.admin_widget_layout)
            views.setInt(
                R.id.admin_widget_root,
                "setBackgroundResource",
                if (alerts > 0) R.drawable.admin_widget_warning else R.drawable.admin_widget_background,
            )
            views.setTextViewText(R.id.admin_widget_title, "Mangeoire · Admin")
            views.setTextViewText(R.id.admin_widget_cows, "$cows vaches")
            views.setTextColor(R.id.admin_widget_title, android.graphics.Color.WHITE)
            views.setTextColor(R.id.admin_widget_cows, android.graphics.Color.WHITE)
            views.setTextViewText(
                R.id.admin_widget_alerts,
                if (alerts == 0) "Aucune alerte d'appétit" else "$alerts alertes d'appétit",
            )
            views.setTextColor(R.id.admin_widget_alerts, 0xFFE3F3E6.toInt())
            val open = PendingIntent.getActivity(
                context, 8102, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.admin_widget_root, open)
            manager.updateAppWidget(id, views)
        }
    }
}
