# 📚 Personal Library & Reading Journal

Applicazione mobile multipiattaforma sviluppata in **Flutter** e **Dart** per la gestione personalizzata della propria libreria digitale e il monitoraggio delle abitudini di lettura (*Reading Journal*), con persistenza locale relazionale su **SQLite** e arricchimento metadati tramite **REST API**.

---

## 🎯 Obiettivo del Progetto

L'applicazione consente all'utente di catalogare opere editoriali di diversa natura (**Libri, Fumetti/Manga e Riviste**), organizzarle per stati di lettura, creare liste tematiche personalizzate e tenere traccia dei progressi quotidiani attraverso sessioni di lettura cronometrate, raggiungimento di obiettivi annuali e statistiche avanzate.

---

## ✨ Funzionalità Principali

* **Catalogazione Multi-Formato:** Gestione unificata di *Libri*, *Fumetti* e *Riviste*, ciascuno con metriche specifiche (pagine, volumi/capitoli o numeri/uscite) e validazione dinamica dei progressi.
* **Stati di Lettura & Valutazione:** Organizzazione per stato (`Da leggere`, `In lettura`, `Completati`, `Abbandonati`), tracciamento della percentuale di avanzamento, assegnazione di valutazioni da $1$ a $5$ stelle e scrittura di note/recensioni personali.
* **Ricerca & Filtri Combinati:** Barra di ricerca testuale in tempo reale (su titolo, sottotitolo, autore ed editore) combinabile con filtri per tipologia, stato di lettura, genere e ordinamento dinamico.
* **Importazione Automatica via REST API (Google Books):** Ricerca online dei titoli tramite **Google Books API** con pre-compilazione automatica di metadati (titolo, autore, editore, anno, descrizione, numero di pagine, ISBN e copertina).
* **Liste Personalizzate (Relazione N:M):** Creazione e gestione di raccolte tematiche con supporto al riordino interno degli elementi (`ReorderableListView`).
* **Tracking & Sessioni di Lettura:**
  * **Cronometro Live:** Timer integrato con calcolo automatico delle pagine lette nella sessione.
  * **Inserimento Manuale:** Registrazione retroattiva di sessioni con aggiornamento automatico della pagina corrente dell'opera e cambio stato automatico a *"Completato"* al raggiungimento dell'ultima pagina.
* **Statistiche & Obiettivi Annuali:**
  * Configurazione dell'obiettivo annuale di lettura con barra di avanzamento e calcolo del ritmo necessario.
  * Griglia di **4 KPI** (*Libri completati*, *Pagine lette*, *Tempo totale di lettura*, *Voto medio*).
  * Grafico mensile comparativo (libri completati e pagine lette per mese) e ripartizione per generi.
* **Backup & Ripristino Portabile:** Esportazione dell'intero database SQLite in formato **JSON** con verifica dell'integrità strutturale in fase di importazione.

---

## 🏗️ Architettura Software

Il progetto adotta una **Layered Architecture (Architettura a Livelli)** combinata con il pattern **Repository**, garantendo una netta separazione delle responsabilità (*Separation of Concerns*) tra logica di persistenza, modelli di dominio e interfaccia utente:

```text
lib/
├── main.dart                     # Entry-point, configurazione tema e bootstrap SQLite/Seed
├── models/                       # Modelli di dominio (DTO) con serializzazione fromMap/toMap
│   ├── item.dart                 # Entità principale (Libro, Fumetto, Rivista)
│   ├── author.dart               # Entità Autore
│   ├── category.dart             # Entità Genere/Categoria
│   ├── reading_list.dart         # Liste personalizzate
│   ├── reading_session.dart      # Sessioni di lettura
│   └── yearly_goal.dart          # Obiettivi annuali
├── database/                     # Livello di persistenza SQLite
│   ├── database_helper.dart      # Singleton DB, definizione schema DDL e migrazioni
│   └── seed_data.dart            # Popolamento iniziale idempotente (Seed)
├── repositories/                 # Pattern Repository (astrae le query SQL dalla UI)
│   └── library_repository.dart   # Query CRUD, join, aggregazioni (KPI) e transazioni
├── services/                     # Servizi esterni e utility
│   ├── book_api_service.dart     # Client HTTP per Google Books REST API
│   └── backup_service.dart       # Serializzazione/deserializzazione JSON per backup
├── screens/                      # Schermate principali e flussi applicativi
│   ├── home_screen.dart          # Dashboard, in lettura, consigliati e riepilogo obiettivi
│   ├── library_screen.dart       # Catalogo completo con ricerca, filtri e ordinamento
│   ├── item_detail_screen.dart   # Dettaglio opera, avanzamento, note e cronologia sessioni
│   ├── add_edit_item_screen.dart # Form creazione/modifica manuale o via Google Books API
│   ├── lists_screen.dart         # Gestione liste personalizzate e ordinamento interno
│   └── stats_screen.dart         # Obiettivo annuale, KPI, grafici e gestione backup
└── widgets/                      # Componenti UI riutilizzabili
    ├── item_card.dart            # Card opera per liste e griglie
    ├── cover_image.dart          # Gestione copertine (rete, file locale, placeholder)
    ├── rating_stars.dart         # Selettore/visualizzatore rating a stelle
    └── log_session_sheet.dart    # Bottom sheet per cronometro live e log sessioni
```

