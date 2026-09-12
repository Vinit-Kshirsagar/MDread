package com.example.mdread

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.InputStreamReader
import java.lang.Exception

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.mdread/intent"
    private var initialFileContent: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIntent(intent, true)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent, false)
    }

    private fun handleIntent(intent: Intent?, isInitial: Boolean) {
        if (intent?.action == Intent.ACTION_VIEW) {
            val uri: Uri? = intent.data
            if (uri != null) {
                try {
                    val inputStream = contentResolver.openInputStream(uri)
                    val reader = BufferedReader(InputStreamReader(inputStream))
                    val content = reader.readText()
                    reader.close()
                    
                    if (isInitial) {
                        initialFileContent = content
                    } else {
                        flutterEngine?.dartExecutor?.binaryMessenger?.let {
                            MethodChannel(it, CHANNEL).invokeMethod("onNewFile", content)
                        }
                    }
                } catch (e: Exception) {
                    e.printStackTrace()
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "getInitialFile") {
                    result.success(initialFileContent)
                    initialFileContent = null
                } else {
                    result.notImplemented()
                }
            }
    }
}
