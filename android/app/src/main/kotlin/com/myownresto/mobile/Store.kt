package com.myownresto.mobile

import android.app.job.*
import android.net.ConnectivityManager
import android.content.*
import android.database.sqlite.*
import org.json.*
import java.net.*
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors
import kotlin.math.roundToLong

typealias J = JSONObject
fun obj(vararg pairs:Pair<String,Any?>) = J().apply { pairs.forEach { put(it.first,it.second) } }
fun J.str(k:String) = if(isNull(k)) "" else optString(k)
fun J.arr(k:String) = optJSONArray(k) ?: JSONArray()
fun JSONArray.rows() = (0 until length()).mapNotNull { optJSONObject(it) }
fun uuid() = UUID.randomUUID().toString()
fun money(p:Long) = "₹%,.2f".format(java.util.Locale.US,p/100.0)
fun J.price() = optLong("discountedPricePaise",optLong("basePricePaise"))
fun J.gross() = getLong("unitPricePaise")*getInt("quantity")
fun J.tax() = (gross()*optDouble("rate",0.0)/(if(optBoolean("inclusive"))100+optDouble("rate",0.0) else 100.0)).roundToLong()
fun List<J>.total(charge:Long = 0, discount:Long=0, service:Int=0):Long {
    val base=sumOf { it.gross() }
    require(discount in 0..base && service in 0..20)
    var left=discount
    var raw=charge+((base-discount)*service/100.0).roundToLong()
    forEachIndexed { i,line ->
        val gross=line.gross()
        val share=if(left==0L) 0L else minOf(left,gross,if(i==lastIndex) left else (discount.toDouble()*gross/base).roundToLong())
        left-=share
        val net=gross-share
        raw+=net
        if(!line.optBoolean("inclusive")) raw+=(net*line.optDouble("rate",0.0)/100).roundToLong()
    }
    return (raw+50)/100*100
}
val work = Executors.newSingleThreadExecutor()
class ApiError(val code:Int,msg:String):IOException(msg)

