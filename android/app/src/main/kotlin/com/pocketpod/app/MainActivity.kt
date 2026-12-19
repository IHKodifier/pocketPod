package com.pocketpod.app

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import androidx.annotation.RequiresApi
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import java.util.concurrent.Executors

/**
 * PocketPod's Android host activity extending [AudioServiceActivity] so
 * `audio_service` shares a single cached [FlutterEngine] across UI and
 * lock-screen/notification playback, while registering our lightweight native
 * platform bridge (`com.pocketpod.app/platform`) against `applicationContext`.
 */
class MainActivity : AudioServiceActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        PocketPodPlatformBridge.handleIncomingIntent(applicationContext, intent, pushToDart = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        PocketPodPlatformBridge.handleIncomingIntent(applicationContext, intent, pushToDart = true)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        PocketPodPlatformBridge.register(applicationContext, flutterEngine)
    }
}

private object PocketPodPlatformBridge {
    private const val CHANNEL_NAME = "com.pocketpod.app/platform"
    private const val SHARED_IMPORTS_DIR = "shared_imports"
    private const val SHARE_CACHE_DIR = "share_cache"

    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var methodChannel: MethodChannel? = null

    @Volatile
    private var pendingAudioPayload: Map<String, Any?>? = null

    @Volatile
    private var resolvingAudioIntent: Boolean = false

    private val pendingInitialCallbacks = mutableListOf<MethodChannel.Result>()

