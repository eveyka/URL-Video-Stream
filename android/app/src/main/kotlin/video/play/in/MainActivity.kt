package video.play.`in`

import android.Manifest
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.drawable.Icon
import android.media.AudioManager
import android.media.MediaScannerConnection
import android.os.Build
import android.util.Rational
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.view.WindowManager

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "video.play.in.link_saver/media_scanner"
    private val PIP_CHANNEL = "video.play.in.link_saver/pip"
    private var methodChannel: MethodChannel? = null
    private var pipChannel: MethodChannel? = null
    private var isPipEnabled: Boolean = false
    private var isVideoPlaying: Boolean = false
    private var currentAspectRatio: Rational = Rational(16, 9)

    private val ACTION_PIP_CONTROL = "video.play.in.link_saver.PIP_CONTROL"
    private val EXTRA_CONTROL_TYPE = "control_type"
    private val CONTROL_TYPE_PLAY_PAUSE = 1

    private val pipReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent == null || intent.action != ACTION_PIP_CONTROL) return
            val controlType = intent.getIntExtra(EXTRA_CONTROL_TYPE, 0)
            if (controlType == CONTROL_TYPE_PLAY_PAUSE) {
                pipChannel?.invokeMethod("onPipAction", "play_pause")
                methodChannel?.invokeMethod("onPipAction", "play_pause")
            }
        }
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {

        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        pipChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL)

        try {
            val filter = IntentFilter(ACTION_PIP_CONTROL)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(pipReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(pipReceiver, filter)
            }
        } catch (_: Exception) {}

        val handlePipCall: (io.flutter.plugin.common.MethodCall, MethodChannel.Result) -> Boolean = { call, result ->
            when (call.method) {
                "setPipEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: enabled
                    val aspect = call.argument<Double>("aspectRatio")

                    if (aspect != null && aspect > 0.42 && aspect < 2.39) {
                        val num = (aspect * 1000).toInt()
                        val den = 1000
                        currentAspectRatio = Rational(num, den)
                    } else {
                        currentAspectRatio = Rational(16, 9)
                    }

                    isPipEnabled = enabled
                    isVideoPlaying = isPlaying
                    updatePipParams()
                    result.success(true)
                    true
                }
                "enterPip", "enterPipMode" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        try {
                            val builder = PictureInPictureParams.Builder()
                                .setAspectRatio(currentAspectRatio)
                            val entered = enterPictureInPictureMode(builder.build())
                            result.success(entered)
                        } catch (e: Exception) {
                            result.error("PIP_ERROR", e.message, null)
                        }
                    } else {
                        result.success(false)
                    }
                    true
                }
                "isPipSupported" -> {
                    val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
                    result.success(supported)
                    true
                }
                "isInPip" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                        result.success(isInPictureInPictureMode)
                    } else {
                        result.success(false)
                    }
                    true
                }
                else -> false
            }
        }

        pipChannel?.setMethodCallHandler { call, result ->
            if (!handlePipCall(call, result)) {
                result.notImplemented()
            }
        }

        methodChannel?.setMethodCallHandler { call, result ->
            if (handlePipCall(call, result)) {
                return@setMethodCallHandler
            }
            when (call.method) {
                "scanFile" -> {
                    val path = call.argument<String>("path")
                    val mimeType = call.argument<String>("mimeType")
                    if (path != null) {
                        MediaScannerConnection.scanFile(
                            applicationContext,
                            arrayOf(path),
                            if (mimeType != null) arrayOf(mimeType) else null
                        ) { _, _ -> }
                        result.success(true)
                    } else {
                        result.error("INVALID_PATH", "Path was null", null)
                    }
                }
                "requestStoragePermission" -> {
                    try {
                        val permissionsToRequest = mutableListOf<String>()
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_MEDIA_VIDEO) != PackageManager.PERMISSION_GRANTED) {
                                permissionsToRequest.add(Manifest.permission.READ_MEDIA_VIDEO)
                            }
                            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                                permissionsToRequest.add(Manifest.permission.POST_NOTIFICATIONS)
                            }
                        } else {
                            if (ContextCompat.checkSelfPermission(this, Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
                                permissionsToRequest.add(Manifest.permission.WRITE_EXTERNAL_STORAGE)
                                permissionsToRequest.add(Manifest.permission.READ_EXTERNAL_STORAGE)
                            }
                        }

                        if (permissionsToRequest.isNotEmpty()) {
                            ActivityCompat.requestPermissions(this, permissionsToRequest.toTypedArray(), 101)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("PERMISSION_ERROR", e.message, null)
                    }
                }
                "setSecureScreen" -> {
                    val isSecure = call.argument<Boolean>("enabled") ?: false
                    try {
                        if (isSecure) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SECURE_ERROR", e.message, null)
                    }
                }
                "resetBrightness" -> {
                    try {
                        val lp = window.attributes
                        lp.screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                        window.attributes = lp
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("BRIGHTNESS_ERROR", e.message, null)
                    }
                }
                "setBrightness" -> {
                    val brightness = call.argument<Double>("brightness")?.toFloat()
                    try {
                        val lp = window.attributes
                        if (brightness == null || brightness < 0f) {
                            lp.screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                        } else {
                            lp.screenBrightness = brightness.coerceIn(0.01f, 1.0f)
                        }
                        window.attributes = lp
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("BRIGHTNESS_ERROR", e.message, null)
                    }
                }

                "getBrightness" -> {
                    try {
                        val lp = window.attributes
                        val cur = if (lp.screenBrightness < 0f) 0.5f else lp.screenBrightness
                        result.success(cur.toDouble())
                    } catch (e: Exception) {
                        result.success(0.5)
                    }
                }
                "setVolume" -> {
                    val volume = call.argument<Double>("volume") ?: 0.5
                    try {
                        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        if (audioManager != null) {
                            val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                            val targetIndex = (volume * maxVol).toInt().coerceIn(0, maxVol)
                            audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, targetIndex, 0)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (e: Exception) {
                        result.error("VOLUME_ERROR", e.message, null)
                    }
                }
                "getVolume" -> {
                    try {
                        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                        if (audioManager != null) {
                            val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                            val curVol = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                            val ratio = if (maxVol > 0) curVol.toDouble() / maxVol.toDouble() else 0.5
                            result.success(ratio)
                        } else {
                            result.success(0.5)
                        }
                    } catch (e: Exception) {
                        result.success(0.5)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun updatePipParams() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val builder = PictureInPictureParams.Builder()
                    .setAspectRatio(currentAspectRatio)

                // Add Remote Action for Play / Pause in PiP window (like YouTube)
                val actions = ArrayList<RemoteAction>()
                val actionIntent = Intent(ACTION_PIP_CONTROL).putExtra(EXTRA_CONTROL_TYPE, CONTROL_TYPE_PLAY_PAUSE)
                val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                } else {
                    PendingIntent.FLAG_UPDATE_CURRENT
                }
                val pendingIntent = PendingIntent.getBroadcast(this, 100, actionIntent, flags)

                val iconRes = if (isVideoPlaying) {
                    android.R.drawable.ic_media_pause
                } else {
                    android.R.drawable.ic_media_play
                }
                val title = if (isVideoPlaying) "Pause" else "Play"
                val action = RemoteAction(Icon.createWithResource(this, iconRes), title, title, pendingIntent)
                actions.add(action)
                builder.setActions(actions)

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    builder.setAutoEnterEnabled(isPipEnabled && isVideoPlaying)
                }

                setPictureInPictureParams(builder.build())
            } catch (_: Exception) {
            }
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && isPipEnabled && isVideoPlaying) {
            try {
                val builder = PictureInPictureParams.Builder()
                    .setAspectRatio(currentAspectRatio)
                enterPictureInPictureMode(builder.build())
            } catch (_: Exception) {
            }
        }
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        methodChannel?.invokeMethod("onPipModeChanged", isInPictureInPictureMode)
        pipChannel?.invokeMethod("onPipModeChanged", isInPictureInPictureMode)
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(pipReceiver)
        } catch (_: Exception) {}
        super.onDestroy()
    }
}
