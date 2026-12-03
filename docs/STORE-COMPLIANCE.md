# Store compliance — SSHLink

Checklist operativa per pubblicare SSHLink su App Store e Google Play.
La parte automatica è coperta dal playbook pubblico
[mjmirza/app-store-compliance](https://github.com/mjmirza/app-store-compliance):
si clona una volta e si esegue lo scanner prima di ogni submit. Blocca il rilascio
se trova un rischio critico.

## Stato dello scan

Ultima esecuzione: 3 dicembre 2026

```text
Summary. critical=0 high=0 medium=3
```

Corretto:

- privacy manifest iOS con le required-reason API (UserDefaults, timestamp, spazio disco)
- `ITSAppUsesNonExemptEncryption` in `ios/Runner/Info.plist`
- privacy policy raggiungibile da Impostazioni → About → Privacy
- consenso esplicito prima della prima richiesta AI
- controllo dinamico dei permessi notifiche con motivazione
- R8 + regole ProGuard nella build Android release
- placeholder `example.com` rimossi dalla libreria comandi

Da fare manualmente (non verificabile da uno scanner):

1. questionario età 2026 in App Store Connect
2. 12 tester per 14 giorni consecutivi su Play Console (account personale)
3. compilare privacy label e Data safety con i dati reali del build

## Prima della submission — Apple

- [ ] App Store Connect: app creata con bundle ID `com.sshlink.sshlink`
- [ ] Privacy policy URL: `https://henry8913.github.io/SSHLink/privacy.html`
- [ ] Support URL e marketing URL raggiungibili
- [ ] Privacy label: **Data Not Collected**; l'AI opzionale invia il prompt direttamente
      al provider scelto dall'utente, senza server SSHLink
- [ ] Export compliance: solo crittografia standard (SSH), `ITSAppUsesNonExemptEncryption = false`
- [ ] Age rating: questionario aggiornato 2026, nessun contenuto sensibile
- [ ] Screenshot per iPhone e iPad, descrizione, keyword e note di revisione
- [ ] Note di revisione: nessun account richiesto; usare **Demo sandbox** per provare
      il terminale senza un server, oppure credenziali di un host di test
- [ ] Build firmata con il team corretto e caricata su TestFlight
- [ ] Test su device reale: blocco app, selezione/copia, notifiche, ripresa sessione

## Prima della submission — Google Play

- [ ] Play Console: app creata, package `com.sshlink.sshlink`
- [ ] AAB firmato con la upload key (`android/key.properties`)
- [ ] Data safety: nessuna raccolta da parte dello sviluppatore; nessun tracker o pubblicità
- [ ] Content rating e target audience
- [ ] Dichiarazione pubblicità: nessun annuncio
- [ ] App access: nessun login; indicare la demo sandbox nelle istruzioni
- [ ] Privacy policy URL nella scheda store
- [ ] 12 tester per 14 giorni consecutivi prima della produzione (account personale)
- [ ] APK/AAB release con R8, test di notifiche e clipboard su un device Android

## Comandi utili

```bash
# Scarica lo scanner una volta
git clone https://github.com/mjmirza/app-store-compliance /tmp/app-store-compliance

# Scansione completa del progetto
bash /tmp/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh "$PWD"

# Build store
flutter build ipa --release
flutter build appbundle --release
```

Lo scanner riconosce anche i comandi di submit (`xcrun altool`, `fastlane`,
`eas submit`, `gradle bundleRelease`) e li blocca se il progetto non è a posto.
