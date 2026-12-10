import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/float_overlay_backend.dart';

/// Provides the platform overlay and quick-app-launcher backend.
final floatOverlayBackendProvider = Provider<FloatOverlayBackend>(
  (ref) => PlatformFloatOverlayBackend(),
);
