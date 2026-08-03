package com.geeheon.spotter

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

// FlutterFragmentActivity, not FlutterActivity: the health plugin casts the
// host to ComponentActivity on attach, and plain FlutterActivity isn't one —
// the app would crash on every launch.
class MainActivity : FlutterFragmentActivity() {
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var audioManager: AudioManager? = null
    private var focusRequest: AudioFocusRequest? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    // Bumped per utterance so a late "done" callback from a flushed line can't
    // release the focus a newer line is still holding.
    private var utteranceSeq = 0

    // Coach lines are assistance speech, not media. Speaking with these
    // attributes + transient-may-duck focus makes music apps (Spotify etc.)
    // lower their volume while the line plays instead of drowning it out.
    private val speechAttributes: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        audioManager = getSystemService(AUDIO_SERVICE) as? AudioManager
        // Android's built-in engine — speaking the coach line needs no plugin.
        tts = TextToSpeech(applicationContext) { status ->
            if (status == TextToSpeech.SUCCESS) {
                tts?.language = Locale.getDefault()
                tts?.setAudioAttributes(speechAttributes)
                tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(utteranceId: String?) {}
                    override fun onDone(utteranceId: String?) =
                        releaseIfCurrent(utteranceId)
                    @Deprecated("Deprecated in Java")
                    override fun onError(utteranceId: String?) =
                        releaseIfCurrent(utteranceId)
                    override fun onError(utteranceId: String?, errorCode: Int) =
                        releaseIfCurrent(utteranceId)
                    override fun onStop(utteranceId: String?, interrupted: Boolean) =
                        releaseIfCurrent(utteranceId)
                })
                ttsReady = true
            }
        }
    }

    /** Gives the music its volume back once the newest line has finished. */
    private fun releaseIfCurrent(utteranceId: String?) {
        mainHandler.post {
            if (utteranceId == "spotter-$utteranceSeq") abandonAudioFocus()
        }
    }

    private fun requestAudioFocus() {
        val am = audioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val req = focusRequest
                ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                    .setAudioAttributes(speechAttributes)
                    .build()
                    .also { focusRequest = it }
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                null,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
            )
        }
    }

    private fun abandonAudioFocus() {
        val am = audioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { am.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spotter/screen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "keepAwake" -> {
                        val on = call.arguments as? Boolean ?: false
                        if (on) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spotter/tts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text").orEmpty()
                        if (!ttsReady || text.isBlank()) {
                            result.success(false)
                        } else {
                            requestAudioFocus()
                            // QUEUE_FLUSH: a newer cue always replaces an older
                            // one — stale coaching mid-set is worse than none.
                            val queued = tts?.speak(
                                text,
                                TextToSpeech.QUEUE_FLUSH,
                                null,
                                "spotter-${++utteranceSeq}"
                            )
                            if (queued != TextToSpeech.SUCCESS) {
                                // No utterance callback will ever fire for a
                                // rejected line, so the ducked music would stay
                                // quiet until the next successful speak.
                                abandonAudioFocus()
                            }
                            result.success(queued == TextToSpeech.SUCCESS)
                        }
                    }
                    "stop" -> {
                        tts?.stop()
                        abandonAudioFocus()
                        result.success(null)
                    }
                    "isAvailable" -> result.success(ttsReady)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spotter/notify")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Double beep on the notification stream — audible with the
                    // screen off, respects the phone's notification volume.
                    "chime" -> {
                        try {
                            val tg = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 85)
                            tg.startTone(ToneGenerator.TONE_PROP_BEEP2, 300)
                            mainHandler.postDelayed({ tg.release() }, 500)
                        } catch (_: Exception) {
                            // No tone hardware / stream — chime is best effort.
                        }
                        result.success(null)
                    }
                    "notifyRest" -> {
                        postRestNotification(
                            call.argument<String>("title") ?: "Rest done",
                            call.argument<String>("body") ?: ""
                        )
                        result.success(null)
                    }
                    "cancelRest" -> {
                        notificationManager()?.cancel(REST_NOTIFICATION_ID)
                        result.success(null)
                    }
                    "requestPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                            android.content.pm.PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(
                                arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 7001
                            )
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spotter/share")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareTextFile" -> {
                        try {
                            val filename = call.argument<String>("filename") ?: "export.txt"
                            val mime = call.argument<String>("mimeType") ?: "text/plain"
                            val content = call.argument<String>("content") ?: ""
                            val dir = File(cacheDir, "shared").apply { mkdirs() }
                            val file = File(dir, filename)
                            file.writeText(content)
                            val uri = FileProvider.getUriForFile(
                                this, "$packageName.fileprovider", file
                            )
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = mime
                                putExtra(Intent.EXTRA_STREAM, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(send, filename))
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun notificationManager(): NotificationManager? =
        getSystemService(NOTIFICATION_SERVICE) as? NotificationManager

    private fun postRestNotification(title: String, body: String) {
        val nm = notificationManager() ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(
                    REST_CHANNEL_ID, "Rest timer",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply { description = "Time-for-your-next-set alerts" }
            )
        }
        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            nm.notify(
                REST_NOTIFICATION_ID,
                NotificationCompat.Builder(this, REST_CHANNEL_ID)
                    // The white dumbbell vector — an adaptive mipmap here
                    // renders as a blank square in the status bar.
                    .setSmallIcon(R.drawable.ic_launcher_foreground)
                    .setContentTitle(title)
                    .setContentText(body)
                    .setAutoCancel(true)
                    .setContentIntent(open)
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    // The ToneGenerator chime already sounded — a channel sound
                    // on top would double up.
                    .setSilent(true)
                    .build()
            )
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS denied — nothing to do.
        }
    }

    companion object {
        private const val REST_CHANNEL_ID = "rest_timer"
        private const val REST_NOTIFICATION_ID = 41
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        abandonAudioFocus()
        super.onDestroy()
    }
}
