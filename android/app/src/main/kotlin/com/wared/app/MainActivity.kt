package com.wared.app

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {

    private val channelName = "wared/installer"
    private val insetsChannelName = "wared/insets"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
}
