/// Builds the single POSIX `sh` command used by the Pro server dashboard.
///
/// Every probe is best effort: missing tools are silenced with `2>/dev/null`
/// and the whole script always exits with status 0, so a minimal server never
/// makes the dashboard look like a failed request. Output is split into
/// `---NAME---` sections that [ServerMetrics.parse] understands.
String buildMetricsCommand() {
  return r'''printf '%s\n' '---LOAD---'
uptime 2>/dev/null || true
if command -v nproc >/dev/null 2>&1; then
  nproc 2>/dev/null || true
elif command -v sysctl >/dev/null 2>&1; then
  sysctl -n hw.ncpu 2>/dev/null || true
fi
printf '%s\n' '---MEM---'
if [ -r /proc/meminfo ]; then
  cat /proc/meminfo 2>/dev/null || true
else
  sysctl hw.memsize 2>/dev/null || true
  vm_stat 2>/dev/null || true
  sysctl vm.swapusage 2>/dev/null || true
fi
printf '%s\n' '---DISK---'
df -Pk / 2>/dev/null || true
printf '%s\n' '---SERVICES---'
if command -v systemctl >/dev/null 2>&1; then
  systemctl list-units --state=failed --no-legend --plain 2>/dev/null | wc -l | tr -d ' ' || true
else
  printf '%s\n' 0
fi
printf '%s\n' '---DOCKER---'
if command -v docker >/dev/null 2>&1; then
  docker ps --format '{{.Names}}|{{.Image}}|{{.Status}}' 2>/dev/null || true
fi
printf '%s\n' '---PS---'
printf '%s\n' 'pid %cpu %mem command'
(
  ps -Ao pid=,pcpu=,pmem=,args= 2>/dev/null ||
    ps -Ao pid,pcpu,pmem,args 2>/dev/null | sed 1d
) | sort -rn -k2 | head -n 6 || true''';
}

/// Snapshot of the core metrics shown in the Pro server dashboard.
///
/// All numeric values are nullable because any probe can fail on a minimal
/// server; the collections are empty rather than null when a section is
/// missing so widgets can render without extra checks.
class ServerMetrics {
  const ServerMetrics({
    this.load1,
    this.load5,
    this.load15,
    this.cpuCount,
    this.uptimeText,
    this.memoryTotalKb,
    this.memoryUsedKb,
    this.swapTotalKb,
    this.swapUsedKb,
    this.diskTotalKb,
    this.diskUsedKb,
    this.failedServices,
    this.dockerContainers = const <DockerContainer>[],
    this.processes = const <ProcessInfo>[],
    required this.collectedAt,
  });

  /// Parses the output produced by [buildMetricsCommand].
  ///
  /// Missing or malformed sections are ignored, and both Linux (`/proc/meminfo`,
  /// `df -Pk`) and macOS (`vm_stat`, `sysctl`, `df -Pk`) formats are accepted.
  factory ServerMetrics.parse(String output, {DateTime? now}) {
    final normalized = output.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final sections = _splitSections(normalized);
    final load = _parseLoad(sections['LOAD'] ?? const <String>[]);
    final memory = _parseMemory(sections['MEM'] ?? const <String>[]);
    final disk = _parseDisk(sections['DISK'] ?? const <String>[]);

    return ServerMetrics(
      load1: load.load1,
      load5: load.load5,
      load15: load.load15,
      cpuCount: load.cpuCount,
      uptimeText: load.uptime,
      memoryTotalKb: memory.totalKb,
      memoryUsedKb: memory.usedKb,
      swapTotalKb: memory.swapTotalKb,
      swapUsedKb: memory.swapUsedKb,
      diskTotalKb: disk.totalKb,
      diskUsedKb: disk.usedKb,
      failedServices: _parseFailedServices(
        sections['SERVICES'] ?? const <String>[],
      ),
      dockerContainers: _parseDockerContainers(
        sections['DOCKER'] ?? const <String>[],
      ),
      processes: _parseProcesses(sections['PS'] ?? const <String>[]),
      collectedAt: now ?? DateTime.now(),
    );
  }

