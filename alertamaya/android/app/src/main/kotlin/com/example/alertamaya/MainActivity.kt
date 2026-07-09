package com.example.alertamaya

import android.Manifest
import android.content.pm.PackageManager
import android.telephony.SmsManager
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val CHANNEL = "alertamaya/sms"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->

            if (call.method == "sendSms") {

                val telefono = call.argument<String>("telefono")
                val mensaje = call.argument<String>("mensaje")

                try {

                    if (
                        ActivityCompat.checkSelfPermission(
                            this,
                            Manifest.permission.SEND_SMS
                        ) != PackageManager.PERMISSION_GRANTED
                    ) {
                        result.error(
                            "PERMISSION",
                            "Permiso SEND_SMS no concedido",
                            null
                        )
                        return@setMethodCallHandler
                    }

                    val smsManager = SmsManager.getDefault()

                    smsManager.sendTextMessage(
                        telefono,
                        null,
                        mensaje,
                        null,
                        null
                    )

                    result.success(true)

                } catch (e: Exception) {
                    result.error(
                        "ERROR_SMS",
                        e.message,
                        null
                    )
                }

            } else {
                result.notImplemented()
            }
        }
    }
}