/// A user-defined collection of questions inside one [QuestionBank].
///
/// Study groups are organizational only: the questions stay owned by the bank
/// and their learning history is shared with every group they belong to.
class StudyGroup {
  const StudyGroup({
    this.id,
    required this.bankId,
    required this.name,
    this.description = '',
    this.color,
    this.icon,
    this.position = 0,
    this.sessionCount = 0,
    this.lastStudiedAt,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int bankId;
  final String name;
  final String description;

  /// Optional ARGB colour chosen from the app palette.
  final int? color;

  /// Optional icon key, resolved by the UI to a Material icon.
  final String? icon;

  /// Ordering within the bank.
  final int position;

  /// How many study sessions have been started for this group.
  final int sessionCount;

  final DateTime? lastStudiedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  StudyGroup copyWith({
    int? id,
    int? bankId,
    String? name,
    String? description,
    int? color,
    String? icon,
    bool clearColor = false,
    bool clearIcon = false,
    int? position,
    int? sessionCount,
    DateTime? lastStudiedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StudyGroup(
      id: id ?? this.id,
      bankId: bankId ?? this.bankId,
      name: name ?? this.name,
      description: description ?? this.description,
      color: clearColor ? null : (color ?? this.color),
      icon: clearIcon ? null : (icon ?? this.icon),
      position: position ?? this.position,
      sessionCount: sessionCount ?? this.sessionCount,
      lastStudiedAt: lastStudiedAt ?? this.lastStudiedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
