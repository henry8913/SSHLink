import 'package:flutter_test/flutter_test.dart';
import 'package:sshlink/ssh/server_metrics.dart';

const _linuxSample = '''
---LOAD---
 10:21:04 up 12 days,  3:47,  2 users,  load average: 0.15, 0.21, 0.18
4
---MEM---
MemTotal:        3884376 kB
MemFree:          245100 kB
MemAvailable:    2451000 kB
Buffers:           65536 kB
Cached:          1200000 kB
SwapTotal:        102400 kB
SwapFree:          81920 kB
---DISK---
Filesystem     1024-blocks     Used Available Capacity Mounted on
/dev/root         30237632 12857344  15827456      45% /
---SERVICES---
1
---DOCKER---
home-assistant|ghcr.io/home-assistant/home-assistant:stable|Up 6 days (healthy)
portainer|portainer/portainer-ce:latest|Up 6 days
---PS---
  PID %CPU %MEM COMMAND
  842 12.4  8.2 node /opt/homebridge/bin/homebridge
 1201  5.1  1.4 /usr/bin/dockerd -H fd://
 1188  2.3  0.9 /usr/bin/containerd
 2210  1.1  2.6 python3 /opt/pi-hole/server.py
  688  0.7  0.8 /usr/sbin/sshd -D
  361  0.4  0.4 /lib/systemd/systemd-journald
    1  0.2  0.3 /sbin/init
''';

const _macSample = '''
---LOAD---
14:15  up 6 days,  4:12, 3 users, load averages: 0.42 0.35 0.31
8
---MEM---
hw.memsize: 17179869184
Mach Virtual Memory Statistics: (page size of 16384 bytes)
Pages free:                               50000.
Pages active:                            200000.
Pages inactive:                          150000.
Pages speculative:                        20000.
Pages wired down:                         80000.
Pages purgeable:                           5000.
Pages occupied by compressor:             30000.
vm.swapusage: total = 2048.00M  used = 512.50M  free = 1535.50M  (encrypted)
---DISK---
Filesystem   1024-blocks      Used Available Capacity  Mounted on
/dev/disk3s1s1   971350180  12345678 800000000     2%  /
---SERVICES---
0
---DOCKER---
---PS---
pid %cpu %mem command
  501  10.2  2.3 /usr/libexec/WindowServer -daemon
  812   4.4  1.1 /usr/sbin/coreaudiod
''';

