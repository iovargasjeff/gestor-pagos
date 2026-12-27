package com.iovargasjeff.gestor_pagos

import android.app.*
import android.content.*
import android.os.*
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar

const val CHANNEL="pagos/device"
private const val NOTICE="vencimientos"
fun Context.options()=getSharedPreferences("pagos",Context.MODE_PRIVATE)
private fun Context.alarms()=getSystemService(AlarmManager::class.java)
fun exact(c:Context)= Build.VERSION.SDK_INT<31 || c.alarms().canScheduleExactAlarms()
fun initChannel(c:Context){
 if(Build.VERSION.SDK_INT>=26)c.getSystemService(NotificationManager::class.java).createNotificationChannel(NotificationChannel(NOTICE,"Vencimientos",NotificationManager.IMPORTANCE_DEFAULT))
}
fun allowed(c:Context):Boolean{
 val m=c.getSystemService(NotificationManager::class.java)
 return m.areNotificationsEnabled() && (Build.VERSION.SDK_INT<26||m.getNotificationChannel(NOTICE)?.importance!=NotificationManager.IMPORTANCE_NONE)
}
fun openApp(c:Context)=PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
private fun alarm(c:Context,action:String)=PendingIntent.getBroadcast(c,0,Intent(c,ReminderReceiver::class.java).setAction(action),PendingIntent.FLAG_IMMUTABLE)
private fun set(c:Context,time:Long,action:String){
 val p=alarm(c,action)
 if(exact(c)){
  try{c.alarms().setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,p);return}catch(_:SecurityException){}
 }
 c.alarms().setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,p)
}
fun queueTest(c:Context)=set(c,System.currentTimeMillis()+5000,"test")
fun schedule(c:Context){
 val prefs=c.options()
 val minute=prefs.getInt("minute",540)
 fun next(m:Int):Long{
  val cal=Calendar.getInstance()
  cal.set(Calendar.HOUR_OF_DAY,m/60);cal.set(Calendar.MINUTE,m%60)
  cal.set(Calendar.SECOND,0);cal.set(Calendar.MILLISECOND,0)
  if(cal.timeInMillis<=System.currentTimeMillis())cal.add(Calendar.DATE,1)
  return cal.timeInMillis
 }
 if(prefs.getBoolean("enabled",false))set(c,next(minute),"due")
 else c.alarms().cancel(alarm(c,"due"))
 if(hasWidgets(c))c.alarms().set(AlarmManager.RTC_WAKEUP,next(0),alarm(c,"refresh"))
 else c.alarms().cancel(alarm(c,"refresh"))
}
@Suppress("DEPRECATION")
private fun notify(c:Context,title:String,lines:List<*>){
 if(lines.isEmpty()||!allowed(c))return
 val b=if(Build.VERSION.SDK_INT>=26)Notification.Builder(c,NOTICE)else Notification.Builder(c)
 val text=lines.joinToString("\n")
 val notification=b.setSmallIcon(R.drawable.ic_notice).setContentTitle(title).setContentText(lines.first().toString())
  .setStyle(Notification.BigTextStyle().bigText(text)).setContentIntent(openApp(c)).setAutoCancel(true)
  .setVisibility(Notification.VISIBILITY_PRIVATE).build()
 c.getSystemService(NotificationManager::class.java).notify(if(title=="Aviso de prueba") 2 else 1,notification)
}
class ReminderReceiver:BroadcastReceiver(){
 override fun onReceive(context:Context,intent:Intent){
  val c=context.applicationContext
  val action=intent.action
  if (isCalendarMove(intent)) {
   val id = changeMonth(c, intent) ?: return
   val pending = goAsync()
   CalendarPages.move(c, id, { plan, release ->
    runBackground(c, null, null, id, plan, release)
   }) { refresh ->
    if (refresh) runBackground(c, action, pending, id) else pending.finish()
   }
   return
  }
  initChannel(c)
  schedule(c)
  if(action!="due" && action!="test" && !hasWidgets(c))return
  runBackground(c, action, goAsync(), null)
 }

 private fun runBackground(
  c: Context, action: String?, pending: PendingResult?, widgetId: Int?,
  prefetch: Map<String, Any>? = null, release: () -> Unit = {}
 ) {
  val engine=FlutterEngine(c)
  val handler=Handler(Looper.getMainLooper())
  var done=false
  val finish = Runnable {
   if (!done) {
    done = true
    handler.removeCallbacksAndMessages(null)
    engine.destroy()
    pending?.finish()
    release()
   }
  }
  handler.postDelayed(finish,8500)
  MethodChannel(engine.dartExecutor.binaryMessenger,CHANNEL).setMethodCallHandler {call,r->
   when(call.method){
    "widgetPlan"->r.success(prefetch ?: widgetPlan(c, widgetId))
    "days"->r.success(c.options().getInt("days",1))
    "deliver","failed"->{
     r.success(null)
     if (call.method == "failed") {
      handler.post(finish)
     } else if (prefetch != null) {
      CalendarPages.publish(c, call.arguments as Map<*, *>, widgetId, intArrayOf()) { handler.post(finish) }
     } else {
      try {
       if(action=="test")notify(c,"Aviso de prueba",listOf("Los recordatorios de pagos funcionan en este celular."))
       if(action=="due"&&c.options().getBoolean("enabled",false))
        notify(c,call.argument<String>("title")!!,call.argument<List<*>>("alerts")!!)
       render(c, call.arguments as Map<*, *>, widgetId) { handler.post(finish) }
      } catch (e: RuntimeException) {
       android.util.Log.w("CalendarPages", "Background refresh failed", e)
       handler.post(finish)
      }
     }
    }
    else->r.notImplemented()
   }
  }
  val path=FlutterInjector.instance().flutterLoader().findAppBundlePath()
  engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(path,"backgroundPayments"))
 }
}
