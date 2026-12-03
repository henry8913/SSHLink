# SSHLink

**Un workspace SSH privato per iOS, Android, macOS, Windows e Linux — un solo codice Flutter, nessun account, nessun cloud.**

SSHLink è un client SSH originale e multipiattaforma, costruito attorno a un'interfaccia
calma e minimale: una tela neutra e calda, superfici grandi e arrotondate, un unico
accento ad alto contrasto e un terminale vero che sembra nato per il telefono.

<p align="center">
  <img src="./img/github-cover.png" width="100%" alt="SSHLink su iPhone: onboarding, terminale e host" />
</p>

<p align="center">
  <img src="https://img.shields.io/badge/App_Store-iOS-000000?logo=apple&logoColor=white&style=for-the-badge" height="34" alt="iOS — App Store" />
  <img src="https://img.shields.io/badge/Google_Play-Android-000000?logo=googleplay&logoColor=3DDC84&style=for-the-badge" height="34" alt="Android — Google Play" />
</p>

<p align="center">
  <a href="https://github.com/henry8913/SSHLink/releases"><img src="https://img.shields.io/badge/release-v1.0.0-C9F45B?style=for-the-badge&logo=github&logoColor=121316" height="26" alt="Release v1.0.0" /></a>
  <img src="https://img.shields.io/badge/license-MIT-121316?style=for-the-badge" height="26" alt="MIT license" />
  <img src="https://img.shields.io/badge/Flutter-3.50-02569B?style=for-the-badge&logo=flutter&logoColor=white" height="26" alt="Flutter 3.50" />
  <a href="https://github.com/henry8913/SSHLink/actions/workflows/ci.yml"><img src="https://github.com/henry8913/SSHLink/actions/workflows/ci.yml/badge.svg" height="26" alt="CI" /></a>
  <img src="https://img.shields.io/badge/PRs-welcome-C9F45B?style=for-the-badge&logoColor=121316" height="26" alt="PRs welcome" />
</p>

## Download

