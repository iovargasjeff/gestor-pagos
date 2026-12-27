package com.iovargasjeff.gestor_pagos

import android.appwidget.*
import android.content.*
import android.widget.RemoteViews

private val providers=listOf(BalanceWidget::class.java, AgendaWidget::class.java)
fun hasWidgets(c:Context)=providers.any{AppWidgetManager.getInstance(c).getAppWidgetIds(ComponentName(c,it)).isNotEmpty()}
fun render(c:Context,data:Map<*,*>){
 providers.forEachIndexed { i,cls->
 val view=RemoteViews(c.packageName,if(i==0) R.layout.balance else R.layout.agenda)
 val bytes=data[if(i==0) "calendar" else "agenda"] as? ByteArray ?: return@forEachIndexed
 val bitmap=android.graphics.BitmapFactory.decodeByteArray(bytes,0,bytes.size) ?: return@forEachIndexed
 view.setImageViewBitmap(R.id.card,bitmap)
 view.setOnClickPendingIntent(R.id.card,openApp(c))
 AppWidgetManager.getInstance(c).updateAppWidget(ComponentName(c,cls),view)
 }
}
open class PaymentWidget:AppWidgetProvider(){
 override fun onUpdate(context:Context,m:AppWidgetManager,ids:IntArray){
 context.sendBroadcast(Intent(context,ReminderReceiver::class.java).setAction("refresh"))
 }
 override fun onDisabled(context:Context){schedule(context)}
}
class BalanceWidget:PaymentWidget()
class AgendaWidget:PaymentWidget()
