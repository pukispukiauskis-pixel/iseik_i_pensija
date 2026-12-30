/// Neon character color styles selectable on the profile setup screen.
enum AvatarStyle {
  cyan,
  emerald,
  violet,
  amber;

  /// Lithuanian display name shown in the setup UI.
  String get displayNameLt {
    switch (this) {
      case AvatarStyle.cyan:
        return 'Žydra (Cyan)';
      case AvatarStyle.emerald:
        return 'Smaragdinė (Emerald)';
      case AvatarStyle.violet:
        return 'Violetinė (Violet)';
      case AvatarStyle.amber:
        return 'Gintarinė (Amber)';
    }
  }

  /// Hex color value for procedural rendering and UI accents.
  int get colorHex {
    switch (this) {
      case AvatarStyle.cyan:
        return 0xFF22D3EE;
      case AvatarStyle.emerald:
        return 0xFF10B981;
      case AvatarStyle.violet:
        return 0xFFA855F7;
      case AvatarStyle.amber:
        return 0xFFF59E0B;
    }
  }

  String toJson() => name;

  static AvatarStyle fromJson(String? value) {
    return AvatarStyle.values.firstWhere(
      (style) => style.name == value,
      orElse: () => AvatarStyle.cyan,
    );
  }
}

/// Custom financial and visual profile created at the start of a new game.
class PlayerProfile {
  const PlayerProfile({
    this.playerName = 'Žaidėjas',
    this.monthlySalary = 1500.0,
    this.monthlyExpenses = 1000.0,
    this.startingCash = 5000.0,
    this.avatarStyle = AvatarStyle.cyan,
  });

  final String playerName;

  /// Monthly net salary in EUR (quarterly salary = monthlySalary * 3).
  final double monthlySalary;

  /// Monthly essential living expenses in EUR (quarterly expenses = monthlyExpenses * 3).
  final double monthlyExpenses;

  /// Starting cash savings in EUR.
  final double startingCash;

  /// Selected neon avatar color style.
  final AvatarStyle avatarStyle;

  /// Quarterly employment income derived from [monthlySalary].
  double get quarterlySalary => monthlySalary * 3.0;

  /// Quarterly essential expenses derived from [monthlyExpenses].
  double get quarterlyExpenses => monthlyExpenses * 3.0;

  PlayerProfile copyWith({
    String? playerName,
    double? monthlySalary,
    double? monthlyExpenses,
    double? startingCash,
    AvatarStyle? avatarStyle,
  }) {
    return PlayerProfile(
      playerName: playerName ?? this.playerName,
      monthlySalary: monthlySalary ?? this.monthlySalary,
      monthlyExpenses: monthlyExpenses ?? this.monthlyExpenses,
      startingCash: startingCash ?? this.startingCash,
      avatarStyle: avatarStyle ?? this.avatarStyle,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'playerName': playerName,
      'monthlySalary': monthlySalary,
      'monthlyExpenses': monthlyExpenses,
      'startingCash': startingCash,
      'avatarStyle': avatarStyle.toJson(),
    };
  }

  factory PlayerProfile.fromJson(Map<String, dynamic> json) {
    return PlayerProfile(
      playerName: (json['playerName'] as String?)?.trim().isNotEmpty == true
          ? (json['playerName'] as String).trim()
          : 'Žaidėjas',
      monthlySalary: (json['monthlySalary'] as num?)?.toDouble() ?? 1500.0,
      monthlyExpenses: (json['monthlyExpenses'] as num?)?.toDouble() ?? 1000.0,
      startingCash: (json['startingCash'] as num?)?.toDouble() ?? 5000.0,
      avatarStyle: AvatarStyle.fromJson(json['avatarStyle'] as String?),
    );
  }
}
