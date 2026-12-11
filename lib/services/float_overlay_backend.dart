import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/overlay_payload.dart';

/// Abstraction over `flutter_overlay_window` and native app launcher intents.
abstract class FloatOverlayBackend {
  Future<bool> isOverlayPermissionGranted();
  Future<bool> requestOverlayPermission();
  Future<bool> isOverlayActive();
  Stream<bool> get onOverlayClosed;

  Future<void> startOverlay({
    required OverlayPayload payload,
    required double devicePixelRatio,
  });
  Future<void> sharePayload(OverlayPayload payload);
  Future<void> closeOverlay();

  Future<List<QuickFloatApp>> getInstalledQuickApps();
  Future<bool> launchQuickApp(QuickFloatApp app);
}

/// Production implementation backed by `flutter_overlay_window` and `MainActivity`.
class PlatformFloatOverlayBackend implements FloatOverlayBackend {
  static const MethodChannel _channel =
      MethodChannel('com.promptly.promptly/float');

  static const int defaultWidthDp = 320;
  static const int defaultHeightDp = 250;

  @override
  Stream<bool> get onOverlayClosed => FlutterOverlayWindow.overlayListener
      .where((msg) => msg is Map && msg['event'] == 'closed')
      .map((_) => true);

  @override
  Future<bool> isOverlayPermissionGranted() =>
      FlutterOverlayWindow.isPermissionGranted();

  @override
  Future<bool> requestOverlayPermission() async {
    final granted = await FlutterOverlayWindow.requestPermission();
    return granted ?? await isOverlayPermissionGranted();
  }

  @override
  Future<bool> isOverlayActive() => FlutterOverlayWindow.isActive();

  @override
  Future<void> startOverlay({
    required OverlayPayload payload,
    required double devicePixelRatio,
  }) async {
    try {
      await Permission.notification.request();
    } catch (_) {}

    final widthPx = (defaultWidthDp * devicePixelRatio).round();
    final heightPx = (defaultHeightDp * devicePixelRatio).round();

    await FlutterOverlayWindow.showOverlay(
      width: widthPx,
      height: heightPx,
      alignment: OverlayAlignment.topCenter,
      flag: OverlayFlag.defaultFlag,
      enableDrag: true,
      dismissConfig: const OverlayDismissConfig(
        backgroundColor: Color(0xCC2A221E),
        activeBackgroundColor: Color(0xFFE05D5D),
        iconColor: Colors.white,
        bottomMargin: 44,
      ),
      overlayTitle: 'Promptly is floating',
      overlayContent: 'Teleprompter overlay is active',
      visibility: NotificationVisibility.visibilityPublic,
    );

    // Wait briefly for the overlay FlutterEngine to finish spinning up before sharing data.
    for (var i = 0; i < 12; i++) {
      if (await FlutterOverlayWindow.isActive()) break;
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }

    await FlutterOverlayWindow.shareData(payload.toMap());
    try {
      await _channel.invokeMethod<bool>('attachOverlayStopNotification');
    } catch (_) {}
  }

  @override
  Future<void> sharePayload(OverlayPayload payload) async {
    if (await FlutterOverlayWindow.isActive()) {
      await FlutterOverlayWindow.shareData(payload.toMap());
    }
  }

  @override
  Future<void> closeOverlay() async {
    try {
      await FlutterOverlayWindow.closeOverlay();
    } catch (_) {}
    try {
      await _channel.invokeMethod<bool>('forceStopOverlay');
    } catch (_) {}
  }

  @override
  Future<List<QuickFloatApp>> getInstalledQuickApps() async {
    final nonCameraPackages = QuickFloatApp.candidates
        .where((app) => !app.isCamera)
        .map((app) => app.packageName)
        .toList();

    bool cameraAvailable = true;
    List<String> installedPackages = const [];

    try {
      cameraAvailable =
          await _channel.invokeMethod<bool>('isCameraAvailable') ?? true;
    } catch (_) {
      cameraAvailable = true;
    }

    try {
      final result = await _channel.invokeListMethod<String>(
        'getInstalledApps',
        {'packages': nonCameraPackages},
      );
      installedPackages = result ?? const [];
    } catch (_) {
      installedPackages = const [];
    }

    final installedSet = installedPackages.toSet();
    return QuickFloatApp.candidates.where((app) {
      if (app.isCamera) return cameraAvailable;
      return installedSet.contains(app.packageName);
    }).toList();
  }

  @override
  Future<bool> launchQuickApp(QuickFloatApp app) async {
    try {
      final launched = await _channel.invokeMethod<bool>(
        'launchApp',
        {
          'packageName': app.packageName,
          'isCamera': app.isCamera,
        },
      );
      return launched ?? false;
    } catch (_) {
      return false;
    }
  }
}
