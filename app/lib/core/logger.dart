import 'dart:collection';
import 'dart:convert';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

enum LogLevel { debug, info, warn, error }

@immutable
final class LogEntry {
  const LogEntry({
    required this.timestampUtc,
    required this.level,
    required this.component,
    required this.event,
    this.fields = const <String, Object?>{},
    this.errorType,
  });

  final DateTime timestampUtc;
  final LogLevel level;
  final String component;
  final String event;
  final Map<String, Object?> fields;
  final String? errorType;

  Map<String, Object?> toJson() => <String, Object?>{
    'ts': timestampUtc.toUtc().toIso8601String(),
    'level': level.name,
    'component': component,
    'event': event,
    if (errorType != null) 'errorType': errorType,
    if (fields.isNotEmpty) 'fields': fields,
  };
}

/// Sanitizes log payloads so message bodies, tokens, SDP, ICE, and secrets never enter sinks.
abstract final class LogSanitizer {
  static const Set<String> _forbiddenKeys = <String>{
    'body',
    'message',
    'text',
    'reply_preview',
    'token',
    'access_token',
    'refresh_token',
    'fcm_token',
    'authorization',
    'apikey',
    'api_key',
    'password',
    'invite_code',
    'recovery_code',
    'secret',
    'credential',
    'sdp',
    'candidate',
    'ice',
    'private_key',
    'cookie',
  };

  static final RegExp _jwtPattern = RegExp(
    r'eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]*',
  );
  static final RegExp _sdpPattern = RegExp(
    r'(^|\s)(v=0|a=ice-|a=fingerprint:|m=(audio|video)|candidate:)',
  );
  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9._-]+',
    caseSensitive: false,
  );

  static Map<String, Object?> sanitizeFields(Map<String, Object?> raw) {
    if (raw.isEmpty) return const <String, Object?>{};
    final out = <String, Object?>{};
    for (final entry in raw.entries) {
      final keyLower = entry.key.toLowerCase();
      if (_forbiddenKeys.any(keyLower.contains)) {
        out[entry.key] = '[REDACTED]';
        continue;
      }
      out[entry.key] = sanitizeValue(entry.value);
    }
    return Map<String, Object?>.unmodifiable(out);
  }

  static Object? sanitizeValue(Object? value) {
    if (value == null || value is num || value is bool) return value;
    if (value is Enum) return value.name;
    final str = value.toString();
    if (_jwtPattern.hasMatch(str) ||
        _sdpPattern.hasMatch(str) ||
        _bearerPattern.hasMatch(str)) {
      return '[REDACTED]';
    }
    if (str.length > 160) {
      return '${str.substring(0, 157)}...';
    }
    return str;
  }
}

/// Bounded, fail-safe structured logger keeping an in-memory ring buffer for diagnostics.
final class AppLogger {
  AppLogger({
    Clock? clock,
    this.maxEntries = 200,
    bool? enableConsoleInDebug,
  }) : _clock = clock ?? const Clock(),
       _enableConsole = enableConsoleInDebug ?? kDebugMode;

  final Clock _clock;
  final int maxEntries;
  final bool _enableConsole;
  final ListQueue<LogEntry> _entries = ListQueue<LogEntry>();

  List<LogEntry> get recentEntries => List<LogEntry>.unmodifiable(_entries);

  void debug(
    String component,
    String event, [
    Map<String, Object?> fields = const {},
  ]) {
    if (!kDebugMode) {
      // Never construct or buffer debug events in release.
      return;
    }
    _record(LogLevel.debug, component, event, fields);
  }

  void info(
    String component,
    String event, [
    Map<String, Object?> fields = const {},
  ]) => _record(LogLevel.info, component, event, fields);

  void warn(
    String component,
    String event, [
    Map<String, Object?> fields = const {},
  ]) => _record(LogLevel.warn, component, event, fields);

  void error(
    String component,
    String event,
    Object error, [
    StackTrace? stackTrace,
    Map<String, Object?> fields = const {},
  ]) {
    _record(
      LogLevel.error,
      component,
      event,
      fields,
      errorType: error.runtimeType.toString(),
    );
  }

  String exportSanitizedJson() => const JsonEncoder.withIndent(
    '  ',
  ).convert(_entries.map((e) => e.toJson()).toList());

  void clear() => _entries.clear();

  void _record(
    LogLevel level,
    String component,
    String event,
    Map<String, Object?> fields, {
    String? errorType,
  }) {
    try {
      final sanitized = LogSanitizer.sanitizeFields(fields);
      final entry = LogEntry(
        timestampUtc: _clock.now().toUtc(),
        level: level,
        component: component,
        event: event,
        fields: sanitized,
        errorType: errorType,
      );
      if (_entries.length >= maxEntries) {
        _entries.removeFirst();
      }
      _entries.addLast(entry);
      if (_enableConsole) {
        debugPrint(
          '[DuoLink][${level.name}][$component] $event ${sanitized.isEmpty ? '' : sanitized}',
        );
      }
    } on Object {
      // Fail-safe sink: logging failure must never disrupt app behavior
    }
  }
}
