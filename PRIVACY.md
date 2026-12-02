# SSHLink Privacy Policy

**Effective date: 1 December 2026**

SSHLink is a local-first SSH client. It does not require an account and does not
send your data to the developer.

## Data stored on your device

SSHLink stores the information you enter — hosts, usernames, ports, groups, tags,
snippets, command history and settings — in the app's local support directory.
Passwords, private keys and key passphrases are encrypted with AES-256-GCM; the
encryption key is kept in the device keychain when available, otherwise in a
`0600` key file.

This data never leaves your device unless you explicitly export a backup or a key.

## Network connections

SSHLink connects only to the SSH servers you configure. When the optional
"Detect public IP" setting is enabled, the app runs `curl ifconfig.me` (with
`api.ipify.org` as fallback) **on the remote server** to read that server's public
address. No request is sent to the developer.

There is no analytics, telemetry, crash reporting, advertising, tracking or cloud
sync. The app does not collect or share personal data.

## AI command generation (optional)

The AI command generator is **disabled by default**. If you enable it and add your
own API key, the text you type and the operating system you select are sent to the
provider you configure (for example an OpenAI-compatible endpoint, OpenRouter or a
local Ollama instance). The API key is stored in the encrypted vault and sent only
to that provider. Terminal output, hostnames, IP addresses and SSH keys are not
sent. This app never runs the generated command automatically. The provider's own
privacy policy applies to that request.

## App lock and notifications

If you enable the app lock, SSHLink stores only a salted hash of your PIN in the
encrypted vault and asks the operating system for Face ID, Touch ID or the device
passcode. The PIN is never sent anywhere. Session notifications are generated
locally on your device; SSHLink does not use a push service and does not send
session details to the developer.

## Backups and exports

Backups and private-key exports are created only when you ask for them, and are
written to the location you choose. You are responsible for protecting those files.

## Data deletion

You can delete hosts, keys, snippets and history inside the app, or remove all
local data by uninstalling SSHLink. Because no data is stored on a developer
server, there is nothing else to delete.

## Children

SSHLink is a developer tool and is not directed to children under 13.

## Changes

If this policy changes, the new version will be published at this URL with an
updated effective date.

## Contact

Henry G. — [henry8913@hotmail.it](mailto:henry8913@hotmail.it) —
[henrydev.it](https://henrydev.it/)

---

# Informativa sulla privacy di SSHLink

**Data di entrata in vigore: 1 dicembre 2026**

SSHLink è un client SSH local-first. Non richiede un account e non invia i tuoi
dati allo sviluppatore.

I dati che inserisci (host, utenti, porte, gruppi, tag, snippet, cronologia e
impostazioni) restano nella directory locale dell'app. Password, chiavi private e
passphrase sono cifrate con AES-256-GCM; la chiave è nel keychain del dispositivo
quando disponibile, altrimenti in un file `0600`.

L'app si connette solo ai server SSH che configuri. Se l'opzione "Detect public
IP" è attiva, esegue `curl ifconfig.me` (con `api.ipify.org` come fallback) **sul
server remoto** per leggere l'indirizzo pubblico di quel server. Nessuna richiesta
viene inviata allo sviluppatore.

Non ci sono analytics, telemetria, crash reporting, pubblicità, tracking o
sincronizzazione cloud. L'app non raccoglie né condivide dati personali.

Backup ed export delle chiavi vengono creati solo su tua richiesta, nella
posizione che scegli. Sei responsabile della protezione di quei file.

Puoi eliminare host, chiavi, snippet e cronologia dall'app, oppure rimuovere tutti
i dati locali disinstallando SSHLink. Non essendoci dati su server dello
sviluppatore, non c'è altro da cancellare.

SSHLink è uno strumento per sviluppatori e non è destinato a bambini sotto i 13
anni.

Per domande: Henry G. — [henry8913@hotmail.it](mailto:henry8913@hotmail.it) —
[henrydev.it](https://henrydev.it/)
