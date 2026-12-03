# SSHLink 1.0.0 — prima release pubblica

Prima release pubblica di SSHLink: un workspace SSH privato e local-first per iOS,
Android, macOS, Windows e Linux.

## In evidenza

- Terminale xterm-256color reale con tab, scrollback, selezione e copia/incolla
- Key bar mobile in stile Apple con `⌃` `⌥` `⇧` `⌘` sticky, `⌃C`, `↵` e pannello `Fn`
- Scorciatoie come su Mac: `⌘C`, `⌘V`, `⌘A`, `⌘K`, `⌘W`, `⌘T`
- 15 palette del terminale più **System**, con risposte OSC 10/11/12 per le TUI
- Browser SFTP con anteprima, upload, download, rinomina, cartelle ed eliminazione
- Port forwarding locale, remoto e SOCKS5 con contatori live
- Generazione chiavi Ed25519, import OpenSSH/RSA/EC ed export della chiave privata
- Known hosts con trust-on-first-use e avviso bloccante se la chiave cambia
- Rilevamento di utente, hostname e IP del server
- Snippet, cronologia ricercabile e comandi rapidi
- Vault locale AES-256-GCM, nessun account e nessun cloud
- Generatore di comandi AI opzionale con API key dell'utente, rischio evidenziato e nessuna esecuzione automatica
- Import degli host da `~/.ssh/config`
- Blocco app con Face ID, Touch ID o PIN e auto-lock
- Notifica locale per sessioni SSH attive in background
- Sessioni persistenti: al rientro l'app riconnette tutte le tab e ritrova la stessa shell, con tmux preparato automaticamente su Linux e macOS
- Selezione del testo con pressione prolungata, maniglie e barra Copia
- Suggerimenti di comandi da cronologia, snippet, libreria e dizionario mentre si scrive
- Allegati da fotocamera, foto o documenti con i picker nativi
- Menu di sistema iOS Copy/Paste/Select All sulla selezione del terminale
- Cinque font da programmazione, import di font esterni e tema terminale completamente personalizzabile con import/export
- Demo sandbox utilizzabile senza un server

## Download

- **Android APK** — installazione diretta / sideload
- **Android AAB** — upload su Google Play
- **iOS** — compila dai sorgenti con Xcode (build per l'App Store in preparazione)
- **macOS** — `flutter build macos --release` oppure compila dai sorgenti

## Installare l'APK

1. Scarica `SSHLink-1.0.0.apk`
2. Se Android lo chiede, consenti l'installazione dal browser o dal file manager
3. Apri SSHLink e aggiungi un host, oppure tocca **Explore with a demo session**

## Compilare dai sorgenti

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Note

- iOS 15+, Android 7.0+ (API 24), macOS 12+
- Nessun analytics, nessuna telemetria, nessun account
- Chiavi e password restano solo nel vault locale cifrato

Changelog completo: [CHANGELOG.md](CHANGELOG.md) · Privacy:
[privacy.html](privacy.html)

## Checksums

I checksum SHA-256 degli artefatti sono allegati alla release come `SHA256SUMS.txt`.
