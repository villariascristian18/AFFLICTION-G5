class PhraseItem {
  final int id;
  final String category;
  final String subanen;
  final String filipino;
  final String english;
  final String phonetic;
  bool isSaved;

  PhraseItem({
    required this.id,
    required this.category,
    required this.subanen,
    required this.filipino,
    required this.english,
    this.phonetic = '',
    this.isSaved = false,
  });

  PhraseItem copyWith({
    int? id,
    String? category,
    String? subanen,
    String? filipino,
    String? english,
    String? phonetic,
    bool? isSaved,
  }) {
    return PhraseItem(
      id: id ?? this.id,
      category: category ?? this.category,
      subanen: subanen ?? this.subanen,
      filipino: filipino ?? this.filipino,
      english: english ?? this.english,
      phonetic: phonetic ?? this.phonetic,
      isSaved: isSaved ?? this.isSaved,
    );
  }
}

