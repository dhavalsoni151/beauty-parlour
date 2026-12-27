package com.beautyparlour.beauty_parlour

import android.annotation.TargetApi
import android.content.Context
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.os.Build

/// An icon on the home screen with the parlour's own logo and name. Android
/// can't change the app's own icon, so this one is beside it.
object LogoShortcut {
    private const val ID = "parlour"

    /// "added", "possible", or "unsupported" by this phone.
    fun state(context: Context): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return "unsupported"
        val manager = manager(context) ?: return "unsupported"
        return when {
            isPinned(manager) -> "added"
            manager.isRequestPinShortcutSupported -> "possible"
            else -> "unsupported"
        }
    }

    /// Android then asks the user. Returns false when it can't.
    fun add(context: Context, name: String, icon: ByteArray?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = manager(context) ?: return false
        return manager.isRequestPinShortcutSupported &&
            manager.requestPinShortcut(shortcut(context, name, icon), null)
    }

    /// Shows the new name and logo on an icon that was added before.
    fun update(context: Context, name: String, icon: ByteArray?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = manager(context) ?: return false
        return isPinned(manager) &&
            manager.updateShortcuts(listOf(shortcut(context, name, icon)))
    }

    @TargetApi(Build.VERSION_CODES.O)
    private fun manager(context: Context) = context.getSystemService(ShortcutManager::class.java)

    @TargetApi(Build.VERSION_CODES.O)
    private fun isPinned(manager: ShortcutManager) = manager.pinnedShortcuts.any { it.id == ID }

    @TargetApi(Build.VERSION_CODES.O)
    private fun shortcut(context: Context, name: String, icon: ByteArray?): ShortcutInfo {
        val picture = icon?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
        return ShortcutInfo.Builder(context, ID)
            .setShortLabel(name)
            .setLongLabel(name)
            .setIcon(
                if (picture == null) Icon.createWithResource(context, R.mipmap.ic_launcher)
                else Icon.createWithAdaptiveBitmap(picture)
            )
            .setIntent(TodayWidget.openApp(context))
            .build()
    }
}
