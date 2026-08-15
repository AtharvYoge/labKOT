package com.labkot.pos

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Classic Bluetooth SPP ESC/POS delivery.
 *
 * Uses the standard Serial Port Profile UUID for thermal printers.
 */
class BluetoothPrinterPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private var appContext: Context? = null
    private val openSockets = ConcurrentHashMap<String, BluetoothSocket>()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        for (address in openSockets.keys.toList()) {
            closeSocket(address)
        }
        appContext = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> result.success(adapter() != null)
            "ensurePermissions" -> result.success(hasBluetoothPermissions())
            "listDevices" -> {
                val includeScan = call.argument<Boolean>("includeUnbondedScan") ?: false
                val scanMs = call.argument<Int>("scanMs") ?: 4000
                try {
                    result.success(listDevices(includeScan, scanMs.toLong()))
                } catch (e: Exception) {
                    result.error("list_failed", e.message, null)
                }
            }
            "pair" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.error("invalid_args", "address required", null)
                    return
                }
                try {
                    result.success(pairDevice(address))
                } catch (e: Exception) {
                    result.error("pair_failed", e.message, null)
                }
            }
            "isBonded" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.error("invalid_args", "address required", null)
                    return
                }
                result.success(isBonded(address))
            }
            "open" -> {
                val address = call.argument<String>("address")
                val timeoutMs = call.argument<Int>("timeoutMs") ?: 8000
                if (address.isNullOrBlank()) {
                    result.error("invalid_args", "address required", null)
                    return
                }
                try {
                    openSocket(address, timeoutMs.toLong())
                    result.success(null)
                } catch (e: Exception) {
                    result.error("open_failed", e.message, null)
                }
            }
            "write" -> {
                val address = call.argument<String>("address")
                val bytes = call.argument<ByteArray>("bytes")
                if (address.isNullOrBlank() || bytes == null) {
                    result.error("invalid_args", "address and bytes required", null)
                    return
                }
                try {
                    result.success(writeSocket(address, bytes))
                } catch (e: Exception) {
                    result.error("write_failed", e.message, null)
                }
            }
            "close" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.error("invalid_args", "address required", null)
                    return
                }
                closeSocket(address)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun adapter(): BluetoothAdapter? {
        val context = appContext ?: return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val manager =
                context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
            manager?.adapter
        } else {
            @Suppress("DEPRECATION")
            BluetoothAdapter.getDefaultAdapter()
        }
    }

    private fun hasBluetoothPermissions(): Boolean {
        val context = appContext ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val connect = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.BLUETOOTH_CONNECT,
            ) == PackageManager.PERMISSION_GRANTED
            val scan = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.BLUETOOTH_SCAN,
            ) == PackageManager.PERMISSION_GRANTED
            connect && scan
        } else {
            true
        }
    }

    private fun listDevices(
        includeUnbondedScan: Boolean,
        scanMs: Long,
    ): List<Map<String, Any?>> {
        if (!hasBluetoothPermissions()) return emptyList()
        val adapter = adapter() ?: return emptyList()
        val byAddress = LinkedHashMap<String, Map<String, Any?>>()

        val bonded = adapter.bondedDevices ?: emptySet()
        for (device in bonded) {
            val address = device.address ?: continue
            byAddress[normalize(address)] = deviceMap(device, bonded = true)
        }

        if (includeUnbondedScan && adapter.isEnabled) {
            val latch = CountDownLatch(1)
            val receiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    when (intent?.action) {
                        BluetoothDevice.ACTION_FOUND -> {
                            val device: BluetoothDevice? =
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                    intent.getParcelableExtra(
                                        BluetoothDevice.EXTRA_DEVICE,
                                        BluetoothDevice::class.java,
                                    )
                                } else {
                                    @Suppress("DEPRECATION")
                                    intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
                                }
                            if (device?.address != null) {
                                val key = normalize(device.address)
                                if (!byAddress.containsKey(key)) {
                                    byAddress[key] = deviceMap(device, bonded = false)
                                }
                            }
                        }
                        BluetoothAdapter.ACTION_DISCOVERY_FINISHED -> latch.countDown()
                    }
                }
            }
            val filter = IntentFilter().apply {
                addAction(BluetoothDevice.ACTION_FOUND)
                addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
            }
            val context = appContext!!
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                context.registerReceiver(receiver, filter)
            }
            try {
                adapter.cancelDiscovery()
                adapter.startDiscovery()
                latch.await(scanMs, TimeUnit.MILLISECONDS)
                adapter.cancelDiscovery()
            } finally {
                try {
                    context.unregisterReceiver(receiver)
                } catch (_: Exception) {
                }
            }
        }

        return byAddress.values.toList()
    }

    private fun pairDevice(address: String): Boolean {
        if (!hasBluetoothPermissions()) return false
        val adapter = adapter() ?: return false
        val device = adapter.getRemoteDevice(normalize(address))
        if (device.bondState == BluetoothDevice.BOND_BONDED) return true
        return device.createBond()
    }

    private fun isBonded(address: String): Boolean {
        if (!hasBluetoothPermissions()) return false
        val adapter = adapter() ?: return false
        val device = adapter.getRemoteDevice(normalize(address))
        return device.bondState == BluetoothDevice.BOND_BONDED
    }

    private fun openSocket(address: String, timeoutMs: Long) {
        if (!hasBluetoothPermissions()) {
            throw IllegalStateException("Bluetooth permission denied")
        }
        val key = normalize(address)
        if (openSockets.containsKey(key)) return
        val adapter = adapter()
            ?: throw IllegalStateException("Bluetooth adapter unavailable")
        adapter.cancelDiscovery()
        val device = adapter.getRemoteDevice(key)
        if (device.bondState != BluetoothDevice.BOND_BONDED) {
            if (!device.createBond()) {
                throw IllegalStateException("Bluetooth pairing failed for $key")
            }
            // Bonding is asynchronous; brief wait for bond state.
            val deadline = System.currentTimeMillis() + timeoutMs
            while (device.bondState != BluetoothDevice.BOND_BONDED &&
                System.currentTimeMillis() < deadline
            ) {
                Thread.sleep(100)
            }
            if (device.bondState != BluetoothDevice.BOND_BONDED) {
                throw IllegalStateException("Bluetooth bond timeout for $key")
            }
        }

        val socket = try {
            device.createRfcommSocketToServiceRecord(SPP_UUID)
        } catch (e: IOException) {
            throw IllegalStateException("Unable to create RFCOMM socket: ${e.message}")
        }

        val connected = booleanArrayOf(false)
        val error = arrayOfNulls<Exception>(1)
        val latch = CountDownLatch(1)
        Thread {
            try {
                socket.connect()
                connected[0] = true
            } catch (e: Exception) {
                error[0] = e
                try {
                    socket.close()
                } catch (_: Exception) {
                }
            } finally {
                latch.countDown()
            }
        }.start()

        val finished = latch.await(timeoutMs, TimeUnit.MILLISECONDS)
        if (!finished) {
            try {
                socket.close()
            } catch (_: Exception) {
            }
            throw IllegalStateException("Bluetooth connect timed out for $key")
        }
        if (!connected[0]) {
            throw IllegalStateException(
                "Bluetooth connect failed for $key: ${error[0]?.message}",
            )
        }
        openSockets[key] = socket
    }

    private fun writeSocket(address: String, bytes: ByteArray): Int {
        val key = normalize(address)
        val socket = openSockets[key]
            ?: throw IllegalStateException("Bluetooth socket not open for $key")
        return try {
            val out = socket.outputStream
            out.write(bytes)
            out.flush()
            bytes.size
        } catch (e: IOException) {
            closeSocket(key)
            throw IllegalStateException("Bluetooth write failed: ${e.message}")
        }
    }

    private fun closeSocket(address: String) {
        val key = normalize(address)
        val socket = openSockets.remove(key) ?: return
        try {
            socket.close()
        } catch (_: Exception) {
        }
    }

    private fun deviceMap(device: BluetoothDevice, bonded: Boolean): Map<String, Any?> {
        val name = try {
            device.name
        } catch (_: SecurityException) {
            null
        }
        return mapOf(
            "address" to device.address,
            "displayName" to (name?.takeIf { it.isNotBlank() } ?: device.address),
            "bonded" to bonded,
        )
    }

    private fun normalize(address: String): String = address.trim().uppercase()

    companion object {
        const val CHANNEL = "labkot/bt_printer"
        private val SPP_UUID: UUID =
            UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }
}
