package com.jaylak.mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build

/**
 * The Android notification channel every order status push lands in.
 *
 * The id is what the send-push function names (supabase/functions/send-push/payload.ts) and what
 * the manifest names as the default channel. It must never change after release: a new id is a
 * new channel, and every customer's notification settings for the old one are lost. The visible
 * name and description come from strings.xml, so they follow the phone language.
 */
object OrderUpdatesChannel {
    const val ID = "order_updates"

    fun register(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            ID,
            context.getString(R.string.channel_order_updates_name),
            NotificationManager.IMPORTANCE_HIGH,
        )
        channel.description = context.getString(R.string.channel_order_updates_description)
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
