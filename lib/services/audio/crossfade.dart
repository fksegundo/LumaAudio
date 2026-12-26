import 'dart:math' as math;

/// Equal-power mix. Keep at least half of each short track outside the overlap.
({double outgoing, double incoming}) crossfadeGains(double progress) {
  final angle = progress.clamp(0.0, 1.0) * math.pi / 2;
  return (outgoing: math.cos(angle), incoming: math.sin(angle));
}

int overlapMs(int seconds, Duration outgoing, Duration? incoming) {
  final requested = math.min(seconds * 1000, outgoing.inMilliseconds ~/ 2);
  return incoming == null
      ? requested
      : math.min(requested, incoming.inMilliseconds ~/ 2);
}
