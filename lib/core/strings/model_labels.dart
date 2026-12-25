import '../../domain/enums/enums.dart';
import 'app_strings.dart';

/// Presentation labels for domain enums (PRD Phase 1). Exact Arabic copy
/// remains in [AppStrings]; models no longer import presentation strings.
extension OwnershipLabel on OwnershipStatus {
  String get label => switch (this) {
    OwnershipStatus.owned => AppStrings.statusOwned,
    OwnershipStatus.wishlist => AppStrings.statusWishlist,
    OwnershipStatus.borrowed => AppStrings.ownershipBorrowed,
    OwnershipStatus.other => AppStrings.ownershipOther,
  };
}

extension ReadingLabel on ReadingStatus {
  String get label => switch (this) {
    ReadingStatus.notStarted => AppStrings.readingNotStarted,
    ReadingStatus.reading => AppStrings.readingNow,
    ReadingStatus.finished => AppStrings.readingFinished,
  };
}

extension WritingKindLabel on WritingKind {
  String get label =>
      this == WritingKind.entry ? AppStrings.kindEntry : AppStrings.kindSpark;
}
