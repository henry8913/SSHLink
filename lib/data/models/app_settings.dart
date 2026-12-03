import 'imported_font.dart';
import 'json_utils.dart';

enum AppThemeMode {
  system,
  light,
  dark;

  static AppThemeMode parse(String? value) {
    return AppThemeMode.values.firstWhere((e) => e.name == value, orElse: () => AppThemeMode.system);
  }

  String get label => switch (this) {
        AppThemeMode.system => 'System',
        AppThemeMode.light => 'Light',
        AppThemeMode.dark => 'Dark',
      };
}

enum CursorStyle {
  block,
  underline,
  bar;

  static CursorStyle parse(String? value) {
    return CursorStyle.values.firstWhere((e) => e.name == value, orElse: () => CursorStyle.block);
  }

  String get label => switch (this) {
        CursorStyle.block => 'Block',
        CursorStyle.underline => 'Underline',
        CursorStyle.bar => 'Bar',
      };
}

const defaultKeyBarKeys = <String>[
  'esc',
  'tab',
  'ctrl',
  'alt',
  'shift',
  'meta',
  'ctrl-c',
  'enter',
  'up',
  'left',
  'down',
  'right',
  'home',
  'end',
  'pgup',
  'pgdn',
  'slash',
  'dash',
  'pipe',
  'tilde',
];

