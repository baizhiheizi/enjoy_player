/// Immutable value object for the active echo / shadow-reading region.
library;

class EchoState {
  const EchoState({
    required this.active,
    required this.startLineIndex,
    required this.endLineIndex,
    required this.startTimeSeconds,
    required this.endTimeSeconds,
  });

  final bool active;
  final int startLineIndex;
  final int endLineIndex;
  final double startTimeSeconds;
  final double endTimeSeconds;

  static const inactive = EchoState(
    active: false,
    startLineIndex: -1,
    endLineIndex: -1,
    startTimeSeconds: -1,
    endTimeSeconds: -1,
  );

  EchoState copyWith({
    bool? active,
    int? startLineIndex,
    int? endLineIndex,
    double? startTimeSeconds,
    double? endTimeSeconds,
  }) {
    return EchoState(
      active: active ?? this.active,
      startLineIndex: startLineIndex ?? this.startLineIndex,
      endLineIndex: endLineIndex ?? this.endLineIndex,
      startTimeSeconds: startTimeSeconds ?? this.startTimeSeconds,
      endTimeSeconds: endTimeSeconds ?? this.endTimeSeconds,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EchoState &&
          other.active == active &&
          other.startLineIndex == startLineIndex &&
          other.endLineIndex == endLineIndex &&
          other.startTimeSeconds == startTimeSeconds &&
          other.endTimeSeconds == endTimeSeconds;

  @override
  int get hashCode => Object.hash(
    active,
    startLineIndex,
    endLineIndex,
    startTimeSeconds,
    endTimeSeconds,
  );
}
