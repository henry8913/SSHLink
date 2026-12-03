class TmuxSessionInfo {
  const TmuxSessionInfo({
    required this.name,
    required this.windows,
    required this.attached,
    this.created,
  });

  final String name;
  final int windows;
  final bool attached;
  final int? created;
}
