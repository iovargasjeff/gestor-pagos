package com.iovargasjeff.gestor_pagos

import android.appwidget.*
import android.content.*
import android.widget.RemoteViews

private val providers=listOf(BalanceWidget::class.java, AgendaWidget::class.java)
fun hasWidgets(c:Context)=providers.any{AppWidgetManager.getInstance(c).getAppWidgetIds(ComponentName(c,it)).isNotEmpty()}
fun render(c:Context,data:Map<*,*>){
 providers.forEachIndexed { i,cls->
 val view=RemoteViews(c.packageName,if(i==0) R.layout.balance else R.layout.agenda)
 if(i==0){
 view.setTextViewText(R.id.amount,data["balance"].toString())
 view.setTextViewText(R.id.details,data["count"].toString())
 }else{
 val lines=data["upcoming"] as List<*>
 view.setTextViewText(R.id.details,if(lines.isEmpty())"Sin vencimientos próximos" else lines.joinToString("\n"))
 }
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
