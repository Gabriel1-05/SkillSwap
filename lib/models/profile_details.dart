const supportedSkillLabels = <String, String>{
  'ui-ux': 'UI/UX',
  'html-css': 'HTML/CSS',
  'python': 'Python',
  'data-science': 'Data Science',
  'photoshop': 'Photoshop',
  'public-speaking': 'Public Speaking',
  'english': 'Bahasa Inggris',
  'music-production': 'Produksi Musik',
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
    this.teachSkillIds,
    this.learnSkillIds,
    this.availability,
    this.learningMode,
  });

  final String name;
  final String university;
  final String major;
  final List<String>? teachSkillIds;
  final List<String>? learnSkillIds;
  final List<String>? availability;
  final String? learningMode;

  factory ProfileDetails.fromMap(Map<String, dynamic> data) {
    final name = data['name'];
    final university = data['university'] ?? '';
    final major = data['major'] ?? '';
    final learningMode = data['learningMode'];
    if (name is! String || university is! String || major is! String) {
      throw const FormatException('Data profil tidak lengkap.');
    }
    if (learningMode != null && learningMode is! String) {
      throw const FormatException('Mode belajar profil tidak valid.');
    }
    return ProfileDetails(
      name: name,
      university: university,
      major: major,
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
    return fields;
  }

  Map<String, dynamic> toPublicDocument({required String uid}) => {
        'id': uid,
        'name': name.trim(),
        'university': university.trim(),
        'major': major.trim(),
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
        'rating': 0,
        'ratingCount': 0,
      };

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