  /// Realistic Raspberry Pi homelab values for the demo sandbox.
  factory ServerMetrics.demo({DateTime? now}) => ServerMetrics(
    load1: 0.42,
    load5: 0.35,
    load15: 0.31,
    cpuCount: 4,
    uptimeText: '6 days, 4:12',
    memoryTotalKb: 3884376,
    memoryUsedKb: 1298432,
    swapTotalKb: 102400,
    swapUsedKb: 20480,
    diskTotalKb: 30237632,
    diskUsedKb: 12857344,
    failedServices: 0,
    dockerContainers: const <DockerContainer>[
      DockerContainer(
        name: 'home-assistant',
        image: 'ghcr.io/home-assistant/home-assistant:stable',
        status: 'Up 6 days (healthy)',
      ),
      DockerContainer(
        name: 'portainer',
        image: 'portainer/portainer-ce:latest',
        status: 'Up 6 days',
      ),
      DockerContainer(
        name: 'nginx-proxy',
        image: 'nginx:1.27-alpine',
        status: 'Up 3 days',
      ),
    ],
    processes: const <ProcessInfo>[
      ProcessInfo(
        pid: 842,
        cpuPercent: 12.4,
        memPercent: 8.2,
        command: 'node /opt/homebridge/bin/homebridge',
      ),
      ProcessInfo(
        pid: 1201,
        cpuPercent: 5.1,
        memPercent: 1.4,
        command: '/usr/bin/dockerd -H fd://',
      ),
      ProcessInfo(
        pid: 1188,
        cpuPercent: 2.3,
        memPercent: 0.9,
        command: '/usr/bin/containerd',
      ),
      ProcessInfo(
        pid: 2210,
        cpuPercent: 1.1,
        memPercent: 2.6,
        command: 'python3 /opt/pi-hole/server.py',
      ),
      ProcessInfo(
        pid: 688,
        cpuPercent: 0.7,
        memPercent: 0.8,
        command: '/usr/sbin/sshd -D',
      ),
      ProcessInfo(
        pid: 361,
        cpuPercent: 0.4,
        memPercent: 0.4,
        command: '/lib/systemd/systemd-journald',
      ),
    ],
    collectedAt: now ?? DateTime.now(),
  );

  final double? load1;
  final double? load5;
  final double? load15;
  final int? cpuCount;
  final String? uptimeText;
  final int? memoryTotalKb;
  final int? memoryUsedKb;
  final int? swapTotalKb;
  final int? swapUsedKb;
  final int? diskTotalKb;
  final int? diskUsedKb;
  final int? failedServices;
  final List<DockerContainer> dockerContainers;
  final List<ProcessInfo> processes;
  final DateTime collectedAt;

  /// Used memory as a percentage of total memory, or null when unknown.
  double? get memoryPercent {
    final total = memoryTotalKb;
    final used = memoryUsedKb;
    if (total == null || used == null || total <= 0) return null;
    return (used / total * 100).clamp(0, 100).toDouble();
  }

  /// Used disk as a percentage of the root filesystem, or null when unknown.
  double? get diskPercent {
    final total = diskTotalKb;
    final used = diskUsedKb;
    if (total == null || used == null || total <= 0) return null;
    return (used / total * 100).clamp(0, 100).toDouble();
  }

  /// Whether at least one container is running (or stopped) on the host.
  bool get hasDocker => dockerContainers.isNotEmpty;

  /// Compact one-line CPU summary, e.g. `4 cores · load 0.42 0.35 0.31`.
  String get cpuSummary {
    final cores = cpuCount;
    final l1 = load1;
    final l5 = load5;
    final l15 = load15;
    final parts = <String>[
      if (cores != null) (cores == 1 ? '1 core' : '$cores cores'),
      if (l1 != null && l5 != null && l15 != null)
        'load ${_twoDecimals(l1)} ${_twoDecimals(l5)} ${_twoDecimals(l15)}'
      else if (l1 != null)
        'load ${_twoDecimals(l1)}',
    ];
    return parts.isEmpty ? '—' : parts.join(' · ');
  }
}

/// A container reported by `docker ps`.
class DockerContainer {
  const DockerContainer({
    required this.name,
    required this.image,
    required this.status,
  });

  final String name;
  final String image;
  final String status;

  @override
  bool operator ==(Object other) =>
      other is DockerContainer &&
      other.name == name &&
      other.image == image &&
      other.status == status;

  @override
  int get hashCode => Object.hash(name, image, status);

  @override
  String toString() => 'DockerContainer($name, $image, $status)';
}

/// One row of the `ps` top-by-CPU list.
class ProcessInfo {
  const ProcessInfo({
    required this.pid,
    required this.cpuPercent,
    required this.memPercent,
    required this.command,
  });

  final int pid;
  final double cpuPercent;
  final double memPercent;
  final String command;

  @override
  bool operator ==(Object other) =>
      other is ProcessInfo &&
      other.pid == pid &&
      other.cpuPercent == cpuPercent &&
      other.memPercent == memPercent &&
      other.command == command;

  @override
  int get hashCode => Object.hash(pid, cpuPercent, memPercent, command);

  @override
  String toString() => 'ProcessInfo($pid, $cpuPercent, $memPercent, $command)';
}

const Set<String> _knownSections = <String>{
  'LOAD',
  'MEM',
  'DISK',
  'SERVICES',
  'DOCKER',
  'PS',
};

