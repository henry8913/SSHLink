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

```
b53a1c292dba4de7707840fe9d6ff2b2591f399abae77603d948f3e515442b5e  SSHLink-1.0.0.apk
b1484e86cc766457d1ac14593cc18f9728c5522dc4be67c377b357ca0c97c47c  SSHLink-1.0.0.aab
```
