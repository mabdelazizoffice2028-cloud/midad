part of 'entities.dart';

class MidadPreferences {
  String theme; // light | dark | system (sepia migrates to light)
  String accent;
  double generalTextSize;
  double readingTextSize;
  double writingTextSize;
  bool libraryGrid;
  bool sounds;
  bool haptics;
  bool reducedMotion;
  bool autosaveIndicator;
  bool onboardingDone;
  bool lockEnabled;
  String pinHash; // salted PBKDF2 hash, never the PIN itself
  String pinSalt;
  int autoLockMinutes; // 0 = immediate
  bool notificationsEnabled;
  bool notifReading;
  bool notifWriting;
  bool notifQuote;
  bool notifData;
  bool notifPaused;
  bool notifPrivateContent;
  int notifHour;
  int notifMinute;
  List<int> notifDays; // 1=Mon..7=Sun
  int dailyGoalMinutes;
  int yearlyGoalBooks;
  String nextPlan;
  DateTime? nextPlanDate;
  String? planBookId;
  int planPageTarget;
  MidadPreferences({
    this.theme = 'light',
    this.accent = 'calmBlue',
    this.generalTextSize = 16,
    this.readingTextSize = 18,
    this.writingTextSize = 18,
    this.libraryGrid = true,
    this.sounds = true,
    this.haptics = true,
    this.reducedMotion = false,
    this.autosaveIndicator = true,
    this.onboardingDone = false,
    this.lockEnabled = false,
    this.pinHash = '',
    this.pinSalt = '',
    this.autoLockMinutes = 0,
    this.notificationsEnabled = false,
    this.notifReading = false,
    this.notifWriting = false,
    this.notifQuote = false,
    this.notifData = false,
    this.notifPaused = false,
    this.notifPrivateContent = false,
    this.notifHour = 20,
    this.notifMinute = 0,
    List<int>? notifDays,
    this.dailyGoalMinutes = 20,
    this.yearlyGoalBooks = 12,
    this.nextPlan = '',
    this.nextPlanDate,
    this.planBookId,
    this.planPageTarget = 0,
  }) : notifDays = notifDays ?? [1, 2, 3, 4, 5, 6, 7];

  // Legacy accessor used by older code paths.
  double get fontScale => generalTextSize / 16;

  Map<String, dynamic> toJson() => {
    'theme': theme,
    'accent': accent,
    'generalTextSize': generalTextSize,
    'readingTextSize': readingTextSize,
    'writingTextSize': writingTextSize,
    'libraryGrid': libraryGrid,
    'sounds': sounds,
    'haptics': haptics,
    'reducedMotion': reducedMotion,
    'autosaveIndicator': autosaveIndicator,
    'onboardingDone': onboardingDone,
    'lockEnabled': lockEnabled,
    'pinHash': pinHash,
    'pinSalt': pinSalt,
    'autoLockMinutes': autoLockMinutes,
    'notificationsEnabled': notificationsEnabled,
    'notifReading': notifReading,
    'notifWriting': notifWriting,
    'notifQuote': notifQuote,
    'notifData': notifData,
    'notifPaused': notifPaused,
    'notifPrivateContent': notifPrivateContent,
    'notifHour': notifHour,
    'notifMinute': notifMinute,
    'notifDays': notifDays,
    'dailyGoalMinutes': dailyGoalMinutes,
    'yearlyGoalBooks': yearlyGoalBooks,
    'nextPlan': nextPlan,
    'nextPlanDate': nextPlanDate?.toIso8601String(),
    'planBookId': planBookId,
    'planPageTarget': planPageTarget,
  };

  factory MidadPreferences.fromJson(Map<String, dynamic> j) {
    var theme = _str(j['theme']);
    if (theme == 'sepia' || theme.isEmpty) theme = 'light'; // BRD §18.1.1
    final legacyScale = _double(j['fontScale']);
    double size(Object? v, double dflt, double lo, double hi) {
      final d = _double(v);
      return d == 0 ? dflt : d.clamp(lo, hi).toDouble();
    }

    return MidadPreferences(
      theme: theme,
      accent: _str(j['accent']).isEmpty ? 'calmBlue' : _str(j['accent']),
      generalTextSize: j['generalTextSize'] == null && legacyScale > 0
          ? (16 * legacyScale).clamp(13, 22).toDouble()
          : size(j['generalTextSize'], 16, 13, 22),
      readingTextSize: size(j['readingTextSize'], 18, 16, 28),
      writingTextSize: size(j['writingTextSize'], 18, 16, 28),
      libraryGrid: j['libraryGrid'] != false,
      sounds: j['sounds'] != false,
      haptics: j['haptics'] != false,
      reducedMotion: j['reducedMotion'] == true,
      autosaveIndicator: j['autosaveIndicator'] != false,
      onboardingDone: j['onboardingDone'] == true,
      lockEnabled: j['lockEnabled'] == true,
      pinHash: _str(j['pinHash']),
      pinSalt: _str(j['pinSalt']),
      autoLockMinutes: _int(j['autoLockMinutes']),
      notificationsEnabled: j['notificationsEnabled'] == true,
      notifReading: j['notifReading'] == true,
      notifWriting: j['notifWriting'] == true,
      notifQuote: j['notifQuote'] == true,
      notifData: j['notifData'] == true,
      notifPaused: j['notifPaused'] == true,
      notifPrivateContent: j['notifPrivateContent'] == true,
      notifHour: j['notifHour'] is num ? _int(j['notifHour']) : 20,
      notifMinute: _int(j['notifMinute']),
      notifDays: j['notifDays'] is List
          ? (j['notifDays'] as List)
                .whereType<num>()
                .map((e) => e.toInt())
                .toList()
          : null,
      dailyGoalMinutes: _int(j['dailyGoalMinutes']) <= 0
          ? 20
          : _int(j['dailyGoalMinutes']),
      yearlyGoalBooks: _int(j['yearlyGoalBooks']) <= 0
          ? 12
          : _int(j['yearlyGoalBooks']),
      nextPlan: _str(j['nextPlan']),
      nextPlanDate: _dateOrNull(j['nextPlanDate']),
      planBookId: j['planBookId'] as String?,
      planPageTarget: _int(j['planPageTarget']),
    );
  }
}