    fun register(appContext: Context, flutterEngine: FlutterEngine) {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "triggerHaptic" -> {
                    val intensity = call.argument<String>("intensity") ?: "mid"
                    result.success(triggerHaptic(appContext, intensity))
                }

                "openExternalUrl" -> {
                    val url = call.argument<String>("url")
                    result.success(openExternalUrl(appContext, url))
                }

                "getInitialAudioIntent" -> {
                    consumeInitialAudioIntent(result)
                }

                "shareAudioFile" -> {
                    val filePath = call.argument<String>("filePath")
                    val mimeType = call.argument<String>("mimeType")
                    val title = call.argument<String>("title")
                    val text = call.argument<String>("text")
                    shareAudioFile(appContext, filePath, mimeType, title, text, result)
                }

                else -> result.notImplemented()
            }
        }
    }

    fun handleIncomingIntent(appContext: Context, intent: Intent?, pushToDart: Boolean) {
        if (intent == null) return
        if (intent.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return

        val scheme = uri.scheme?.lowercase(Locale.ROOT)
        if (scheme != ContentResolver.SCHEME_CONTENT && scheme != ContentResolver.SCHEME_FILE) {
            return
        }

        val intentMimeType = intent.type
        synchronized(this) {
            resolvingAudioIntent = true
        }

        ioExecutor.execute {
            val resolved = resolveIncomingUri(appContext, uri, intentMimeType)
            mainHandler.post {
                val waiters = synchronized(this) {
                    resolvingAudioIntent = false
                    val copy = pendingInitialCallbacks.toList()
                    pendingInitialCallbacks.clear()
                    copy
                }

                if (resolved == null) {
                    waiters.forEach { it.success(null) }
                    return@post
                }

                if (waiters.isNotEmpty()) {
                    // Cold launch where Dart asked before resolution completed.
                    waiters.first().success(resolved)
                    for (i in 1 until waiters.size) {
                        waiters[i].success(null)
                    }
                    return@post
                }

                val activeChannel = methodChannel
                if (pushToDart && activeChannel != null) {
                    activeChannel.invokeMethod("onIncomingAudioFile", resolved)
                } else {
                    pendingAudioPayload = resolved
                }
            }
        }
    }

    private fun consumeInitialAudioIntent(result: MethodChannel.Result) {
        val immediate = synchronized(this) {
            val payload = pendingAudioPayload
            if (payload != null) {
                pendingAudioPayload = null
                return@synchronized Pair(true, payload)
            }
            if (resolvingAudioIntent) {
                pendingInitialCallbacks.add(result)
                return@synchronized Pair(false, null)
            }
            Pair(true, null)
        }
        if (immediate.first) {
            result.success(immediate.second)
        }
    }

    private fun resolveIncomingUri(
        context: Context,
        uri: Uri,
        intentMimeType: String?,
    ): Map<String, Any?>? {
        return try {
            val resolver = context.contentResolver
            val resolvedMime = normalizeAudioMimeType(
                intentMimeType ?: resolver.getType(uri),
                uri.lastPathSegment,
            )

            // Direct readable file:// path (zero copy needed)
            if (uri.scheme.equals(ContentResolver.SCHEME_FILE, ignoreCase = true)) {
                val rawPath = uri.path ?: return null
                val directFile = File(rawPath)
                if (directFile.exists() && directFile.canRead() && directFile.isFile) {
                    return mapOf(
                        "filePath" to directFile.absolutePath,
                        "displayName" to directFile.name,
                        "mimeType" to normalizeAudioMimeType(resolvedMime, directFile.name),
                        "sizeBytes" to directFile.length(),
                    )
                }
            }

            // content:// URI -> copy into app cacheDir/shared_imports for reliable
            // just_audio playback, ID3 tag extraction, and sharing.
            val displayName = queryDisplayName(resolver, uri)
                ?: buildFallbackFileName(uri, resolvedMime)
            val safeName = sanitizeFileName(ensureAudioExtension(displayName, resolvedMime))

            val importDir = File(context.cacheDir, SHARED_IMPORTS_DIR)
            if (!importDir.exists()) {
                importDir.mkdirs()
            }
            pruneOldCacheFiles(importDir, maxFiles = 15)

            val targetFile = File(importDir, safeName)
            resolver.openInputStream(uri)?.use { input ->
                targetFile.outputStream().use { output ->
                    input.copyTo(output, bufferSize = 64 * 1024)
                }
            } ?: return null

            if (!targetFile.exists() || targetFile.length() == 0L) {
                return null
            }

            mapOf(
                "filePath" to targetFile.absolutePath,
                "displayName" to safeName,
                "mimeType" to normalizeAudioMimeType(resolvedMime, safeName),
                "sizeBytes" to targetFile.length(),
            )
        } catch (_: Throwable) {
            null
        }
    }

    private fun shareAudioFile(
        context: Context,
        rawPath: String?,
        rawMimeType: String?,
        title: String?,
        text: String?,
        result: MethodChannel.Result,
    ) {
        val trimmedPath = rawPath?.trim().orEmpty()
        if (trimmedPath.isEmpty()) {
            result.success(false)
            return
        }

        ioExecutor.execute {
            val shared = try {
                val sourceFile = File(trimmedPath)
                if (!sourceFile.exists() || !sourceFile.isFile || !sourceFile.canRead()) {
                    false
                } else {
                    val authority = "${context.packageName}.fileprovider"
                    val shareUri = try {
                        FileProvider.getUriForFile(context, authority, sourceFile)
                    } catch (_: IllegalArgumentException) {
                        // Removable SD card or mount point outside external-path:
                        // copy into cacheDir/share_cache and share from there.
                        val cacheDir = File(context.cacheDir, SHARE_CACHE_DIR)
                        if (!cacheDir.exists()) {
                            cacheDir.mkdirs()
                        }
                        pruneOldCacheFiles(cacheDir, maxFiles = 10)
                        val safeName = sanitizeFileName(sourceFile.name)
                        val cachedFile = File(cacheDir, safeName)
                        if (!cachedFile.exists() || cachedFile.length() != sourceFile.length()) {
                            sourceFile.inputStream().use { input ->
                                cachedFile.outputStream().use { output ->
                                    input.copyTo(output, bufferSize = 64 * 1024)
                                }
                            }
                        }
                        FileProvider.getUriForFile(context, authority, cachedFile)
                    }

                    val resolvedMime = normalizeAudioMimeType(rawMimeType, sourceFile.name)
                    val resolvedTitle = title?.trim()?.takeIf { it.isNotEmpty() }
                        ?: sourceFile.nameWithoutExtension

                    val sendIntent = Intent(Intent.ACTION_SEND).apply {
                        type = resolvedMime
                        putExtra(Intent.EXTRA_STREAM, shareUri)
                        putExtra(Intent.EXTRA_TITLE, resolvedTitle)
                        putExtra(Intent.EXTRA_SUBJECT, resolvedTitle)
                        if (!text.isNullOrBlank()) {
                            putExtra(Intent.EXTRA_TEXT, text.trim())
                        }
                        clipData = ClipData.newRawUri(resolvedTitle, shareUri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }

                    val chooser = Intent.createChooser(sendIntent, "Share Track").apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }

                    mainHandler.post {
                        try {
                            context.startActivity(chooser)
                            result.success(true)
                        } catch (_: Throwable) {
                            result.success(false)
                        }
                    }
                    return@execute
                }
            } catch (_: Throwable) {
                false
            }

            mainHandler.post {
                result.success(shared)
            }
        }
    }

    private fun queryDisplayName(resolver: ContentResolver, uri: Uri): String? {
        return try {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) cursor.getString(idx)?.trim()?.takeIf { it.isNotEmpty() } else null
                } else {
                    null
                }
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun buildFallbackFileName(uri: Uri, mimeType: String?): String {
        val segment = uri.lastPathSegment
            ?.substringAfterLast('/')
            ?.substringAfterLast(':')
            ?.trim()
            ?.takeIf { it.isNotEmpty() }
            ?: "PocketPod_Track"
        return ensureAudioExtension(segment, mimeType)
    }

    private fun ensureAudioExtension(name: String, mimeType: String?): String {
        if (name.contains('.') && name.substringAfterLast('.').length in 2..5) {
            return name
        }
        val extFromMime = mimeType
            ?.let { MimeTypeMap.getSingleton().getExtensionFromMimeType(it) }
            ?.lowercase(Locale.ROOT)
        val ext = when {
            !extFromMime.isNullOrBlank() -> extFromMime
            mimeType?.contains("mpeg", ignoreCase = true) == true -> "mp3"
            mimeType?.contains("flac", ignoreCase = true) == true -> "flac"
            mimeType?.contains("ogg", ignoreCase = true) == true -> "ogg"
            mimeType?.contains("wav", ignoreCase = true) == true -> "wav"
            else -> "mp3"
        }
        return "$name.$ext"
    }

    private fun sanitizeFileName(raw: String): String {
        val base = raw.substringAfterLast('/').substringAfterLast('\\')
            .replace("..", "_")
            .replace(Regex("[<>:\"|?*\\x00-\\x1F]"), "_")
            .trim()
        return base.ifEmpty { "track.mp3" }
    }

    private fun normalizeAudioMimeType(rawMime: String?, fileName: String?): String {
        val trimmed = rawMime?.trim()?.lowercase(Locale.ROOT).orEmpty()
        if (trimmed.startsWith("audio/") && trimmed != "audio/*") {
            return trimmed
        }
        val ext = fileName?.substringAfterLast('.', "")?.lowercase(Locale.ROOT).orEmpty()
        return when (ext) {
            "mp3" -> "audio/mpeg"
            "flac" -> "audio/flac"
            "m4a", "mp4", "alac" -> "audio/mp4"
            "aac" -> "audio/aac"
            "ogg" -> "audio/ogg"
            "opus" -> "audio/opus"
            "wav" -> "audio/wav"
            "aiff", "aif" -> "audio/aiff"
            else -> "audio/*"
        }
    }

    private fun pruneOldCacheFiles(dir: File, maxFiles: Int) {
        val files = dir.listFiles()?.filter { it.isFile } ?: return
        if (files.size <= maxFiles) return
        files.sortedBy { it.lastModified() }
            .take(files.size - maxFiles)
            .forEach { file ->
                try {
                    file.delete()
                } catch (_: Throwable) {
                }
            }
    }

    private fun resolveVibrator(context: Context): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager =
                context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun triggerHaptic(context: Context, intensity: String): Boolean {
        return try {
            val vibrator = resolveVibrator(context) ?: return false
            if (!vibrator.hasVibrator()) return false

            val (predefinedEffect, durationMs, amplitude) = when (intensity) {
                "low" -> Triple(VibrationEffect.EFFECT_TICK, 15L, 90)
                "high" -> Triple(VibrationEffect.EFFECT_HEAVY_CLICK, 45L, 255)
                else -> Triple(VibrationEffect.EFFECT_CLICK, 25L, 180)
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = buildVibrationEffect(
                    vibrator = vibrator,
                    predefinedEffect = predefinedEffect,
                    durationMs = durationMs,
                    amplitude = amplitude,
                )

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    val attrs = VibrationAttributes.Builder()
                        .setUsage(VibrationAttributes.USAGE_TOUCH)
                        .build()
                    vibrator.vibrate(effect, attrs)
                } else {
                    val audioAttrs = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(effect, audioAttrs)
                }
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(durationMs)
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun buildVibrationEffect(
        vibrator: Vibrator,
        predefinedEffect: Int,
        durationMs: Long,
        amplitude: Int,
    ): VibrationEffect {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val predefinedSupported = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                vibrator.areAllEffectsSupported(predefinedEffect) ==
                    Vibrator.VIBRATION_EFFECT_SUPPORT_YES
            } else {
                true
            }
            if (predefinedSupported) {
                return VibrationEffect.createPredefined(predefinedEffect)
            }
        }
        return VibrationEffect.createOneShot(durationMs, amplitude)
    }

    private fun openExternalUrl(context: Context, rawUrl: String?): Boolean {
        val trimmed = rawUrl?.trim().orEmpty()
        if (trimmed.isEmpty()) return false
        return try {
            val uri = Uri.parse(trimmed)
            val action = if (uri.scheme.equals("mailto", ignoreCase = true)) {
                Intent.ACTION_SENDTO
            } else {
                Intent.ACTION_VIEW
            }
            val intent = Intent(action, uri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: Throwable) {
            false
        }
    }
}