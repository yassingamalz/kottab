import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/utils/app_logger.dart';

/// Global error capture and the friendly in-place error widget.
/// [install] must be called exactly once, before `runApp`.
class ErrorHandler {
  ErrorHandler._();

  static bool _installed = false;

  static void install() {
    if (_installed) return;
    _installed = true;

    FlutterError.onError = (details) {
      AppLogger.e('Flutter error', error: details.exception, stackTrace: details.stack);
      if (kDebugMode) FlutterError.dumpErrorToConsole(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      AppLogger.e('Uncaught error', error: error, stackTrace: stack);
      return true;
    };
    ErrorWidget.builder = (details) => _FriendlyErrorWidget(details: details);
  }
}

class _FriendlyErrorWidget extends StatelessWidget {
  final FlutterErrorDetails details;
  const _FriendlyErrorWidget({required this.details});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(AppIcons.circleAlert, color: Colors.redAccent, size: 40),
              const SizedBox(height: 8),
              const Text('حدث خطأ غير متوقع في هذا الجزء', textAlign: TextAlign.center),
              if (kDebugMode) ...[
                const SizedBox(height: 8),
                Text(
                  details.exceptionAsString(),
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
