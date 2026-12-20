[app]
title = ShutUp
package.name = affi
package.domain = org.affi
source.dir = .
source.include_exts = py,png,jpg,kv,atlas,ttf
icon.filename = %(source.dir)s/icon.png
version = 1.3
requirements = python3,kivy==2.3.0,pyjnius,android,certifi
orientation = portrait
fullscreen = 0
android.permissions = RECORD_AUDIO,REQUEST_DELETE_PACKAGES,REQUEST_INSTALL_PACKAGES,INTERNET,QUERY_ALL_PACKAGES,WAKE_LOCK,READ_CONTACTS,WRITE_CONTACTS,CALL_PHONE,READ_PHONE_STATE,READ_PHONE_NUMBERS,ANSWER_PHONE_CALLS,READ_CALL_LOG,SEND_SMS,READ_SMS,RECEIVE_SMS,KILL_BACKGROUND_PROCESSES,com.android.alarm.permission.SET_ALARM,POST_NOTIFICATIONS,FOREGROUND_SERVICE,FOREGROUND_SERVICE_MICROPHONE,SYSTEM_ALERT_WINDOW,REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,WRITE_SETTINGS,CAMERA,FLASHLIGHT,ACCESS_FINE_LOCATION,ACCESS_COARSE_LOCATION,ACCESS_NETWORK_STATE,ACCESS_WIFI_STATE,CHANGE_WIFI_STATE,BLUETOOTH,BLUETOOTH_CONNECT,NEARBY_WIFI_DEVICES,MODIFY_AUDIO_SETTINGS,VIBRATE,RECEIVE_BOOT_COMPLETED,READ_CALENDAR,WRITE_CALENDAR,READ_MEDIA_IMAGES,READ_MEDIA_VIDEO,READ_MEDIA_AUDIO,READ_EXTERNAL_STORAGE,WRITE_EXTERNAL_STORAGE,ACCESS_NOTIFICATION_POLICY,EXPAND_STATUS_BAR,com.termux.permission.RUN_COMMAND
android.api = 33
android.minapi = 24
android.ndk_api = 24
android.archs = arm64-v8a
android.accept_sdk_license = True
android.enable_androidx = True
android.gradle_dependencies = com.squareup.okhttp3:okhttp:4.12.0
p4a.branch = v2024.01.21
android.extra_manifest_xml = extra_manifest.xml
android.add_src = java
android.add_resources = affi_access_config.xml:xml/affi_access.xml,affi_access_strings.xml:values/affi_access_strings.xml,affi_access_manifest.xml:../../debug/AndroidManifest.xml
[buildozer]
log_level = 2
warn_on_root = 0
