package com.iovargasjeff.gestor_pagos

import android.app.*
import android.appwidget.AppWidgetManager
import android.content.*
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
 private lateinit var deviceChannel: MethodChannel

 override fun onNewIntent(intent: Intent) {
  super.onNewIntent(intent)
  setIntent(intent)
  if (intent.action == OPEN_CALENDAR && ::deviceChannel.isInitialized) {
   deviceChannel.invokeMethod("calendarReady", null)
  }
 }

 private fun takeCalendarTarget(): Int? {
  if (intent.action != OPEN_CALENDAR ||
      intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
  val target = intent.getIntExtra("calendarTarget", -1)
  intent.removeExtra("calendarTarget")
  return target.takeIf { it in 19000100..22001231 }
 }

 private var pending: MethodChannel.Result? = null
 private var contents: String? = null
 override fun configureFlutterEngine(engine:FlutterEngine){
  super.configureFlutterEngine(engine)
  val ctx=applicationContext
  val prefs=ctx.options()
  initChannel(ctx)
  deviceChannel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
  deviceChannel.setMethodCallHandler { call,r ->
   try{
    when(call.method){
     "calendarTarget" -> r.success(takeCalendarTarget())
     "widgetPlan"->r.success(widgetPlan(ctx))
     "update"->{render(ctx,call.arguments as Map<*,*>);schedule(ctx);r.success(null)}
     "config"->r.success(mapOf("enabled" to prefs.getBoolean("enabled",false),"days" to prefs.getInt("days",1),"minute" to prefs.getInt("minute",540),"allowed" to allowed(ctx),"exact" to exact(ctx)))
     "save"->{
      prefs.edit().putBoolean("enabled",call.argument<Boolean>("enabled")!!).putInt("days",call.argument<Int>("days")!!).putInt("minute",call.argument<Int>("minute")!!).apply()
      schedule(ctx);r.success(null)
     }
     "permission"->{
      if(allowed(ctx))r.success(true)
      else if(Build.VERSION.SDK_INT>=33 && checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=0 && pending==null){
       pending=r;requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"),91)
      }else r.success(false)
     }
     "settings","exact"->{
      val uri=android.net.Uri.parse("package:$packageName")
      startActivity(Intent(if(call.method=="exact") Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM else Settings.ACTION_APPLICATION_DETAILS_SETTINGS,uri));r.success(null)
     }
     "test"->{queueTest(ctx);r.success(null)}
     "pin"->{
      val m=AppWidgetManager.getInstance(ctx)
      r.success(Build.VERSION.SDK_INT>=26 && m.isRequestPinAppWidgetSupported && m.requestPinAppWidget(ComponentName(ctx,if(call.arguments==0) BalanceWidget::class.java else AgendaWidget::class.java),null,null))
     }
     "export","import"->{
      check(pending==null)
      val write=call.method=="export"
      contents=call.arguments as? String
      require(!write || contents!!.toByteArray().size<=LIMIT)
      val intent=Intent(if(write) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
      intent.type="application/json"
      if(write)intent.putExtra(Intent.EXTRA_TITLE,"pagos-${System.currentTimeMillis()}.json")
      startActivityForResult(intent,if(write)92 else 93)
      pending=r
     }
     else->r.notImplemented()
    }
   }catch(e:Exception){r.error("android",e.message,null)}
  }
 }
 override fun onRequestPermissionsResult(code:Int, permissions:Array<out String>, results:IntArray){
  super.onRequestPermissionsResult(code,permissions,results)
  if(code==91){pending?.success(results.firstOrNull()==0);pending=null}
 }
 override fun onActivityResult(code:Int,result:Int,data:Intent?){
  super.onActivityResult(code,result,data)
  if(code!=92 && code!=93)return
  val r=pending?:return
  val text=contents
  contents=null;pending=null
  val uri=data?.data
  if(result!=RESULT_OK||uri==null){r.success(null);return}
  Thread{
   try{
    if(code==92){
     contentResolver.openOutputStream(uri,"wt")!!.use{it.write(text!!.toByteArray())}
     runOnUiThread{r.success(true)}
    }else{
     val bytes=ByteArrayOutputStream()
     contentResolver.openInputStream(uri)!!.use{ stream->
      val buf=ByteArray(8192)
      while(true){
       val n=stream.read(buf)
       if(n<0)break
       require(bytes.size()+n<=LIMIT)
       bytes.write(buf,0,n)
      }
     }
     val value=bytes.toString("UTF-8")
     runOnUiThread{r.success(value)}
    }
   }catch(e:Exception){runOnUiThread{r.error("file",e.message,null)}}
  }.start()
 }
}
private const val LIMIT=16*1024*1024
