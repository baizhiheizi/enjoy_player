/// State models for the store IAP controller.
library;

enum StoreIapNoticeKind {
  subscriptionActivated,
  creditsGranted,
  verificationPending,
  restored,
  restoreEmpty,
  stripeConflict,
  error,
}

class StoreIapNotice {
  const StoreIapNotice({
    required this.id,
    required this.kind,
    this.creditsGranted,
    this.message,
  });

  final int id;
  final StoreIapNoticeKind kind;
  final int? creditsGranted;
  final String? message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StoreIapNotice &&
          other.id == id &&
          other.kind == kind &&
          other.creditsGranted == creditsGranted &&
          other.message == message;

  @override
  int get hashCode => Object.hash(id, kind, creditsGranted, message);
}

class StoreIapState {
  const StoreIapState({
    this.started = false,
    this.available = false,
    this.busy = false,
    this.notice,
  });

  final bool started;
  final bool available;
  final bool busy;
  final StoreIapNotice? notice;

  StoreIapState copyWith({
    bool? started,
    bool? available,
    bool? busy,
    StoreIapNotice? notice,
    bool clearNotice = false,
  }) {
    return StoreIapState(
      started: started ?? this.started,
      available: available ?? this.available,
      busy: busy ?? this.busy,
      notice: clearNotice ? null : (notice ?? this.notice),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StoreIapState &&
          other.started == started &&
          other.available == available &&
          other.busy == busy &&
          other.notice == notice;

  @override
  int get hashCode => Object.hash(started, available, busy, notice);
}
