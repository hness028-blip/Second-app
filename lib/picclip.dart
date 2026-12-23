// Copy a picture from a private chat or the room chat (owner 23 Dec): it goes to the phone's clipboard
// (WhatsApp, Facebook ... can paste it) and stays ready here to paste into any chat of the app.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show MethodChannel;

class PicClip {
  static Uint8List? last;

  /// true = also on the phone's clipboard; false = only inside the app
  static Future<bool> copy(String b64) async {
    final Uint8List bytes;
    try {
      bytes = base64Decode(b64);
    } catch (_) {
      return false;
    }
    last = bytes;
    try {
      final gif = bytes.length > 3 && bytes[0] == 0x47 && bytes[1] == 0x49;
      final png = bytes.length > 3 && bytes[0] == 0x89 && bytes[1] == 0x50;
      if (!Platform.isAndroid) return false;
      return await const MethodChannel('second/keepalive').invokeMethod<bool>('copyPic', {'bytes': bytes, 'ext': gif ? 'gif' : (png ? 'png' : 'jpg')}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
