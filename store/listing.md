# Store listing copy

Ready-to-paste copy for App Store Connect and Google Play Console. Keep the
Italian and English versions in sync when the app changes.

## Identifiers

| Field | Value |
| --- | --- |
| App name | SSHLink |
| iOS bundle ID | `com.sshlink.sshlink` |
| Android application ID | `com.sshlink.sshlink` |
| Version | `1.0.0` (build 1) |
| Category (iOS) | Developer Tools |
| Category (Play) | Tools |
| Price | Free |
| Ads | No |
| In-app purchases | No |
| Account required | No |

## URLs

| Field | Value |
| --- | --- |
| Privacy policy | `https://henry8913.github.io/SSHLink/privacy.html` |
| Support | `https://github.com/henry8913/SSHLink/issues` |
| Marketing | `https://github.com/henry8913/SSHLink` |
| Copyright | `2026 Henry G.` |

> Enable GitHub Pages on the repository (branch `main`, folder `/`) so the
> privacy URL above resolves to `privacy.html`. If you prefer your own domain,
> host the same file at `https://henrydev.it/sshlink/privacy` and update this
> table and both store consoles.

## Italiano

**Nome**
SSHLink

**Sottotitolo (30)**
SSH, SFTP e tunnel senza cloud

**Testo promozionale (170)**
Il tuo workspace SSH privato: terminale reale, SFTP, port forwarding e chiavi, con vault locale cifrato. Nessun account, nessun cloud.

**Descrizione breve Play (80)**
Client SSH privato con terminale, SFTP, tunnel e chiavi. Nessun account, nessun cloud.

**Parole chiave (100)**
ssh,client ssh,terminale,sftp,tunnel,port forwarding,server,linux,chiavi,devops,terminale ssh

**Descrizione completa**
SSHLink è un client SSH locale-first per iPhone, iPad, Android e desktop. Nessun account, nessun cloud: host, chiavi e cronologia restano sul tuo dispositivo.

TERMINALE VERO
• emulazione xterm-256color con scrollback, selezione e copia/incolla
• più sessioni in tab, ognuna con il proprio tema e dimensione del testo
• tastiera mobile in stile Apple con ⌃ ⌥ ⇧ ⌘, ⌃C, Invio e pannello Fn (F1–F12, frecce, Home/End, simboli)
• scorciatoie da Mac: ⌘C copia, ⌘V incolla, ⌘A seleziona tutto, ⌘K pulisce, ⌘W chiude la tab, ⌘T nuova tab

FILE E RETE
• browser SFTP con anteprima di testo e immagini, upload, download, rinomina, cartelle ed eliminazione
• port forwarding locale, remoto e SOCKS5 con contatori live
• allega un file al terminale con un tocco: viene caricato via SFTP e il percorso viene inserito nel prompt

CHIAVI E SICUREZZA
• genera chiavi Ed25519, importa chiavi OpenSSH/RSA/EC, copia la chiave pubblica ed esporta quella privata
• known hosts con trust-on-first-use e avvisi bloccanti se una chiave cambia
• rilevamento automatico di utente, hostname e IP del server
• vault locale cifrato con AES-256-GCM e chiave nel keychain del dispositivo

AI OPZIONALE
• genera un comando descrivendo cosa vuoi fare, con la tua API key
• nessuna esecuzione automatica: il comando si copia, si inserisce o si salva
• rischio evidenziato per i comandi distruttivi
• chiave cifrata nel vault, nessun server SSHLink

SICUREZZA
• blocco app con Face ID, Touch ID o PIN
• notifica locale quando una sessione SSH resta aperta in background

COMODITÀ
• snippet con variabili e cronologia comandi ricercabile
• backup e ripristino JSON, con o senza segreti
• 15 palette del terminale più System, con temi chiari e scuri
• demo sandbox per provare l'app senza un server

SSHLink non raccoglie dati, non ha pubblicità e non richiede un account. Le uniche connessioni di rete sono verso i server SSH che configuri.

**Note per la revisione**
L'app non richiede credenziali: dalla schermata iniziale tocca "Explore with a demo session" per provare terminale e comandi senza un server. Il permesso Rete locale serve solo per connettersi a host sulla LAN.

L'AI è opzionale e disattivata per default. Se l'utente la abilita, inserisce la propria API key e il prompt viene inviato al provider scelto dall'utente; SSHLink non ha un backend AI e non invia output del terminale, hostname, IP o chiavi.

## English

**Name**
SSHLink

**Subtitle (30)**
Private SSH, SFTP and tunnels

**Promotional text (170)**
Your private SSH workspace: a real terminal, SFTP, port forwarding and keys in a local encrypted vault. No account, no cloud.

**Short description (80)**
Private SSH client with terminal, SFTP, tunnels and keys. No account, no cloud.

**Keywords (100)**
ssh,ssh client,terminal,sftp,tunnel,port forwarding,server,linux,keys,devops,ssh terminal

**Full description**
SSHLink is a local-first SSH client for iPhone, iPad, Android and desktop. No account and no cloud: hosts, keys and history stay on your device.

A REAL TERMINAL
• xterm-256color emulation with scrollback, selection and copy/paste
• multiple sessions in tabs, each with its own theme and text size
• Apple-style mobile key bar with ⌃ ⌥ ⇧ ⌘, ⌃C, Return and a Fn panel (F1–F12, arrows, Home/End, symbols)
• Mac-like shortcuts: ⌘C copy, ⌘V paste, ⌘A select all, ⌘K clear, ⌘W close tab, ⌘T new tab

FILES AND NETWORK
• SFTP browser with text and image preview, upload, download, rename, folders and delete
• local, remote and SOCKS5 port forwarding with live counters
• attach a file to the prompt in one tap: it is uploaded over SFTP and its remote path is inserted

KEYS AND SECURITY
• generate Ed25519 keys, import OpenSSH/RSA/EC keys, copy the public key and export the private key
• known hosts with trust-on-first-use and blocking warnings when a key changes
• automatic detection of the server user, hostname and IP
• encrypted local vault with AES-256-GCM and the key stored in the device keychain

OPTIONAL AI
• describe a task and generate a command with your own API key
• nothing runs automatically: copy, insert or save it
• risk badge for destructive commands
• key encrypted in the vault, no SSHLink server

SECURITY
• app lock with Face ID, Touch ID or PIN
• local notification when an SSH session stays open in the background

CONVENIENCE
• snippets with variables and searchable command history
• JSON backup and restore, with or without secrets
• 15 terminal palettes plus System, with light and dark themes
• demo sandbox to try the app without a server

SSHLink collects no data, has no ads and needs no account. The only network connections are to the SSH servers you configure.

**Review notes**
No credentials are required. From the first screen tap "Explore with a demo session" to try the terminal and commands without a server. The Local Network permission is only used to reach hosts on your LAN.

AI is optional and disabled by default. If enabled, the user supplies their own API key and the prompt is sent to the provider they configure; SSHLink has no AI backend and does not send terminal output, hostnames, IPs or keys.
