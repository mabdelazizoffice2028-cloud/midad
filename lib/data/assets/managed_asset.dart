/// Managed-asset model (BRD §26.1, §26.9, §29.6).
///
/// Three asset classes stay separate in the model, storage accounting,
/// deletion, backup, and gallery operations: bundled (read-only, shipped
/// with the app), user (imported/created by the user, copied into
/// app-private managed storage), and derived (thumbnails/crops/temp files,
/// always regenerable, never the only copy of user content).
///
/// Asset identity is the stable [ManagedAsset.id]; filenames and internal
/// paths are metadata only and are never used as identifiers (§29.6).
/// Binary content lives as managed files, never as base64 inside the main
/// preferences JSON (§12.3.1, §26.1).
library;

/// Which of the three BRD §26.1 asset classes an asset belongs to.
enum AssetClass { bundled, user, derived }

/// Coarse content kind, used for gallery filters and storage breakdowns
/// (BRD §26.4.1, §26.7.1).
enum AssetKind { image, pdf, epub, text, document, other }

/// Availability state shown to the user (BRD §29.6).
enum AssetAvailability {
  available,
  missing,
  corrupt,
  unsupported,
  pendingValidation,
  deleted,
}

/// Role of an asset inside one parent record. A book cover is a distinct
/// role from an ordinary attachment even when both share the same storage
/// service (BRD §26.3.3, §26.9).
enum AssetRole { cover, attachment, digitalBook, illustration, other }

extension AssetEnumNames<T extends Enum> on List<T> {
  T byNameOr(String? name, T fallback) =>
      firstWhere((e) => e.name == name, orElse: () => fallback);
}

/// One relationship between an underlying asset and a parent record
/// (BRD §26.9). Identity and each relationship are separate records:
/// removing one link never deletes the underlying asset or other links.
class AssetLink {
  /// Parent area, e.g. `book`, `writing`, `salon`, `library`.
  final String parentType;
  final String parentId;

  /// Human-readable parent title captured for gallery/search display
  /// (BRD §26.4.1–26.4.2); may be empty.
  final String parentTitle;
  final AssetRole role;
  final DateTime linkedAt;

  AssetLink({
    required this.parentType,
    required this.parentId,
    this.parentTitle = '',
    this.role = AssetRole.attachment,
    DateTime? linkedAt,
  }) : linkedAt = linkedAt ?? DateTime.now();

  bool sameTarget(AssetLink other) =>
      parentType == other.parentType &&
      parentId == other.parentId &&
      role == other.role;

  Map<String, dynamic> toJson() => {
    'parentType': parentType,
    'parentId': parentId,
    'parentTitle': parentTitle,
    'role': role.name,
    'linkedAt': linkedAt.toIso8601String(),
  };

  factory AssetLink.fromJson(Map<String, dynamic> json) => AssetLink(
    parentType: _str(json['parentType']),
    parentId: _str(json['parentId']),
    parentTitle: _str(json['parentTitle']),
    role: AssetRole.values.byNameOr(
      json['role'] as String?,
      AssetRole.attachment,
    ),
    linkedAt: _date(json['linkedAt']),
  );
}

/// A single managed asset record (BRD §26.1, §29.6).
class ManagedAsset {
  final String id;
  final AssetClass assetClass;
  final AssetKind kind;

  /// Detected MIME type (from signature validation, not extension alone).
  final String mimeType;

  /// Original filename as picked; preserved as metadata forever (§29.6).
  final String originalName;

  /// User-facing name; renaming it never renames the stored file or ID.
  String displayName;

  /// Optional user caption/description (§29.6).
  String caption;
  String description;

  /// Path relative to the managed-assets root, e.g. `files/<id>.jpg`.
  /// Generated internally to avoid traversal/collisions (§12.3.1); empty
  /// for bundled assets, which use [bundledId] instead.
  String relativePath;

  /// Stable bundled-library identifier for [AssetClass.bundled] assets
  /// (BRD §26.2); empty otherwise.
  final String bundledId;

  final int sizeBytes;

  /// Lowercase hex SHA-256 of the file bytes, computed streaming
  /// (BRD §29.3); empty when not yet computed (e.g. bundled assets).
  final String sha256;

  /// Import origin, e.g. `photoPicker`, `documentPicker`, `bundled`.
  final String source;

  final DateTime createdAt;
  DateTime modifiedAt;
  DateTime? deletedAt;
  AssetAvailability availability;

  /// Parent relationships; one underlying asset may link to several
  /// records only through explicit user action (BRD §26.9).
  final List<AssetLink> links;

  /// Non-destructive cover transform (crop frame, zoom, pan, rotation)
  /// as returned by the cover editor; the original stays intact (§26.3.2).
  Map<String, dynamic>? transform;

  ManagedAsset({
    required this.id,
    this.assetClass = AssetClass.user,
    required this.kind,
    required this.mimeType,
    required this.originalName,
    String? displayName,
    this.caption = '',
    this.description = '',
    this.relativePath = '',
    this.bundledId = '',
    required this.sizeBytes,
    this.sha256 = '',
    this.source = '',
    DateTime? createdAt,
    DateTime? modifiedAt,
    this.deletedAt,
    this.availability = AssetAvailability.available,
    List<AssetLink>? links,
    this.transform,
  }) : displayName = displayName ?? originalName,
       createdAt = createdAt ?? DateTime.now(),
       modifiedAt = modifiedAt ?? createdAt ?? DateTime.now(),
       links = links ?? <AssetLink>[];

