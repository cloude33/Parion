package com.bulut.wallet

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class ParionWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    appWidgetIds.forEach { widgetId ->
      val views =
          RemoteViews(context.packageName, R.layout.widget_parion).apply {
            // Temaya dokununca uygulamayı aç
            val pendingIntent =
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
            setOnClickPendingIntent(R.id.widget_container, pendingIntent)

            setTextViewText(
                R.id.widget_balance,
                widgetData.getString("total_balance", null) ?: "₺0",
            )
            setTextViewText(
                R.id.widget_income,
                widgetData.getString("month_income", null) ?: "₺0",
            )
            setTextViewText(
                R.id.widget_expense,
                widgetData.getString("month_expense", null) ?: "₺0",
            )
            setTextViewText(
                R.id.widget_net,
                widgetData.getString("net_balance", null) ?: "₺0",
            )
            val updated = widgetData.getString("updated_at", null)
            setTextViewText(
                R.id.widget_updated,
                if (updated != null) "Son güncelleme: $updated" else "",
            )
          }

      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }
}