void main() {
  group('buildMetricsCommand', () {
    final command = buildMetricsCommand();

    test('prints every delimited section in order', () {
      const headers = <String>[
        '---LOAD---',
        '---MEM---',
        '---DISK---',
        '---SERVICES---',
        '---DOCKER---',
        '---PS---',
      ];
      var previous = -1;
      for (final header in headers) {
        final index = command.indexOf(header);
        expect(index, greaterThan(previous), reason: 'missing $header');
        previous = index;
      }
    });

    test('never fails when a probe or tool is missing', () {
      expect(command, contains('2>/dev/null'));
      expect(command, contains('|| true'));
      expect(command, contains('command -v systemctl'));
      expect(command, contains('command -v docker'));
      expect(command, contains('printf \'%s\\n\' 0'));
      expect(command, contains(r'{{.Names}}|{{.Image}}|{{.Status}}'));
    });

    test('reads Linux or macOS CPU, memory and swap sources', () {
      expect(command, contains('/proc/meminfo'));
      expect(command, contains(r'sysctl -n hw.ncpu'));
      expect(command, contains('vm_stat'));
      expect(command, contains('vm.swapusage'));
      expect(command, contains('df -Pk /'));
      expect(command, contains('systemctl list-units --state=failed'));
    });
  });

  group('ServerMetrics.parse — Linux', () {
    late ServerMetrics metrics;

    setUp(() {
      metrics = ServerMetrics.parse(_linuxSample);
    });

    test('reads load, CPU count and uptime', () {
      expect(metrics.load1, 0.15);
      expect(metrics.load5, 0.21);
      expect(metrics.load15, 0.18);
      expect(metrics.cpuCount, 4);
      expect(metrics.uptimeText, '12 days, 3:47');
    });

    test('reads memory and swap from /proc/meminfo', () {
      expect(metrics.memoryTotalKb, 3884376);
      expect(metrics.memoryUsedKb, 3884376 - 2451000);
      expect(metrics.swapTotalKb, 102400);
      expect(metrics.swapUsedKb, 20480);
      expect(metrics.memoryPercent, closeTo(36.9, 0.1));
    });

    test('reads root filesystem usage', () {
      expect(metrics.diskTotalKb, 30237632);
      expect(metrics.diskUsedKb, 12857344);
      expect(metrics.diskPercent, closeTo(42.52, 0.01));
    });

    test('reads services, docker containers and top processes', () {
      expect(metrics.failedServices, 1);
      expect(metrics.hasDocker, isTrue);
      expect(metrics.dockerContainers, hasLength(2));
      expect(metrics.dockerContainers.first.name, 'home-assistant');
      expect(
        metrics.dockerContainers.first.image,
        'ghcr.io/home-assistant/home-assistant:stable',
      );
      expect(metrics.dockerContainers.first.status, 'Up 6 days (healthy)');

      expect(metrics.processes, hasLength(6));
      final top = metrics.processes.first;
      expect(top.pid, 842);
      expect(top.cpuPercent, 12.4);
      expect(top.memPercent, 8.2);
      expect(top.command, 'node /opt/homebridge/bin/homebridge');
    });

    test('builds a one-line CPU summary', () {
      expect(metrics.cpuSummary, '4 cores · load 0.15 0.21 0.18');
    });
  });

  group('ServerMetrics.parse — macOS', () {
    late ServerMetrics metrics;

    setUp(() {
      metrics = ServerMetrics.parse(_macSample);
    });

    test('reads load averages with the plural label', () {
      expect(metrics.load1, 0.42);
      expect(metrics.load5, 0.35);
      expect(metrics.load15, 0.31);
      expect(metrics.cpuCount, 8);
      expect(metrics.uptimeText, '6 days, 4:12');
    });

    test('derives memory from hw.memsize and vm_stat pages', () {
      expect(metrics.memoryTotalKb, 16777216);
      expect(metrics.memoryUsedKb, 4960000);
      expect(metrics.memoryPercent, closeTo(29.56, 0.01));
    });

    test('reads swap from vm.swapusage', () {
      expect(metrics.swapTotalKb, 2097152);
      expect(metrics.swapUsedKb, 524800);
    });

    test('parses disk, services and processes', () {
      expect(metrics.diskTotalKb, 971350180);
      expect(metrics.diskUsedKb, 12345678);
      expect(metrics.failedServices, 0);
      expect(metrics.hasDocker, isFalse);
      expect(metrics.processes, hasLength(2));
      expect(metrics.processes.first.pid, 501);
      expect(
        metrics.processes.first.command,
        '/usr/libexec/WindowServer -daemon',
      );
    });
  });

  group('ServerMetrics.parse — robustness', () {
    test('tolerates CRLF and padded section headers', () {
      final crlf = _linuxSample
          .replaceAll('\n', '\r\n')
          .replaceAll('---LOAD---', '  ---LOAD---  ')
          .replaceAll('---PS---', '\t---PS---\t');
      final metrics = ServerMetrics.parse(crlf);
      expect(metrics.load1, 0.15);
      expect(metrics.memoryTotalKb, 3884376);
      expect(metrics.processes, hasLength(6));
    });

    test('returns empty metrics when every section is missing', () {
      for (final output in <String>['', '   \n  \n', 'command not found']) {
        final metrics = ServerMetrics.parse(output);
        expect(metrics.load1, isNull);
        expect(metrics.cpuCount, isNull);
        expect(metrics.uptimeText, isNull);
        expect(metrics.memoryTotalKb, isNull);
        expect(metrics.memoryUsedKb, isNull);
        expect(metrics.diskTotalKb, isNull);
        expect(metrics.failedServices, isNull);
        expect(metrics.dockerContainers, isEmpty);
        expect(metrics.processes, isEmpty);
        expect(metrics.memoryPercent, isNull);
        expect(metrics.diskPercent, isNull);
        expect(metrics.hasDocker, isFalse);
        expect(metrics.cpuSummary, '—');
      }
    });

    test('keeps the sections that are present', () {
      const output = '''
---LOAD---
up 3 days, load average: 1.00, 0.50, 0.25
---DISK---
Filesystem 1024-blocks Used Available Capacity Mounted on
/dev/sda1 1000 250 750 25% /
''';
      final metrics = ServerMetrics.parse(output);
      expect(metrics.load1, 1.0);
      expect(metrics.load5, 0.5);
      expect(metrics.load15, 0.25);
      expect(metrics.uptimeText, '3 days');
      expect(metrics.cpuCount, isNull);
      expect(metrics.memoryTotalKb, isNull);
      expect(metrics.diskPercent, 25.0);
      expect(metrics.memoryPercent, isNull);
      expect(metrics.cpuSummary, 'load 1.00 0.50 0.25');
    });

    test('ignores malformed rows and the ps header', () {
      const output = '''
---DOCKER---
name|image|status
nginx|nginx:latest|Up 2 hours
broken line
---PS---
pid %cpu %mem command
not a process row
900 3.5 0.5 /bin/sh -c sleep 1
''';
      final metrics = ServerMetrics.parse(output);
      expect(metrics.dockerContainers, hasLength(1));
      expect(metrics.dockerContainers.single.name, 'nginx');
      expect(metrics.processes, hasLength(1));
      expect(metrics.processes.single.pid, 900);
    });

    test('uses the supplied collection time', () {
      final now = DateTime.utc(2026, 12, 3, 10, 30);
      expect(ServerMetrics.parse(_linuxSample, now: now).collectedAt, now);
    });
  });

  group('ServerMetrics.demo', () {
    final now = DateTime.utc(2026, 12, 3, 10, 30);
    final demo = ServerMetrics.demo(now: now);

    test('has Raspberry Pi-like hardware values', () {
      expect(demo.cpuCount, 4);
      expect(demo.load1, 0.42);
      expect(demo.load5, 0.35);
      expect(demo.load15, 0.31);
      expect(demo.uptimeText, '6 days, 4:12');
      expect(demo.memoryTotalKb, 3884376);
      expect(demo.memoryUsedKb, 1298432);
      expect(demo.swapTotalKb, 102400);
      expect(demo.swapUsedKb, 20480);
      expect(demo.diskTotalKb, 30237632);
      expect(demo.diskUsedKb, 12857344);
      expect(demo.failedServices, 0);
      expect(demo.collectedAt, now);
    });

    test('has realistic derived values', () {
      expect(demo.memoryPercent, closeTo(33.43, 0.01));
      expect(demo.diskPercent, closeTo(42.52, 0.01));
      expect(demo.cpuSummary, '4 cores · load 0.42 0.35 0.31');
      expect(demo.hasDocker, isTrue);
      expect(demo.dockerContainers, hasLength(3));
      expect(demo.processes, hasLength(6));
      expect(demo.processes.first.pid, 842);
    });
  });

  group('immutable rows', () {
    test('DockerContainer and ProcessInfo compare by value', () {
      const container = DockerContainer(
        name: 'nginx',
        image: 'nginx:latest',
        status: 'Up 1 hour',
      );
      expect(
        container,
        const DockerContainer(
          name: 'nginx',
          image: 'nginx:latest',
          status: 'Up 1 hour',
        ),
      );
      expect(container.hashCode, isA<int>());

      const process = ProcessInfo(
        pid: 1,
        cpuPercent: 0.1,
        memPercent: 0.2,
        command: '/sbin/init',
      );
      expect(
        process,
        const ProcessInfo(
          pid: 1,
          cpuPercent: 0.1,
          memPercent: 0.2,
          command: '/sbin/init',
        ),
      );
    });
  });
}
