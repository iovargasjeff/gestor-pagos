package com.iovargasjeff.gestor_pagos

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import java.text.SimpleDateFormat
import java.util.Locale
import android.util.DisplayMetrics
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import java.util.GregorianCalendar

private fun Context.ids(provider: Class<out AppWidgetProvider>) =
    AppWidgetManager.getInstance(this).getAppWidgetIds(ComponentName(this, provider))

fun hasWidgets(c: Context) =
    c.ids(BalanceWidget::class.java).isNotEmpty() || c.ids(AgendaWidget::class.java).isNotEmpty()

internal const val FIRST_MONTH = 1900 * 12
internal const val LAST_MONTH = 2200 * 12 + 11
private const val MOVE = "com.iovargasjeff.gestor_pagos.CHANGE_MONTH"
const val OPEN_CALENDAR = "com.iovargasjeff.gestor_pagos.OPEN_CALENDAR"
internal fun shownKey(id: Int) = "calendar.shown.$id"
private fun key(id: Int) = "calendar.month.$id"
internal fun currentMonth() = GregorianCalendar().run { get(Calendar.YEAR) * 12 + get(Calendar.MONTH) }

// An absent selection follows the local calendar across midnight, including New Year.
internal fun Context.month(id: Int, today: Int): Int {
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
    val version = CalendarPages.version(c, invalidate = only == null)
    val pages = months.toMutableSet()
    if (months.isNotEmpty()) {
        pages.add(today)
        if (only != null) pages.add(c.options().getInt(shownKey(only), today))
        for (offset in listOf(-1, 1, -2, 2, -3, 3)) {
            for (month in months) {
                val index = month + offset
                if (index in FIRST_MONTH..LAST_MONTH && pages.size < CalendarPages.LIMIT) pages.add(index)
            }
        }
    }
    return mapOf("months" to pages.toList(), "agenda" to agenda, "pageVersion" to version)
}

// YYYYMM00 opens the month. YYYYMMDD opens one date. Use the date as
// requestCode so Android never reuses the extras from a different page.
private fun openCalendar(c: Context, target: Int): PendingIntent {
    val intent = Intent(c, MainActivity::class.java)
        .setAction(OPEN_CALENDAR)
        .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        .putExtra("calendarTarget", target)
    return PendingIntent.getActivity(c, target, intent, PendingIntent.FLAG_IMMUTABLE)
}

private val dayIds = intArrayOf(R.id.day_mon, R.id.day_tue, R.id.day_wed, R.id.day_thu,
    R.id.day_fri, R.id.day_sat, R.id.day_sun)

private fun RemoteViews.bindCalendar(c: Context, month: Int) {
    val initial = GregorianCalendar(month / 12, month % 12, 1)
    val es = Locale.forLanguageTag("es-PE")
    val title = SimpleDateFormat("MMMM 'de' yyyy", es).format(initial.time)
    setContentDescription(R.id.open_calendar, "Abrir $title")
    setOnClickPendingIntent(R.id.open_calendar, openCalendar(c, (month / 12 * 100 + month % 12 + 1) * 100))
    val label = SimpleDateFormat("EEEE, d 'de' MMMM 'de' yyyy", es)
    // PaperMonth uses Monday first, including adjacent months and leap days.
    initial.add(Calendar.DAY_OF_MONTH, -((initial.get(Calendar.DAY_OF_WEEK) + 5) % 7))
    removeAllViews(R.id.weeks)
    repeat(6) {
        val row = RemoteViews(c.packageName, R.layout.calendar_week)
        for (cell in dayIds) {
            val year = initial.get(Calendar.YEAR)
            if (year in 1900..2200) {
                val date = year * 10000 + (initial.get(Calendar.MONTH) + 1) * 100 + initial.get(Calendar.DAY_OF_MONTH)
                row.setContentDescription(cell, label.format(initial.time))
                row.setOnClickPendingIntent(cell, openCalendar(c, date))
            }
            initial.add(Calendar.DAY_OF_MONTH, 1)
        }
        addView(R.id.weeks, row)
    }
}

// One full update attaches the correct 42 day targets to the high quality page.
internal fun showCalendar(c: Context, id: Int, month: Int, bitmap: Bitmap) {
    val today = currentMonth()
    bitmap.density = DisplayMetrics.DENSITY_DEFAULT
    val views = RemoteViews(c.packageName, R.layout.balance).apply {
        setImageViewBitmap(R.id.card, bitmap)
        bindCalendar(c, month)
        setViewVisibility(R.id.today, if (month == today) View.INVISIBLE else View.VISIBLE)
        setOnClickPendingIntent(R.id.today, moveIntent(c, id, 0))
        setOnClickPendingIntent(R.id.previous_month, moveIntent(c, id, -1))
        setOnClickPendingIntent(R.id.next_month, moveIntent(c, id, 1))
    }
    if (c.month(id, today) != month) return
    AppWidgetManager.getInstance(c).updateAppWidget(id, views)
    c.options().edit().putInt(shownKey(id), month).apply()
}

fun render(c: Context, data: Map<*, *>, only: Int? = null, done: () -> Unit = {}) {
    CalendarPages.publish(c, data, only, c.ids(BalanceWidget::class.java), done)
    if (only != null) return
    val manager = AppWidgetManager.getInstance(c)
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
        ids.forEach { edit.remove(key(it)).remove(shownKey(it)) }
        edit.apply()
    }
}

class AgendaWidget : PaymentWidget()
