/// Curated commands that ship with SSHLink. They are added once per install;
/// deleting one does not bring it back on the next launch.
class StarterCommand {
  const StarterCommand({
    required this.name,
    required this.command,
    required this.description,
    required this.tags,
    this.favorite = false,
  });

  final String name;
  final String command;
  final String description;
  final List<String> tags;
  final bool favorite;
}

const starterCommands = <StarterCommand>[
  // Linux / Unix
  StarterCommand(
    name: 'Kernel and distro',
    command: r'uname -a && cat /etc/os-release',
    description: 'Kernel, architecture and Linux distribution.',
    tags: ['linux', 'system'],
  ),
  StarterCommand(
    name: 'Memory and swap',
    command: 'free -h',
    description: 'RAM and swap usage in a human-readable table.',
    tags: ['linux', 'system'],
  ),
  StarterCommand(
    name: 'Disk usage',
    command: 'df -h',
    description: 'Free space on every mounted filesystem.',
    tags: ['linux', 'macos', 'disk'],
  ),
  StarterCommand(
    name: 'Largest directories',
    command: 'du -sh * 2>/dev/null | sort -h | tail -20',
    description: 'The heaviest folders in the current directory.',
    tags: ['linux', 'disk'],
  ),
  StarterCommand(
    name: 'Top CPU processes',
    command: 'ps aux --sort=-%cpu | head -15',
    description: 'The processes using the most CPU right now.',
    tags: ['linux', 'process'],
  ),
  StarterCommand(
    name: 'Top memory processes',
    command: 'ps aux --sort=-%mem | head -15',
    description: 'The processes using the most memory right now.',
    tags: ['linux', 'process'],
  ),
  StarterCommand(
    name: 'Listening ports',
    command: 'ss -tulpn',
    description: 'TCP and UDP sockets with the owning process.',
    tags: ['linux', 'network'],
  ),
  StarterCommand(
    name: 'Network interfaces',
    command: 'ip -brief addr',
    description: 'Interfaces and assigned addresses.',
    tags: ['linux', 'network'],
  ),
  StarterCommand(
    name: 'Public IP',
    command: r'curl -fsS https://ifconfig.me',
    description: 'The public address of the server.',
    tags: ['linux', 'macos', 'network'],
  ),
  StarterCommand(
    name: 'DNS lookup',
    command: 'dig +short example.com',
    description: 'Resolve a hostname to its addresses.',
    tags: ['linux', 'macos', 'network'],
  ),
  StarterCommand(
    name: 'Ping test',
    command: 'ping -c 4 1.1.1.1',
    description: 'Check reachability and latency.',
    tags: ['linux', 'macos', 'network'],
  ),
  StarterCommand(
    name: 'Failed services',
    command: 'systemctl --failed',
    description: 'Systemd units that failed to start.',
    tags: ['linux', 'service'],
  ),
  StarterCommand(
    name: 'Service status',
    command: 'systemctl status {{env:SERVICE}}',
    description: 'State, PID and recent logs for a service.',
    tags: ['linux', 'service'],
  ),
  StarterCommand(
    name: 'Restart service',
    command: 'sudo systemctl restart {{env:SERVICE}}',
    description: 'Restart the service configured in the host environment.',
    tags: ['linux', 'service'],
  ),
  StarterCommand(
    name: 'Service logs',
    command: 'journalctl -u {{env:SERVICE}} -f -n 200',
    description: 'Follow the last 200 lines of a systemd unit.',
    tags: ['linux', 'logs'],
  ),
  StarterCommand(
    name: 'Boot errors',
    command: 'journalctl -b -p err',
    description: 'Errors recorded since the last boot.',
    tags: ['linux', 'logs'],
  ),
  StarterCommand(
    name: 'Recent logins',
    command: 'last -n 20',
    description: 'Last logins on the machine.',
    tags: ['linux', 'macos', 'security'],
  ),
  StarterCommand(
    name: 'Logged-in users',
    command: 'who',
    description: 'Users currently connected.',
    tags: ['linux', 'macos', 'security'],
  ),
  StarterCommand(
    name: 'SSH key fingerprint',
    command: r'ssh-keygen -lf ~/.ssh/id_ed25519.pub',
    description: 'Fingerprint of the default Ed25519 public key.',
    tags: ['linux', 'macos', 'ssh'],
  ),
  StarterCommand(
    name: 'Generate Ed25519 key',
    command: r'ssh-keygen -t ed25519 -C "{{username}}@{{host}}"',
    description: 'Create a new key with a useful comment.',
    tags: ['linux', 'macos', 'ssh'],
  ),
  StarterCommand(
    name: 'Copy SSH key',
    command: 'ssh-copy-id {{username}}@{{hostname}}',
    description: 'Install your public key on a server.',
    tags: ['linux', 'macos', 'ssh'],
  ),
  StarterCommand(
    name: 'Rsync upload',
    command: 'rsync -avz --progress ./ {{username}}@{{hostname}}:/tmp/',
    description: 'Copy the current folder to a remote host.',
    tags: ['linux', 'macos', 'files'],
  ),
  StarterCommand(
    name: 'Tar archive',
    command: r'tar -czf backup-$(date +%F).tar.gz {{env:APP_DIR}}',
    description: 'Create a dated tarball of an application directory.',
    tags: ['linux', 'files'],
  ),
  StarterCommand(
    name: 'Find large files',
    command: 'find / -xdev -type f -size +500M -print 2>/dev/null',
    description: 'Files larger than 500 MB on the root filesystem.',
    tags: ['linux', 'disk'],
  ),
  StarterCommand(
    name: 'Search in files',
    command: r'grep -RIn --exclude-dir=.git --exclude-dir=node_modules "{{env:SEARCH}}" .',
    description: 'Recursive search skipping Git and node_modules.',
    tags: ['linux', 'macos', 'files'],
  ),
  StarterCommand(
    name: 'Inode usage',
    command: 'df -i',
    description: 'Inode consumption per filesystem.',
    tags: ['linux', 'disk'],
  ),
  StarterCommand(
    name: 'Firewall status',
    command: 'sudo ufw status verbose',
    description: 'Rules and state of the UFW firewall.',
    tags: ['linux', 'network', 'security'],
  ),
  StarterCommand(
    name: 'APT updates',
    command: 'sudo apt update && apt list --upgradable',
    description: 'Refresh package lists and show available updates.',
    tags: ['linux', 'package'],
  ),
  StarterCommand(
    name: 'Journal errors',
    command: 'journalctl -p err -n 100 --no-pager',
    description: 'The last 100 error-priority journal entries.',
    tags: ['linux', 'logs'],
  ),
  StarterCommand(
    name: 'HTTP headers',
    command: 'curl -I https://example.com',
    description: 'Fetch response headers for a URL.',
    tags: ['linux', 'macos', 'web'],
  ),
  StarterCommand(
    name: 'HTTP status code',
    command: r'curl -o /dev/null -s -w "%{http_code}\n" https://example.com',
    description: 'Print only the HTTP status code.',
    tags: ['linux', 'macos', 'web'],
  ),
  StarterCommand(
    name: 'Nginx test',
    command: 'sudo nginx -t',
    description: 'Validate the Nginx configuration.',
    tags: ['linux', 'web'],
  ),
  StarterCommand(
    name: 'Nginx reload',
    command: 'sudo systemctl reload nginx',
    description: 'Reload Nginx without dropping connections.',
    tags: ['linux', 'web'],
  ),

  // Docker and Git
  StarterCommand(
    name: 'Docker stats',
    command: 'docker stats --no-stream',
    description: 'CPU, memory and network usage per container.',
    tags: ['docker', 'system'],
  ),
  StarterCommand(
    name: 'Docker compose logs',
    command: 'docker compose logs -f --tail=200',
    description: 'Follow the logs of a compose project.',
    tags: ['docker', 'logs'],
  ),
  StarterCommand(
    name: 'Docker images',
    command: 'docker images',
    description: 'Local images with size and tags.',
    tags: ['docker'],
  ),
  StarterCommand(
    name: 'Docker disk usage',
    command: 'docker system df',
    description: 'Space used by images, containers and volumes.',
    tags: ['docker', 'disk'],
  ),
  StarterCommand(
    name: 'Git status',
    command: 'git status -sb',
    description: 'Short branch and working tree status.',
    tags: ['git'],
  ),
  StarterCommand(
    name: 'Git log',
    command: 'git log --oneline --graph --decorate -20',
    description: 'Recent history as a compact graph.',
    tags: ['git'],
  ),
  StarterCommand(
    name: 'Git pull',
    command: 'git pull --ff-only',
    description: 'Update the branch only when it can fast-forward.',
    tags: ['git'],
  ),
  StarterCommand(
    name: 'Git fetch prune',
    command: 'git fetch --all --prune',
    description: 'Fetch all remotes and remove stale branches.',
    tags: ['git'],
  ),
  StarterCommand(
    name: 'Git branches',
    command: 'git branch -vv',
    description: 'Local branches with upstream and last commit.',
    tags: ['git'],
  ),
  StarterCommand(
    name: 'Git diff stat',
    command: 'git diff --stat',
    description: 'Summary of uncommitted changes.',
    tags: ['git'],
  ),

  // macOS
  StarterCommand(
    name: 'macOS version',
    command: 'sw_vers && uname -m',
    description: 'macOS release and CPU architecture.',
    tags: ['macos', 'system'],
  ),
  StarterCommand(
    name: 'Hardware info',
    command: 'system_profiler SPHardwareDataType',
    description: 'Model, chip and memory of the Mac.',
    tags: ['macos', 'system'],
  ),
  StarterCommand(
    name: 'Listening ports (macOS)',
    command: 'lsof -i -P -n | grep LISTEN',
    description: 'Listening sockets with the owning process.',
    tags: ['macos', 'network'],
  ),
  StarterCommand(
    name: 'Flush DNS',
    command: 'sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder',
    description: 'Clear the macOS DNS cache.',
    tags: ['macos', 'network'],
  ),
  StarterCommand(
    name: 'Homebrew outdated',
    command: 'brew update && brew outdated',
    description: 'Refresh Homebrew and list outdated packages.',
    tags: ['macos', 'package'],
  ),
  StarterCommand(
    name: 'Brew services',
    command: 'brew services list',
    description: 'Homebrew-managed background services.',
    tags: ['macos', 'service'],
  ),
  StarterCommand(
    name: 'macOS errors',
    command: r"log show --last 10m --style compact --predicate 'messageType == error'",
    description: 'Recent error messages from the unified log.',
    tags: ['macos', 'logs'],
  ),
  StarterCommand(
    name: 'Disk list',
    command: 'diskutil list',
    description: 'Disks, partitions and volumes.',
    tags: ['macos', 'disk'],
  ),
  StarterCommand(
    name: 'Software updates',
    command: 'softwareupdate -l',
    description: 'Available macOS updates.',
    tags: ['macos', 'package'],
  ),
  StarterCommand(
    name: 'Power status',
    command: 'pmset -g batt',
    description: 'Battery level and power source.',
    tags: ['macos', 'system'],
  ),

  // Windows PowerShell
  StarterCommand(
    name: 'Windows info',
    command: 'Get-ComputerInfo | Select-Object WindowsProductName,WindowsVersion,OsBuildNumber',
    description: 'Windows edition, version and build.',
    tags: ['windows', 'system'],
  ),
  StarterCommand(
    name: 'Top CPU processes (Windows)',
    command: 'Get-Process | Sort-Object CPU -Descending | Select-Object -First 15 Name,CPU,WorkingSet',
    description: 'Processes using the most CPU.',
    tags: ['windows', 'process'],
  ),
  StarterCommand(
    name: 'Running services (Windows)',
    command: r"Get-Service | Where-Object Status -eq 'Running' | Sort-Object Name",
    description: 'Services currently running.',
    tags: ['windows', 'service'],
  ),
  StarterCommand(
    name: 'Listening ports (Windows)',
    command: 'Get-NetTCPConnection -State Listen | Sort-Object LocalPort',
    description: 'TCP ports in listening state.',
    tags: ['windows', 'network'],
  ),
  StarterCommand(
    name: 'Test port',
    command: 'Test-NetConnection {{hostname}} -Port 443',
    description: 'Check whether a remote port is reachable.',
    tags: ['windows', 'network'],
  ),
  StarterCommand(
    name: 'IP configuration',
    command: 'ipconfig /all',
    description: 'Full network configuration.',
    tags: ['windows', 'network'],
  ),
  StarterCommand(
    name: 'DNS lookup (Windows)',
    command: 'Resolve-DnsName example.com',
    description: 'Resolve a hostname with PowerShell.',
    tags: ['windows', 'network'],
  ),
  StarterCommand(
    name: 'Disk volumes',
    command: 'Get-Volume | Format-Table DriveLetter,FileSystemLabel,SizeRemaining,Size',
    description: 'Volumes with free and total space.',
    tags: ['windows', 'disk'],
  ),
  StarterCommand(
    name: 'System errors (Windows)',
    command: r"Get-WinEvent -LogName System -MaxEvents 30 | Where-Object LevelDisplayName -eq 'Error'",
    description: 'Recent errors from the System event log.',
    tags: ['windows', 'logs'],
  ),
  StarterCommand(
    name: 'Installed updates',
    command: 'Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 15',
    description: 'Recently installed Windows updates.',
    tags: ['windows', 'package'],
  ),
  StarterCommand(
    name: 'Restart service (Windows)',
    command: 'Restart-Service -Name {{env:SERVICE}}',
    description: 'Restart a Windows service.',
    tags: ['windows', 'service'],
  ),
  StarterCommand(
    name: 'Winget upgrades',
    command: 'winget upgrade',
    description: 'Packages with an available update.',
    tags: ['windows', 'package'],
  ),
  StarterCommand(
    name: 'Firewall profiles (Windows)',
    command: 'Get-NetFirewallProfile | Select-Object Name,Enabled',
    description: 'State of the Windows firewall profiles.',
    tags: ['windows', 'security'],
  ),
];
