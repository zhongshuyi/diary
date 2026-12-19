import 'diary_mood.dart';

enum DiaryEditorType { plainText, markdown, richText }

extension DiaryEditorTypeCodec on DiaryEditorType {
  String get wireValue {
    switch (this) {
      case DiaryEditorType.plainText:
        return 'plain_text';
      case DiaryEditorType.markdown:
        return 'markdown';
      case DiaryEditorType.richText:
        return 'rich_text';
    }
  }

  String get label {
    switch (this) {
      case DiaryEditorType.plainText:
        return '纯文本';
      case DiaryEditorType.markdown:
        return 'Markdown';
      case DiaryEditorType.richText:
        return '富文本';
    }
  }

  static DiaryEditorType fromWireValue(String? value) {
    return DiaryEditorType.values.firstWhere(
      (type) => type.wireValue == value,
      orElse: () => DiaryEditorType.plainText,
    );
  }

  static DiaryEditorType fromIndex(int? index) {
    if (index == null || index < 0 || index >= DiaryEditorType.values.length) {
      return DiaryEditorType.plainText;
    }
    return DiaryEditorType.values[index];
  }
}

class DiaryEntry {
  const DiaryEntry({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.occurredAt,
    this.deletedAt,
    this.revision = 1,
    this.deviceId = '',
    this.isConflict = false,
    this.conflictOf,
    this.conflictStatus = 'pending',
    required this.title,
    required this.content,
    required this.contentText,
    required this.category,
    this.editorType = DiaryEditorType.plainText,
    this.mood = 0.5,
    String? moodLabel,
    this.tags = const [],
    this.attachmentIds = const [],
    this.imagePaths = const [],
    this.audioPaths = const [],
    List<String> audioTranscripts = const [],
    this.videoPaths = const [],
    this.weather = const [],
    this.positions = const [],
    this.latitude,
    this.longitude,
    this.colorValue = 0xFFE4E0ED,
    this.isFavorite = false,
    this.isInTrash = false,
    this.isDeleted = false,
  }) : _moodLabel = moodLabel,
       _audioTranscripts = audioTranscripts;

  static const maxAudioTranscripts = 32;
  static const maxAudioTranscriptCharacters = 16000;

  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? occurredAt;
  final DateTime? deletedAt;
  final int revision;
  final String deviceId;
  final bool isConflict;
  final String? conflictOf;
  final String conflictStatus;
  final String title;
  final String content;
  final String contentText;
  final DiaryEditorType editorType;
  final double mood;
  final String? _moodLabel;

  static final _chatMoodTitle = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d 的心情$');

  // Older sync servers kept the score but omitted the label. Resolve it on
  // read so records already stored locally recover without a migration.
  String? get moodLabel {
    final label = _moodLabel?.trim();
    if (label != null && label.isNotEmpty) return label;
    if (isDeleted ||
        contentText.trim().isNotEmpty ||
        content.trim().isNotEmpty ||
        hasMedia ||
        attachmentIds.isNotEmpty ||
        positions.isNotEmpty) {
      return null;
    }
    // .5 also means no mood was selected. Only a standalone chat mood has
    // the generated time title that disambiguates an explicit neutral mood.
    if (mood == .5 && !_chatMoodTitle.hasMatch(title.trim())) return null;
    return diaryMoodLabel(mood);
  }

  bool get hasExplicitMood => mood != .5 || moodLabel != null;
  final String category;
  final List<String> tags;
  final List<String> attachmentIds;
  final List<String> imagePaths;
  final List<String> audioPaths;
  final List<String> _audioTranscripts;

  /// Results align with [audioPaths]; empty slots have not been transcribed.
  /// Positions, rather than device file paths, survive portable backups/sync.
  List<String> get audioTranscripts =>
      _readAudioTranscripts(_audioTranscripts, audioPaths.length);

  String? transcriptForAudioPath(String path) {
    final index = audioPaths.indexOf(path);
    if (index < 0 || index >= maxAudioTranscripts) return null;
    final transcripts = audioTranscripts;
    if (index >= transcripts.length || transcripts[index].isEmpty) return null;
    return transcripts[index];
  }

  /// A stale result for an attachment that was removed does not modify entries.
  DiaryEntry withAudioTranscript(String path, String text) {
    final index = audioPaths.indexOf(path);
    if (index < 0) return this;
    if (index >= maxAudioTranscripts) {
      throw const FormatException('每条日记最多保存 32 条录音转写');
    }
    final result = text.trim();
    if (result.length > maxAudioTranscriptCharacters) {
      throw const FormatException('录音转写内容超过 16000 字，请使用较短的录音');
    }
    final previous = audioTranscripts;
    return copyWith(
      audioTranscripts: List.generate(
        audioPaths.length.clamp(0, maxAudioTranscripts),
        (position) => position == index
            ? result
            : position < previous.length
            ? previous[position]
            : '',
        growable: false,
      ),
    );
  }

