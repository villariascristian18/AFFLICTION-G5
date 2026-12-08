enum EntryStatus { verified, pending, rejected }

enum EntryType { word, phrase, aiSuggestion }

class LexiconEntry {
  final String id;
  String subanen;
  String phonetic;
  String filipino;
  String english;
  String partOfSpeech;
  String meaning;
  String exampleSubanen;
  String exampleFilipino;
  String exampleEnglish;
  String culturalNote;
  String dialect;
  String related;
  bool isVerified;
  bool isAiSuggestion;
  bool isCorrectionSuggestion;
  String? sourceCollection;
  String? correctionTargetId;
  String? correctionTargetCollection;
  String? originalFilipino;
  String? originalEnglish;
  bool hasAudio;
  bool consentGiven;
  DateTime? consentRecordedAt;
  int audioDurationSeconds;
  String? audioId;
  String? ownerUid;
  String category;
  String submittedBy;
  DateTime submittedAt;
  EntryStatus status;
  String? reviewerNotes;
  bool isSaved;
  bool isReported;

  LexiconEntry({
    required this.id,
    required this.subanen,
    required this.phonetic,
    required this.filipino,
    required this.english,
    this.partOfSpeech = 'Noun',
    this.meaning = '',
    this.exampleSubanen = '',
    this.exampleFilipino = '',
    this.exampleEnglish = '',
    this.culturalNote = '',
    this.dialect = '',
    this.related = '',
    this.isVerified = true,
    this.isAiSuggestion = false,
    this.isCorrectionSuggestion = false,
    this.sourceCollection,
    this.correctionTargetId,
    this.correctionTargetCollection,
    this.originalFilipino,
    this.originalEnglish,
    this.hasAudio = true,
    this.consentGiven = false,
    this.consentRecordedAt,
    this.audioDurationSeconds = 2,
    this.audioId,
    this.ownerUid,
    this.category = 'General',
    this.submittedBy = 'Elder Bae / Contributor',
    DateTime? submittedAt,
    this.status = EntryStatus.verified,
    this.reviewerNotes,
    this.isSaved = false,
    this.isReported = false,
  }) : submittedAt = submittedAt ?? DateTime.now();

  String get typeLabel {
    if (isCorrectionSuggestion) return 'Correction';
    if (isAiSuggestion) return 'AI Suggestion';
    if (partOfSpeech.toLowerCase().contains('phrase') ||
        subanen.contains(' ')) {
      return 'Phrase';
    }
    return 'Word';
  }

  String get timeAgo {
    final diff = DateTime.now().difference(submittedAt);
    if (diff.inDays > 0) return '${diff.inDays}d';
    if (diff.inHours > 0) return '${diff.inHours}h';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m';
    return 'just now';
  }

  LexiconEntry copyWith({
    String? id,
    String? subanen,
    String? phonetic,
    String? filipino,
    String? english,
    String? partOfSpeech,
    String? meaning,
    String? exampleSubanen,
    String? exampleFilipino,
    String? exampleEnglish,
    String? culturalNote,
    String? dialect,
    String? related,
    bool? isVerified,
    bool? isAiSuggestion,
    bool? isCorrectionSuggestion,
    String? sourceCollection,
    String? correctionTargetId,
    String? correctionTargetCollection,
    String? originalFilipino,
    String? originalEnglish,
    bool? hasAudio,
    bool? consentGiven,
    DateTime? consentRecordedAt,
    int? audioDurationSeconds,
    String? audioId,
    String? ownerUid,
    String? category,
    String? submittedBy,
    DateTime? submittedAt,
    EntryStatus? status,
    String? reviewerNotes,
    bool? isSaved,
    bool? isReported,
  }) {
    return LexiconEntry(
      id: id ?? this.id,
      subanen: subanen ?? this.subanen,
      phonetic: phonetic ?? this.phonetic,
      filipino: filipino ?? this.filipino,
      english: english ?? this.english,
      partOfSpeech: partOfSpeech ?? this.partOfSpeech,
      meaning: meaning ?? this.meaning,
      exampleSubanen: exampleSubanen ?? this.exampleSubanen,
      exampleFilipino: exampleFilipino ?? this.exampleFilipino,
      exampleEnglish: exampleEnglish ?? this.exampleEnglish,
      culturalNote: culturalNote ?? this.culturalNote,
      dialect: dialect ?? this.dialect,
      related: related ?? this.related,
      isVerified: isVerified ?? this.isVerified,
      isAiSuggestion: isAiSuggestion ?? this.isAiSuggestion,
      isCorrectionSuggestion:
          isCorrectionSuggestion ?? this.isCorrectionSuggestion,
      sourceCollection: sourceCollection ?? this.sourceCollection,
      correctionTargetId: correctionTargetId ?? this.correctionTargetId,
      correctionTargetCollection:
          correctionTargetCollection ?? this.correctionTargetCollection,
      originalFilipino: originalFilipino ?? this.originalFilipino,
      originalEnglish: originalEnglish ?? this.originalEnglish,
      hasAudio: hasAudio ?? this.hasAudio,
      consentGiven: consentGiven ?? this.consentGiven,
      consentRecordedAt: consentRecordedAt ?? this.consentRecordedAt,
      audioDurationSeconds: audioDurationSeconds ?? this.audioDurationSeconds,
      audioId: audioId ?? this.audioId,
      ownerUid: ownerUid ?? this.ownerUid,
      category: category ?? this.category,
      submittedBy: submittedBy ?? this.submittedBy,
      submittedAt: submittedAt ?? this.submittedAt,
      status: status ?? this.status,
      reviewerNotes: reviewerNotes ?? this.reviewerNotes,
      isSaved: isSaved ?? this.isSaved,
      isReported: isReported ?? this.isReported,
    );
  }
}