  bool get isImage => kind == AssetKind.image;
  bool get isBundled => assetClass == AssetClass.bundled;
  bool get isDeleted =>
      deletedAt != null || availability == AssetAvailability.deleted;
  bool get isMissing => availability == AssetAvailability.missing;
  bool get isCover => links.any((l) => l.role == AssetRole.cover);

  /// Lowercase extension of the original filename, without the dot.
  String get extension {
    final dot = originalName.lastIndexOf('.');
    return dot < 0 ? '' : originalName.substring(dot + 1).toLowerCase();
  }

  /// Adds [link] unless an identical relationship already exists.
  /// Returns true when a new link was added.
  bool addLink(AssetLink link) {
    if (links.any((l) => l.sameTarget(link))) return false;
    links.add(link);
    modifiedAt = DateTime.now();
    return true;
  }

  /// Removes only the matching relationship; the underlying asset and its
  /// other relationships stay intact (BRD §26.4.3, §29.3).
  bool removeLink(String parentType, String parentId, {AssetRole? role}) {
    final before = links.length;
    links.removeWhere(
      (l) =>
          l.parentType == parentType &&
          l.parentId == parentId &&
          (role == null || l.role == role),
    );
    if (links.length != before) modifiedAt = DateTime.now();
    return links.length != before;
  }

  ManagedAsset copyWith({
    String? displayName,
    String? caption,
    String? description,
    String? relativePath,
    DateTime? modifiedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    AssetAvailability? availability,
    List<AssetLink>? links,
    Map<String, dynamic>? transform,
  }) => ManagedAsset(
    id: id,
    assetClass: assetClass,
    kind: kind,
    mimeType: mimeType,
    originalName: originalName,
    displayName: displayName ?? this.displayName,
    caption: caption ?? this.caption,
    description: description ?? this.description,
    relativePath: relativePath ?? this.relativePath,
    bundledId: bundledId,
    sizeBytes: sizeBytes,
    sha256: sha256,
    source: source,
    createdAt: createdAt,
    modifiedAt: modifiedAt ?? this.modifiedAt,
    deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    availability: availability ?? this.availability,
    links: links ?? List.of(this.links),
    transform: transform ?? this.transform,
  );

  /// Manifest/backup JSON (BRD §11.1, §29.6): ID, parent relationships,
  /// original filename, MIME type, byte size, relative storage path,
  /// checksum, and timestamps. Never an absolute device path.
  Map<String, dynamic> toJson() => {
    'id': id,
    'assetClass': assetClass.name,
    'kind': kind.name,
    'mimeType': mimeType,
    'originalName': originalName,
    'displayName': displayName,
    'caption': caption,
    'description': description,
    'relativePath': relativePath,
    'bundledId': bundledId,
    'sizeBytes': sizeBytes,
    'sha256': sha256,
    'source': source,
    'createdAt': createdAt.toIso8601String(),
    'modifiedAt': modifiedAt.toIso8601String(),
    'deletedAt': deletedAt?.toIso8601String(),
    'availability': availability.name,
    'links': links.map((l) => l.toJson()).toList(),
    if (transform != null) 'transform': transform,
  };

  factory ManagedAsset.fromJson(Map<String, dynamic> json) => ManagedAsset(
    id: _str(json['id']),
    assetClass: AssetClass.values.byNameOr(
      json['assetClass'] as String?,
      AssetClass.user,
    ),
    kind: AssetKind.values.byNameOr(json['kind'] as String?, AssetKind.other),
    mimeType: _str(json['mimeType']),
    originalName: _str(json['originalName']),
    displayName: _strOrNull(json['displayName']),
    caption: _str(json['caption']),
    description: _str(json['description']),
    relativePath: _str(json['relativePath']),
    bundledId: _str(json['bundledId']),
    sizeBytes: json['sizeBytes'] is num
        ? (json['sizeBytes'] as num).toInt()
        : 0,
    sha256: _str(json['sha256']),
    source: _str(json['source']),
    createdAt: _date(json['createdAt']),
    modifiedAt: _date(json['modifiedAt']),
    deletedAt: _date(json['deletedAt']),
    availability: AssetAvailability.values.byNameOr(
      json['availability'] as String?,
      AssetAvailability.available,
    ),
    links: (json['links'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => AssetLink.fromJson(m.cast<String, dynamic>()))
        .toList(),
    transform: json['transform'] is Map
        ? (json['transform'] as Map).cast<String, dynamic>()
        : null,
  );
}

String _str(Object? v) => v is String ? v : '';
String? _strOrNull(Object? v) => v is String && v.isNotEmpty ? v : null;
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Arabic byte-size label for attachment rows and storage screens.
String formatAssetBytes(int bytes) {
  if (bytes < 1024) return '$bytes بايت';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} كيلوبايت';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} ميجابايت';
  return '${(mb / 1024).toStringAsFixed(2)} جيجابايت';
}
