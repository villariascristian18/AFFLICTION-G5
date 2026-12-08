enum UserRole {
  learner('Learner', 'Search, translate and learn words'),
  contributor('Contributor', 'Add words, spellings and recordings'),
  reviewer('Reviewer', 'Verify entries. Subanen speaker'),
  admin('Admin', 'Manage users, consent, & language data');

  final String displayName;
  final String description;
  const UserRole(this.displayName, this.description);
}

class UserProfile {
  String id;
  String name;
  String email;
  UserRole role;
  int savedCount;
  int entriesCount;
  int verifiedCount;
  bool reviewNotifications;
  bool autoplayPronunciation;
  bool requestedReviewer;

  UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.savedCount = 11,
    this.entriesCount = 4,
    this.verifiedCount = 3,
    this.reviewNotifications = true,
    this.autoplayPronunciation = false,
    this.requestedReviewer = false,
  });

  String get initial => (name.trim().isNotEmpty ? name.trim()[0] : 'U').toUpperCase();

  UserProfile copyWith({
    String? id,
    String? name,
    String? email,
    UserRole? role,
    int? savedCount,
    int? entriesCount,
    int? verifiedCount,
    bool? reviewNotifications,
    bool? autoplayPronunciation,
    bool? requestedReviewer,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      savedCount: savedCount ?? this.savedCount,
      entriesCount: entriesCount ?? this.entriesCount,
      verifiedCount: verifiedCount ?? this.verifiedCount,
      reviewNotifications: reviewNotifications ?? this.reviewNotifications,
      autoplayPronunciation: autoplayPronunciation ?? this.autoplayPronunciation,
      requestedReviewer: requestedReviewer ?? this.requestedReviewer,
    );
  }
}

