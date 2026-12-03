class ImportedFont {
  const ImportedFont({
    required this.id,
    required this.label,
    required this.family,
    required this.path,
  });

  final String id;
  final String label;
  final String family;
  final String path;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'family': family,
        'path': path,
      };

  static ImportedFont? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final family = json['family'];
    final path = json['path'];
    if (id is! String || family is! String || path is! String) return null;
    final label = json['label'];
    return ImportedFont(
      id: id,
      label: label is String && label.isNotEmpty ? label : family,
      family: family,
      path: path,
    );
  }
}
