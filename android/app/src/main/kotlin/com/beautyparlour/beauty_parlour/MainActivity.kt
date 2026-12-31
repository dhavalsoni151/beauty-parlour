package com.beautyparlour.beauty_parlour

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/// Hides customer and money details in the recent apps view. Screenshots taken
/// while using the app still work.
///
/// The fingerprint question needs a FragmentActivity.
///
/// Also opens the contact picker, dialler and WhatsApp for PhoneService, and
/// puts the parlour's logo on the home screen for ParlourIcon.
class MainActivity : FlutterFragmentActivity() {
    private var pendingContact: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "beauty_parlour/phone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickContact" -> pickContact(result)
                    "dial" -> result.success(
                        open(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", call.arguments as String, null)))
                    )
                    "openWhatsApp" -> result.success(
                        openWhatsApp(call.argument("phone")!!, call.argument("business")!!)
                    )
                    "sendOnWhatsApp" -> result.success(
                        sendOnWhatsApp(
                            call.argument("phone")!!, call.argument("business")!!, call.argument("text"),
                            call.argument("pdf"), call.argument("pdfName")
                        )
                    )
                    "shortcutState" -> result.success(LogoShortcut.state(this))
                    "addShortcut" -> result.success(
                        LogoShortcut.add(this, call.argument("name")!!, call.argument("icon"))
                    )
                    "updateShortcut" -> result.success(
                        LogoShortcut.update(this, call.argument("name")!!, call.argument("icon"))
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun open(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (e: ActivityNotFoundException) {
        false
    }

    /// Opens it in the chosen WhatsApp, or else in the other one.
    private fun inWhatsApp(business: Boolean, intent: () -> Intent): Boolean {
        val apps = listOf("com.whatsapp", "com.whatsapp.w4b")
        return (if (business) apps.reversed() else apps).any { app -> open(intent().setPackage(app)) }
    }

    private fun openWhatsApp(phone: String, business: Boolean): Boolean =
        inWhatsApp(business) { Intent(Intent.ACTION_VIEW, Uri.parse("https://wa.me/$phone")) }

    /// Opens the chat with the text typed in, or the PDF attached with the text
    /// as its caption, which WhatsApp doesn't promise to show. Links can't
    /// carry a file, so a PDF goes through sharing, with the chat named in
    /// "jid". WhatsApp asks who it is for if it doesn't know the number.
    private fun sendOnWhatsApp(
        phone: String, business: Boolean, text: String?, pdf: ByteArray?, pdfName: String?
    ): Boolean {
        if (pdf == null) {
            val link = Uri.parse("https://wa.me/$phone").buildUpon()
                .appendQueryParameter("text", text).build()
            return inWhatsApp(business) { Intent(Intent.ACTION_VIEW, link) }
        }
        // share_plus shares files from this folder, and empties it itself.
        val file = File(File(cacheDir, "share_plus").apply { mkdirs() }, pdfName ?: "Bill.pdf")
        file.writeBytes(pdf)
        val uri = FileProvider.getUriForFile(this, "$packageName.flutter.share_provider", file)
        return inWhatsApp(business) {
            Intent(Intent.ACTION_SEND).setType("application/pdf")
                .putExtra(Intent.EXTRA_STREAM, uri)
                .apply { if (text != null) putExtra(Intent.EXTRA_TEXT, text) }
                .putExtra("jid", "$phone@s.whatsapp.net")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    }

    @Suppress("DEPRECATION") // Simpler than the newer way for one picker.
    private fun pickContact(result: MethodChannel.Result) {
        // A second tap while the picker opens must not lose the first answer.
        pendingContact?.success(null)
        pendingContact = result
        try {
            startActivityForResult(Intent(Intent.ACTION_PICK, Phone.CONTENT_URI), PICK_CONTACT)
        } catch (e: ActivityNotFoundException) {
            pendingContact = null
            result.error("unavailable", "No contacts app", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_CONTACT) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingContact ?: return
        pendingContact = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        // The picker lets the app read this one contact.
        try {
            val columns = arrayOf(Phone.DISPLAY_NAME, Phone.NUMBER)
            contentResolver.query(uri, columns, null, null, null).use { row ->
                if (row != null && row.moveToFirst()) {
                    result.success(mapOf("name" to row.getString(0), "phone" to row.getString(1)))
                } else {
                    result.error("unreadable", "The contact could not be read", null)
                }
            }
        } catch (e: RuntimeException) {
            result.error("unreadable", e.message, null)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(false)
        }
    }

    // Older Android versions have no setting for this, so block screenshots
    // only while the app is leaving the screen.
    override fun onPause() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onPause()
    }

    // The home screen shows next, so this is when its widget must be right.
    override fun onStop() {
        super.onStop()
        TodayWidget.refresh(this)
    }

    override fun onResume() {
        super.onResume()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private companion object {
        const val PICK_CONTACT = 4711
    }
}