  final List<String> videoPaths;
  final List<String> weather;
  final List<String> positions;
  final double? latitude;
  final double? longitude;
  final int colorValue;
  final bool isFavorite;
  final bool isInTrash;

  /// A synchronized tombstone for a record that was permanently deleted.
  ///
  /// Tombstones are never rendered in the recycle bin. They exist only long
  /// enough to prevent an older device from restoring the record during sync.
  final bool isDeleted;

  factory DiaryEntry.tombstone(DiaryEntry entry, {DateTime? deletedAt}) {
    final deletedOn = deletedAt ?? DateTime.now();
    return DiaryEntry(
      id: entry.id,
      createdAt: entry.createdAt,
      updatedAt: deletedOn,
      occurredAt: entry.occurredAt,
      deletedAt: deletedOn,
      revision: entry.revision + 1,
      deviceId: entry.deviceId,
      title: '',
      content: '',
      contentText: '',
      category: entry.category,
      isInTrash: true,
      isDeleted: true,
    );
  }

  DateTime get effectiveOccurredAt => occurredAt ?? createdAt;

  String get yearMonth =>
      '${effectiveOccurredAt.year}/${effectiveOccurredAt.month}';

  String get yearMonthDay =>
      '${effectiveOccurredAt.year}/${effectiveOccurredAt.month}/${effectiveOccurredAt.day}';

  bool get hasMedia =>
      imagePaths.isNotEmpty || audioPaths.isNotEmpty || videoPaths.isNotEmpty;

  bool get isStandaloneLocation =>
      latitude != null &&
      longitude != null &&
      positions.isNotEmpty &&
      title.trim() == positions.first.trim() &&
      contentText.trim().isEmpty &&
      audioPaths.isEmpty &&
      videoPaths.isEmpty;

  bool get hasGenericLocationName =>
      positions.isNotEmpty &&
      (positions.first.trim() == '地图中心位置' || positions.first.trim() == '选定位置');

  String get locationDisplayName {
    if (!hasGenericLocationName) return positions.first.trim();
    if (positions.length > 1 && positions[1].trim().isNotEmpty) {
      return positions[1].trim();
    }
    if (latitude != null && longitude != null) {
      return '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}';
    }
    return positions.first.trim();
  }

  String get locationDisplayAddress =>
      hasGenericLocationName || positions.length < 2 ? '' : positions[1].trim();

  int get wordCount => contentText.trim().runes.length;

  bool matches(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    final searchable = [
      title,
      contentText,
      category,
      ...tags,
      ...audioTranscripts,
    ].join(' ').toLowerCase();
    return searchable.contains(normalized);
  }