Map<String, List<String>> _splitSections(String output) {
  final sections = <String, List<String>>{};
  List<String>? current;
  for (final raw in output.split('\n')) {
    final line = raw.trim();
    final header = RegExp(r'^---\s*([A-Za-z]+)\s*---$').firstMatch(line);
    if (header != null) {
      final name = header.group(1)!.toUpperCase();
      if (!_knownSections.contains(name)) {
        current = null;
        continue;
      }
      current = sections.putIfAbsent(name, () => <String>[]);
      continue;
    }
    current?.add(raw);
  }
  return sections;
}

({double? load1, double? load5, double? load15, int? cpuCount, String? uptime})
_parseLoad(List<String> lines) {
  double? load1;
  double? load5;
  double? load15;
  int? cpuCount;
  String? uptime;

  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty) continue;

    if (RegExp(r'^\d+$').hasMatch(line)) {
      cpuCount ??= int.tryParse(line);
      continue;
    }

    final lower = line.toLowerCase();
    final loadIndex = lower.indexOf('load average');
    if (loadIndex >= 0) {
      final numbers = <double>[];
      for (final match in RegExp(
        r'\d+(?:[.,]\d+)?',
      ).allMatches(line.substring(loadIndex))) {
        final value = double.tryParse(match.group(0)!.replaceAll(',', '.'));
        if (value != null) numbers.add(value);
      }
      if (numbers.isNotEmpty) {
        load1 ??= numbers[0];
        if (numbers.length > 1) load5 ??= numbers[1];
        if (numbers.length > 2) load15 ??= numbers[2];
      }
    }

    var upIndex = lower.indexOf(' up ');
    var upOffset = ' up '.length;
    if (upIndex < 0 && lower.startsWith('up ')) {
      upIndex = 0;
      upOffset = 'up '.length;
    }
    if (upIndex >= 0) {
      final end = loadIndex > upIndex ? loadIndex : line.length;
      var text = line.substring(upIndex + upOffset, end).trim();
      text = text.replaceFirst(
        RegExp(r',?\s*\d+\s+users?\s*,?\s*$', caseSensitive: false),
        '',
      );
      text = text.replaceFirst(RegExp(r'[,\s]+$'), '');
      text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.isNotEmpty) uptime ??= text;
    }
  }

  return (
    load1: load1,
    load5: load5,
    load15: load15,
    cpuCount: cpuCount,
    uptime: uptime,
  );
}

({int? totalKb, int? usedKb, int? swapTotalKb, int? swapUsedKb}) _parseMemory(
  List<String> lines,
) {
  final values = <String, int>{};
  final pages = <String, int>{};
  int? pageSize;
  int? totalBytes;
  int? usageTotalKb;
  int? usageUsedKb;

  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final lower = line.toLowerCase();

    final pageSizeMatch = RegExp(r'page size of (\d+) bytes').firstMatch(line);
    if (pageSizeMatch != null) {
      pageSize = int.tryParse(pageSizeMatch.group(1)!);
      continue;
    }

    final pageMatch = RegExp(r'^(Pages [A-Za-z -]+):\s+(\d+)\.?$')
        .firstMatch(line);
    if (pageMatch != null) {
      final count = int.tryParse(pageMatch.group(2)!);
      if (count != null) pages[pageMatch.group(1)!] = count;
      continue;
    }

    final swapUsageMatch = RegExp(
      r'total\s*=\s*([\d.,]+)\s*([KMGTP]?)B?',
      caseSensitive: false,
    ).firstMatch(line);
    if (swapUsageMatch != null &&
        (lower.contains('swap') || lower.startsWith('total'))) {
      usageTotalKb = _toKb(swapUsageMatch.group(1)!, swapUsageMatch.group(2));
      final usedMatch = RegExp(
        r'used\s*=\s*([\d.,]+)\s*([KMGTP]?)B?',
        caseSensitive: false,
      ).firstMatch(line);
      if (usedMatch != null) {
        usageUsedKb = _toKb(usedMatch.group(1)!, usedMatch.group(2));
      }
      continue;
    }

    if (RegExp(r'^\d{5,}$').hasMatch(line)) {
      totalBytes ??= int.tryParse(line);
      continue;
    }

    final keyValue = RegExp(
      r'^([A-Za-z][A-Za-z0-9._()-]*):\s*(\d+)(?:\s*(kB|bytes|B))?$',
    ).firstMatch(line);
    if (keyValue == null) continue;

    final key = keyValue.group(1)!;
    final value = int.tryParse(keyValue.group(2)!);
    if (value == null) continue;
    final unit = keyValue.group(3);
    if (key.startsWith('hw.') || unit == 'bytes' || unit == 'B') {
      if (key == 'hw.memsize' || key == 'hw.memsize_usable') {
        totalBytes ??= value;
      }
    } else {
      values[key] = value;
    }
  }

  var totalKb = values['MemTotal'];
  if (totalKb == null && totalBytes != null) {
    totalKb = (totalBytes / 1024).round();
  }

  int? usedKb;
  if (totalKb != null) {
    final available = values['MemAvailable'];
    if (available != null) {
      usedKb = totalKb - available;
    } else if (values['MemFree'] != null) {
      usedKb =
          totalKb -
          values['MemFree']! -
          (values['Buffers'] ?? 0) -
          (values['Cached'] ?? 0) -
          (values['SReclaimable'] ?? 0);
    }
  }

  if (usedKb == null && pages.isNotEmpty) {
    final pageBytes = pageSize ?? 4096;
    final activePages =
        (pages['Pages active'] ?? 0) +
        (pages['Pages wired down'] ?? 0) +
        (pages['Pages occupied by compressor'] ?? 0);
    if (activePages > 0) {
      usedKb = (activePages * pageBytes / 1024).round();
    } else if (totalKb != null) {
      final freePages =
          (pages['Pages free'] ?? 0) +
          (pages['Pages inactive'] ?? 0) +
          (pages['Pages speculative'] ?? 0) +
          (pages['Pages purgeable'] ?? 0);
      usedKb = totalKb - (freePages * pageBytes / 1024).round();
    }
  }

  if (totalKb != null && usedKb != null) {
    usedKb = usedKb.clamp(0, totalKb).toInt();
  }

  var swapTotalKb = values['SwapTotal'] ?? usageTotalKb;
  var swapUsedKb = usageUsedKb;
  if (swapUsedKb == null && swapTotalKb != null && values['SwapFree'] != null) {
    swapUsedKb = swapTotalKb - values['SwapFree']!;
  }
  if (swapTotalKb == null || swapTotalKb < 0) {
    swapTotalKb = null;
  }
  if (swapUsedKb != null && swapTotalKb != null) {
    swapUsedKb = swapUsedKb.clamp(0, swapTotalKb).toInt();
  }

  return (
    totalKb: totalKb,
    usedKb: usedKb,
    swapTotalKb: swapTotalKb,
    swapUsedKb: swapUsedKb,
  );
}

