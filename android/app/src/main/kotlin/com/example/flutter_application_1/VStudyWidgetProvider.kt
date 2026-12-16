package com.example.flutter_application_1

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class VStudyWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: android.content.SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.vstudy_widget)
            views.setTextViewText(R.id.widget_title, widgetData.getString("title", "Lịch ngày mai"))
            views.setTextViewText(R.id.widget_classes, widgetData.getString("classes", "Đang tải lịch học…"))
            views.setTextViewText(R.id.widget_dues, widgetData.getString("dues", "Đang tải deadline…"))
            val intent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                data = Uri.parse("vstudy://voice")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            views.setOnClickPendingIntent(R.id.widget_mic, android.app.PendingIntent.getActivity(
                context, 42, intent,
                android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
            ))
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
