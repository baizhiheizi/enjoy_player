/// State models for the store IAP controller.
library;

enum StoreIapNoticeKind {
  subscriptionActivated,
  creditsGranted,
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
}
