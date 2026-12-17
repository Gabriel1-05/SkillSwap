const supportedSkillLabels = <String, String>{
  'ui-ux': 'UI/UX',
  'html-css': 'HTML/CSS',
  'python': 'Python',
  'data-science': 'Data Science',
  'photoshop': 'Photoshop',
  'public-speaking': 'Public Speaking',
  'english': 'Bahasa Inggris',
  'music-production': 'Produksi Musik',
  'entrepreneurship': 'Kewirausahaan',
  'digital-marketing': 'Digital Marketing',
  'time-management': 'Manajemen Waktu',
  'academic-writing': 'Penulisan Akademik',
};

const supportedAvailabilityLabels = <String, String>{
  'mon_morning': 'Senin pagi',
  'mon_afternoon': 'Senin siang',
  'mon_evening': 'Senin malam',
  'tue_evening': 'Selasa malam',
  'wed_evening': 'Rabu malam',
  'thu_evening': 'Kamis malam',
  'fri_evening': 'Jumat malam',
  'sat_morning': 'Sabtu pagi',
  'sat_afternoon': 'Sabtu siang',
  'sun_afternoon': 'Minggu siang',
};

const supportedLearningModes = ['online', 'offline', 'flexible'];

class ProfileDetails {
  const ProfileDetails({
    required this.name,
    required this.university,
    required this.major,
    this.year,
    this.teachSkillIds,
    this.learnSkillIds,
    this.availability,
    this.learningMode,
    this.rating = 0,
    this.ratingCount = 0,
    this.totalSessions = 0,
  });

  final String name;
  final String university;
  final String major;
  final int? year;
  final List<String>? teachSkillIds;
  final List<String>? learnSkillIds;
  final List<String>? availability;
  final String? learningMode;
  final double rating;
  final int ratingCount;
  final int totalSessions;

  factory ProfileDetails.fromMap(Map<String, dynamic> data) {
    final name = data['name'];
    final university = data['university'] ?? '';
    final major = data['major'] ?? '';
    final learningMode = data['learningMode'];
    final year = data['year'];
    final rating = data['rating'];
    final ratingCount = data['ratingCount'];
    final totalSessions = data['totalSessions'];
    if (name is! String || university is! String || major is! String) {
      throw const FormatException('Data profil tidak lengkap.');
    }
    if (learningMode != null && learningMode is! String) {
      throw const FormatException('Mode belajar profil tidak valid.');
    }
    if (year != null && year is! int) {
      throw const FormatException('Tahun angkatan profil tidak valid.');
    }
    if ((rating != null && rating is! num) ||
        (ratingCount != null && ratingCount is! int) ||
        (totalSessions != null && totalSessions is! int)) {
      throw const FormatException('Statistik profil tidak valid.');
    }
    return ProfileDetails(
      name: name,
      university: university,
      major: major,
      year: year as int?,
      rating: (rating as num?)?.toDouble() ?? 0,
      ratingCount: ratingCount as int? ?? 0,
      totalSessions: totalSessions as int? ?? 0,
      teachSkillIds: _readOptionalStringList(data, 'teachSkillIds'),
      learnSkillIds: _readOptionalStringList(data, 'learnSkillIds'),
      availability: _readOptionalStringList(data, 'availability'),
      learningMode: learningMode as String?,
    );
  }

  Map<String, dynamic> toEditableFields() {
    final fields = <String, dynamic>{
      'name': name.trim(),
      'university': university.trim(),
      'major': major.trim(),
    };
    if (teachSkillIds != null) fields['teachSkillIds'] = teachSkillIds;
    if (learnSkillIds != null) fields['learnSkillIds'] = learnSkillIds;
    if (availability != null) fields['availability'] = availability;
    if (learningMode != null) fields['learningMode'] = learningMode;
    if (year != null) fields['year'] = year;
    return fields;
  }

  Map<String, dynamic> toPublicDocument({required String uid}) => {
        'id': uid,
        'name': name.trim(),
        'university': university.trim(),
        'major': major.trim(),
        if (year != null) 'year': year,
        'teachSkillIds': teachSkillIds ?? const <String>[],
        'learnSkillIds': learnSkillIds ?? const <String>[],
        'availability': availability ?? const <String>[],
        'learningMode': learningMode ?? 'online',
      };

  Map<String, dynamic> toNewDocument({
    required String uid,
    required String email,
  }) =>
      {
        'id': uid,
        'email': email,
        ...toEditableFields(),
        'teachSkillIds': teachSkillIds ?? const <String>[],
        'learnSkillIds': learnSkillIds ?? const <String>[],
        'availability': availability ?? const <String>[],
        'learningMode': learningMode ?? 'online',
        'rating': rating,
        'ratingCount': ratingCount,
        'ratingSum': (rating * ratingCount).round(),
        'totalSessions': totalSessions,
      };

  bool get isComplete {
    final teach = teachSkillIds ?? const <String>[];
    final learn = learnSkillIds ?? const <String>[];
    return name.trim().length >= 2 &&
        university.trim().length >= 2 &&
        major.trim().length >= 2 &&
        year != null &&
        year! >= 2000 &&
        year! <= DateTime.now().year &&
        teach.isNotEmpty &&
        learn.isNotEmpty &&
        teach.toSet().intersection(learn.toSet()).isEmpty &&
        availability?.isNotEmpty == true &&
        learningMode != null &&
        supportedLearningModes.contains(learningMode);
  }

  static List<String>? _readOptionalStringList(
    Map<String, dynamic> data,
    String key,
  ) {
    final value = data[key];
    if (value == null) return null;
    if (value is! List || value.any((item) => item is! String)) {
      throw FormatException('Daftar $key pada profil tidak valid.');
    }
    return List<String>.unmodifiable(value.cast<String>());
  }
}
