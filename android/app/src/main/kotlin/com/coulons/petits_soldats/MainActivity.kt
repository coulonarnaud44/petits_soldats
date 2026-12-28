package com.coulons.petits_soldats

import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Pendant une partie le téléphone reste posé sur la table : pas de veille
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "petits_soldats/ecran")
            .setMethodCallHandler { appel, retour ->
                if (appel.method == "garderAllume") {
                    val drapeau = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (appel.arguments == true) window.addFlags(drapeau) else window.clearFlags(drapeau)
                    retour.success(null)
                } else {
                    retour.notImplemented()
                }
            }
    }
}
