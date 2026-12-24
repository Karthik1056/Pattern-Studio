package dev.karthik.pattern_studio

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.security.KeyStore
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private val background = Executors.newSingleThreadExecutor()
    private val reminderExecutor = Executors.newSingleThreadExecutor()
    private val database by lazy { RemotePracticeStorage(applicationContext) }
    private val proxySettings by lazy { ProxySettings(applicationContext) }
    private var documentResult: MethodChannel.Result? = null
    private var problemBrowserResult: MethodChannel.Result? = null
    private var pendingExport: String? = null
    private var notificationPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pattern_studio/storage")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "load" -> runInBackground(result) {
                            val (payload, practiceSettings) = database.loadRaw()
                            reminderExecutor.execute { refreshReminders(practiceSettings) }
                            payload
                        }
                        "commit" -> {
                            val changes = requireNotNull(call.arguments as? String)
                            runInBackground(result) {
                                if (database.commit(changes)) refreshReminders()
                                null
                            }
                        }
                        "requestNotificationPermission" -> requestNotificationPermission(result)
                        "loadProxySettings" -> runInBackground(result, proxySettings::load)
                        "accountStatus" -> runInBackground(result, database::accountStatus)
                        "signIn" -> {
                            val method = requireNotNull(call.argument<String>("method"))
                            val payload = requireNotNull(call.argument<String>("payload"))
                            runInBackground(result) { database.signIn(method, JSONObject(payload)) }
                        }
                        "signOut" -> runInBackground(result) {
                            database.signOut()
                            reminderExecutor.execute { refreshReminders(JSONObject()) }
                            null
                        }
                        "saveProxySettings" -> {
                            val endpoint = requireNotNull(call.argument<String>("endpoint"))
                            val token = requireNotNull(call.argument<String>("token"))
                            runInBackground(result) { proxySettings.save(endpoint, token); null }
                        }
                        "export", "import" -> openDocument(call, result)
                        "protectBackup", "openProtectedBackup" -> runInBackground(result) {
                            check(Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                "Protected backups require Android 8 or later."
                            }
                            val passphrase = requireNotNull(call.argument<String>("passphrase"))
                            if (call.method == "protectBackup") {
                                BackupCipher.encrypt(passphrase, requireNotNull(call.argument<ByteArray>("plaintext")))
                            } else {
                                try {
                                    BackupCipher.decrypt(
                                        passphrase,
                                        requireNotNull(call.argument<ByteArray>("salt")),
                                        requireNotNull(call.argument<ByteArray>("nonce")),
                                        requireNotNull(call.argument<ByteArray>("ciphertext")),
                                    )
                                } catch (error: java.security.GeneralSecurityException) {
                                    throw IllegalArgumentException("Wrong passphrase or damaged backup.")
                                }
                            }
                        }
                        "openUrl" -> {
                            val uri = Uri.parse(call.arguments as String)
                            require(uri.scheme == "https" && !uri.host.isNullOrBlank())
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                            result.success(null)
                        }
                        "openInApp" -> {
                            val rawUrl = requireNotNull(call.argument<String>("url"))
                            val uri = Uri.parse(rawUrl)
                            require(uri.scheme == "https" && !uri.host.isNullOrBlank() && uri.userInfo == null)
                            val title = call.argument<String>("title").orEmpty()
                            val browser = Intent(this, ProblemWebViewActivity::class.java)
                                .putExtra(ProblemWebViewActivity.EXTRA_URL, uri.toString())
                                .putExtra(ProblemWebViewActivity.EXTRA_TITLE, title)
                            if (call.argument<Boolean>("allowImport") == true) {
                                check(problemBrowserResult == null) { "A problem browser is already open." }
                                browser.putExtra(ProblemWebViewActivity.EXTRA_ALLOW_IMPORT, true)
                                @Suppress("DEPRECATION")
                                startActivityForResult(browser, PROBLEM_BROWSER_REQUEST)
                                problemBrowserResult = result
                            } else {
                                startActivity(browser)
                                result.success(null)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    documentResult = null
                    pendingExport = null
                    result.error("operation_failed", error.message, null)
                }
            }
    }

    private fun refreshReminders(preloadedSettings: JSONObject? = null) {
        try {
            PracticeReminders.refresh(
                applicationContext,
                database,
                preloadedSettings = preloadedSettings
            )
        } catch (error: Exception) {
            Log.w("PatternStudioReminders", "Could not schedule practice reminders", error)
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(getSystemService(NotificationManager::class.java).areNotificationsEnabled())
        } else if (notificationPermissionResult != null) {
            result.error("busy", "Notification permission is already being requested.", null)
        } else {
            notificationPermissionResult = result
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATION_REQUEST)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != NOTIFICATION_REQUEST) return
        val result = notificationPermissionResult
        notificationPermissionResult = null
        result?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    private fun runInBackground(result: MethodChannel.Result, action: () -> Any?) {
        background.execute {
            try {
                val output = action()
                runOnUiThread { result.success(output) }
            } catch (error: Exception) {
                val code = if (error is PracticeApiError && error.status == 401) {
                    "unauthorized"
                } else "operation_failed"
                runOnUiThread { result.error(code, error.message, null) }
            }
        }
    }

    private fun openDocument(call: MethodCall, result: MethodChannel.Result) {
        if (documentResult != null) {
            result.error("busy", "Another document operation is active.", null)
            return
        }
        val exporting = call.method == "export"
        val intent = Intent(if (exporting) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        if (exporting) {
            intent.type = requireNotNull(call.argument<String>("mime"))
            intent.putExtra(Intent.EXTRA_TITLE, requireNotNull(call.argument<String>("name")))
            pendingExport = requireNotNull(call.argument<String>("text"))
        } else {
            intent.type = "*/*"
        }
        documentResult = result
        @Suppress("DEPRECATION")
        startActivityForResult(intent, if (exporting) EXPORT_REQUEST else IMPORT_REQUEST)
    }

    @Deprecated("Used for the Android Storage Access Framework")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PROBLEM_BROWSER_REQUEST) {
            val result = problemBrowserResult
            problemBrowserResult = null
            result?.success(
                if (resultCode == Activity.RESULT_OK) {
                    data?.getStringExtra(ProblemWebViewActivity.EXTRA_STATEMENT)
                } else null
            )
            return
        }
        if (requestCode != EXPORT_REQUEST && requestCode != IMPORT_REQUEST) return
        val result = documentResult ?: return
        val content = pendingExport
        documentResult = null
        pendingExport = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        runInBackground(result) {
            if (requestCode == EXPORT_REQUEST) {
                val stream = requireNotNull(contentResolver.openOutputStream(uri, "wt"))
                stream.bufferedWriter(Charsets.UTF_8).use { it.write(requireNotNull(content)) }
                null
            } else {
                readBackup(uri)
            }
        }
    }

    private fun readBackup(uri: Uri): String {
        val input = requireNotNull(contentResolver.openInputStream(uri))
        return input.use {
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val count = input.read(buffer)
                if (count == -1) break
                require(output.size() + count <= MAX_BACKUP_BYTES) { "Backup exceeds 64 MB." }
                output.write(buffer, 0, count)
            }
            output.toString(Charsets.UTF_8.name())
        }
    }

    private companion object {
        const val EXPORT_REQUEST = 301
        const val IMPORT_REQUEST = 302
        const val NOTIFICATION_REQUEST = 303
        const val PROBLEM_BROWSER_REQUEST = 304
        const val MAX_BACKUP_BYTES = 64 * 1024 * 1024
    }
}