class Store private constructor(val ctx:Context):SQLiteOpenHelper(ctx,"native.db",null,1) {
    companion object {
        private var instance:Store?=null
        @Synchronized fun get(c:Context)=instance?:Store(c.applicationContext).also{instance=it}
    }
    override fun onCreate(db:SQLiteDatabase) {
        db.execSQL("CREATE TABLE bills(id TEXT PRIMARY KEY,scope TEXT,body TEXT,stage INTEGER,remote TEXT,error TEXT)")
    }
    override fun onUpgrade(db:SQLiteDatabase,old:Int,new:Int) {}
    val prefs=ctx.getSharedPreferences("native",Context.MODE_PRIVATE)
    val access get()=J(prefs.getString("access","{}")!!)
    val scope get()=access.run {listOf("tenantId","outletId","id").joinToString(":"){str(it)} }
    fun can(permission:String)=access.arr("permissions").let{a->(0 until a.length()).any{a.optString(it)==permission}}
    fun has(feature:String)=access.arr("entitlements").let{a->(0 until a.length()).any{a.optString(it)==feature}}
    fun locked():Boolean {
        val a=access
        val end=a.str("expiresAt")
        return a.optBoolean("paymentRequired") || a.optBoolean("suspended") || (end.isNotEmpty() &&
            runCatching {java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSSX",java.util.Locale.US).parse(end)!!.time<=System.currentTimeMillis()}.getOrDefault(true))
    }
    fun cache(key:String)=JSONArray(prefs.getString(scope+key,"[]"))
    fun cache(key:String,data:JSONArray){prefs.edit().putString(scope+key,data.toString()).apply()}
    private fun tokens(r:J) {
        check(prefs.edit().remove("rotationId").putString("token",r.getString("accessToken")).putString("refresh",r.getString("refreshToken")).commit())
    }
    fun login(phone:String,pin:String) {
        snapshots.evictAll()
        prefs.edit().remove("registered").remove("push").remove("access").commit()
        val r=request("auth/phone-pin-login",obj("phone" to phone,"pin" to pin)) as J
        tokens(r)
        refreshAccess(r.getJSONObject("user"))
    }
    fun refreshAccess(expected:J=access) {
        if(expected.str("role")=="qr_display"){
            check(prefs.edit().putString("access",expected.toString()).commit())
            return
        }
        val a=request("saas/access") as J
        for(k in listOf("tenantId","outletId","id"))check(a.getString(k)==expected.getString(k)){"Workspace changed. Sign in again."}
        if(!a.has("outletType") || a.str("outletType").isEmpty()){
            runCatching {
                val outletId=a.str("outletId")
                val list=request("outlets")
                if(list is JSONArray){
                    list.rows().firstOrNull{it.str("id")==outletId}?.let { o ->
                        o.str("outletType").takeIf{it.isNotEmpty()}?.let{a.put("outletType",it)}
                        o.optJSONObject("settingsOverrides")?.let{a.put("settingsOverrides",it)}
                    }
                }
            }
        }
        prefs.edit().putString("access",a.toString()).commit()
    }
    fun logout(){
        snapshots.evictAll()
        prefs.edit().remove("push").remove("registered").commit()
        ctx.getSystemService(android.app.NotificationManager::class.java).cancelAll()
        runCatching{request("auth/logout",obj("refreshToken" to prefs.getString("refresh","")))}
        prefs.edit().remove("access").remove("refresh").remove("rotationId").remove("token").commit()
    }
    // Keep only revalidatable reads in memory. Every reuse requires a server 304.
    private val snapshots=android.util.LruCache<String,Pair<String,String>>(16)
    // The request ID survives process death until both replacement tokens are durable.
    // All store requests run on the same serial worker, including the upload job.
    private fun rotateSession() {
        val refresh = prefs.getString("refresh", null) ?: throw ApiError(401, "Sign in again")
        val attempt = prefs.getString("rotationId", null) ?: uuid().also {
            check(prefs.edit().putString("rotationId", it).commit())
        }
        val response = request("auth/refresh", obj("refreshToken" to refresh),
            key = attempt, retry = false) as J
        tokens(response)
    }

    // Validate snapshots before updating either the ETag cache or offline storage.
    private fun decodeRead(path: String, text: String): Any {
        val value = JSONTokener(text).nextValue()
        if (path == "menu/items") {
            val items = when (value) {
                is JSONArray -> value
                is JSONObject -> {
                    if (value.optBoolean("reuseImages")) throw IOException("Incomplete menu image response")
                    value.optJSONArray("items")
                }
                else -> null
            } ?: throw IOException("Invalid menu response")
            for (index in 0 until items.length()) {
                val item = items.optJSONObject(index) ?: throw IOException("Invalid menu entry")
                if (item.str("id").isBlank() || item.str("name").isBlank() ||
                    item.optLong("basePricePaise", -1) < 0) throw IOException("Incomplete menu entry")
            }
            return items
        }
        if (path.substringBefore('?') == "tables/live") {
            val tables = (value as? JSONObject)?.optJSONArray("tables")
                ?: throw IOException("Invalid floor response")
            for (index in 0 until tables.length()) {
                if (tables.optJSONObject(index)?.str("id").isNullOrBlank()) throw IOException("Incomplete table")
            }
        }
        return value
    }

    fun request(path:String,body:J?=null,method:String=if(body==null)"GET" else "POST",key:String="",retry:Boolean=true,file:Triple<String,String,ByteArray>?=null,minimal:Boolean=false):Any{
        val network = ctx.getSystemService(ConnectivityManager::class.java)
        val initialNetwork = network.activeNetwork ?: throw IOException("Offline")
        val url = URL(ctx.getString(R.string.pos_origin) + "/api/v1/" + path)
        // Keep the selected route for this attempt. A failed proxy must not silently
        // send the same session to another server via a direct connection.
        val route = ProxySelector.getDefault()?.select(url.toURI())?.firstOrNull() ?: Proxy.NO_PROXY
        val c = url.openConnection(route) as HttpURLConnection
        val conditional=method=="GET" && body==null && file==null &&
            path.substringBefore('?') in setOf("menu/items","tables/live","orders","waitlist/board","kds/kots","online-orders","saas/access","inventory/ingredients","suppliers")
        val cacheKey=if(conditional) "$scope/$path" else ""
        val saved=if(conditional)snapshots.get(cacheKey) else null
        val auth=!path.startsWith("auth/phone") && path!="auth/refresh"
        try {
            c.instanceFollowRedirects=false
            c.connectTimeout=6500
            c.readTimeout=if(file!=null||path.startsWith("menu/ai/"))120000 else 15000
            c.useCaches=false
            if(saved!=null)c.setRequestProperty("If-None-Match",saved.first)
            c.requestMethod=method
            c.setRequestProperty("Accept","application/json")
            if(minimal)c.setRequestProperty("Prefer","return=minimal")
            if(auth)c.setRequestProperty("Authorization","Bearer "+prefs.getString("token",""))
            if(key.isNotEmpty())c.setRequestProperty("Idempotency-Key",key)
            if(file!=null){
                val boundary="POS"+UUID.randomUUID()
                c.doOutput=true
                c.setRequestProperty("Content-Type","multipart/form-data; boundary=$boundary")
                c.outputStream.use{
                    it.write("--$boundary\r\nContent-Disposition: form-data; name=\"file\"; filename=\"menu.${file.first}\"\r\nContent-Type: ${file.second}\r\n\r\n".toByteArray())
                    it.write(file.third)
                    it.write("\r\n--$boundary--\r\n".toByteArray())
                }
            }else if(body!=null){
                c.doOutput=true
                c.setRequestProperty("Content-Type","application/json")
                c.outputStream.use{it.write(body.toString().toByteArray())}
            }
            val code=c.responseCode
            if (code == 401 && (network.activeNetwork != initialNetwork ||
                (ProxySelector.getDefault()?.select(url.toURI())?.firstOrNull() ?: Proxy.NO_PROXY) != route)) {
                throw IOException("Connection changed. Retry on the current network.")
            }
            if(code==401 && auth && retry){
                c.disconnect()
                rotateSession()
                return request(path,body,method,key,false,file,minimal)
            }
            if(code==304 && saved!=null)return decodeRead(path, saved.second)
            if(code !in 200..299){
                val msg=runCatching{J(c.errorStream.bufferedReader().use{it.readText()}).str("message")}.getOrNull()
                throw ApiError(code,msg?.takeIf{it.isNotBlank()}?:"Server error $code")
            }
            val text=c.inputStream.bufferedReader().use{it.readText()}
            val result = if (conditional) decodeRead(path, text) else if (text.isBlank()) J() else JSONTokener(text).nextValue()
            if(conditional && code==200){
                val tag=c.getHeaderField("ETag")
                if(!tag.isNullOrEmpty() && text.length in 1..262144 &&
                    c.getHeaderField("Cache-Control")?.contains("no-store",true)!=true)
                    snapshots.put(cacheKey,tag to text)
                else snapshots.remove(cacheKey)
            }
            return result
        }finally{c.disconnect()}
    }
    // Persist only confirmed changes. Preserve variants, promotions and outlet prices.
    fun cacheMenuResponse(path: String, body: J?, result: Any) {
        if (path == "menu/items" && result is JSONArray) {
            cache("menu", result)
            return
        }
        val (ids, enabled) = when {
            path.endsWith("/availability") && result is J && result.has("isAvailable") ->
                setOf(result.str("id")) to result.getBoolean("isAvailable")
            path == "menu/items/bulk" && body != null && body.str("action") in setOf("enable", "disable") -> {
                val items = body.arr("itemIds")
                (0 until items.length()).map { items.getString(it) }.toSet() to (body.str("action") == "enable")
            }
            else -> return
        }
        val menu = cache("menu")
        for (dish in menu.rows()) {
            if (dish.str("id") in ids) dish.put("isAvailable", enabled)
        }
        cache("menu", menu)
    }

    fun refreshMenu()=(request("menu/items") as JSONArray).also { cache("menu",it) }
    fun loadMenu(){
        if(has("pos")&&can("create_order")){
            refreshMenu()
            if(has("tables"))cache("tables",(request("tables/live?view=pos") as J).arr("tables"))
        }
    }
    // Keep the queue predicate identical for reads and counts.
    private val pendingFilter = "scope=? AND stage<3"

    fun pendingCount(): Int = readableDatabase.rawQuery(
        "SELECT COUNT(*) FROM bills WHERE $pendingFilter", arrayOf(scope)
    ).use { cursor ->
        cursor.moveToFirst()
        cursor.getInt(0)
    }

    fun bills(pending:Boolean=false):List<J>{
        val query="SELECT id,body,stage,remote,error FROM bills WHERE "+(if(pending)"$pendingFilter ORDER BY rowid" else "scope=? ORDER BY rowid DESC LIMIT 200")
        return readableDatabase.rawQuery(query,arrayOf(scope)).use{c->
            buildList {while(c.moveToNext())add(J(c.getString(1)).put("id",c.getString(0)).put("stage",c.getInt(2)).put("remote",c.getString(3)).put("error",c.getString(4)))}
        }
    }
    fun save(b:J){
        check(!locked() && can("create_order") && has("pos"))
        check(b.str("method").isEmpty()||can("settle_bill"))
        val id=b.getString("clientOrderId")
        writableDatabase.execSQL("INSERT INTO bills VALUES(?,?,?,0,'','')",arrayOf(id,scope,b.toString()))
        schedule()
    }
    fun schedule(){
        val scheduler=ctx.getSystemService(JobScheduler::class.java)
        scheduler.schedule(JobInfo.Builder(50,ComponentName(ctx,UploadJob::class.java))
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setPersisted(true)
            .setBackoffCriteria(30000,JobInfo.BACKOFF_POLICY_EXPONENTIAL).build())
    }
    // Persist each acknowledged step before attempting the next. Every replay uses the original keys.
    fun sync():Boolean {
        val queue=bills(true)
        if(queue.isEmpty())return false
        refreshAccess()
        check(!locked()){"Licence expired"}
        var retry=false
        for(b in queue){
            val id=b.getString("id")
            var remote=b.str("remote")
            fun stage(n:Int){ writableDatabase.execSQL("UPDATE bills SET stage=?,remote=?,error='' WHERE id=?",arrayOf(n,remote,id)) }
            try {
                val paid=b.str("method").isNotEmpty()
                if(b.getInt("stage")==0){
                    val items=JSONArray()
                    b.arr("lines").rows().forEach{l->items.put(obj(*listOf("itemId","quantity","unitPricePaise","notes","variantName").map{it to if(it=="notes"&&l.str("extras").isNotEmpty()) listOf(l.str("extras"),l.str("notes")).filter{it.isNotEmpty()}.joinToString(" · ") else l.opt(it)}.toTypedArray()))}
                    val payload=obj("items" to items,"orderType" to b.str("orderType"),"clientOrderId" to id,"tableId" to b.opt("tableId"))
                    val charge=b.optLong("deliveryChargePaise")
                    for(field in listOf("customerName","customerPhone","discountValue","discountType","serviceChargeRate")) if(b.has(field)) payload.put(field,b.get(field))
                    if(charge>0)payload.put("deliveryChargePaise",charge)
                    val order=(request("orders/sync?view=sync",payload,key="order-$id") as J).getJSONObject("order")
                    remote=order.getString("id")
                    check(order.getLong("totalPaise")==b.getLong("total")){"Total changed. Review in Orders before collecting."}
                    stage(1)
                }
                if(b.getInt("stage")<2){
                    request("orders/$remote/kot?view=sync",method="POST",key="kot-$id",minimal=true)
                    stage(if(paid)2 else 3)
                }
                if(paid){
                    val payment=obj("orderId" to remote,"method" to b.str("method"),"amountPaise" to b.getLong("total"),"idempotencyKey" to "pay-$id")
                    request("payments/capture?view=sync",payment,key="pay-$id",minimal=true)
                    stage(3)
                }
            } catch(e:Exception){
                writableDatabase.execSQL("UPDATE bills SET error=? WHERE id=?",arrayOf(e.message?.take(150)?:"Sync failed",id))
                if(e is IOException && (e !is ApiError || e.code>=500 || e.code==429)){retry=true;break}
            }
        }
        return retry
    }
}
class UploadJob:JobService(){
    override fun onStartJob(params:JobParameters):Boolean{
        work.execute { val retry=runCatching{Store.get(this).sync()}.getOrDefault(true)
            jobFinished(params,retry) }
        return true
    }
    override fun onStopJob(params:JobParameters)=true
}
