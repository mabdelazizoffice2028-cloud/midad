/// Domain enums (strict separation): no presentation or data imports.
enum OwnershipStatus { owned, wishlist, borrowed, other }

enum ReadingStatus { notStarted, reading, finished }

enum WritingKind { entry, spark }

enum AssetFailureCode {
  fileTooLarge,
  fileTooLargeUnknownSize,
  unreadable,
  validation,
  missingManagedFile,
  checksumMismatch,
  metadataSaveFailed,
}

enum AssetRejectionCode {
  unsupportedExtension,
  emptyFile,
  unknownSignature,
  signatureMismatch,
  imageRequired,
}

extension OwnershipStatusName on OwnershipStatus {
  static OwnershipStatus fromName(String? n) => OwnershipStatus.values
      .firstWhere((e) => e.name == n, orElse: () => OwnershipStatus.owned);
}

extension ReadingStatusName on ReadingStatus {
  static ReadingStatus fromName(String? n) => ReadingStatus.values.firstWhere(
    (e) => e.name == n,
    orElse: () => ReadingStatus.notStarted,
  );
}