internal class ProxySettings(context: Context) {
    private val preferences = context.getSharedPreferences("generation-proxy", Context.MODE_PRIVATE)
    private val keyStore get() = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
    private val sessionKeyAlias = "pattern-studio-session"

    fun save(endpoint: String, token: String) {
        require(endpoint.length <= 2048)
        val uri = java.net.URI(endpoint)
        require(uri.userInfo == null && !uri.host.isNullOrBlank())
        require(uri.scheme == "https" || (uri.scheme == "http" && uri.host in setOf("10.0.2.2", "localhost")))
        require(uri.path.orEmpty() in setOf("", "/") && uri.query == null && uri.fragment == null)
        val origin = endpoint.trimEnd('/')
        val edit = preferences.edit().putString("endpoint", origin).remove("token").remove("iv")
        if (origin != endpoint()) edit.remove("session").remove("session_iv").remove("session_endpoint")
        check(edit.commit())
    }
    private fun endpoint() =
        preferences.getString("endpoint", null)?.trimEnd('/') ?: BuildConfig.PATTERN_STUDIO_API_URL

    fun load(): Map<String, String> = buildMap {
        val origin = endpoint()
        put("endpoint", origin)
        val token = runCatching {
            if (preferences.getString("session_endpoint", null) != origin) return@runCatching null
            val data = preferences.getString("session", null) ?: return@runCatching null
            val iv = Base64.decode(preferences.getString("session_iv", null), Base64.NO_WRAP)
            val key = keyStore.getKey(sessionKeyAlias, null) as SecretKey
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, iv))
            cipher.doFinal(Base64.decode(data, Base64.NO_WRAP)).toString(Charsets.UTF_8)
        }.getOrNull()
        if (token != null) put("token", token)
    }

    fun saveSession(token: String) {
        val key = keyStore.getKey(sessionKeyAlias, null) as? SecretKey
            ?: KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
                init(KeyGenParameterSpec.Builder(
                    sessionKeyAlias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
                ).setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
            }.generateKey()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        val encrypted = cipher.doFinal(token.toByteArray(Charsets.UTF_8))
        check(preferences.edit()
            .putString("session_endpoint", endpoint())
            .putString("session", Base64.encodeToString(encrypted, Base64.NO_WRAP))
            .putString("session_iv", Base64.encodeToString(cipher.iv, Base64.NO_WRAP)).commit())
    }

    fun clearSession() {
        check(preferences.edit().remove("session").remove("session_iv").remove("session_endpoint").commit())
    }
}

