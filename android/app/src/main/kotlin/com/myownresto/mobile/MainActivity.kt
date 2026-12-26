package com.myownresto.mobile

import android.net.*
import android.content.Intent
import android.os.Build
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray

class MainActivity:FlutterActivity(){
    val db by lazy { Store.get(this) }
    val net by lazy { getSystemService(ConnectivityManager::class.java) }
    lateinit var bridge:MethodChannel
    val callback=object:ConnectivityManager.NetworkCallback(){
        override fun onAvailable(network:Network){runOnUiThread{if(!isDestroyed)bridge.invokeMethod("online",null)}}
        override fun onLost(network:Network){runOnUiThread{if(!isDestroyed)bridge.invokeMethod("offline",null)}}
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.hasExtra("readyTicket") && ::bridge.isInitialized) {
            bridge.invokeMethod("ticketTap", null)
        }
    }

    override fun configureFlutterEngine(engine:FlutterEngine){
        super.configureFlutterEngine(engine)
        bridge=MethodChannel(engine.dartExecutor.binaryMessenger,"myownresto/pos")
        bridge.setMethodCallHandler{call,reply->
            val action=call.method
            val data=J(call.arguments as String)
            if (action == "consumeTicket") {
                val ticket = intent.getStringExtra("readyTicket")
                val owner = intent.getStringExtra("ticketScope")
                intent.removeExtra("readyTicket")
                intent.removeExtra("ticketScope")
                val allowed = owner == data.str("scope") && owner == db.scope &&
                    !db.locked() && owner == db.prefs.getString("push", "")
                reply.success(if (allowed && ticket != null) obj("id" to ticket).toString() else "{}")
                return@setMethodCallHandler
            }
            if(action=="menuFile"||action=="aiFile"){
                val chat=action=="aiFile"
                if(pendingMenu!=null||db.scope!=data.str("scope")||db.locked()||!(if(chat) db.has("ai")&&db.can("view_reports") else db.has("menu")&&db.can("edit_menu"))){
                    reply.error("menu","Menu import unavailable",null)
                    return@setMethodCallHandler
                }
                val scan=chat||data.optBoolean("scan")
                try{
                    pendingMenu=Triple(reply,db.scope,scan)
                    startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply{
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type="*/*"
                        putExtra(Intent.EXTRA_MIME_TYPES,if(scan)arrayOf("image/jpeg","image/png","application/pdf") else arrayOf("text/csv","text/comma-separated-values","application/vnd.ms-excel","application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"))
                    },if(chat) 9216 else 9215)
                }catch(e:Exception){pendingMenu=null;reply.error("menu","File picker unavailable",null)}
                return@setMethodCallHandler
            }
            if(action=="guestLink"){
                try{
                    val path=data.getString("path")
                    val dial=path.startsWith("tel:")
                    val intent=if(dial){
                        val phone=path.drop(4).filter{it.isDigit()||it=='+'}
                        require(phone.length in 7..16)
                        Intent(Intent.ACTION_DIAL,Uri.fromParts("tel",phone,null))
                    }else{
                        require(listOf("/qr/","/menu/","/track/").any{path.startsWith(it)})
                        Intent(Intent.ACTION_VIEW,Uri.parse(getString(R.string.pos_origin)+path))
                    }
                    startActivity(intent)
                    reply.success("{}")
                }catch(e:Exception){reply.error("guestLink","Cannot open this link on this device",null)}
                return@setMethodCallHandler
            }
            if(action=="export"){
                if(pendingFile!=null){reply.error("busy","Finish the current download first",null);return@setMethodCallHandler}
                try{
                    pendingFile=reply to android.util.Base64.decode(data.getString("bytes"),0)
                    startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply{
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type=data.getString("mime")
                        putExtra(Intent.EXTRA_TITLE,data.getString("name"))
                    },9214)
                }catch(e:Exception){pendingFile=null;reply.error("export","Could not open file picker",null)}
                return@setMethodCallHandler
            }
            if(action=="alerts"){
                if(data.optBoolean("auto") && db.prefs.getBoolean("disabled:"+db.scope,false)){reply.success("{}");return@setMethodCallHandler}
                enable()
                reply.success("{}")
                return@setMethodCallHandler
            }
            work.execute {
                try{
                    val result=handle(action,data).toString()
                    runOnUiThread{reply.success(result)}
                }catch(e:Exception){
                    val msg=when(e){
                        is ApiError->e.message
                        is java.io.IOException->"Cannot reach the POS server. Check Wi-Fi."
                        else->e.message?:"Unable to complete request"
                    }
                    runOnUiThread{reply.error((e as? ApiError)?.code?.toString()?:"error",msg,null)}
                }
            }
        }
        net.registerDefaultNetworkCallback(callback)
    }
    private var pendingMenu:Triple<MethodChannel.Result,String,Boolean>?=null
    private var pendingFile:Pair<MethodChannel.Result,ByteArray>?=null
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        if(requestCode==9215||requestCode==9216){
            val chat=requestCode==9216
            val (reply,scope,scan)=pendingMenu?:return
            pendingMenu=null
            val uri=data?.data
            if(resultCode!=RESULT_OK||uri==null){reply.success("{}");return}
            work.execute{
                try{
                    check(scope==db.scope&&!db.locked()&&(if(chat) db.has("ai")&&db.can("view_reports") else db.has("menu")&&db.can("edit_menu")&&(!scan||db.has("ai"))))
                    val mime=contentResolver.getType(uri)?:"application/octet-stream"
                    val ext=when(mime){
                        "image/png"->"png"
                        "image/jpeg"->"jpg"
                        "application/pdf"->"pdf"
                        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"->"xlsx"
                        else->"csv"
                    }
                    require(mime.matches(Regex("[a-zA-Z0-9.+/-]+")))
                    val bytes=java.io.ByteArrayOutputStream()
                    requireNotNull(contentResolver.openInputStream(uri)).use{file->
                        val buf=ByteArray(8192)
                        while(true){
                            val count=file.read(buf)
                            if(count<0)break
                            require(bytes.size()+count<=10*1024*1024){"Select a file under 10 MB"}
                            bytes.write(buf,0,count)
                        }
                    }
                    val response=db.request(if(chat)"ai/assistant" else if(scan)"menu/ai/parse-menu-card" else "menu/import",method="POST",file=Triple(ext,mime,bytes.toByteArray()))
                    runOnUiThread{reply.success(response.toString())}
                }catch(e:Exception){runOnUiThread{reply.error("import",e.message?:"Import failed",null)}}
            }
            return
        }
        if(requestCode!=9214){super.onActivityResult(requestCode,resultCode,data);return}
        val (reply,bytes)=pendingFile?:return
        pendingFile=null
        val uri=data?.data
        if(resultCode!=RESULT_OK||uri==null){reply.success("{}");return}
        work.execute {
            try{
                requireNotNull(contentResolver.openOutputStream(uri,"wt")).use{it.write(bytes)}
                runOnUiThread{reply.success(obj("saved" to true).toString())}
            }catch(e:Exception){runOnUiThread{reply.error("export","Could not write the file",null)}}
        }
    }
    override fun onDestroy(){net.unregisterNetworkCallback(callback);super.onDestroy()}
    fun state()=obj("version" to BuildConfig.VERSION_NAME, "origin" to getString(R.string.pos_origin),"user" to db.access,"locked" to db.locked(),"menu" to db.cache("menu"),"tables" to db.cache("tables"),
        "online" to (net.activeNetwork!=null),"pending" to db.pendingCount(),
        "push" to (db.prefs.getString("push","")==db.scope && getSystemService(android.app.NotificationManager::class.java).areNotificationsEnabled()))
    fun handle(action:String,d:J):Any{
        if(action=="state")return state()
        if(action=="login"){
            db.login(d.getString("phone"),d.getString("pin"))
            if(!db.locked() && db.access.str("role")!="qr_display")runCatching{db.loadMenu()}
            if(db.access.str("role")!="qr_display")db.schedule()
            return state()
        }
        if(action=="logout"){db.logout();return state()}
        check(db.scope!="::" && db.scope==d.str("scope")){"Sign in again"}
        if(action=="access"){
            db.refreshAccess()
            return obj("user" to db.access,"locked" to db.locked())
        }
        if(action=="upload"){
            if(db.sync())db.schedule()
            return obj("user" to db.access,"locked" to db.locked(),"pending" to db.pendingCount())
        }
        if(action=="sync"){
            if(db.pendingCount() == 0)db.refreshAccess() else if(db.sync())db.schedule()
            if(!db.locked())db.loadMenu()
            return state()
        }
        if(action=="test")return db.request("staff-alerts/test",obj("endpoint" to db.prefs.getString("endpoint",null)))
        if(action=="history")return JSONArray(db.bills())
        if(action=="disable"){
            db.prefs.edit().remove("push").remove("registered").putBoolean("disabled:"+db.scope,true).commit()
            getSystemService(android.app.NotificationManager::class.java).cancelAll()
            db.prefs.getString("endpoint",null)?.let{db.request("staff-alerts",obj("endpoint" to it),"DELETE")}
            return state()
        }
        val pathForAccess=d.str("path")
        val ownerPlan=action=="api" && db.access.str("role")=="owner" &&
            Regex("saas/(plans|subscription|buyer|history|invoices/[A-Za-z0-9_-]+|checkout(/[A-Za-z0-9_-]+/verify)?|renewal/(verify|refresh|cancel))").matches(pathForAccess.substringBefore('?'))
        check(!db.locked() || ownerPlan && !db.access.optBoolean("suspended")){"Licence expired"}
        return when(action){
            "catalog"->{
                check(db.has("pos") && db.can("create_order") && db.has("menu") && db.can("edit_menu"))
                return db.refreshMenu()
            }
            "paper"->{
                val kind=d.getString("kind")
                require(kind=="KOT"||kind=="Bill")
                val key="print:"+db.access.str("tenantId")+":"+db.access.str("outletId")+":"+kind
                d.optJSONObject("config")?.let{
                    check(db.has("settings")&&db.can("manage_devices"))
                    check(db.prefs.edit().putString(key,it.toString()).commit())
                }
                J(db.prefs.getString(key,"{}")?:"{}")
            }
            "kiosk"->{
                check(db.has("kiosk") && db.can("manage_devices"))
                val key="kiosk:"+db.access.str("tenantId")+":"+db.access.str("outletId")
                d.optJSONObject("config")?.let{check(db.prefs.edit().putString(key,it.toString()).commit())}
                J(db.prefs.getString(key,"{}")?:"{}")
            }
            "save"->{
                val b=d.getJSONObject("bill")
                val lines=b.arr("lines").rows()
                val charge = b.optLong("deliveryChargePaise")
                check(charge in 0L..999999999L && (charge==0L || b.str("orderType") in setOf("takeout","delivery"))){"Invalid extra charge"}
                check(lines.isNotEmpty() && lines.all{it.getInt("quantity")>0} && (db.can("give_discount") || (b.optLong("discountValue")==0L && b.optInt("serviceChargeRate")==0)) && lines.total(charge,b.optLong("discountValue"),b.optInt("serviceChargeRate"))==b.getLong("total")){"Please review totals"}
                db.save(b)
                // Saving a bill does not change the cached menu or tables.
                obj("pending" to db.pendingCount(), "online" to (net.activeNetwork != null),
                    "user" to db.access, "locked" to db.locked())
            }
            "api"->{
                val path=d.getString("path")
                require(!path.contains("..") && !path.startsWith("auth/"))
                val result=db.request(path,d.optJSONObject("body"),d.getString("method"),d.str("key"))
                if (path.startsWith("menu/items") && db.has("pos") && db.can("create_order")) {
                    db.cacheMenuResponse(path, d.optJSONObject("body"), result)
                }
                if(path.substringBefore('?')=="tables/live" && result is J && db.has("tables"))db.cache("tables",result.arr("tables"))
                result
            }
            else->error("Unknown operation")
        }
    }
    private fun enable(){
        if(db.scope=="::"||db.locked()||net.activeNetwork==null)return
        if(Build.VERSION.SDK_INT>=33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)!=0){
            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),55);return
        }
        val scope=db.scope
        db.prefs.edit().remove("disabled:$scope").apply()
        val messaging=FirebaseMessaging.getInstance()
        messaging.isAutoInitEnabled=true
        messaging.token.addOnSuccessListener {token->work.execute{
            if(db.scope==scope)runCatching{db.connectPush(token)}.onSuccess{
                runOnUiThread{if(!isDestroyed)bridge.invokeMethod("push",null)}
            }.onFailure{runOnUiThread{if(!isDestroyed)bridge.invokeMethod("pushError",null)}}
        }}.addOnFailureListener{bridge.invokeMethod("pushError",null)}
    }
    override fun onRequestPermissionsResult(code:Int,p:Array<out String>,grants:IntArray){
        super.onRequestPermissionsResult(code,p,grants)
        if(code==55 && grants.firstOrNull()==0)enable()
    }
}
