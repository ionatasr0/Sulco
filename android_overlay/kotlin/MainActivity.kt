package com.joojdevs.sulco

import android.Manifest
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.MediaStore
import android.provider.Settings
import android.util.Size
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/** A ponte entre o Flutter e o Android: músicas, capas, tela acesa e o que precisa ficar guardado. */
class MainActivity : AudioServiceActivity() {
    // Prioridade baixa: carregar capa nunca passa na frente do som.
    private val worker = Executors.newFixedThreadPool(2) { job ->
        Thread({
            Process.setThreadPriority(Process.THREAD_PRIORITY_BACKGROUND)
            job.run()
        }, "sulco-capas")
    }
    private val prefs by lazy { getSharedPreferences("sulco", MODE_PRIVATE) }
    private val main = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sulco/phone").setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> askPermission(result)
                "openSettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)),
                    )
                    result.success(null)
                }
                "tracks" -> background(result) { tracks() }
                "art", "artPath" -> {
                    val id = call.argument<Number>("id")!!.toLong()
                    val px = call.argument<Int>("px")!!
                    val modified = call.argument<Number>("modified")!!.toLong()
                    val asPath = call.method == "artPath"
                    background(result) {
                        val file = artFile(id, px, modified)
                        if (file.length() == 0L) null else if (asPath) file.path else file.readBytes()
                    }
                }
                "keepAwake" -> {
                    if (call.argument<Boolean>("on") == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                "read" -> result.success(prefs.getString(call.argument<String>("key"), null))
                "write" -> {
                    prefs.edit().putString(call.argument<String>("key"), call.argument<String>("value")).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        worker.execute { trimArt() }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            val value = runCatching(work)
            main.post {
                value.fold({ result.success(it) }, { result.error("sulco", it.message, null) })
            }
        }
    }

    private val readPermission: String
        get() = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE

    private fun askPermission(result: MethodChannel.Result) {
        if (checkSelfPermission(readPermission) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        pending?.success(false)
        pending = result
        val wanted = if (Build.VERSION.SDK_INT >= 33) {
            arrayOf(readPermission, Manifest.permission.POST_NOTIFICATIONS)
        } else {
            arrayOf(readPermission)
        }
        requestPermissions(wanted, 71)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 71) return
        pending?.success(checkSelfPermission(readPermission) == PackageManager.PERMISSION_GRANTED)
        pending = null
    }

    private fun trackUri(id: Long): Uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)

    /** Todas as músicas, do celular e do cartão. Sem limite de duração: vinheta faz parte do disco. */
    private fun tracks(): List<Map<String, Any?>> {
        val columns = arrayOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.TITLE,
            MediaStore.MediaColumns.ARTIST,
            MediaStore.MediaColumns.ALBUM,
            MediaStore.MediaColumns.ALBUM_ARTIST,
            MediaStore.MediaColumns.DISC_NUMBER,
            MediaStore.MediaColumns.CD_TRACK_NUMBER,
            MediaStore.Audio.AudioColumns.TRACK,
            MediaStore.Audio.AudioColumns.YEAR,
            MediaStore.MediaColumns.DURATION,
            MediaStore.MediaColumns.RELATIVE_PATH,
            MediaStore.MediaColumns.DATE_ADDED,
            MediaStore.MediaColumns.DATE_MODIFIED,
        )
        val out = ArrayList<Map<String, Any?>>()
        contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            columns,
            "${MediaStore.Audio.AudioColumns.IS_MUSIC} != 0",
            null,
            null,
        )?.use { c ->
            while (c.moveToNext()) {
                val id = c.getLong(0)
                out.add(
                    mapOf(
                        "id" to id,
                        "title" to c.getString(1),
                        "artist" to c.getString(2),
                        "album" to c.getString(3),
                        "albumArtist" to c.getString(4),
                        "disc" to c.getString(5),
                        "cdTrack" to c.getString(6),
                        "track" to c.getInt(7),
                        "year" to c.getInt(8),
                        "durationMs" to c.getLong(9),
                        "folder" to c.getString(10),
                        "addedAt" to c.getLong(11),
                        "modified" to c.getLong(12),
                        "uri" to trackUri(id).toString(),
                    ),
                )
            }
        }
        return out
    }

    private val artFolder by lazy { File(cacheDir, "capas").apply { mkdirs() } }

    /** A capa guardada em disco; arquivo vazio quer dizer "não tem capa". */
    private fun artFile(id: Long, px: Int, modified: Long): File {
        val file = File(artFolder, "${id}_${modified}_$px.jpg")
        if (file.exists()) {
            file.setLastModified(System.currentTimeMillis())
            return file
        }
        val bitmap = runCatching { contentResolver.loadThumbnail(trackUri(id), Size(px, px), null) }.getOrNull()
        val part = File("${file.path}.${Process.myTid()}")
        part.outputStream().use { bitmap?.compress(Bitmap.CompressFormat.JPEG, 90, it) }
        part.renameTo(file)
        return file
    }

    /** Teto de 200 MB: saem as capas que ninguém vê há mais tempo. */
    private fun trimArt() {
        val files = artFolder.listFiles()?.sortedByDescending { it.lastModified() } ?: return
        var total = 0L
        for (file in files) {
            total += file.length()
            if (total > 200L * 1024 * 1024) file.delete()
        }
    }
}
