package com.aftab.affi

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.telephony.SmsManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat

object AffiFixes {

    private const val SMS_REQUEST_CODE = 101

    fun requestSmsPermissions(activity: Activity) {
        val needed = arrayOf(
            Manifest.permission.READ_SMS,
            Manifest.permission.SEND_SMS
        ).filter {
            ContextCompat.checkSelfPermission(activity, it) != PackageManager.PERMISSION_GRANTED
        }
        if (needed.isNotEmpty()) {
            ActivityCompat.requestPermissions(activity, needed.toTypedArray(), SMS_REQUEST_CODE)
        }
    }

    fun hasSmsPermissions(context: Context): Boolean {
        val read = ContextCompat.checkSelfPermission(
            context, Manifest.permission.READ_SMS
        ) == PackageManager.PERMISSION_GRANTED
        val send = ContextCompat.checkSelfPermission(
            context, Manifest.permission.SEND_SMS
        ) == PackageManager.PERMISSION_GRANTED
        return read && send
    }

    fun readLatestSms(context: Context, count: Int = 5): List<Pair<String, String>> {
        val result = mutableListOf<Pair<String, String>>()
        if (!hasSmsPermissions(context)) return result
        val cursor = context.contentResolver.query(
            Uri.parse("content://sms/inbox"),
            arrayOf("address", "body"),
            null, null,
            "date DESC"
        )
        cursor?.use {
            val addrIdx = it.getColumnIndex("address")
            val bodyIdx = it.getColumnIndex("body")
            while (it.moveToNext() && result.size < count) {
                result.add(it.getString(addrIdx) to it.getString(bodyIdx))
            }
        }
        return result
    }

    fun sendSms(context: Context, phoneNumber: String, message: String): Boolean {
        if (!hasSmsPermissions(context)) return false
        return try {
            val smsManager = if (android.os.Build.VERSION.SDK_INT >= 31) {
                context.getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION") SmsManager.getDefault()
            }
            val parts = smsManager.divideMessage(message)
            smsManager.sendMultipartTextMessage(phoneNumber, null, parts, null, null)
            true
        } catch (e: Exception) {
            false
        }
    }

    fun getAppList(context: Context): List<Pair<String, String>> {
        val pm = context.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(intent, 0)
            .map {
                val name = it.loadLabel(pm).toString()
                val pkg = it.activityInfo.packageName
                name to pkg
            }
            .distinctBy { it.second }
            .sortedBy { it.first.lowercase() }
    }

    fun openAppByName(context: Context, appName: String): Boolean {
        val match = getAppList(context).firstOrNull {
            it.first.contains(appName, ignoreCase = true)
        } ?: return false
        val launch = context.packageManager.getLaunchIntentForPackage(match.second)
            ?: return false
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(launch)
        return true
    }
}
