# Changelog

All notable changes to SSHLink are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Libreria di comandi pronta per Linux, macOS e Windows, con filtri per piattaforma e categoria
- Creazione di un comando direttamente da Quick commands, senza uscire dal terminale
- «Salva come snippet» da AI apre l'editor con nome, comando, descrizione e tag già compilati, da rivedere e modificare prima del salvataggio
- Generatore di comandi AI opzionale con API key dell'utente, rischio evidenziato e nessuna esecuzione automatica
- Import degli host da un file `~/.ssh/config`
- Blocco app con Face ID, Touch ID o PIN e auto-lock configurabile
- Le password e gli input nascosti non vengono salvati nella cronologia; le voci si possono eliminare singolarmente
- Notifica locale quando una sessione SSH resta aperta in background, inviata prima della sospensione e con un identificativo nuovo a ogni passaggio
- Le tab SSH aperte vengono salvate e ripristinate al riavvio, con riconnessione automatica al rientro
- tmux viene preparato automaticamente su Linux e macOS (build statica in `~/.sshlink/bin`), così al rientro si ritrova la stessa shell con i processi ancora attivi, senza installare nulla sul server
- Decodifica UTF-8 in streaming per output remoto con caratteri multibyte
- Pressione prolungata per selezionare il testo del terminale, maniglie trascinabili e barra Copia/Seleziona tutto
- Suggerimenti di comandi mentre si scrive, presi da cronologia, snippet e libreria, attivabili nelle impostazioni
- Privacy manifest iOS, dichiarazione di export compliance, consenso AI esplicito e link alla privacy policy
- Build Android release con R8 e regole ProGuard per le notifiche locali
- Pulsante Copia/Incolla sempre visibile nell'header del terminale, con Copia selezione, Seleziona tutto e Incolla
- Le notifiche di sessione includono anche le tab aperte non più connesse, vengono richieste al primo collegamento e sono attive di default
- Testi selezionabili nella scheda Connection info, per copiare IP, hostname e comandi
- Su iOS la selezione del terminale apre il vero menu di sistema con Copy, Paste e Select All
- Allegati con fotocamera, libreria foto o documenti tramite i picker nativi, come nelle app di messaggistica
- Suggerimenti ampliati con un dizionario dei comandi più comuni, oltre a cronologia, snippet e libreria
- I suggerimenti leggono la riga di prompt reale dal buffer, quindi funzionano con tmux e dopo correzioni; restano completamente locali e non usano l'AI
- Cinque font da programmazione inclusi e selezione del font del terminale, con import di .ttf/.otf esterni
- Tema terminale Custom con tutti i colori modificabili, import/export JSON e condivisione dello schema
- I suggerimenti includono i comandi disponibili sul server, letti da `compgen -c`, senza AI
- Export della configurazione SSH per riusare gli host con OpenSSH
- Protezione dal data loss del vault: niente rigenerazione silenziosa della chiave, backup del blob corrotto e blocco della sovrascrittura
- Export dei segreti annullabile senza fallback in chiaro; il ripristino senza segreti disattiva l'app lock e ricarica font e tema
- Al rientro vengono riconnesse solo le sessioni cadute
- Le richieste AI richiedono HTTPS fuori dalla rete locale; chiave Gemini in header
- Struttura SSHLink Pro: abbonamento mensile/annuale con in_app_purchase, paywall, ripristino acquisti e toggle di debug
- tmux session manager: elenco sessioni, attach, nuova sessione e kill (funzione Pro)
- Barra AI rapida sopra la tastiera con Paste e AI, attivabile o disattivabile, che prepara il comando senza eseguirlo
- Anteprima live completa del tema Custom con prompt, output, selezione, errori e colori ANSI; “Use this theme” applica il tema alle sessioni aperte e “Reset to Graphite” torna ai preset
- Scelta dell'ambito del tema: tutti gli host, solo il default per le nuove sessioni o host selezionati; le sessioni aperte si aggiornano subito
- Il box AI è più compatto, genera il comando al suo interno e lo inserisce con il tasto di invio
- “Terminal tips” aggiornato con tutte le funzioni: selezione, clipboard, AI, allegati, suggerimenti, tmux, temi, font, SFTP, tunnel, privacy
- Le impostazioni complete sono raggiungibili dal menu del terminale, senza uscire dall'host
- “Customize current theme” parte dal tema selezionato con tutti i colori già compilati: cambiandone uno diventa Custom
- Nel Keychain le impronte delle chiavi e dei known hosts sono mascherate (prime 4 e ultime 4) con un pulsante a occhio per mostrarle
- Demo sandbox più completa: filesystem realistico (Desktop, Documents, Downloads, GitHub…), cd/ls -la/tree/cat/mkdir/touch/rm, neofetch e fastfetch, top/ps, rete, Docker, git, systemd, apt, sudo e tmux; all'avvio mostra le caratteristiche della macchina come fastfetch, l'help è in colonna singola e ls elenca un file per riga con colori da terminale
- Lo scroll del terminale non viene più convertito in PgUp/PgDn su una shell normale: si scorre davvero lo storico locale; i tasti pagina restano solo per le TUI a schermo intero
- Modalità History nel key bar: swipe up/down per richiamare i comandi precedenti senza perdere lo scroll normale
- tmux viene avviato senza alternate screen (`terminal-overrides`), così lo scroll usa lo scrollback locale come nella demo e non serve la copy-mode che cattura la tastiera
- Lo scroll non apre più la tastiera: si apre solo con l'icona tastiera o toccando un campo di testo; al tap sul terminale resta il comportamento standard
- La demo sandbox conta come sessione attiva per le notifiche: uscendo dall'app si riceve la stessa notifica di un host reale
- Demo sandbox visibile nella lista Hosts come una riga host, con lo stesso tap per aprire il terminale
- Demo con SFTP sul filesystem simulato, allegati, tmux manager simulato, ripristino della tab e notifiche come un host reale
- Voce “Persistent session (simulated)” nella demo: attiva il tmux simulato e conferma il ripristino della tab
- Help della demo su due colonne nei terminali larghi e una colonna su telefono, come un help Linux
- L'help e gli output multiriga della demo usano CRLF, quindi restano incolonnati a sinistra
- Output demo: ogni riga viene normalizzata in CRLF, quindi help e riepiloghi restano incolonnati a sinistra
- La barra AI genera inline, ha il tasto per inserire e quello per salvare come snippet con i campi precompilati; niente più pulsante Paste ridondante
- Ambito del tema selezionabile: tutti gli host, solo default o host scelti; le sessioni aperte si aggiornano subito
- Menu di selezione ridisegnato in stile iOS con Copy, Paste, Select All e AI; overlay nativo disattivato per evitare blocchi
- Notifiche di sessione: delegate iOS impostato e stato del permesso visibile nelle impostazioni

