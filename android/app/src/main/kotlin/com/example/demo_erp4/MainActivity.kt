package com.example.demo_erp4

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val prefsChannelName = "wahana_pos/prefs"
    private val locationChannelName = "wahana_pos/location"
    private val printerChannelName = "wahana_pos/printer"
    private val cameraChannelName = "wahana_pos/camera"
    private val deviceChannelName = "wahana_pos/device"
    private val prefsName = "wahana_pos_session"

    private val locationRequestCode = 9401
    private val bluetoothRequestCode = 9402
    private val cameraPermRequestCode = 9403
    private val cameraCaptureRequestCode = 9404
    private val sppUuid: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")

    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingBluetoothResult: MethodChannel.Result? = null
    private var pendingCameraResult: MethodChannel.Result? = null
    private var pendingCameraFile: File? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 1. Channel penyimpanan sesi & preferensi printer lokal
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, prefsChannelName)
            .setMethodCallHandler { call, result ->
                val prefs = applicationContext.getSharedPreferences(prefsName, Context.MODE_PRIVATE)
                when (call.method) {
                    "getAll" -> {
                        result.success(prefs.all)
                    }
                    "saveAll" -> {
                        val map = call.arguments as? Map<*, *>
                        if (map != null) {
                            val editor = prefs.edit()
                            for ((k, v) in map) {
                                val key = k?.toString() ?: continue
                                when (v) {
                                    is Int -> editor.putInt(key, v)
                                    is Long -> editor.putLong(key, v)
                                    is Boolean -> editor.putBoolean(key, v)
                                    is Float -> editor.putFloat(key, v)
                                    is Double -> editor.putFloat(key, v.toFloat())
                                    null -> editor.remove(key)
                                    else -> editor.putString(key, v.toString())
                                }
                            }
                            editor.apply()
                        }
                        result.success(null)
                    }
                    "clear" -> {
                        prefs.edit().clear().apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // 1b. Channel identitas perangkat (Android ID + Model + OS + Versi APK)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deviceChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceInfo" -> {
                        val androidId = try {
                            Settings.Secure.getString(
                                applicationContext.contentResolver,
                                Settings.Secure.ANDROID_ID
                            ) ?: ""
                        } catch (_: Exception) {
                            ""
                        }
                        var appVersion = ""
                        var appBuild = ""
                        try {
                            val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                packageManager.getPackageInfo(
                                    packageName,
                                    PackageManager.PackageInfoFlags.of(0)
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getPackageInfo(packageName, 0)
                            }
                            appVersion = pkgInfo.versionName ?: ""
                            appBuild = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                pkgInfo.longVersionCode.toString()
                            } else {
                                @Suppress("DEPRECATION")
                                pkgInfo.versionCode.toString()
                            }
                        } catch (_: Exception) {
                        }
                        val brand = Build.MANUFACTURER?.trim().orEmpty()
                        val model = Build.MODEL?.trim().orEmpty()
                        val osVersion = "Android ${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT})"
                        result.success(
                            mapOf(
                                "device_id" to androidId,
                                "device_brand" to brand,
                                "device_model" to model,
                                "device_name" to deviceInfoLabel(),
                                "os_name" to "Android",
                                "os_version" to osVersion,
                                "app_version" to appVersion,
                                "app_build" to appBuild
                            )
                        )
                    }
                    "getApkCacheDir" -> {
                        val dir = File(cacheDir, "apk_updates")
                        if (!dir.exists()) {
                            dir.mkdirs()
                        }
                        result.success(dir.absolutePath)
                    }
                    "canRequestPackageInstalls" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }
                    "openInstallUnknownAppsSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(intent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SETTINGS_ERROR", e.message, null)
                        }
                    }
                    "installApk" -> {
                        val path = (call.argument<String>("path") ?: "").trim()
                        if (path.isEmpty()) {
                            result.error("INVALID_PATH", "Path file APK kosong.", null)
                            return@setMethodCallHandler
                        }
                        val apkFile = File(path)
                        if (!apkFile.exists()) {
                            result.error("FILE_NOT_FOUND", "File APK tidak ditemukan.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val apkUri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                apkFile
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(apkUri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(installIntent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INSTALL_ERROR", e.message ?: "Gagal membuka installer APK.", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // 2. Channel lokasi GPS perangkat
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, locationChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCurrentLocation" -> {
                        if (hasLocationPermission()) {
                            fetchDeviceLocation(result)
                        } else {
                            if (pendingLocationResult != null) {
                                result.success(
                                    mapOf(
                                        "granted" to false,
                                        "deviceInfo" to deviceInfoLabel()
                                    )
                                )
                            } else {
                                pendingLocationResult = result
                                ActivityCompat.requestPermissions(
                                    this,
                                    arrayOf(
                                        Manifest.permission.ACCESS_FINE_LOCATION,
                                        Manifest.permission.ACCESS_COARSE_LOCATION
                                    ),
                                    locationRequestCode
                                )
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // 4. Channel Kamera Native (Khusus foto bukti konsinyasi — langsung kamera, tanpa galeri)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, cameraChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "capturePhoto" -> {
                        if (pendingCameraResult != null) {
                            result.success(
                                mapOf(
                                    "success" to false,
                                    "cancelled" to false,
                                    "message" to "Kamera sedang terbuka."
                                )
                            )
                            return@setMethodCallHandler
                        }
                        if (hasCameraPermission()) {
                            launchNativeCamera(result)
                        } else {
                            pendingCameraResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.CAMERA),
                                cameraPermRequestCode
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // 3. Channel Printer Thermal Bluetooth (SPP ESC/POS) & Share Struk Native
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, printerChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPairedPrinters" -> {
                        if (hasBluetoothPermission()) {
                            result.success(readPairedDevicesPayload())
                        } else {
                            if (pendingBluetoothResult != null) {
                                result.success(
                                    mapOf(
                                        "supported" to true,
                                        "enabled" to false,
                                        "granted" to false,
                                        "devices" to emptyList<Map<String, Any>>()
                                    )
                                )
                            } else {
                                pendingBluetoothResult = result
                                requestBluetoothPermissions()
                            }
                        }
                    }
                    "openBluetoothSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Throwable) {
                            result.success(false)
                        }
                    }
                    "testConnection" -> {
                        val address = call.argument<String>("address")?.trim().orEmpty()
                        if (address.isEmpty()) {
                            result.success(mapOf("success" to false, "message" to "Alamat MAC printer kosong."))
                        } else if (!hasBluetoothPermission()) {
                            result.success(mapOf("success" to false, "message" to "Izin Bluetooth belum diberikan."))
                        } else {
                            ioExecutor.execute {
                                val outcome = testPrinterSocket(address)
                                mainHandler.post { result.success(outcome) }
                            }
                        }
                    }
                    "printBytes" -> {
                        val address = call.argument<String>("address")?.trim().orEmpty()
                        val bytes = call.argument<ByteArray>("bytes")
                        if (address.isEmpty() || bytes == null || bytes.isEmpty()) {
                            result.success(mapOf("success" to false, "message" to "Data cetak atau alamat printer belum lengkap."))
                        } else if (!hasBluetoothPermission()) {
                            result.success(mapOf("success" to false, "message" to "Izin Bluetooth belum diaktifkan di HP."))
                        } else {
                            ioExecutor.execute {
                                val outcome = sendEscPosToPrinter(address, bytes)
                                mainHandler.post { result.success(outcome) }
                            }
                        }
                    }
                    "shareReceipt" -> {
                        val text = call.argument<String>("text").orEmpty()
                        val subject = call.argument<String>("subject") ?: "Struk Sales Order"
                        val fileName = call.argument<String>("fileName") ?: "struk_so.png"
                        val pngBytes = call.argument<ByteArray>("pngBytes")
                        val ok = launchShareChooser(text, subject, fileName, pngBytes)
                        result.success(ok)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getBluetoothAdapterCompat(): BluetoothAdapter? {
        val mgr = applicationContext.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return mgr?.adapter
    }

    private fun hasBluetoothPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun requestBluetoothPermissions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.BLUETOOTH_CONNECT,
                    Manifest.permission.BLUETOOTH_SCAN
                ),
                bluetoothRequestCode
            )
        }
    }

    @SuppressLint("MissingPermission")
    private fun readPairedDevicesPayload(): Map<String, Any> {
        val adapter = getBluetoothAdapterCompat()
            ?: return mapOf(
                "supported" to false,
                "enabled" to false,
                "granted" to true,
                "devices" to emptyList<Map<String, Any>>()
            )

        if (!adapter.isEnabled) {
            return mapOf(
                "supported" to true,
                "enabled" to false,
                "granted" to true,
                "devices" to emptyList<Map<String, Any>>()
            )
        }

        val bonded = try {
            adapter.bondedDevices ?: emptySet<BluetoothDevice>()
        } catch (_: Throwable) {
            emptySet<BluetoothDevice>()
        }

        val list = bonded.map { dev ->
            val rawName = try {
                dev.name?.trim().orEmpty()
            } catch (_: Throwable) {
                ""
            }
            val displayName = if (rawName.isNotEmpty()) rawName else "Perangkat Bluetooth"
            val mac = dev.address ?: ""
            val isImagingClass = try {
                dev.bluetoothClass?.majorDeviceClass == BluetoothClass.Device.Major.IMAGING
            } catch (_: Throwable) {
                false
            }
            val upper = displayName.uppercase()
            val nameHint = listOf(
                "RPP", "MTP", "PT-", "POS", "PRINT", "THERMAL",
                "EPPOS", "VSC", "PANDA", "CODESHOP", "58", "80", "BT"
            ).any { upper.contains(it) }

            mapOf(
                "name" to displayName,
                "address" to mac,
                "isPrinter" to (isImagingClass || nameHint)
            )
        }.sortedWith(
            compareByDescending<Map<String, Any>> { it["isPrinter"] == true }
                .thenBy { (it["name"] as? String).orEmpty() }
        )

        return mapOf(
            "supported" to true,
            "enabled" to true,
            "granted" to true,
            "devices" to list
        )
    }

    @SuppressLint("MissingPermission")
    private fun openPrinterSocket(adapter: BluetoothAdapter, address: String): BluetoothSocket {
        try {
            if (adapter.isDiscovering) {
                adapter.cancelDiscovery()
            }
        } catch (_: Throwable) {}

        val device = adapter.getRemoteDevice(address)
        try {
            val socket = device.createRfcommSocketToServiceRecord(sppUuid)
            socket.connect()
            return socket
        } catch (primaryErr: IOException) {
            // Fallback channel 1 untuk printer thermal generik (RPP02N, Eppos, VSC, Panda, dll.)
            try {
                val fallbackMethod = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                val fallbackSocket = fallbackMethod.invoke(device, 1) as BluetoothSocket
                fallbackSocket.connect()
                return fallbackSocket
            } catch (_: Throwable) {
                throw primaryErr
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun testPrinterSocket(address: String): Map<String, Any> {
        val adapter = getBluetoothAdapterCompat()
            ?: return mapOf("success" to false, "message" to "Perangkat ini tidak mendukung Bluetooth.")
        if (!adapter.isEnabled) {
            return mapOf("success" to false, "message" to "Bluetooth HP sedang mati. Nyalakan Bluetooth terlebih dahulu.")
        }

        var socket: BluetoothSocket? = null
        return try {
            socket = openPrinterSocket(adapter, address)
            mapOf("success" to true, "message" to "Printer berhasil terhubung & siap mencetak!")
        } catch (_: Throwable) {
            mapOf(
                "success" to false,
                "message" to "Tidak dapat terhubung ke printer. Pastikan printer thermal menyala & berada di dekat HP."
            )
        } finally {
            try {
                socket?.close()
            } catch (_: Throwable) {}
        }
    }

    @SuppressLint("MissingPermission")
    private fun sendEscPosToPrinter(address: String, bytes: ByteArray): Map<String, Any> {
        val adapter = getBluetoothAdapterCompat()
            ?: return mapOf("success" to false, "message" to "Perangkat ini tidak mendukung Bluetooth.")
        if (!adapter.isEnabled) {
            return mapOf("success" to false, "message" to "Bluetooth HP sedang mati. Nyalakan Bluetooth terlebih dahulu.")
        }

        var socket: BluetoothSocket? = null
        return try {
            socket = openPrinterSocket(adapter, address)
            val out = socket.outputStream
            val chunkSize = 512
            var offset = 0
            while (offset < bytes.size) {
                val end = minOf(offset + chunkSize, bytes.size)
                out.write(bytes, offset, end - offset)
                out.flush()
                offset = end
                if (offset < bytes.size) {
                    Thread.sleep(15)
                }
            }
            Thread.sleep(280)
            mapOf("success" to true, "message" to "Struk berhasil dikirim ke printer!")
        } catch (_: Throwable) {
            mapOf(
                "success" to false,
                "message" to "Gagal mencetak. Pastikan printer thermal menyala, kertas tersedia, dan Bluetooth aktif."
            )
        } finally {
            try {
                socket?.close()
            } catch (_: Throwable) {}
        }
    }

    private fun launchShareChooser(
        text: String,
        subject: String,
        fileName: String,
        pngBytes: ByteArray?
    ): Boolean {
        return try {
            if (pngBytes != null && pngBytes.isNotEmpty()) {
                val dir = File(cacheDir, "receipts")
                if (!dir.exists()) {
                    dir.mkdirs()
                }
                val safeName = fileName.replace(Regex("[^A-Za-z0-9._-]"), "_")
                val outFile = File(dir, if (safeName.endsWith(".png")) safeName else "$safeName.png")
                outFile.writeBytes(pngBytes)

                val uri = FileProvider.getUriForFile(
                    this,
                    "${applicationContext.packageName}.fileprovider",
                    outFile
                )

                val sendIntent = Intent(Intent.ACTION_SEND).apply {
                    type = "image/png"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    if (text.isNotEmpty()) {
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    putExtra(Intent.EXTRA_SUBJECT, subject)
                    clipData = ClipData.newRawUri(subject, uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                val chooser = Intent.createChooser(sendIntent, "Bagikan Struk ke…")
                startActivity(chooser)
                true
            } else {
                val sendIntent = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_SUBJECT, subject)
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                val chooser = Intent.createChooser(sendIntent, "Bagikan Teks Struk ke…")
                startActivity(chooser)
                true
            }
        } catch (_: Throwable) {
            false
        }
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
        val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION)
        return fine == PackageManager.PERMISSION_GRANTED || coarse == PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == locationRequestCode) {
            val res = pendingLocationResult
            pendingLocationResult = null
            if (res != null) {
                if (hasLocationPermission()) {
                    fetchDeviceLocation(res)
                } else {
                    res.success(
                        mapOf(
                            "granted" to false,
                            "deviceInfo" to deviceInfoLabel()
                        )
                    )
                }
            }
        } else if (requestCode == bluetoothRequestCode) {
            val res = pendingBluetoothResult
            pendingBluetoothResult = null
            if (res != null) {
                if (hasBluetoothPermission()) {
                    res.success(readPairedDevicesPayload())
                } else {
                    res.success(
                        mapOf(
                            "supported" to true,
                            "enabled" to false,
                            "granted" to false,
                            "devices" to emptyList<Map<String, Any>>()
                        )
                    )
                }
            }
        } else if (requestCode == cameraPermRequestCode) {
            val res = pendingCameraResult
            pendingCameraResult = null
            if (res != null) {
                if (hasCameraPermission()) {
                    launchNativeCamera(res)
                } else {
                    res.success(
                        mapOf(
                            "success" to false,
                            "cancelled" to false,
                            "message" to "Izin kamera ditolak. Aktifkan izin kamera di pengaturan aplikasi."
                        )
                    )
                }
            }
        }
    }

    private fun hasCameraPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.CAMERA
        ) == PackageManager.PERMISSION_GRANTED
    }

    @Suppress("DEPRECATION")
    private fun launchNativeCamera(result: MethodChannel.Result) {
        try {
            val dir = File(cacheDir, "camera")
            if (!dir.exists()) dir.mkdirs()
            val photoFile = File(dir, "kn_${System.currentTimeMillis()}.jpg")
            val uri = FileProvider.getUriForFile(
                this,
                "${applicationContext.packageName}.fileprovider",
                photoFile
            )
            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                putExtra(MediaStore.EXTRA_OUTPUT, uri)
                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            pendingCameraResult = result
            pendingCameraFile = photoFile
            startActivityForResult(intent, cameraCaptureRequestCode)
        } catch (e: Throwable) {
            pendingCameraResult = null
            pendingCameraFile = null
            result.success(
                mapOf(
                    "success" to false,
                    "cancelled" to false,
                    "message" to "Gagal membuka kamera: ${e.message ?: "perangkat tidak mendukung"}"
                )
            )
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != cameraCaptureRequestCode) return

        val res = pendingCameraResult
        val file = pendingCameraFile
        pendingCameraResult = null
        pendingCameraFile = null
        if (res == null) return

        if (resultCode != Activity.RESULT_OK || file == null || !file.exists() || file.length() <= 0L) {
            try { file?.delete() } catch (_: Throwable) {}
            res.success(
                mapOf(
                    "success" to false,
                    "cancelled" to true,
                    "message" to "Pengambilan foto dibatalkan."
                )
            )
            return
        }

        ioExecutor.execute {
            try {
                // Decode + scale proporsional maksimal 1080px agar ringan & cepat diunggah
                val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(file.absolutePath, opts)
                val maxDim = 1080
                var sample = 1
                while ((opts.outWidth / sample) > maxDim * 2 || (opts.outHeight / sample) > maxDim * 2) {
                    sample *= 2
                }
                val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sample }
                val rawBmp = BitmapFactory.decodeFile(file.absolutePath, decodeOpts)
                    ?: throw IOException("File foto tidak terbaca.")

                val scaledBmp = if (rawBmp.width > maxDim || rawBmp.height > maxDim) {
                    val ratio = minOf(maxDim.toFloat() / rawBmp.width, maxDim.toFloat() / rawBmp.height)
                    val w = maxOf(1, (rawBmp.width * ratio).toInt())
                    val h = maxOf(1, (rawBmp.height * ratio).toInt())
                    Bitmap.createScaledBitmap(rawBmp, w, h, true).also {
                        if (it !== rawBmp) rawBmp.recycle()
                    }
                } else {
                    rawBmp
                }

                val baos = ByteArrayOutputStream()
                scaledBmp.compress(Bitmap.CompressFormat.JPEG, 76, baos)
                scaledBmp.recycle()
                val bytes = baos.toByteArray()
                val b64 = Base64.encodeToString(bytes, Base64.NO_WRAP)
                try { file.delete() } catch (_: Throwable) {}

                mainHandler.post {
                    res.success(
                        mapOf(
                            "success" to true,
                            "cancelled" to false,
                            "base64" to b64,
                            "byteLength" to bytes.size
                        )
                    )
                }
            } catch (e: Throwable) {
                try { file.delete() } catch (_: Throwable) {}
                mainHandler.post {
                    res.success(
                        mapOf(
                            "success" to false,
                            "cancelled" to false,
                            "message" to "Gagal memproses foto: ${e.message ?: "error"}"
                        )
                    )
                }
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun fetchDeviceLocation(result: MethodChannel.Result) {
        val lm = applicationContext.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (lm == null) {
            result.success(mapOf("granted" to true, "deviceInfo" to deviceInfoLabel()))
            return
        }

        val bestCached = getBestLastKnownLocation(lm)
        val nowMs = System.currentTimeMillis()
        if (bestCached != null && (nowMs - bestCached.time) in 0..45_000) {
            result.success(locationToMap(bestCached))
            return
        }

        var completed = false

        val listener = object : LocationListener {
            override fun onLocationChanged(loc: Location) {
                if (completed) return
                completed = true
                try {
                    lm.removeUpdates(this)
                } catch (_: Throwable) {}
                result.success(locationToMap(loc))
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }

        var requestedAny = false
        for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            try {
                if (lm.isProviderEnabled(provider)) {
                    lm.requestLocationUpdates(provider, 0L, 0f, listener, Looper.getMainLooper())
                    requestedAny = true
                }
            } catch (_: Throwable) {}
        }

        if (!requestedAny) {
            if (bestCached != null) {
                result.success(locationToMap(bestCached))
            } else {
                result.success(mapOf("granted" to true, "deviceInfo" to deviceInfoLabel()))
            }
            return
        }

        mainHandler.postDelayed({
            if (!completed) {
                completed = true
                try {
                    lm.removeUpdates(listener)
                } catch (_: Throwable) {}
                val fallback = getBestLastKnownLocation(lm) ?: bestCached
                if (fallback != null) {
                    result.success(locationToMap(fallback))
                } else {
                    result.success(mapOf("granted" to true, "deviceInfo" to deviceInfoLabel()))
                }
            }
        }, 4000L)
    }

    @SuppressLint("MissingPermission")
    private fun getBestLastKnownLocation(lm: LocationManager): Location? {
        var best: Location? = null
        val providers = try {
            lm.getProviders(true)
        } catch (_: Throwable) {
            listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)
        }

        for (p in providers) {
            val loc = try {
                lm.getLastKnownLocation(p)
            } catch (_: Throwable) {
                null
            } ?: continue

            if (best == null || loc.time > best.time || (loc.accuracy < best.accuracy && loc.time >= best.time - 60_000)) {
                best = loc
            }
        }
        return best
    }

    @Suppress("DEPRECATION")
    private fun isMockLocation(loc: Location): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            loc.isMock
        } else {
            loc.isFromMockProvider
        }
    }

    private fun locationToMap(loc: Location): Map<String, Any> {
        return mapOf(
            "granted" to true,
            "latitude" to loc.latitude,
            "longitude" to loc.longitude,
            "accuracy" to loc.accuracy.toDouble(),
            "isMock" to isMockLocation(loc),
            "deviceInfo" to deviceInfoLabel()
        )
    }

    private fun deviceInfoLabel(): String {
        val brand = Build.MANUFACTURER?.trim().orEmpty()
        val model = Build.MODEL?.trim().orEmpty()
        return "$brand $model (Android ${Build.VERSION.RELEASE})".trim()
    }

    override fun onDestroy() {
        ioExecutor.shutdownNow()
        super.onDestroy()
    }
}
