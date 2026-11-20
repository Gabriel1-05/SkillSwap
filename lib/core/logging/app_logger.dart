import 'dart:developer' as developer;

/// Runtime logs for diagnosing the app without writing user data to the log.
///
/// Pass stable event names only. Error messages, emails, tokens, IDs, and form
/// values are intentionally omitted; only the error type and stack are logged.
abstract final class AppLogger {
  static const _name = 'skillswap';
  static final _safeEventName = RegExp(r'^[a-z][a-z0-9_.-]{1,79}$');

  static void info(String event) => _write(event, level: 800);

  static void warning(
    String event, {
    Object? error,
    StackTrace? stackTrace,
  }) =>
      _write(event, level: 900, error: error, stackTrace: stackTrace);

  static void error(
    String event, {
    Object? error,
    StackTrace? stackTrace,
  }) =>
      _write(event, level: 1000, error: error, stackTrace: stackTrace);

  static void _write(
    String event, {
    required int level,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final safeEvent = _safeEventName.hasMatch(event) ? event : 'invalid_event';
    final errorType = error == null ? '' : ' errorType=${error.runtimeType}';
    developer.log(
      '$safeEvent$errorType',
      name: _name,
      level: level,
      stackTrace: stackTrace,
    );
  }
}