  DiaryEntry copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? occurredAt,
    DateTime? deletedAt,
    int? revision,
    String? deviceId,
    bool? isConflict,
    String? conflictOf,
    String? conflictStatus,
    String? title,
    String? content,
    String? contentText,
    DiaryEditorType? editorType,
    double? mood,
    String? moodLabel,
    String? category,
    List<String>? tags,
    List<String>? attachmentIds,
    List<String>? imagePaths,
    List<String>? audioPaths,
    List<String>? audioTranscripts,
    List<String>? videoPaths,
    List<String>? weather,
    List<String>? positions,
    double? latitude,
    double? longitude,
    int? colorValue,
    bool? isFavorite,
    bool? isInTrash,
    bool? isDeleted,
  }) {
    final nextDeletedAt =
        deletedAt ??
        (isInTrash == null
            ? this.deletedAt
            : isInTrash
            ? (updatedAt ?? DateTime.now())
            : null);
    final nextAudioPaths = audioPaths ?? this.audioPaths;
    // Attachment editing follows paths, while a portable-path rewrite must
    // explicitly carry the existing parallel results with audioTranscripts.
    final nextTranscripts =
        audioTranscripts ??
        (audioPaths == null
            ? this.audioTranscripts
            : nextAudioPaths
                  .take(maxAudioTranscripts)
                  .map((path) => transcriptForAudioPath(path) ?? '')
                  .toList(growable: false));
    return DiaryEntry(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      occurredAt: occurredAt ?? this.occurredAt,
      deletedAt: nextDeletedAt,
      revision: revision ?? this.revision,
      deviceId: deviceId ?? this.deviceId,
      isConflict: isConflict ?? this.isConflict,
      conflictOf: conflictOf ?? this.conflictOf,
      conflictStatus: conflictStatus ?? this.conflictStatus,
      title: title ?? this.title,
      content: content ?? this.content,
      contentText: contentText ?? this.contentText,
      editorType: editorType ?? this.editorType,
      mood: mood ?? this.mood,
      moodLabel: moodLabel ?? _moodLabel,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      attachmentIds: attachmentIds ?? this.attachmentIds,
      imagePaths: imagePaths ?? this.imagePaths,
      audioPaths: nextAudioPaths,
      audioTranscripts: nextTranscripts,
      videoPaths: videoPaths ?? this.videoPaths,
      weather: weather ?? this.weather,
      positions: positions ?? this.positions,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      colorValue: colorValue ?? this.colorValue,
      isFavorite: isFavorite ?? this.isFavorite,
      isInTrash: isInTrash ?? this.isInTrash,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': 2,
      'id': id,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'occurredAt': effectiveOccurredAt.toIso8601String(),
      'deletedAt': deletedAt?.toIso8601String(),
      'revision': revision,
      'deviceId': deviceId,
      'isConflict': isConflict,
      'conflictOf': conflictOf,
      'conflictStatus': conflictStatus,
      'title': title,
      'content': content,
      'contentText': contentText,
      'editorType': editorType.wireValue,
      'mood': mood,
      'moodLabel': moodLabel,
      'category': category,
      'tags': tags,
      'attachmentIds': attachmentIds,
      'imagePaths': imagePaths,
      'audioPaths': audioPaths,
      'audioTranscripts': audioTranscripts,
      'videoPaths': videoPaths,
      'weather': weather,
      'positions': positions,
      'latitude': latitude,
      'longitude': longitude,
      'colorValue': colorValue,
      'isFavorite': isFavorite,
      'isInTrash': isInTrash,
      'isDeleted': isDeleted,
    };
  }

  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final deletedAt = _readNullableDate(json['deletedAt']);
    final isDeleted = json['isDeleted'] == true;
    final inTrash =
        isDeleted ||
        json['isInTrash'] == true ||
        json['show'] == false ||
        deletedAt != null;
    final rawAudioPaths = json['audioPaths'] ?? json['audioName'];
    final audioPaths = _readStringList(rawAudioPaths);
    final rawAudioTranscripts = json['audioTranscripts'];
    final audioTranscripts = <Object?>[];
    if (rawAudioPaths is List && rawAudioTranscripts is List) {
      for (
        var index = 0;
        index < rawAudioPaths.length &&
            audioTranscripts.length < maxAudioTranscripts;
        index++
      ) {
        if (rawAudioPaths[index] is! String) continue;
        audioTranscripts.add(
          index < rawAudioTranscripts.length ? rawAudioTranscripts[index] : '',
        );
      }
    }
    return DiaryEntry(
      id: _readString(
        json['id'],
        fallback: now.microsecondsSinceEpoch.toString(),
      ),
      createdAt: _readDate(json['createdAt'] ?? json['time'], fallback: now),
      updatedAt: _readDate(
        json['updatedAt'] ?? json['lastModified'],
        fallback: now,
      ),
      occurredAt: _readDate(
        json['occurredAt'],
        fallback: _readDate(json['createdAt'] ?? json['time'], fallback: now),
      ),
      deletedAt:
          deletedAt ??
          (inTrash
              ? _readDate(
                  json['updatedAt'] ?? json['lastModified'],
                  fallback: now,
                )
              : null),
      revision: _readInt(json['revision'], fallback: 1),
      deviceId: _readString(json['deviceId']),
      isConflict: json['isConflict'] == true,
      conflictOf: json['conflictOf'] is String
          ? json['conflictOf'] as String
          : null,
      conflictStatus: json['conflictStatus'] == 'resolved'
          ? 'resolved'
          : 'pending',
      title: _readString(json['title']),
      content: _readString(json['content']),
      contentText: _readString(
        json['contentText'],
        fallback: _readString(json['content']),
      ),
      editorType: DiaryEditorTypeCodec.fromWireValue(
        json['editorType'] as String?,
      ),
      mood: _readDouble(json['mood'], fallback: 0.5).clamp(0, 1),
      moodLabel: _readNullableString(json['moodLabel']),
      category: _readString(json['category'], fallback: '生活'),
      tags: _readStringList(json['tags']),
      attachmentIds: _readStringList(json['attachmentIds']),
      imagePaths: _readStringList(json['imagePaths'] ?? json['imageName']),
      audioPaths: audioPaths,
      audioTranscripts: _readAudioTranscripts(
        audioTranscripts,
        audioPaths.length,
      ),
      videoPaths: _readStringList(json['videoPaths'] ?? json['videoName']),
      weather: _readStringList(json['weather']),
      positions: _readStringList(json['positions'] ?? json['position']),
      latitude: _readNullableDouble(json['latitude']),
      longitude: _readNullableDouble(json['longitude']),
      colorValue: _readInt(json['colorValue'], fallback: 0xFFE4E0ED),
      isFavorite: json['isFavorite'] == true,
      isInTrash: inTrash,
      isDeleted: isDeleted,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DiaryEntry &&
        id == other.id &&
        createdAt == other.createdAt &&
        updatedAt == other.updatedAt &&
        effectiveOccurredAt == other.effectiveOccurredAt &&
        deletedAt == other.deletedAt &&
        revision == other.revision &&
        deviceId == other.deviceId &&
        isConflict == other.isConflict &&
        conflictOf == other.conflictOf &&
        conflictStatus == other.conflictStatus &&
        title == other.title &&
        content == other.content &&
        contentText == other.contentText &&
        editorType == other.editorType &&
        mood == other.mood &&
        moodLabel == other.moodLabel &&
        category == other.category &&
        _listEquals(tags, other.tags) &&
        _listEquals(attachmentIds, other.attachmentIds) &&
        _listEquals(imagePaths, other.imagePaths) &&
        _listEquals(audioPaths, other.audioPaths) &&
        _listEquals(audioTranscripts, other.audioTranscripts) &&
        _listEquals(videoPaths, other.videoPaths) &&
        _listEquals(weather, other.weather) &&
        _listEquals(positions, other.positions) &&
        latitude == other.latitude &&
        longitude == other.longitude &&
        colorValue == other.colorValue &&
        isFavorite == other.isFavorite &&
        isInTrash == other.isInTrash &&
        isDeleted == other.isDeleted;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    createdAt,
    updatedAt,
    effectiveOccurredAt,
    deletedAt,
    revision,
    deviceId,
    isConflict,
    conflictOf,
    conflictStatus,
    title,
    content,
    contentText,
    editorType,
    mood,
    moodLabel,
    category,
    Object.hashAll(tags),
    Object.hashAll(attachmentIds),
    Object.hashAll(imagePaths),
    Object.hashAll(audioPaths),
    Object.hashAll(audioTranscripts),
    Object.hashAll(videoPaths),
    Object.hashAll(weather),
    Object.hashAll(positions),
    latitude,
    longitude,
    colorValue,
    isFavorite,
    isInTrash,
    isDeleted,
  ]);
}