---

## 🗄️ Progettazione del Database Relazionale (SQLite)

La persistenza locale è gestita tramite **`sqflite`** con integrità referenziale attiva (`PRAGMA foreign_keys = ON`). Lo schema relazionale è strutturato su **7 tabelle** normalizzate:

| Tabella | Chiave Primaria | Descrizione e Vincoli Principali |
| :--- | :--- | :--- |
| **`authors`** | `id` (PK) | Anagrafica autori (`name`, `bio`). |
| **`categories`** | `id` (PK) | Generi letterari (`name UNIQUE`, `color_hex`). |
| **`items`** | `id` (PK) | Catalogo centrale. Contiene `author_id` (FK $\rightarrow$ `authors`, `ON DELETE SET NULL`), `category_id` (FK $\rightarrow$ `categories`, `ON DELETE SET NULL`), `type`, `status`, progressi (`current_page`, `total_pages`), `rating` e metadati editoriali. |
| **`reading_lists`** | `id` (PK) | Raccolte tematiche create dall'utente (`name`, `description`). |
| **`list_items`** | `(list_id, item_id)` | **Tabella ponte (Relazione N:M)** tra `reading_lists` e `items` con `ON DELETE CASCADE` e attributo `position` per l'ordinamento interno. |
| **`reading_sessions`** | `id` (PK) | Storico sessioni (`item_id` FK $\rightarrow$ `items` `ON DELETE CASCADE`, `session_date`, `pages_read`, `duration_minutes`). |
| **`yearly_goals`** | `year` (PK) | Obiettivo di lettura annuale (`target_books`). |

### Scelte Tecniche Rilevanti sul Database
* **Transazioni Atomiche (`db.transaction`):** Le operazioni critiche (come la creazione/modifica di un libro con risoluzione dell'autore e l'aggiornamento congiunto di una sessione di lettura e dello stato del libro) sono racchiuse in transazioni SQLite per garantire consistenza ed evitare stati parziali.
* **Seed Idempotente:** Al primo avvio, `SeedData` popola il database con contenuti dimostrativi, liste e sessioni. Tutti i controlli preliminari e le logiche *Get-or-Create* rendono il seeding completamente idempotente, evitando duplicazioni ai riavvii successivi.
* **Query di Aggregazione SQL:** Le metriche della sezione Statistiche (KPI, conteggi mensili e distribuzione per genere) vengono calcolate direttamente tramite query SQL ottimizzate (`SUM`, `AVG`, `COUNT`, `GROUP BY`).

---

## 🛠️ Stack Tecnologico & Dipendenze

* **Framework:** Flutter (SDK $\ge 3.0$) & Dart
* **Database Locale:** `sqflite` & `path` (SQLite relazionale)
* **Networking / API:** `http` (integrazione REST con Google Books API)
* **Gestione File & Media:** `image_picker`, `path_provider`, `share_plus`, `file_picker`
* **Internazionalizzazione:** `intl` (formattazione date e localizzazione)

---

## 🚀 Installazione ed Esecuzione

### Prerequisiti
* **Flutter SDK** installato e configurato (`flutter doctor` senza errori).
* Un emulatore Android/iOS attivo oppure un dispositivo fisico collegato.

### Passaggi per l'avvio
1. **Clonare la repository:**
   ```bash
   git clone <URL_DELLA_REPOSITORY>
   cd personal_library
   ```
2. **Installare le dipendenze:**
   ```bash
   flutter pub get
   ```
3. **Avviare l'applicazione:**
   ```bash
   flutter run
   ```

*(Nota: al primo avvio l'applicazione inizializza automaticamente il database SQLite locale e carica un set dimostrativo di opere, liste e sessioni di lettura per consentire un test immediato di tutte le funzionalità).*