int? _toKb(String number, String? unit) {
  final value = double.tryParse(number.replaceAll(',', '.'));
  if (value == null) return null;
  return switch (unit?.toUpperCase()) {
    'K' => value.round(),
    'M' => (value * 1024).round(),
    'G' => (value * 1024 * 1024).round(),
    'T' => (value * 1024 * 1024 * 1024).round(),
    'P' => (value * 1024 * 1024 * 1024 * 1024).round(),
    _ => (value / 1024).round(),
  };
}

({int? totalKb, int? usedKb}) _parseDisk(List<String> lines) {
  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final lower = line.toLowerCase();
    if (lower.startsWith('filesystem') || lower.contains('mounted on')) {
      continue;
    }
    final parts = line.split(RegExp(r'\s+'));
    if (parts.length < 4) continue;
    final totalKb = int.tryParse(parts[1]);
    final usedKb = int.tryParse(parts[2]);
    if (totalKb == null || usedKb == null || totalKb <= 0) continue;
    return (totalKb: totalKb, usedKb: usedKb);
  }
  return (totalKb: null, usedKb: null);
}

int? _parseFailedServices(List<String> lines) {
  for (final raw in lines) {
    final match = RegExp(r'(\d+)').firstMatch(raw);
    if (match != null) return int.tryParse(match.group(1)!);
  }
  return null;
}

List<DockerContainer> _parseDockerContainers(List<String> lines) {
  final containers = <DockerContainer>[];
  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final parts = line.split('|');
    if (parts.length < 3) continue;
    final name = parts.first.trim();
    final image = parts[1].trim();
    final isHeader =
        const <String>['name', 'names'].contains(name.toLowerCase()) ||
        image.toLowerCase() == 'image';
    if (name.isEmpty || isHeader) continue;
    containers.add(
      DockerContainer(
        name: name,
        image: image,
        status: parts.skip(2).join('|').trim(),
      ),
    );
  }
  return containers;
}

List<ProcessInfo> _parseProcesses(List<String> lines) {
  final processes = <ProcessInfo>[];
  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty || line.toLowerCase().startsWith('pid')) continue;
    final match = RegExp(r'^(\d+)\s+([\d.]+)\s+([\d.]+)\s+(.+)$')
        .firstMatch(line);
    if (match == null) continue;
    final pid = int.tryParse(match.group(1)!);
    final cpu = double.tryParse(match.group(2)!);
    final mem = double.tryParse(match.group(3)!);
    if (pid == null || cpu == null || mem == null) continue;
    processes.add(
      ProcessInfo(
        pid: pid,
        cpuPercent: cpu,
        memPercent: mem,
        command: match.group(4)!.trim(),
      ),
    );
    if (processes.length >= 6) break;
  }
  return processes;
}

String _twoDecimals(double value) => value.toStringAsFixed(2);
