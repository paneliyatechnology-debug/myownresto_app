package com.myownresto.mobile

import android.app.*
import android.content.*
import android.os.Build
import com.google.firebase.messaging.*

fun Store.connectPush(token:String){
    val user=scope
    if(user=="::" || locked() || prefs.getBoolean("disabled:$user",false))return
    val notification=ctx.getSystemService(NotificationManager::class.java)
    if(!notification.areNotificationsEnabled())return
    val endpoint=prefs.getString("endpoint",null) ?: "https://android.invalid/"+uuid()
    prefs.edit().putString("endpoint",endpoint).commit()
    val registered=user+":"+token
    if(prefs.getString("registered","")==registered && prefs.getString("push","")==user)return
    request("staff-alerts", obj("endpoint" to endpoint,"fcmToken" to token))
    prefs.edit().putString("push",user).putString("registered",registered).commit()
}
class PosMessaging:FirebaseMessagingService(){
    override fun onNewToken(token:String){
        work.execute {runCatching{Store.get(this).connectPush(token)}}
    }
    override fun onMessageReceived(message:RemoteMessage){
        val store=Store.get(this)
        val data=message.data
        if(store.locked() || store.scope!=data["scope"] || store.prefs.getString("push","")!=store.scope)return
        val manager=getSystemService(NotificationManager::class.java)
        if(!manager.areNotificationsEnabled())return
        val channel="pos_orders"
        val builder=if(Build.VERSION.SDK_INT>=26){
            manager.createNotificationChannel(NotificationChannel(channel,"Orders & kitchen",NotificationManager.IMPORTANCE_HIGH))
            Notification.Builder(this,channel)
        }else Notification.Builder(this)
        val open=Intent(this,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
        if (data["kind"] == "ready" && !data["ticketId"].isNullOrEmpty()) {
            // Extras alone do not distinguish PendingIntents for multiple tickets.
            open.action = "com.myownresto.mobile.READY." + data["ticketId"]
            open.putExtra("ticketScope", data["scope"])
            open.putExtra("readyTicket", data["ticketId"])
        }
        val action=PendingIntent.getActivity(this,0,open,PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val alert=builder.setSmallIcon(R.drawable.alert).setContentTitle(data["title"]).setContentText(data["body"])
            .setStyle(Notification.BigTextStyle().bigText(data["body"])).setContentIntent(action)
            .setPriority(Notification.PRIORITY_HIGH).setVisibility(Notification.VISIBILITY_PRIVATE)
            .setOnlyAlertOnce(true).setAutoCancel(true).build()
        manager.notify(data["id"]?:message.messageId,1,alert)
    }
}
