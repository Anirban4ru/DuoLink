import 'package:clock/clock.dart';
import 'package:duolink/core/env.dart';
import 'package:duolink/core/logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final clockProvider = Provider<Clock>((ref) => const Clock());

final appLoggerProvider = Provider<AppLogger>(
  (ref) => AppLogger(clock: ref.watch(clockProvider)),
);

final appEnvProvider = Provider<AppEnv>((ref) => AppEnv.fromDefines());