Le build della release sono su [GitHub Releases](https://github.com/henry8913/SSHLink/releases):
APK per Android, AAB per Google Play e build macOS. Le schede App Store e Google Play
sono in preparazione; fino ad allora iOS si compila dai sorgenti con le istruzioni qui sotto.

## In breve

- **Terminale SSH reale** — xterm-256color con password, chiave o keyboard-interactive, scrollback e selezione
- **Key bar in stile Apple** — `⌃` `⌥` `⇧` `⌘`, `⌃C`, `↵` e `fn`, con modifier sticky come su Mac
- **File e rete** — SFTP con anteprime e port forwarding locale, remoto e SOCKS5
- **Sicurezza locale** — vault AES-256-GCM, chiavi nel keychain, known hosts TOFU; nessun account e nessun cloud
- **Temi che seguono l'app** — 15 palette più System e una palette Custom modificabile colore per colore, con import/export
- **Font per programmare** — JetBrains Mono, Fira Code, IBM Plex Mono, Source Code Pro e Cascadia Code, più import di .ttf/.otf
- **AI opzionale** — genera comandi dal linguaggio naturale con la tua API key; nessuna esecuzione automatica
- **Blocco app** — Face ID, Touch ID o PIN anche con telefono sbloccato
- **Notifiche locali** — promemoria di sessione SSH attiva quando l’app va in background
- **Ripresa delle sessioni** — al rientro o al riavvio le tab SSH vengono riaperte e riconnesse automaticamente, con la stessa shell e gli stessi processi
- **SSHLink Pro** — abbonamento opzionale per jump host/ProxyJump, dashboard server, multi-exec, registrazione sessioni, tmux manager, widget e Live Activity; il core resta gratuito e senza account
- **tmux manager** — elenco, attach, nuova sessione e kill delle sessioni remote
- **Suggerimenti comandi** — mentre scrivi, SSHLink propone completamenti da cronologia, snippet e libreria, come un editor
- **Selezione e copia** — tieni premuto sul terminale per selezionare, con barra Copy/Paste/Select All/AI e maniglie blu
- **AI sopra la tastiera** — campo rapido “Ask AI to generate a command”, con Paste e AI, attivabile/disattivabile dalle impostazioni e senza esecuzione automatica
- **Allegati dal telefono** — fotocamera, libreria foto o documenti, con i picker nativi di iOS e Android

## Su desktop

Lo stesso vault cifrato, gli stessi host, sessioni e convenzioni del terminale, disposti
attorno a una sidebar persistente con più spazio per il terminale.

<p align="center">
  <img src="docs/screenshots/macos-hosts.png" width="620" alt="Host su macOS" />
</p>

## Funzionalità

**Terminale e tastiera**
- xterm-256color con scrollback, selezione, copia/incolla e ridimensionamento PTY
- key bar compatta con comandi rapidi `{}`, allega file e mostra/nascondi tastiera
- pannello `Fn` con F1–F12, Home/End/PgUp/PgDn, frecce, editing, controllo, simboli e password salvata
- scrollback con trascinamento touch o rotellina del mouse/trackpad

**Host, chiavi e sicurezza**
- import degli host da `~/.ssh/config` e export della configurazione per tornare a OpenSSH
- known hosts con trust-on-first-use e avviso bloccante se la chiave cambia
- generazione Ed25519, import di chiavi OpenSSH/RSA/EC, export della chiave privata su file o negli appunti
- rilevamento del server con `whoami`, `hostname`, `hostname -I` e `ifconfig.me` opzionale
- connection info con comando `ssh user@host -p port`, chiave pubblica e passaggi per `authorized_keys`
- vault AES-256-GCM con chiave nel keychain o fallback `0600`
- backup e ripristino JSON, con o senza segreti
- allega file via SFTP in `/tmp` con percorso inserito nel prompt

**AI opzionale**
- generazione di comandi con OpenAI, OpenRouter, Claude, Gemini o un endpoint compatibile
- API key cifrata nel vault e nessun server SSHLink
- rischio evidenziato, comando da copiare, inserire o salvare come snippet
- nessuna esecuzione automatica e nessun output del terminale inviato al provider

**Aspetto**
- cinque font monospaziata inclusi, con anteprima e selezione globale
- import di font esterni `.ttf`/`.otf` dal Files, caricati a runtime e salvati nell'app
- tema terminale Custom: sfondo, testo, cursore, selezione e 16 colori ANSI, con anteprima live; si può partire da un tema esistente e cambiare solo i colori che servono
- applicazione del tema a tutti gli host, solo ai nuovi o a host selezionati, con aggiornamento immediato delle sessioni aperte
- import/export di schemi colore in JSON, compatibile con i nomi dei temi Windows Terminal

**Selezione e suggerimenti**
- pressione prolungata su una parola per selezionarla, con maniglie trascinabili per estendere la selezione
- su iOS il menu contestuale è quello di sistema (Copy, Paste, Select All)
- barra contestuale con Copia, Seleziona tutto e chiusura, con vibrazione leggera
- suggerimenti di completamento da cronologia, snippet, libreria e dizionario dei comandi più usati, attivabili in Impostazioni → Terminale → Assistenza
- i suggerimenti sono locali al 100%: nessuna API key e nessuna chiamata AI, leggono solo la riga di prompt
- il completamento aggiunge solo i caratteri mancanti e non esegue mai il comando

**Sessioni persistenti**
- al rientro l'app riconnette tutte le tab aperte e rientra nella stessa shell remota
- su Linux e macOS SSHLink prepara tmux da solo in `~/.sshlink/bin/tmux` alla prima connessione, senza sudo, senza package manager e senza configurazione manuale
- se tmux è già installato sul server viene usato quello, senza caricare nulla
- directory corrente, installazioni e CLI (per esempio un LLM) restano attivi durante il blocco dello schermo
- alla riapertura dell'app le tab salvate vengono ricreate e riconnesse
- i server Windows non hanno un multiplexer equivalente: la tab viene riconnessa, ma i processi avviati nella shell precedente non possono sopravvivere

**File, rete e automazione**
- libreria di comandi pronta per Linux, macOS e Windows, con filtri per piattaforma e categoria
- crea un nuovo comando direttamente da Quick commands, senza uscire dal terminale
- browser SFTP: esplora, anteprima testo e immagini, upload, download, rinomina, cartelle ed eliminazione
- port forwarding locale (`-L`), remoto (`-R`) e dinamico SOCKS5 (`-D`) con contatori live
- snippet con `{{host}}`, `{{hostname}}`, `{{username}}`, `{{port}}`, `{{timestamp}}` e `{{env:NAME}}`
- cronologia comandi con ricerca e ri-esecuzione con un tocco
- più sessioni in tab, ognuna con palette e dimensione del testo indipendenti
- interfaccia responsive: tab bar flottante su telefono, sidebar su desktop
- demo sandbox con shell Linux simulata (filesystem, neofetch/fastfetch, top, rete, Docker, git, systemd, apt, tmux), SFTP sul filesystem demo, allegati e tmux manager per provare l'app senza server

## Struttura del progetto

```
lib/
  app.dart                     bootstrap, tema, provider, root gate
  core/theme/                  token di colore, tema, palette del terminale
  core/widgets/                card, pulsanti, campi, sheet, dialoghi, navigazione
  data/
    models/                    host, chiave, snippet, regola di forward, impostazioni
    app_state.dart             stato osservabile + persistenza + CRUD
    store.dart                 store JSON versionato, backup, import/export
    vault.dart                 vault dei segreti AES-256-GCM + fallback keychain
  ssh/
    terminal_session.dart      ciclo di vita SSH, PTY, bridge xterm, shell demo
    session_manager.dart       tab aperte e sessione attiva
    sftp_service.dart          operazioni SFTP
    forward_manager.dart       tunnel locali/remoti/dinamici
    key_tools.dart             generazione Ed25519 e import chiavi
    session_prompts.dart       hook per host-key e richiesta password
  screens/                     onboarding, host, terminale, SFTP, snippet,
                               forward, portachiavi, impostazioni, shell
test/                          test di modelli, crypto/chiavi e flussi UI
tool/ssh_smoke.dart            smoke test manuale di connettività SSH + SFTP
tool/build_release.sh          build locale di APK, AAB, macOS e checksum

android/ ios/ macos/ windows/ linux/   target nativi
store/                                 testi per gli store, checklist e screenshot
img/                                   cover GitHub, feature graphic e icone store
privacy.html                           informativa privacy pubblicabile
```

## Compilazione ed esecuzione

Requisiti: **Flutter 3.50+** e la toolchain della piattaforma che vuoi compilare.

```bash
flutter pub get
flutter analyze
flutter test
```

### macOS

```bash
flutter run -d macos
# oppure
flutter build macos --release
open build/macos/Build/Products/Release/SSHLink.app
```

Al primo avvio macOS chiede l'accesso alla **Rete locale**. Consentilo se ti connetti a
host sulla tua LAN (puoi riabilitarlo in Impostazioni di Sistema → Privacy e sicurezza →
Rete locale). Senza questo permesso SSH su internet funziona ancora, ma connessioni e
scoperta sulla LAN sono bloccate.

Il target macOS è in sandbox con accesso di rete in uscita, socket locali in ingresso
(per il port forwarding) e accesso ai file scelti dall'utente. Per una build firmata e
notarizzata, apri `macos/Runner.xcworkspace` in Xcode, scegli il tuo team e abilita
**Keychain Sharing** con `$(AppIdentifierPrefix)$(CFBundleIdentifier)` in entrambi i file
di entitlement. Finché quella capability non è presente, il vault ripiega in modo
trasparente su un file chiave `0600` accanto al vault cifrato (sempre AES-256-GCM a
riposo).

### iOS

```bash
open ios/Runner.xcworkspace          # dopo il primo pod install
flutter run -d "iPhone 18 Pro"       # simulatore
flutter build ipa --release          # device / App Store, richiede un signing team
```

In Xcode imposta il Team, un bundle identifier univoco se necessario, e avvia su un
dispositivo. Per gli host sulla LAN iOS chiede il permesso Rete locale alla prima
connessione; consentilo in Impostazioni → Privacy e sicurezza → Rete locale se è stato
negato.

### iOS: "In iOS 14+, debug mode Flutter apps can only be launched…"

È un limite standard di Flutter, non un errore di SSHLink. Le build debug usano la JIT
e iOS non permette di avviarle dalla home screen a freddo. Per aprire l'app dalla home
screen installa una build **profile** o **release**:

```bash
flutter run --release -d <device-id>
# oppure
flutter build ipa --release
```

In questo repository lo scheme condiviso **Runner** è già configurato con
**Run = Release**, quindi premendo Run in Xcode si installa una build che parte dalla
home screen. Riporta Run su **Debug** (o usa `flutter run`) quando ti servono hot
reload o debugger.

La release macOS viene copiata in `/Applications/SSHLink.app`. Se Finder o il Dock
mostrano ancora la vecchia icona, rimuovi la vecchia app/pin e trascina la nuova da
Applicazioni: macOS memorizza le icone per bundle identifier.

L'artwork delle icone è generato da `tool/generate_icons.py`; dopo averlo modificato
esegui `dart run flutter_launcher_icons` e reinstalla l'app, perché iOS memorizza le
icone della home screen.

Lo scrollback del terminale si muove con un trascinamento touch o con la rotellina del
mouse/trackpad. La key bar compatta espone i comandi rapidi `{}`, i tasti estesi `Fn`
(F1–F12, editing, controllo e simboli) e il controllo mostra/nascondi tastiera.

### Android

```bash
flutter run -d emulator-5554
flutter build apk --release
flutter build appbundle --release
```

Il manifest include già `INTERNET` e `ACCESS_NETWORK_STATE`. La firma release usa
`android/key.properties` e il keystore di upload quando sono presenti; senza di essi
ripiega sulla chiave debug. Per pubblicare crea il keystore, compila `key.properties`
(entrambi gitignored) e carica l'AAB su Play Console.

### Windows (da eseguire su una macchina Windows)

```powershell
flutter config --enable-windows-desktop
flutter pub get
flutter run -d windows
flutter build windows --release
```

### Linux (da eseguire su una macchina Linux)

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libsecret-1-dev
flutter config --enable-linux-desktop
flutter run -d linux
flutter build linux --release
```

`libsecret-1-dev` è richiesto da `flutter_secure_storage`; senza un secret service
attivo, SSHLink ripiega sul file chiave locale descritto sopra.

## Robustezza dei dati

- se la chiave del vault non è disponibile (ripristino del telefono, keychain svuotato) l'app **non genera una nuova chiave** e non sovrascrive il vault: mostra un errore e conserva il blob cifrato
- un vault corrotto viene copiato in `vault.bin.corrupt.<timestamp>` prima di qualsiasi intervento
- l'export di un backup con segreti non usa mai un fallback in chiaro nella memoria dell'app
- il rientro in primo piano riconnette solo le sessioni davvero cadute, senza uccidere quelle ancora attive
- le richieste AI non accettano endpoint in chiaro fuori dalla rete locale e la chiave Gemini viaggia in header, non nell'URL

## Privacy e conformità store

- `ios/Runner/PrivacyInfo.xcprivacy` dichiara le required-reason API usate (UserDefaults, timestamp e spazio su disco) e nessun tracciamento.
- `ITSAppUsesNonExemptEncryption` è impostato in `Info.plist`: SSHLink usa solo crittografia standard per l'autenticazione SSH e i tunnel.
- L'AI richiede un consenso esplicito la prima volta e indica provider e dati inviati; il prompt non contiene output del terminale, host o credenziali.
- La privacy policy completa è raggiungibile da Impostazioni → About → Privacy.
- La build Android release usa R8 con regole ProGuard per le notifiche locali.

La checklist completa per App Store Connect e Play Console è in
[`docs/STORE-COMPLIANCE.md`](docs/STORE-COMPLIANCE.md); piani e product ID sono in
[`docs/MONETIZATION.md`](docs/MONETIZATION.md).

## Modello di sicurezza

- Host, metadati delle chiavi, snippet e impostazioni vivono in un file JSON versionato
  nella directory di supporto dell'app.
- Password, chiavi private e passphrase vivono in `vault.bin`, cifrato con AES-256-GCM
  usando una chiave casuale a 256 bit.
- La chiave del vault è nel keychain della piattaforma (iOS/macOS/Android/Windows,
  Linux libsecret) quando disponibile, altrimenti in un file chiave `0600`.
- Le host key nuove usano un trust-on-first-use esplicito. Una chiave cambiata produce
  un avviso bloccante e non viene mai accettata in silenzio.
- Non esistono account, telemetria, sincronizzazione cloud o log remoti. L'unico traffico
  di rete è verso i server SSH che configuri, più l'eventuale smoke test manuale.
- L'AI è disattivata per default. Se la abiliti, solo il testo della richiesta e il sistema
  operativo scelto vengono inviati al provider configurato; chiave e prompt non passano
  da server SSHLink.
- Il blocco app salva solo un hash salato del PIN nel vault cifrato. Le notifiche di
  sessione sono locali: non esiste un servizio push e nessun dato viene inviato a SSHLink.

## Stato dei test

| Verifica | Risultato |
| --- | --- |
| `flutter analyze` | 0 errori, 0 warning |
| `flutter test` | 47 test offline passati (1 test di rete opzionale saltato) |
| Build + avvio macOS release | passato |
| Build + avvio simulatore iOS (iPhone 18 Pro Max, iOS 27) | passato |
| Build release iOS su device (firmata, arm64) | passato |
| Android APK + AAB release | passato |
| Smoke test SSH + SFTP (`tool/ssh_smoke.dart`) | passato |
| Sessione app end-to-end + SFTP (`SSHLINK_NETWORK_TESTS=1`) | passato |
| Windows / Linux | progetto generato; compila sul sistema target (vedi sopra) |

L'emulatore Android headless API 37 con 8 GB ha mostrato
l'onboarding dell'app ma il suo `system_server` ha prodotto ANR con rendering software;
l'APK in sé è stato compilato, installato e avviato. Usa l'emulatore con accelerazione
hardware di Android Studio per i test interattivi.

## 🤝 Contributi

SSHLink è open source e i contributi sono benvenuti: bug, idee, documentazione,
traduzioni e codice. Prima di aprire una pull request, leggi la guida.

- [Come contribuire](CONTRIBUTING.md) — setup, stile, test e DCO
- [Codice di condotta](CODE_OF_CONDUCT.md) — regole della community
- [Sicurezza](SECURITY.md) — segnalazioni private, mai in una issue pubblica

Per modifiche importanti apri prima una issue: così concordiamo l'approccio senza
farti perdere tempo. Le pull request devono passare `flutter analyze` e
`flutter test`.

Informativa privacy: [privacy.html](privacy.html) · Cronologia: [CHANGELOG.md](CHANGELOG.md).

## 👤 Autore

Progetto sviluppato da [Henry](https://github.com/henry8913).

## 📫 Contatti

<div align="center">

[![Website](https://img.shields.io/badge/-Website-000000?style=for-the-badge&logo=web&logoColor=white)](https://henrydev.it/)
[![LinkedIn](https://img.shields.io/badge/-LinkedIn-0A66C2?style=for-the-badge&logo=linkedin&logoColor=white)](https://linkedin.com/in/henry-k-grecchi-555454254)
[![Email](https://img.shields.io/badge/-Email-EA4335?style=for-the-badge&logo=gmail&logoColor=white)](mailto:henry8913@hotmail.it)
[![WhatsApp](https://img.shields.io/badge/-WhatsApp-25D366?style=for-the-badge&logo=whatsapp&logoColor=white)](https://api.whatsapp.com/send/?phone=393926936916&text&type=phone_number&app_absent=0)

</div>

<img src="./img/h_cover.jpg" alt="Cover" width="100%" />

---

## 📄 Licenza

Il codice è rilasciato sotto licenza [MIT](LICENSE): puoi usarlo, modificarlo e
ridistribuirlo, anche commercialmente, mantenendo l'avviso di copyright.

Il nome **SSHLink**, il logo e l'icona non sono coperti dalla licenza MIT e restano
marchi del progetto: i fork possono riutilizzare il codice, ma devono usare un nome
e un'identità visiva diversi.

I font inclusi sono Manrope (SIL OFL) e JetBrains Mono (SIL OFL); Flutter, DartSSH2
e xterm.dart mantengono le proprie licenze, visibili in Settings → Open source
licences.

Le build statiche di tmux usate per le sessioni persistenti provengono da
[tmux/tmux-builds](https://github.com/tmux/tmux-builds) e sono distribuite con licenza
ISC; i testi delle licenze sono in `assets/tmux/`.
