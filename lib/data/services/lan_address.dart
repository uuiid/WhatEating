import 'dart:io';

import 'package:network_info_plus/network_info_plus.dart';

Future<String?> detectLanAddress() async {
  try {
    final wifi = await NetworkInfo().getWifiIP();
    if (wifi != null && wifi.isNotEmpty && !wifi.startsWith('127.')) {
      return wifi;
    }
  } catch (_) {}

  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    for (final interface in interfaces) {
      for (final address in interface.addresses) {
        if (!address.isLoopback) return address.address;
      }
    }
  } catch (_) {}

  return null;
}
