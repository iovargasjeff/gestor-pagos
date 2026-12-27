package com.iovargasjeff.gestor_pagos

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.util.DisplayMetrics
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import java.util.GregorianCalendar

private fun Context.ids(provider: Class<out AppWidgetProvider>) =
    AppWidgetManager.getInstance(this).getAppWidgetIds(ComponentName(this, provider))

fun hasWidgets(c: Context) =
    c.ids(BalanceWidget::class.java).isNotEmpty() || c.ids(AgendaWidget::class.java).isNotEmpty()

private const val FIRST_MONTH = 1900 * 12
private const val LAST_MONTH = 2200 * 12 + 11
private const val MOVE = "com.iovargasjeff.gestor_pagos.CHANGE_MONTH"
private fun key(id: Int) = "calendar.month.$id"
private fun currentMonth() = GregorianCalendar().run { get(Calendar.YEAR) * 12 + get(Calendar.MONTH) }

// An absent selection follows the local calendar across midnight, including New Year.
private fun Context.month(id: Int, today: Int): Int {
    val prefs = options()
    val selected = prefs.getInt(key(id), today)
    if (selected == today && prefs.contains(key(id))) prefs.edit().remove(key(id)).apply()
    return selected
}

private fun moveIntent(c: Context, id: Int, step: Int): PendingIntent {
    val intent = Intent(c, ReminderReceiver::class.java)
        .setAction(MOVE)
        .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
        .putExtra("step", step)
    // Extras are not part of PendingIntent identity.
    return PendingIntent.getBroadcast(c, id * 3 + step, intent, PendingIntent.FLAG_IMMUTABLE)
}

fun isCalendarMove(intent: Intent) = intent.action == MOVE

fun changeMonth(c: Context, intent: Intent): Int? {
    val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, -1)
    val step = intent.getIntExtra("step", 2)
    if (step !in -1..1 || id !in c.ids(BalanceWidget::class.java)) return null
    val today = currentMonth()
    val target = if (step == 0) today else c.month(id, today) + step
    if (target !in FIRST_MONTH..LAST_MONTH) return null
    val edit = c.options().edit()
    if (target == today) edit.remove(key(id)) else edit.putInt(key(id), target)
    edit.apply()
    return id
}

fun widgetPlan(c: Context, only: Int? = null): Map<String, Any>? {
    val today = currentMonth()
    val months = c.ids(BalanceWidget::class.java)
        .filter { only == null || it == only }
        .map { c.month(it, today) }.distinct()
    val agenda = only == null && c.ids(AgendaWidget::class.java).isNotEmpty()
    if (months.isEmpty() && !agenda) return null
    return mapOf("months" to months, "agenda" to agenda)
}

fun render(c: Context, data: Map<*, *>, only: Int? = null) {
    val manager = AppWidgetManager.getInstance(c)
    val today = currentMonth()
    for (id in c.ids(BalanceWidget::class.java)) {
        if (only != null && id != only) continue
        // Ignore an older render if another tap changed the selected month.
        val month = c.month(id, today)
        val bytes = data["calendar:$month"] as? ByteArray ?: continue
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: continue
        bitmap.density = DisplayMetrics.DENSITY_DEFAULT
        val views = RemoteViews(c.packageName, R.layout.balance).apply {
            setImageViewBitmap(R.id.card, bitmap)
            setOnClickPendingIntent(R.id.open_calendar, openApp(c))
            setViewVisibility(R.id.today, if (month == today) View.INVISIBLE else View.VISIBLE)
            setOnClickPendingIntent(R.id.today, moveIntent(c, id, 0))
            setOnClickPendingIntent(R.id.previous_month, moveIntent(c, id, -1))
            setOnClickPendingIntent(R.id.next_month, moveIntent(c, id, 1))
        }
        manager.updateAppWidget(id, views)
    }
    if (only != null) return
    val bytes = data["agenda"] as? ByteArray ?: return
    val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return
    val views = RemoteViews(c.packageName, R.layout.agenda).apply {
        setImageViewBitmap(R.id.card, bitmap)
        setOnClickPendingIntent(R.id.card, openApp(c))
    }
    manager.updateAppWidget(ComponentName(c, AgendaWidget::class.java), views)
}

open class PaymentWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        context.sendBroadcast(Intent(context, ReminderReceiver::class.java).setAction("refresh"))
    }

    override fun onDisabled(context: Context) = schedule(context)
}

class BalanceWidget : PaymentWidget() {
    override fun onDeleted(context: Context, ids: IntArray) {
        val edit = context.options().edit()
        ids.forEach { edit.remove(key(it)) }
        edit.apply()
    }
}

class AgendaWidget : PaymentWidget()
