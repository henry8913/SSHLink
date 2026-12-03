# SSHLink Pro — piani e attivazione

## Modello

- **Free**: host illimitati, SSH, SFTP, tunnel, tmux, temi, font, snippet, cronologia, app lock, notifiche, AI con chiave dell'utente.
- **Pro**: tmux session manager, jump host/ProxyJump, dashboard server, multi-exec, registrazione ed export sessioni, widget iOS/Android, Live Activity e Shortcuts iOS. La sincronizzazione via file è in arrivo.
- Abbonamento **mensile** con rinnovo automatico, annullabile in qualsiasi momento.
- Nessun account: l'abilitazione è locale e viene ripristinata dagli store.

## Prezzi consigliati

| Piano | Prezzo | Note |
|---|---|---|
| Mensile | 4,99 € | prezzo pieno |
| Annuale | 44,99 € | circa tre mesi gratis |
| Prova | 7 giorni | configurata in App Store Connect / Play Console |

Se in futuro il Pro includerà un servizio cloud (relay, VPS, sync gestito), va separato in **Pro Cloud** a 9,99–14,99 €/mese per coprire i costi reali.

## Product ID

- `sshlink_pro_monthly`
- `sshlink_pro_yearly`

Devono essere creati come **auto-renewable subscription** nello stesso gruppo su App Store Connect e come subscription su Play Console.

## Attivazione store

1. App Store Connect → App → Monetization → Subscriptions → gruppo `SSHLink Pro`.
2. Creare i due prodotti con prezzi e localizzazioni (italiano e inglese).
3. Aggiungere la prova gratuita di 7 giorni al prodotto mensile.
4. Play Console → Monetize → Subscriptions → stessi ID.
5. Compilare la sezione “App Store Review” con il valore continuativo del Pro.

Senza prodotti configurati il paywall mostra “Store non disponibile”; in build di debug è presente **Attiva Pro (debug)** per testare l’interfaccia.

## Test

- iOS: selezionare uno StoreKit Configuration locale nello schema Xcode per provare acquisto e rinnovo senza addebiti.
- Sandbox: usare un account Sandbox con il prezzo minimo reale (0,49 €/mese circa) per verificare ricevuta, restore e rinnovo.
- Android: licenza di test e account di test in Play Console.

## Limiti attuali

- L’entitlement è memorizzato localmente e ripristinato con `restorePurchases`; non c’è ancora validazione server della ricevuta.
- Se l’abbonamento scade mentre l’app è chiusa, il flag locale resta attivo fino al prossimo restore. Prima del lancio aggiungere una data di scadenza e una verifica periodica.
- La regola App Store 3.1.2 richiede valore continuativo: il Pro deve continuare a ricevere funzioni e supporto, non essere solo uno sblocco statico.