class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.accentName = 'Ink',
    this.terminalPaletteId = 'graphite',
    this.terminalFontId = 'jetbrains',
    this.customTerminalColors = const {},
    this.importedFonts = const [],
    this.terminalFontSize = 13,
    this.terminalLineHeight = 1.18,
    this.cursorStyle = CursorStyle.block,
    this.hapticsEnabled = true,
    this.showKeyBar = true,
    this.keyBarKeys = defaultKeyBarKeys,
    this.confirmOnClose = true,
    this.autoReconnect = true,
    this.keepScreenOn = true,
    this.historyEnabled = true,
    this.historyLimit = 500,
    this.detectPublicIp = true,
    this.onboardingComplete = false,
    this.defaultUsername = '',
    this.defaultPort = 22,
    this.lastVersion = '',
    this.hasSeenWelcome = false,
    this.commandLibraryVersion = 0,
    this.aiEnabled = false,
    this.aiProvider = 'openai',
    this.aiBaseUrl = 'https://api.openai.com/v1',
    this.aiModel = 'gpt-4o-mini',
    this.aiConsentAccepted = false,
    this.aiQuickBar = true,
    this.proActive = false,
    this.proPlan = '',
    this.appLockEnabled = false,
    this.appLockTimeoutSeconds = 0,
    this.sessionNotifications = false,
    this.persistWithTmux = true,
    this.resumeSessions = true,
    this.commandSuggestions = true,
    this.sessionPersistenceVersion = 0,
    this.notificationsDefaultVersion = 0,
  });

  final AppThemeMode themeMode;
  final String accentName;
  final String terminalPaletteId;
  final String terminalFontId;
  final Map<String, int> customTerminalColors;
  final List<ImportedFont> importedFonts;
  final double terminalFontSize;
  final double terminalLineHeight;
  final CursorStyle cursorStyle;
  final bool hapticsEnabled;
  final bool showKeyBar;
  final List<String> keyBarKeys;
  final bool confirmOnClose;
  final bool autoReconnect;
  final bool keepScreenOn;
  final bool historyEnabled;
  final int historyLimit;
  final bool detectPublicIp;
  final bool onboardingComplete;
  final String defaultUsername;
  final int defaultPort;
  final String lastVersion;
  final bool hasSeenWelcome;
  final int commandLibraryVersion;
  final bool aiEnabled;
  final String aiProvider;
  final String aiBaseUrl;
  final String aiModel;
  final bool aiConsentAccepted;
  final bool aiQuickBar;
  final bool proActive;
  final String proPlan;
  final bool appLockEnabled;
  final int appLockTimeoutSeconds;
  final bool sessionNotifications;
  final bool persistWithTmux;
  final bool resumeSessions;
  final bool commandSuggestions;
  final int sessionPersistenceVersion;
  final int notificationsDefaultVersion;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    String? accentName,
    String? terminalPaletteId,
    String? terminalFontId,
    Map<String, int>? customTerminalColors,
    List<ImportedFont>? importedFonts,
    double? terminalFontSize,
    double? terminalLineHeight,
    CursorStyle? cursorStyle,
    bool? hapticsEnabled,
    bool? showKeyBar,
    List<String>? keyBarKeys,
    bool? confirmOnClose,
    bool? autoReconnect,
    bool? keepScreenOn,
    bool? historyEnabled,
    int? historyLimit,
    bool? detectPublicIp,
    bool? onboardingComplete,
    String? defaultUsername,
    int? defaultPort,
    String? lastVersion,
    bool? hasSeenWelcome,
    int? commandLibraryVersion,
    bool? aiEnabled,
    String? aiProvider,
    String? aiBaseUrl,
    String? aiModel,
    bool? aiConsentAccepted,
    bool? aiQuickBar,
    bool? proActive,
    String? proPlan,
    bool? appLockEnabled,
    int? appLockTimeoutSeconds,
    bool? sessionNotifications,
    bool? persistWithTmux,
    bool? resumeSessions,
    bool? commandSuggestions,
    int? sessionPersistenceVersion,
    int? notificationsDefaultVersion,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      accentName: accentName ?? this.accentName,
      terminalPaletteId: terminalPaletteId ?? this.terminalPaletteId,
      terminalFontId: terminalFontId ?? this.terminalFontId,
      customTerminalColors: customTerminalColors ?? this.customTerminalColors,
      importedFonts: importedFonts ?? this.importedFonts,
      terminalFontSize: terminalFontSize ?? this.terminalFontSize,
      terminalLineHeight: terminalLineHeight ?? this.terminalLineHeight,
      cursorStyle: cursorStyle ?? this.cursorStyle,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      showKeyBar: showKeyBar ?? this.showKeyBar,
      keyBarKeys: keyBarKeys ?? this.keyBarKeys,
      confirmOnClose: confirmOnClose ?? this.confirmOnClose,
      autoReconnect: autoReconnect ?? this.autoReconnect,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      historyEnabled: historyEnabled ?? this.historyEnabled,
      historyLimit: historyLimit ?? this.historyLimit,
      detectPublicIp: detectPublicIp ?? this.detectPublicIp,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      defaultUsername: defaultUsername ?? this.defaultUsername,
      defaultPort: defaultPort ?? this.defaultPort,
      lastVersion: lastVersion ?? this.lastVersion,
      hasSeenWelcome: hasSeenWelcome ?? this.hasSeenWelcome,
      commandLibraryVersion: commandLibraryVersion ?? this.commandLibraryVersion,
      aiEnabled: aiEnabled ?? this.aiEnabled,
      aiProvider: aiProvider ?? this.aiProvider,
      aiBaseUrl: aiBaseUrl ?? this.aiBaseUrl,
      aiModel: aiModel ?? this.aiModel,
      aiConsentAccepted: aiConsentAccepted ?? this.aiConsentAccepted,
      aiQuickBar: aiQuickBar ?? this.aiQuickBar,
      proActive: proActive ?? this.proActive,
      proPlan: proPlan ?? this.proPlan,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      appLockTimeoutSeconds: appLockTimeoutSeconds ?? this.appLockTimeoutSeconds,
      sessionNotifications: sessionNotifications ?? this.sessionNotifications,
      persistWithTmux: persistWithTmux ?? this.persistWithTmux,
      resumeSessions: resumeSessions ?? this.resumeSessions,
      commandSuggestions: commandSuggestions ?? this.commandSuggestions,
      sessionPersistenceVersion: sessionPersistenceVersion ?? this.sessionPersistenceVersion,
      notificationsDefaultVersion: notificationsDefaultVersion ?? this.notificationsDefaultVersion,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'accentName': accentName,
        'terminalPaletteId': terminalPaletteId,
        'terminalFontId': terminalFontId,
        'customTerminalColors': customTerminalColors,
        'importedFonts': importedFonts.map((font) => font.toJson()).toList(),
        'terminalFontSize': terminalFontSize,
        'terminalLineHeight': terminalLineHeight,
        'cursorStyle': cursorStyle.name,
        'hapticsEnabled': hapticsEnabled,
        'showKeyBar': showKeyBar,
        'keyBarKeys': keyBarKeys,
        'confirmOnClose': confirmOnClose,
        'autoReconnect': autoReconnect,
        'keepScreenOn': keepScreenOn,
        'historyEnabled': historyEnabled,
        'historyLimit': historyLimit,
        'detectPublicIp': detectPublicIp,
        'onboardingComplete': onboardingComplete,
        'defaultUsername': defaultUsername,
        'defaultPort': defaultPort,
        'lastVersion': lastVersion,
        'hasSeenWelcome': hasSeenWelcome,
        'commandLibraryVersion': commandLibraryVersion,
        'aiEnabled': aiEnabled,
        'aiProvider': aiProvider,
        'aiBaseUrl': aiBaseUrl,
        'aiModel': aiModel,
        'aiConsentAccepted': aiConsentAccepted,
        'aiQuickBar': aiQuickBar,
        'proActive': proActive,
        'proPlan': proPlan,
        'appLockEnabled': appLockEnabled,
        'appLockTimeoutSeconds': appLockTimeoutSeconds,
        'sessionNotifications': sessionNotifications,
        'persistWithTmux': persistWithTmux,
        'resumeSessions': resumeSessions,
        'commandSuggestions': commandSuggestions,
        'sessionPersistenceVersion': sessionPersistenceVersion,
        'notificationsDefaultVersion': notificationsDefaultVersion,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    var keys = asStringList(json['keyBarKeys']).toList();
    if (keys.isEmpty) {
      keys = List<String>.from(defaultKeyBarKeys);
    } else {
      void ensureAfter(String key, String after) {
        if (keys.contains(key)) return;
        final index = keys.indexOf(after);
        keys.insert(index >= 0 ? index + 1 : keys.length, key);
      }

      ensureAfter('shift', 'alt');
      ensureAfter('meta', 'shift');
      void insertAfter(String key, String after) {
        keys.remove(key);
        final index = keys.indexOf(after);
        keys.insert(index >= 0 ? index + 1 : keys.length, key);
      }

      insertAfter('ctrl-c', 'meta');
      insertAfter('enter', 'ctrl-c');
    }
    return AppSettings(
      themeMode: AppThemeMode.parse(json['themeMode'] as String?),
      accentName: asString(json['accentName'], 'Ink'),
      terminalPaletteId: asString(json['terminalPaletteId'], 'graphite'),
      terminalFontId: asString(json['terminalFontId'], 'jetbrains'),
      customTerminalColors: {
        if (json['customTerminalColors'] is Map)
          for (final entry in (json['customTerminalColors'] as Map).entries)
            if (entry.value is int) '${entry.key}': entry.value as int,
      },
      importedFonts: (json['importedFonts'] as List?)
              ?.map(ImportedFont.fromJson)
              .whereType<ImportedFont>()
              .toList() ??
          const [],
      terminalFontSize: asDouble(json['terminalFontSize'], 13),
      terminalLineHeight: asDouble(json['terminalLineHeight'], 1.18),
      cursorStyle: CursorStyle.parse(json['cursorStyle'] as String?),
      hapticsEnabled: asBool(json['hapticsEnabled'], true),
      showKeyBar: asBool(json['showKeyBar'], true),
      keyBarKeys: keys,
      confirmOnClose: asBool(json['confirmOnClose'], true),
      autoReconnect: asBool(json['autoReconnect'], true),
      keepScreenOn: asBool(json['keepScreenOn'], true),
      historyEnabled: asBool(json['historyEnabled'], true),
      historyLimit: asInt(json['historyLimit'], 500),
      detectPublicIp: asBool(json['detectPublicIp'], true),
      onboardingComplete: asBool(json['onboardingComplete']),
      defaultUsername: asString(json['defaultUsername']),
      defaultPort: asInt(json['defaultPort'], 22),
      lastVersion: asString(json['lastVersion']),
      hasSeenWelcome: asBool(json['hasSeenWelcome']),
      commandLibraryVersion: asInt(json['commandLibraryVersion']),
      aiEnabled: asBool(json['aiEnabled']),
      aiProvider: asString(json['aiProvider'], 'openai'),
      aiBaseUrl: asString(json['aiBaseUrl'], 'https://api.openai.com/v1'),
      aiModel: asString(json['aiModel'], 'gpt-4o-mini'),
      aiConsentAccepted: asBool(json['aiConsentAccepted']),
      aiQuickBar: asBool(json['aiQuickBar'], true),
      proActive: asBool(json['proActive']),
      proPlan: asString(json['proPlan']),
      appLockEnabled: asBool(json['appLockEnabled']),
      appLockTimeoutSeconds: asInt(json['appLockTimeoutSeconds']),
      sessionNotifications: asBool(json['sessionNotifications']),
      persistWithTmux: asBool(json['persistWithTmux'], true),
      resumeSessions: asBool(json['resumeSessions'], true),
      commandSuggestions: asBool(json['commandSuggestions'], true),
      sessionPersistenceVersion: asInt(json['sessionPersistenceVersion']),
      notificationsDefaultVersion: asInt(json['notificationsDefaultVersion']),
    );
  }
}