- “New window” crea una sessione tmux separata e persistente per ogni finestra, con ripristino di tutte le tab e della finestra attiva al riavvio
- La demo sandbox supporta più finestre indipendenti con filesystem condiviso, “New window” nel menu host e nel terminale, e storico tmux simulato
- Pro attivo automaticamente nelle build di anteprima; il paywall mostra sempre piani, prezzi e confronto Free/Pro anche con l’abbonamento attivo
- Jump host / ProxyJump con catene tra host salvati, verifica host key e password per ogni salto (Pro)
- Dashboard server con load, CPU, memoria, disco, uptime, servizi falliti, container Docker e processi principali (Pro)
- Multi-exec su più host con output separato, durata e stato per ogni server (Pro)
- Registrazione sessione con transcript pulito, export e condivisione dal terminale (Pro)
- Storico completo della sessione da `tmux capture-pane`, con ricerca, copia, condivisione e pulsante dedicato nel terminale
- Scrollback completo con tmux control mode (`tmux -CC`): il terminale riceve il flusso raw del pane, semina lo storico con `capture-pane` a ogni riconnessione e ripristina lo stato alternate-screen delle TUI
- Le TUI OpenCode ricevono i tasti di scroll `Ctrl+Alt+Y/E` invece degli eventi mouse che la loro viewport ignora
- Widget iOS e Android con accesso rapido alla demo, Live Activity su iOS per le sessioni attive e App Intents/Shortcuts per aprire SSHLink
- Export e salvataggi con dialogo nativo: backup, SSH config, tema, chiave privata, download SFTP, transcript e registrazioni chiedono sempre dove salvare
- Spaziature uniformate in Sessions, Impostazioni e nelle schermate Pro; Terminal tips e Keyboard shortcuts sono raggiungibili anche dalle impostazioni

### Changed

- Moduli e dialoghi si alzano sopra la tastiera e restano scrollabili
- Scorrendo una lista o un modulo la tastiera si chiude automaticamente
- Scroll riga per riga nelle TUI che supportano scorciatoie dedicate, più fluido di un salto pagina

## [1.0.0] — 2026-12-01

First public release.

### Added

- Native SSH sessions with password, private-key and keyboard-interactive auth
- xterm-256color terminal with scrollback, selection, copy/paste and tabs
- Apple-style mobile key bar with sticky `⌃` `⌥` `⇧` `⌘`, `⌃C`, `↵` and a `Fn` panel
- Mac-like app shortcuts: `⌘C`, `⌘V`, `⌘A`, `⌘K`, `⌘W`, `⌘T`
- 15 terminal palettes plus **System**, with OSC 10/11/12 colour replies for TUIs
- SFTP browser with text/image preview, upload, download, rename, mkdir and delete
- Local, remote and SOCKS5 port forwarding with live counters
- Ed25519 key generation, OpenSSH/RSA/EC import, public-key copy and private-key export
- Known hosts with trust-on-first-use and changed-key blocking warnings
- Remote device detection (`whoami`, `hostname`, `hostname -I`, optional `ifconfig.me`)
- Snippets with variables, searchable command history and quick commands
- Encrypted local vault (AES-256-GCM) with keychain or `0600` fallback
- JSON backup and restore, with or without secrets
- Demo sandbox that works without a server
- Responsive phone tab bar and desktop sidebar
- Italian and English README, privacy policy and store metadata

### Platforms

- iOS 15+
- Android 7.0+ (API 24), target API 36
- macOS 12+
- Windows and Linux targets generated
