package com.geeheon.spotter

import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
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
                            tts?.speak(
                                text,
                                TextToSpeech.QUEUE_FLUSH,
                                null,
                                "spotter-${++utteranceSeq}"
                            )
                            result.success(true)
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
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        abandonAudioFocus()
        super.onDestroy()
    }
}