private class PracticeApiError(val status: Int, message: String) : IllegalStateException(message)

internal class RemotePracticeStorage(private val context: Context) : java.io.Closeable {
    override fun close() = Unit
    private var revision: Int? = null
    private var loadedConnection: Map<String, String>? = null

    private fun request(
        method: String,
        path: String,
        body: JSONObject? = null,
        settings: Map<String, String> = ProxySettings(context).load()
    ): JSONObject {
        val origin = settings["endpoint"]?.takeIf { it.isNotBlank() }
            ?: error("Set a backend URL in Connection settings.")
        val endpoint = java.net.URI(origin)
        require(endpoint.scheme == "https" || (endpoint.scheme == "http" && endpoint.host in listOf("localhost", "10.0.2.2"))) { "Use an HTTPS backend URL." }
        require(endpoint.userInfo == null && !endpoint.host.isNullOrBlank())
        val connection = endpoint.resolve(path).toURL().openConnection() as java.net.HttpURLConnection
        try {
            connection.requestMethod = method
            connection.connectTimeout = 10000
            connection.readTimeout = 35000
            connection.instanceFollowRedirects = false
            settings["token"]?.let { connection.setRequestProperty("Authorization", "Bearer $it") }
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            }
            val status = connection.responseCode
            if (status !in 200..299) {
                val message = runCatching {
                    connection.errorStream?.use {
                        val bytes = ByteArray(8192)
                        val size = it.read(bytes)
                        if (size > 0) JSONObject(String(bytes, 0, size, Charsets.UTF_8)).optString("error") else null
                    }
                }.getOrNull()
                throw PracticeApiError(status, message?.takeIf { it.isNotBlank() } ?: "Request failed (HTTP $status).")
            }
            if (status == 204) return JSONObject()
            val bytes = connection.inputStream.use { it.readBytes() }
            check(bytes.size <= 32 * 1024 * 1024) { "Backend response is too large." }
            return JSONObject(bytes.toString(Charsets.UTF_8))
        } finally { connection.disconnect() }
    }

    fun accountStatus(): Boolean = ProxySettings(context).load()["token"] != null

    fun signIn(method: String, payload: JSONObject) {
        require(method == "signup" || method == "login")
        val response = request("POST", "/api/pattern-studio/auth/$method", payload)
        ProxySettings(context).saveSession(response.getString("token"))
        loadedConnection = null
        revision = null
        clearHttpCache()
    }

    fun signOut() {
        try {
            request("POST", "/api/pattern-studio/auth/logout")
        } finally {
            ProxySettings(context).clearSession()
            loadedConnection = null
            revision = null
            clearHttpCache()
        }
    }

    private fun snapshot(updateRevision: Boolean, bucket: String? = null, id: String? = null): List<JSONObject> {
        val rows = mutableListOf<JSONObject>()
        var offset = 0
        var snapshotRevision: Int? = null
        while (true) {
            val filter = buildString {
                if (bucket != null) append("&bucket=" + java.net.URLEncoder.encode(bucket, "UTF-8"))
                if (id != null) append("&id=" + java.net.URLEncoder.encode(id, "UTF-8"))
            }
            val page = request("GET", "/api/pattern-studio/records?offset=$offset&limit=3000$filter")
            val current = page.getInt("revision")
            check(snapshotRevision == null || snapshotRevision == current) { "Data changed while loading. Retry." }
            snapshotRevision = current
            val items = page.getJSONArray("items")
            for (index in 0 until items.length()) rows.add(items.getJSONObject(index))
            if (page.isNull("next_offset")) break
            offset = page.getInt("next_offset")
        }
        if (updateRevision) revision = snapshotRevision
        return rows
    }

    private fun cacheFile(): java.io.File = java.io.File(context.filesDir, "pattern_studio_http_cache.json")

    private fun readHttpCache(endpoint: String): Pair<Int, String>? = try {
        val file = cacheFile()
        if (!file.exists()) return null
        val obj = JSONObject(file.readText(Charsets.UTF_8))
        if (obj.optString("endpoint") != endpoint) return null
        val rev = obj.optInt("revision", -1)
        val payload = obj.optString("payload", "")
        if (rev < 0 || !payload.startsWith("[")) null else rev to payload
    } catch (_: Exception) {
        null
    }

    private fun writeHttpCache(endpoint: String, rev: Int, payload: String) {
        try {
            val tmp = java.io.File(context.filesDir, "pattern_studio_http_cache.tmp")
            tmp.writeText(
                JSONObject()
                    .put("endpoint", endpoint)
                    .put("revision", rev)
                    .put("payload", payload)
                    .toString(),
                Charsets.UTF_8
            )
            val target = cacheFile()
            if (target.exists()) target.delete()
            tmp.renameTo(target)
        } catch (error: Exception) {
            Log.w("PatternStudioStorage", "Could not update HTTP cache", error)
        }
    }

    private fun clearHttpCache() {
        try {
            val file = cacheFile()
            if (file.exists()) file.delete()
        } catch (_: Exception) {
        }
    }

    private fun extractPracticeSettings(rows: JSONArray): JSONObject {
        for (index in 0 until rows.length()) {
            val item = rows.getJSONObject(index)
            if (item.getString("bucket") == "daily_settings" &&
                item.getString("id") == "practice" &&
                !item.isNull("data")
            ) {
                return item.getJSONObject("data")
            }
        }
        return JSONObject()
    }

    private fun cacheKey(connection: Map<String, String>): String {
        val token = connection["token"].orEmpty()
        return connection["endpoint"].orEmpty() + "#" +
            Base64.encodeToString(
                java.security.MessageDigest.getInstance("SHA-256")
                    .digest(token.toByteArray(Charsets.UTF_8)),
                Base64.NO_WRAP
            )
    }

    private fun patchHttpCache(
        endpoint: String,
        previousRev: Int,
        newRev: Int,
        changes: JSONArray
    ) {
        val cached = readHttpCache(endpoint)
        if (cached == null || cached.first != previousRev) {
            clearHttpCache()
            return
        }
        try {
            val existing = JSONArray(cached.second)
            val byKey = LinkedHashMap<String, JSONObject>(existing.length() + changes.length())
            for (index in 0 until existing.length()) {
                val item = existing.getJSONObject(index)
                byKey[item.getString("bucket") + "\u0000" + item.getString("id")] = item
            }
            for (index in 0 until changes.length()) {
                val change = changes.getJSONObject(index)
                val bucket = change.getString("bucket")
                if (bucket == "taxonomy") continue
                val key = bucket + "\u0000" + change.getString("id")
                if (change.isNull("data")) {
                    byKey.remove(key)
                } else {
                    byKey[key] = change
                }
            }
            val merged = JSONArray()
            for (item in byKey.values) merged.put(item)
            writeHttpCache(endpoint, newRev, merged.toString())
        } catch (error: Exception) {
            Log.w("PatternStudioStorage", "Could not patch HTTP cache; clearing", error)
            clearHttpCache()
        }
    }

    private fun handleUnauthorized(error: PracticeApiError): Nothing {
        ProxySettings(context).clearSession()
        loadedConnection = null
        revision = null
        clearHttpCache()
        throw error
    }

    @Synchronized
    fun loadRaw(): Pair<String, JSONObject?> {
        val started = android.os.SystemClock.elapsedRealtime()
        val connection = ProxySettings(context).load()
        if (connection["token"] == null) throw PracticeApiError(401, "Sign in to Pattern Studio.")
        val endpoint = cacheKey(connection)
        val cached = readHttpCache(endpoint)
        if (cached != null) {
            val (cachedRev, cachedPayload) = cached
            try {
                val summary = request(
                    "GET",
                    "/api/pattern-studio/records/summary?since_revision=$cachedRev&exclude=taxonomy",
                    settings = connection
                )
                val serverRev = summary.getInt("revision")
                if (!summary.optBoolean("changed", true) && serverRev == cachedRev) {
                    check(connection == ProxySettings(context).load()) { "Connection changed while loading. Reopen the app." }
                    revision = serverRev
                    loadedConnection = connection
                    val settings = extractPracticeSettings(JSONArray(cachedPayload))
                    Log.i(
                        "PatternStudioStorage",
                        "Delta cache HIT rev=$serverRev (${cachedPayload.length} cached bytes) in ${android.os.SystemClock.elapsedRealtime() - started}ms"
                    )
                    return cachedPayload to settings
                }
            } catch (error: PracticeApiError) {
                if (error.status == 401) handleUnauthorized(error)
                Log.w("PatternStudioStorage", "Summary check failed, falling back to full load", error)
            } catch (error: Exception) {
                Log.w("PatternStudioStorage", "Summary check failed, falling back to full load", error)
            }
        }

        val rows = JSONArray()
        var practiceSettings: JSONObject? = null
        var offset = 0
        var snapshotRevision: Int? = null
        while (true) {
            val page = try {
                request("GET", "/api/pattern-studio/records?offset=$offset&limit=3000&exclude=taxonomy", settings = connection)
            } catch (error: PracticeApiError) {
                if (error.status == 401) handleUnauthorized(error)
                throw error
            }
            val current = page.getInt("revision")
            check(snapshotRevision == null || snapshotRevision == current) { "Data changed while loading. Retry." }
            snapshotRevision = current
            val items = page.getJSONArray("items")
            for (index in 0 until items.length()) {
                val item = items.getJSONObject(index)
                rows.put(item)
                if (item.getString("bucket") == "daily_settings" &&
                    item.getString("id") == "practice" &&
                    !item.isNull("data")
                ) {
                    practiceSettings = item.getJSONObject("data")
                }
            }
            if (page.isNull("next_offset")) break
            offset = page.getInt("next_offset")
        }
        check(connection == ProxySettings(context).load()) { "Connection changed while loading. Reopen the app." }
        val finalRev = snapshotRevision ?: 0
        revision = finalRev
        loadedConnection = connection
        val payload = rows.toString()
        writeHttpCache(endpoint, finalRev, payload)
        Log.i(
            "PatternStudioStorage",
            "Loaded ${rows.length()} records (${payload.length} bytes, exclude=taxonomy) in ${android.os.SystemClock.elapsedRealtime() - started}ms"
        )
        return payload to (practiceSettings ?: JSONObject())
    }

    @Synchronized
    fun load(): List<String> {
        val rows = JSONArray(loadRaw().first)
        return List(rows.length()) { index -> rows.getJSONObject(index).toString() }
    }

    fun record(bucket: String, id: String): JSONObject? = snapshot(false, bucket, id)
        .firstOrNull { it.getString("bucket") == bucket && it.getString("id") == id }?.getJSONObject("data")

    fun records(bucket: String): List<JSONObject> = snapshot(false, bucket)
        .filter { it.getString("bucket") == bucket }.map { it.getJSONObject("data") }

    @Synchronized
    fun commit(encoded: String): Boolean {
        val connection = ProxySettings(context).load()
        check(loadedConnection == connection) { "Connection settings changed. Reopen the app before saving." }
        val changes = JSONArray(encoded)
        val previousRev = revision ?: error("Load your data before saving.")
        val response = request("POST", "/api/pattern-studio/records/commit", JSONObject()
            .put("revision", previousRev)
            .put("changes", changes), connection)
        val nextRev = response.getInt("revision")
        revision = nextRev
        patchHttpCache(cacheKey(connection), previousRev, nextRev, changes)
        return (0 until changes.length()).any {
            val item = changes.getJSONObject(it)
            item.getString("bucket") == "daily_settings" && item.getString("id") == "practice"
        }
    }
}