String _readString(Object? value, {String fallback = ''}) {
  return value is String ? value : fallback;
}

String? _readNullableString(Object? value) {
  final result = value is String ? value.trim() : '';
  return result.isEmpty ? null : result;
}

DateTime _readDate(Object? value, {required DateTime fallback}) {
  return value is String ? DateTime.tryParse(value) ?? fallback : fallback;
}

DateTime? _readNullableDate(Object? value) {
  return value is String ? DateTime.tryParse(value) : null;
}

double _readDouble(Object? value, {required double fallback}) {
  return value is num ? value.toDouble() : fallback;
}

double? _readNullableDouble(Object? value) {
  return value is num ? value.toDouble() : null;
}

int _readInt(Object? value, {required int fallback}) {
  return value is num ? value.toInt() : fallback;
}

List<String> _readStringList(Object? value) {
  if (value is! List) return const [];
  return value.whereType<String>().toList(growable: false);
}

List<String> _readAudioTranscripts(Object? value, int audioCount) {
  if (value is! List || value.isEmpty || audioCount == 0) return const [];
  final count = audioCount.clamp(0, DiaryEntry.maxAudioTranscripts);
  final result = List<String>.generate(count, (index) {
    final text = index < value.length && value[index] is String
        ? (value[index] as String).trim()
        : '';
    if (text.length <= DiaryEntry.maxAudioTranscriptCharacters) return text;
    var end = DiaryEntry.maxAudioTranscriptCharacters;
    // Never leave half of a supplementary Unicode character at the boundary.
    final codeUnit = text.codeUnitAt(end - 1);
    if (codeUnit >= 0xd800 && codeUnit <= 0xdbff) end--;
    return text.substring(0, end);
  }, growable: false);
  if (result.every((text) => text.isEmpty)) return const [];
  return List.unmodifiable(result);
}

bool _listEquals(List<String> left, List<String> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}
