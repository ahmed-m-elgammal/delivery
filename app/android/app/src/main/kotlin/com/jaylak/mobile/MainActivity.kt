package com.jaylak.mobile

import android.app.LocaleManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.os.LocaleList
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        OrderUpdatesChannel.register(this)
        applyAppLanguage()
    }

    /**
     * The app's own language is the one its pushes should speak. Android resolves
     * the string names a push carries from the app's resources, and those follow
     * the app's locale, not the language picked inside Flutter: a phone set to
     * English showed English order updates to a customer reading the app in
     * Arabic. Android 13 and later lets the app declare its locale, so the app's
     * saved choice is applied here; below 13 the phone's own language wins.
     *
     * The choice is the same `app_language` value packages/settings writes
     * (shared_preferences keeps it in this file, prefixed `flutter.`), so the app
     * and its notifications cannot disagree. Changing the language in the app
     * takes effect on the next launch.
     */
    private fun applyAppLanguage() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val saved = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString("flutter.app_language", null) ?: return
        val manager = getSystemService(LocaleManager::class.java) ?: return
        if (manager.applicationLocales.toLanguageTags() != saved) {
            manager.applicationLocales = LocaleList.forLanguageTags(saved)
        }
    }

    private companion object {
        const val PREFS = "FlutterSharedPreferences"
    }
}
