import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/env.dart';
import '../data/update_checker.dart';
import '../domain/app_update.dart';

/// Versión más nueva que la instalada, o null. Solo Android: en iOS las
/// actualizaciones llegan por TestFlight / App Store.
final availableUpdateProvider = FutureProvider<AppUpdate?>((ref) async {
  if (!Platform.isAndroid || Env.updateManifestUrl.isEmpty) return null;
  final info = await PackageInfo.fromPlatform();
  final installed = int.tryParse(info.buildNumber) ?? 0;
  final latest = await fetchLatestUpdate(Env.updateManifestUrl);
  if (latest == null || !latest.isNewerThan(installed)) return null;
  return latest;
});

/// El usuario descartó el aviso en esta sesión.
class UpdateDismissed extends Notifier<bool> {
  @override
  bool build() => false;

  void dismiss() => state = true;
}

final updateDismissedProvider =
    NotifierProvider<UpdateDismissed, bool>(UpdateDismissed.new);
