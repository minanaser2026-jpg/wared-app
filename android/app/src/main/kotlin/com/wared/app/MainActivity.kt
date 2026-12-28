package com.wared.app

import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Environment
import android.os.Build
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.FileProvider
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest

class MainActivity : FlutterActivity() {

    private val channelName = "wared/installer"
    private val insetsChannelName = "wared/insets"
    private val exportsChannelName = "wared/exports"

    /** نتيجة اختيار ملف النسخة الاحتياطية من ملفات الجهاز. */
    private var pickResult: MethodChannel.Result? = null
    private var pickLauncher: ActivityResultLauncher<Intent>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pickLauncher = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { res ->
            val pending = pickResult
            pickResult = null
            if (pending == null) return@registerForActivityResult
            if (res.resultCode != Activity.RESULT_OK) {
                pending.success(null)
                return@registerForActivityResult
            }
            val uri = res.data?.data
            if (uri == null) {
                pending.success(null)
                return@registerForActivityResult
            }
            try {
                val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() } ?: ByteArray(0)
                if (bytes.size > 64 * 1024 * 1024) {
                    pending.error("too_large", "الملف أكبر من المسموح", null)
                    return@registerForActivityResult
                }
                pending.success(mapOf("name" to displayNameOf(uri), "bytes" to bytes))
            } catch (e: Exception) {
                pending.error("read_failed", e.message, null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "apkPath" -> result.success(applicationInfo.sourceDir)
                    "abi" -> result.success(Build.SUPPORTED_ABIS.firstOrNull())
                    "installer" -> result.success(installerPackage())
                    "sameSigner" -> {
                        val path = call.argument<String>("path")
                        result.success(path != null && sameSigner(path))
                    }
                    "install" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("no_path", "مسار التحديث مش موجود", null)
                        } else {
                            try {
                                installApk(path)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("install_failed", e.message, null)
                            }
                        }
                    }
                    "canInstall" -> {
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else true
                        result.success(ok)
                    }
                    "askInstallPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val i = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                            i.data = Uri.parse("package:$packageName")
                            startActivity(i)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // حفظ الملفات في مجلد عام يشوفه المستخدم (Downloads/WARED ONE).
        // API 29+: MediaStore.Downloads. أقل من كده: مجلد Downloads العام.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, exportsChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveToDownloads" -> {
                        try {
                            val name = call.argument<String>("name") ?: "file"
                            val mime = call.argument<String>("mime") ?: "application/octet-stream"
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            result.success(saveToDownloads(name, mime, bytes))
                        } catch (e: Exception) {
                            result.error("save_failed", e.message, null)
                        }
                    }
                    "pickFile" -> {
                        if (pickResult != null) {
                            result.error("busy", "فيه اختيار ملف شغال بالفعل", null)
                        } else {
                            pickResult = result
                            try {
                                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "*/*"
                                }
                                pickLauncher?.launch(intent)
                                    ?: run {
                                        pickResult = null
                                        result.error("no_picker", "مش قادر أفتح ملفات الجهاز", null)
                                    }
                            } catch (e: Exception) {
                                pickResult = null
                                result.error("no_picker", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // مقاسات النظام الحقيقية: شريط التنقل وفتحة الكاميرا، بالـdp.
        // Flutter بيرجّع صفر على بعض الأجهزة، فبنقراها من النظام نفسه.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, insetsChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "systemInsets") {
                    result.success(systemInsetsDp())
                } else {
                    result.notImplemented()
                }
            }
    }

    /** [شريط التنقل، فتحة العرض] بالـdp من نظام أندرويد نفسه. */
    private fun systemInsetsDp(): Map<String, Double> {
        val density = resources.displayMetrics.density.toDouble()
        var nav = 0.0
        var cutout = 0.0
        try {
            val root = window.decorView
            val insets = ViewCompat.getRootWindowInsets(root)
            if (insets != null) {
                val bars = insets.getInsets(WindowInsetsCompat.Type.navigationBars())
                nav = bars.bottom / density
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val cut = insets.getInsets(WindowInsetsCompat.Type.displayCutout())
                    cutout = cut.bottom / density
                }
            }
        } catch (_: Exception) {
        }
        // احتياطي: لو النظام رجّع صفر ولسه فيه شريط تنقل، نقرا من موارد النظام.
        if (nav <= 0.0) {
            val id = resources.getIdentifier("navigation_bar_height", "dimen", "android")
            if (id > 0) nav = (resources.getDimensionPixelSize(id) / density)
        }
        return mapOf("navBottom" to nav, "cutoutBottom" to cutout)
    }

    /** الحزمة اللي ثبّتت التطبيق: com.android.vending يعني جوجل بلاي. */
    private fun installerPackage(): String? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                packageManager.getInstallSourceInfo(packageName).installingPackageName
            } else {
                @Suppress("DEPRECATION")
                packageManager.getInstallerPackageName(packageName)
            }
        } catch (e: Exception) {
            null
        }
    }

    /** التوقيع الفعلي للتطبيق المثبت. */
    private fun ownSignature(): String? {
        return try {
            val pi: PackageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
            }
            signatureOf(pi)
        } catch (e: Exception) {
            null
        }
    }

    /** توقيع ملف APK على القرص. */
    private fun fileSignature(path: String): String? {
        return try {
            val pi = packageManager.getPackageArchiveInfo(path, PackageManager.GET_SIGNING_CERTIFICATES)
                ?: return null
            signatureOf(pi)
        } catch (e: Exception) {
            null
        }
    }

    private fun signatureOf(pi: PackageInfo): String? {
        val cert = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pi.signingInfo?.apkContentsSigners?.firstOrNull()
        } else {
            @Suppress("DEPRECATION")
            pi.signatures?.firstOrNull()
        } ?: return null
        val md = MessageDigest.getInstance("SHA-256")
        return md.digest(cert.toByteArray()).joinToString("") { "%02x".format(it) }
    }

    /** نفس الموقّع = أندرويد هيقبل التحديث فوق النسخة المثبتة. */
    private fun sameSigner(path: String): Boolean {
        val a = ownSignature() ?: return false
        val b = fileSignature(path) ?: return false
        return a == b
    }

    private fun installApk(path: String) {
        val file = File(path)
        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }

    /** اسم الملف اللي المستخدم اختاره، زي ما بيبان في «الملفات». */
    private fun displayNameOf(uri: Uri): String {
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { c ->
                    if (c.moveToFirst()) {
                        val i = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (i >= 0) {
                            val n = c.getString(i)
                            if (!n.isNullOrBlank()) return n
                        }
                    }
                }
        } catch (_: Exception) {
        }
        return uri.lastPathSegment ?: "backup.json"
    }

    /**
     * بيحفظ ملف في مجلد عام اسمه WARED ONE جوه التنزيلات، ويرجّع المسار الظاهر
     * للمستخدم (Download/WARED ONE/<الاسم>) عشان يلاقيه في الملفات وواتساب والطباعة.
     */
    private fun saveToDownloads(name: String, mime: String, bytes: ByteArray): String {
        val folder = "WARED ONE"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/" + folder)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val resolver = applicationContext.contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("مش قادر أعمل ملف في التنزيلات")
            resolver.openOutputStream(uri)?.use { it.write(bytes) }
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return "Download/$folder/$name"
        }
        // أندرويد 9 وأقدم: الكتابة في التنزيلات العام محتاجة إذن التخزين.
        if (checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(
                arrayOf(android.Manifest.permission.WRITE_EXTERNAL_STORAGE), 4711
            )
            throw IllegalStateException("اسمح للتطبيق بالتخزين عشان الملف يتحفظ في التنزيلات")
        }
        val dir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            folder
        )
        if (!dir.exists()) dir.mkdirs()
        val out = File(dir, name)
        FileOutputStream(out).use { it.write(bytes) }
        return "Download/$folder/$name"
    }
}