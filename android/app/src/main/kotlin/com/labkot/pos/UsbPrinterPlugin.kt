package com.labkot.pos

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.os.Build
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentHashMap

/**
 * USB host ESC/POS delivery via UsbManager bulk OUT.
 *
 * Prefers USB Printer Class (0x07); falls back to any bulk-OUT endpoint.
 */
class UsbPrinterPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private var appContext: Context? = null
    private var usbManager: UsbManager? = null

    private val openConnections = ConcurrentHashMap<String, OpenSession>()
    private var permissionResult: MethodChannel.Result? = null
    private var permissionDeviceId: String? = null

    private data class OpenSession(
        val device: UsbDevice,
        val connection: UsbDeviceConnection,
        val usbInterface: UsbInterface,
        val endpoint: UsbEndpoint,
    )

    private val permissionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != ACTION_USB_PERMISSION) return
            val device: UsbDevice? =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(UsbManager.EXTRA_DEVICE, UsbDevice::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(UsbManager.EXTRA_DEVICE)
                }
            val granted =
                intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
            val result = permissionResult
            permissionResult = null
            val expectedId = permissionDeviceId
            permissionDeviceId = null
            if (result == null) return
            if (device == null || deviceId(device) != expectedId) {
                result.success(false)
                return
            }
            result.success(granted)
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        usbManager =
            binding.applicationContext.getSystemService(Context.USB_SERVICE) as UsbManager
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)

        val filter = IntentFilter(ACTION_USB_PERMISSION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            binding.applicationContext.registerReceiver(
                permissionReceiver,
                filter,
                Context.RECEIVER_NOT_EXPORTED,
            )
        } else {
            binding.applicationContext.registerReceiver(permissionReceiver, filter)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        try {
            binding.applicationContext.unregisterReceiver(permissionReceiver)
        } catch (_: Exception) {
        }
        for (id in openConnections.keys.toList()) {
            closeDevice(id)
        }
        appContext = null
        usbManager = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> result.success(usbManager != null)
            "listDevices" -> result.success(listDevices())
            "requestPermission" -> {
                val deviceId = call.argument<String>("deviceId")
                if (deviceId.isNullOrEmpty()) {
                    result.error("invalid_args", "deviceId required", null)
                    return
                }
                requestPermission(deviceId, result)
            }
            "open" -> {
                val deviceId = call.argument<String>("deviceId")
                if (deviceId.isNullOrEmpty()) {
                    result.error("invalid_args", "deviceId required", null)
                    return
                }
                try {
                    openDevice(deviceId)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("open_failed", e.message, null)
                }
            }
            "write" -> {
                val deviceId = call.argument<String>("deviceId")
                val bytes = call.argument<ByteArray>("bytes")
                if (deviceId.isNullOrEmpty() || bytes == null) {
                    result.error("invalid_args", "deviceId and bytes required", null)
                    return
                }
                try {
                    result.success(writeDevice(deviceId, bytes))
                } catch (e: Exception) {
                    result.error("write_failed", e.message, null)
                }
            }
            "close" -> {
                val deviceId = call.argument<String>("deviceId")
                if (deviceId.isNullOrEmpty()) {
                    result.error("invalid_args", "deviceId required", null)
                    return
                }
                closeDevice(deviceId)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun listDevices(): List<Map<String, Any?>> {
        val manager = usbManager ?: return emptyList()
        return manager.deviceList.values.map { device ->
            mapOf(
                "deviceId" to deviceId(device),
                "displayName" to displayName(device),
                "vendorId" to device.vendorId,
                "productId" to device.productId,
                "hasPermission" to manager.hasPermission(device),
            )
        }
    }

    private fun requestPermission(deviceId: String, result: MethodChannel.Result) {
        val manager = usbManager
        val context = appContext
        if (manager == null || context == null) {
            result.success(false)
            return
        }
        val device = findDevice(deviceId)
        if (device == null) {
            result.success(false)
            return
        }
        if (manager.hasPermission(device)) {
            result.success(true)
            return
        }
        permissionResult?.success(false)
        permissionResult = result
        permissionDeviceId = deviceId
        val flags =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_MUTABLE
            } else {
                0
            }
        val intent = PendingIntent.getBroadcast(
            context,
            0,
            Intent(ACTION_USB_PERMISSION).setPackage(context.packageName),
            flags,
        )
        manager.requestPermission(device, intent)
    }

    private fun openDevice(deviceId: String) {
        if (openConnections.containsKey(deviceId)) return
        val manager = usbManager
            ?: throw IllegalStateException("USB manager unavailable")
        val device = findDevice(deviceId)
            ?: throw IllegalStateException("USB device not found: $deviceId")
        if (!manager.hasPermission(device)) {
            throw IllegalStateException("USB permission not granted for $deviceId")
        }
        val connection = manager.openDevice(device)
            ?: throw IllegalStateException("Unable to open USB device $deviceId")
        val ifaceAndEndpoint = findBulkOut(device)
            ?: run {
                connection.close()
                throw IllegalStateException(
                    "No bulk OUT endpoint on USB device $deviceId",
                )
            }
        val (usbInterface, endpoint) = ifaceAndEndpoint
        if (!connection.claimInterface(usbInterface, true)) {
            connection.close()
            throw IllegalStateException("Unable to claim USB interface for $deviceId")
        }
        openConnections[deviceId] = OpenSession(device, connection, usbInterface, endpoint)
    }

    private fun writeDevice(deviceId: String, bytes: ByteArray): Int {
        val session = openConnections[deviceId]
            ?: throw IllegalStateException("USB device not open: $deviceId")
        var offset = 0
        var writtenTotal = 0
        val chunkSize = session.endpoint.maxPacketSize.coerceAtLeast(64).coerceAtMost(16384)
        while (offset < bytes.size) {
            val length = minOf(chunkSize, bytes.size - offset)
            val chunk = bytes.copyOfRange(offset, offset + length)
            val transferred = session.connection.bulkTransfer(
                session.endpoint,
                chunk,
                chunk.size,
                TIMEOUT_MS,
            )
            if (transferred < 0) {
                throw IllegalStateException(
                    "USB bulkTransfer failed at offset $offset (code $transferred)",
                )
            }
            writtenTotal += transferred
            offset += length
        }
        return writtenTotal
    }

    private fun closeDevice(deviceId: String) {
        val session = openConnections.remove(deviceId) ?: return
        try {
            session.connection.releaseInterface(session.usbInterface)
        } catch (_: Exception) {
        }
        try {
            session.connection.close()
        } catch (_: Exception) {
        }
    }

    private fun findDevice(deviceId: String): UsbDevice? {
        val manager = usbManager ?: return null
        return manager.deviceList.values.firstOrNull { deviceId(it) == deviceId }
    }

    private fun findBulkOut(device: UsbDevice): Pair<UsbInterface, UsbEndpoint>? {
        // Prefer USB Printer Class (0x07).
        for (i in 0 until device.interfaceCount) {
            val iface = device.getInterface(i)
            if (iface.interfaceClass != UsbConstants.USB_CLASS_PRINTER) continue
            val endpoint = bulkOutEndpoint(iface) ?: continue
            return iface to endpoint
        }
        // Fallback: any bulk OUT (CDC / vendor-specific thermal printers).
        for (i in 0 until device.interfaceCount) {
            val iface = device.getInterface(i)
            val endpoint = bulkOutEndpoint(iface) ?: continue
            return iface to endpoint
        }
        return null
    }

    private fun bulkOutEndpoint(iface: UsbInterface): UsbEndpoint? {
        for (e in 0 until iface.endpointCount) {
            val endpoint = iface.getEndpoint(e)
            if (endpoint.type == UsbConstants.USB_ENDPOINT_XFER_BULK &&
                endpoint.direction == UsbConstants.USB_DIR_OUT
            ) {
                return endpoint
            }
        }
        return null
    }

    private fun deviceId(device: UsbDevice): String {
        return "usb-${device.vendorId.toString(16)}-${device.productId.toString(16)}-${device.deviceName}"
    }

    private fun displayName(device: UsbDevice): String {
        val product = device.productName?.takeIf { it.isNotBlank() }
        if (product != null) return product
        return "USB ${device.vendorId.toString(16)}:${device.productId.toString(16)}"
    }

    companion object {
        const val CHANNEL = "labkot/usb_printer"
        private const val ACTION_USB_PERMISSION = "com.labkot.USB_PERMISSION"
        private const val TIMEOUT_MS = 5000
    }
}
