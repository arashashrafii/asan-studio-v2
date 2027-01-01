// Italian (it) translations for Asan Studio dashboard.
// Based on en.dart (717 keys) plus 3 account.google* keys used by
// account_signin_dialog.dart. Terminology follows the earlier partial
// map in world_locales.dart (e.g. Raccolte for Collections).
// Typographic apostrophe ’ is used so elisions never break Dart strings.
const Map<String, String> itStrings = {
  // App & Branding
  'app.title': 'Asan Studio',
  'app.adminTitle': 'Asan Studio · Pannello di amministrazione',
  'app.offlineEngine': 'CMS offline e motore Hugo',
  'app.loading': 'Caricamento...',
  'app.saveChanges': 'Salva modifiche',
  'app.saving': 'Salvataggio...',
  'app.discard': 'Annulla modifiche',
  'app.cancel': 'Annulla',
  'app.confirm': 'Conferma',
  'app.delete': 'Elimina',
  'app.edit': 'Modifica',
  'app.create': 'Crea',
  'app.add': 'Aggiungi',
  'app.close': 'Chiudi',
  'app.apply': 'Applica',
  'app.retry': 'Riprova',
  'app.back': 'Indietro',
  'app.yes': 'Sì',
  'app.no': 'No',
  'app.published': 'Pubblicato',
  'app.draft': 'Bozza',
  'app.defaultTag': 'Tag',
  'app.defaultCategory': 'Generale',
  'list.showMore': 'Mostra altri 10',

  // Language Selector
  'lang.selectLabel': 'Lingua',
  'lang.tooltip': 'Cambia lingua interfaccia',
  'lang.settingsTitle': 'Lingua dell’interfaccia',
  'lang.settingsSubtitle':
      'Cambia la lingua dell’interfaccia di amministrazione in tutte le schermate. Il valore predefinito è l’inglese.',
  'lang.changedTo': 'Lingua cambiata in {name}.',

  // Account / Google Username Session & Connections
  'account.signIn': 'Accedi',
  'account.signedInAs': 'Accesso eseguito come {email}',
  'account.dialogTitle': 'Sessione account Google',
  'account.dialogSubtitle':
      'Inserisci la tua email Google per connettere il tuo account per la pubblicazione con un clic. Le funzioni IA usano la tua chiave API Gemini salvata.',
  'account.aiKeyContinueBtn': 'Continua con la chiave salvata',
  'account.aiKeyOnlyTitle': 'Usa l’IA con la tua chiave API',
  'account.aiKeyOnlyPrompt':
      'Salva la tua chiave API Gemini per usare le funzioni di IA. È memorizzata solo su questo dispositivo — non serve accedere con Google.',
  'account.emailLabel': 'Email Google / Nome utente',
  'account.emailHint': 'name@gmail.com',
  'account.emailInvalid': 'Inserisci un indirizzo email Google valido.',
  'account.signOut': 'Esci',
  'account.saveAccount': 'Continua con Google',
  'account.requiredForPublish':
      'Accedi prima con la tua email Google per pubblicare.',
  'account.backupNowBtn': 'Esegui il backup di tema e dati su GitHub',
  'account.connectedAs': 'Connesso ({name})',
  'account.notConnectedYet': 'Non ancora connesso',
  // Keys missing from en.dart (derived from account_signin_dialog.dart)
  'account.googleSignInFailed': 'Accesso con Google non riuscito. Riprova.',
  'account.googleSigningIn': 'Accesso con Google in corso...',
  'account.switchGoogleAccount': 'Cambia account Google',

  // Setup Screen
  'setup.title': 'Configura Asan Studio',
  'setup.heroTitle': 'Crea il tuo sito offline',
  'setup.heroSubtitle':
      'Scegli un tema qui sotto, digita il nome del sito e inizia a creare completamente offline.',
  'setup.signInGoogleBtn': 'Accedi con Google',
  'setup.siteNameLabel': 'Nome del sito',
  'setup.siteNameHint': 'es. Studio Asan',
  'setup.themeSectionTitle': 'Scegli tema del sito',
  'setup.themeSectionSubtitle':
      'Scegli un tema, importalo da GitHub o da un .zip, oppure creane uno con l’IA.',
  'setup.createEmpty': 'Sito vuoto',
  'setup.createSample': 'Dati di esempio',
  'setup.startWithTheme': 'Inizia con un tema',
  'setup.siteInitActivity': 'Configurazione iniziale del sito',
  'setup.siteCreatedMessage':
      'Sito inizializzato localmente su questo dispositivo.',
  'setup.bundledStarterSampleMessage':
      'GitHub non è raggiungibile. Il tuo sito è stato creato con il campione AsanStarter incluso.',
  'setup.starterSampleUnavailable':
      'Il campione AsanStarter non è disponibile. Riconnettiti a GitHub e riprova.',
  'setup.noThemesHint': 'Verrà usato il tema predefinito AsanStarter.',
  'setup.githubSourceTitle': 'Importa tema da GitHub',
  'setup.githubSourceSubtitle':
      'Scegli uno dei tuoi repository (privato o pubblico) per importarne il tema.',
  'setup.githubImportSelectedBtn': 'Importa tema selezionato',

  // Navigation & Breadcrumbs
  'nav.overview': 'Panoramica',
  'nav.pages': 'Pagine',
  'nav.collections': 'Raccolte',
  'nav.preview': 'Anteprima',
  'nav.publish': 'Pubblica',
  'nav.settings': 'Impostazioni',
  'nav.breadcrumbHome': 'Home',
  'nav.breadcrumbEditPage': 'Modifica pagina',
  'nav.breadcrumbNewCollection': 'Nuova raccolta',
  'nav.breadcrumbCollection': 'Raccolta',
  'nav.breadcrumbCollectionSettings': 'Impostazioni e tag',
  'nav.breadcrumbEditItem': 'Modifica elemento',
  'nav.darkModeTooltip': 'Alterna tema chiaro / scuro',
  'nav.previewTooltip': 'Apri l’anteprima live del sito',
  'nav.dirtyBadge': 'Modifiche non salvate',
  'nav.savedBadge': 'Salvato localmente',

  // Overview Screen
  'overview.title': 'Panoramica',
  'overview.subtitle':
      'Modifica pagine, gestisci raccolte, anteprima offline e pubblica il tuo sito.',
  'overview.kpiPages': 'Pagine',
  'overview.kpiCollections': 'Raccolte',
  'overview.kpiItems': 'Elementi',
  'overview.kpiMedia': 'File multimediali',
  'overview.quickActions': 'Azioni rapide',
  'overview.actionNewPage': 'Crea pagina',
  'overview.actionAiPage': 'Crea pagina con IA',
  'overview.actionNewCollection': 'Crea raccolta',
  'overview.actionAiTheme': 'Genera tema con IA',
  'overview.actionPreview': 'Anteprima live',
  'overview.actionPublish': 'Compila e pubblica',
  'overview.activityChartTitle': 'Attività di modifica in 7 giorni',
  'overview.recentActivityTitle': 'Attività recente',
  'overview.noActivity': 'Nessuna attività recente registrata.',
  'overview.backupSectionTitle': 'Backup e ripristino offline',
  'overview.downloadBackup': 'Scarica backup completo (.zip)',
  'overview.restoreBackup': 'Ripristina backup (.zip / .json)',
  'overview.backupReady': 'Archivio di backup completo (.zip) preparato.',
  'overview.backupRestored': 'Backup ripristinato correttamente.',
  'overview.backupInvalid': 'Il formato del file di backup non è valido.',

  // Search
  'search.placeholder': 'Cerca pagine, raccolte o elementi...',
  'search.noResults': 'Nessun risultato corrispondente trovato.',
  'search.typePage': 'Pagina',
  'search.typeCollection': 'Raccolta',
  'search.typeItem': 'Elemento',

  // Pages & Page Editor
  'pages.title': 'Pagine',
  'pages.subtitle': 'Crea e organizza pagine statiche e sezioni della home.',
  'pages.newPage': 'Nuova pagina',
  'pages.aiCreatePage': 'Crea pagina con IA',
  'pages.empty':
      'Nessuna pagina ancora. Creane una manualmente o generane una con l’IA.',
  'pages.blocksCount': '{count} blocchi',
  'pages.deleteTitle': 'Elimina pagina',
  'pages.deleteConfirm':
      'Eliminare la pagina "{title}"? Questa azione può essere annullata prima del salvataggio.',
  'pages.createDialogTitle': 'Crea nuova pagina',
  'pages.titleLabel': 'Titolo pagina',
  'pages.slugLabel': 'Slug URL',
  'pages.activityCreate': 'Pagina "{title}" creata',
  'pages.activityDelete': 'Pagina "{title}" eliminata',
  'pages.notFound': 'Pagina non trovata.',
  'pageEditor.pageDetails': 'Dettagli pagina',
  'pageEditor.seoDescription': 'Descrizione SEO',
  'pageEditor.seoAutoHint':
      'Generata automaticamente dal contenuto, a meno che non venga inserito un testo manuale.',
  'pageEditor.seoManual': 'Descrizione SEO manuale',
  'pageEditor.seoAuto': 'Descrizione SEO automatica',
  'pageEditor.publishSwitch': 'Pubblica la pagina sul sito live',
  'pageEditor.blocksTitle': 'Blocchi di contenuto della pagina',
  'pageEditor.addRichText': 'Aggiungi testo formattato',
  'pageEditor.addImage': 'Aggiungi immagine',
  'pageEditor.addGallery': 'Aggiungi galleria',
  'pageEditor.addCollectionView': 'Aggiungi vista raccolta',
  'pageEditor.blockRichText': 'Blocco di testo formattato',
  'pageEditor.blockImage': 'Blocco immagine',
  'pageEditor.blockGallery': 'Blocco galleria',
  'pageEditor.blockCollectionView': 'Blocco vista raccolta',
  'pageEditor.chooseImage': 'Scegli immagine',
  'pageEditor.align': 'Allineamento',
  'pageEditor.size': 'Dimensione',
  'pageEditor.alignStart': 'Inizio',
  'pageEditor.alignCenter': 'Centro',
  'pageEditor.alignEnd': 'Fine',
  'pageEditor.sizeSmall': 'Piccola',
  'pageEditor.sizeMedium': 'Media',
  'pageEditor.sizeLarge': 'Grande',
  'pageEditor.viewStyle': 'Layout',
  'pageEditor.sortOrder': 'Ordine di ordinamento',
  'pageEditor.limitCount': 'Elementi max',
  'pageEditor.sortManual': 'Manuale',
  'pageEditor.sortNewest': 'Più recenti',
  'pageEditor.sortTitle': 'Titolo',
  'pageEditor.selectCollection': 'Seleziona raccolta',
  'pageEditor.moveUp': 'Sposta su',
  'pageEditor.moveDown': 'Sposta giù',
  'pageEditor.removeBlock': 'Rimuovi blocco',

  // Collections & Items
  'collections.title': 'Raccolte',
  'collections.subtitle':
      'Organizza articoli, portfolio, mostre e gallerie di immagini.',
  'collections.newCollection': 'Nuova raccolta',
  'collections.aiCreateOrImport': 'Crea / Importa con IA',
  'collections.empty':
      'Nessuna raccolta ancora. Crea o importa raccolte per iniziare.',
  'collections.itemsCount': '{count} elementi',
  'collections.kindContent': 'Contenuti / Articoli',
  'collections.kindGallery': 'Galleria di immagini',
  'collections.openItems': 'Gestisci elementi',
  'collections.openSettings': 'Impostazioni',
  'collections.createTitle': 'Crea raccolta',
  'collections.nameLabel': 'Nome raccolta',
  'collections.slugLabel': 'Slug raccolta',
  'collections.kindLabel': 'Tipo di raccolta',
  'collections.layoutLabel': 'Layout elenco',
  'collections.loadingLabel': 'Modalità di impaginazione',
  'collections.layoutGrid': 'Griglia',
  'collections.layoutList': 'Elenco',
  'collections.layoutMasonry': 'Masonry',
  'collections.loadingShowMore': 'Pulsante mostra altro',
  'collections.loadingPagination': 'Numeri di pagina',
  'collections.activityCreate': 'Raccolta "{name}" creata',
  'collections.activityDelete': 'Raccolta "{name}" eliminata',
  'collections.notFound': 'Raccolta non trovata.',
  'collections.deleteTitle': 'Elimina raccolta',
  'collections.deleteConfirm': 'Eliminare la raccolta "{name}"?',
  'collections.itemsTitle': 'Elementi',
  'collections.addItem': 'Aggiungi elemento',
  'collections.noItems': 'Nessun elemento ancora in questa raccolta.',
  'collections.settingsTitle': 'Impostazioni e tag della raccolta',
  'collections.tagsTitle': 'Tag',
  'collections.addTagHint': 'Nome nuovo tag',
  'collections.addTagButton': 'Aggiungi tag',
  'collections.fieldsTitle': 'Campi personalizzati',
  'collections.addFieldButton': 'Aggiungi campo',
  'collections.fieldLabel': 'Etichetta campo',
  'collections.fieldType': 'Tipo di campo',
  'collections.fieldTextPlain': 'Testo semplice',
  'collections.fieldTextRich': 'Testo formattato',
  'collections.fieldGallery': 'Galleria',
  'collections.fieldLink': 'Link',
  'collections.deleteCollectionBtn': 'Elimina raccolta',
  'collections.activityAddItem': 'Elemento aggiunto a "{name}"',
  'collections.activityDeleteItem': 'Elemento "{name}" eliminato',
  'itemEditor.title': 'Modifica elemento',
  'itemEditor.notFound': 'Elemento non trovato.',
  'itemEditor.itemTitleLabel': 'Titolo',
  'itemEditor.itemSlugLabel': 'Slug URL',
  'itemEditor.publishItem': 'Pubblica questo elemento',
  'itemEditor.coverImage': 'Immagine di copertina',
  'itemEditor.setCoverImage': 'Carica immagine di copertina',
  'itemEditor.removeCoverImage': 'Rimuovi copertina',
  'itemEditor.excerptLabel': 'Estratto / Sommario',
  'itemEditor.excerptAuto': 'Estratto automatico dal testo principale',
  'itemEditor.excerptManual': 'Estratto manuale',
  'itemEditor.deleteItem': 'Elimina elemento',
  'itemEditor.deleteConfirm': 'Eliminare l’elemento "{name}"?',
  'itemEditor.noTagsAvailable': 'Nessun tag configurato in questa raccolta.',
  'itemEditor.linkLabel': 'Etichetta link',
  'itemEditor.linkHref': 'URL del link',

  // Rich Document & Media Editors
  'richEditor.paragraph': 'Paragrafo',
  'richEditor.heading2': 'Intestazione 2',
  'richEditor.heading3': 'Intestazione 3',
  'richEditor.heading4': 'Intestazione 4',
  'richEditor.addParagraph': 'Paragrafo',
  'richEditor.addHeading': 'Intestazione',
  'richEditor.addGallery': 'Galleria',
  'richEditor.insertImage': 'Inserisci immagine',
  'richEditor.aiAssist': 'Scrittura e immagini IA',
  'richEditor.bold': 'Grassetto',
  'richEditor.italic': 'Corsivo',
  'richEditor.small': 'Piccolo',
  'richEditor.normal': 'Normale',
  'richEditor.large': 'Grande',
  'richEditor.placeholder': 'Scrivi qui...',
  'mediaGallery.addImage': 'Aggiungi immagine',
  'mediaGallery.aiImage': 'Genera immagine con IA',
  'mediaGallery.empty': 'Nessuna immagine aggiunta ancora.',
  'mediaGallery.altLabel': 'Testo alternativo / Didascalia',
  'mediaGallery.placementInline': 'In linea',
  'mediaGallery.placementWrapStart': 'Avvolgimento iniziale',
  'mediaGallery.placementWrapEnd': 'Avvolgimento finale',
  'mediaGallery.placementBlockStart': 'Blocco iniziale',
  'mediaGallery.placementBlockCenter': 'Blocco centrato',
  'mediaGallery.placementBlockEnd': 'Blocco finale',
  'mediaGallery.remove': 'Rimuovi immagine',

  // Settings & Theme Panel
  'settings.title': 'Impostazioni',
  'settings.subtitle': 'Gestisci nome del sito, tema, lingua e backup.',
  'settings.siteInfoTitle': 'Informazioni sul sito',
  'settings.siteName': 'Nome del sito',
  'settings.siteTagline': 'Slogan / Sottotitolo',
  'settings.siteEmail': 'Email di contatto',
  'settings.sitePhone': 'Numero di telefono',
  'settings.siteContentLang': 'Lingua del sito generato',
  'settings.siteContentDir': 'Direzione del sito generato',
  'settings.dirLtr': 'Da sinistra a destra (LTR)',
  'settings.dirRtl': 'Da destra a sinistra (RTL)',
  'settings.themeSectionTitle': 'Tema e design del sito',
  'settings.backupSectionTitle': 'Backup e portabilità dei dati',
  'settings.geminiKeyTitle': 'Chiave API Gemini',
  'settings.geminiKeySubtitle':
      'Usa la tua chiave API Gemini per generare temi e contenuti con IA. È memorizzata solo su questo dispositivo.',
  'settings.geminiKeyLabel': 'Chiave API Gemini',
  'settings.geminiKeyHint': 'AIza...',
  'settings.geminiKeySaved':
      'Una chiave personale è salvata su questo dispositivo.',
  'settings.geminiKeySaveBtn': 'Salva chiave',
  'settings.geminiKeyClearBtn': 'Rimuovi chiave',
  'settings.geminiKeySavedMsg':
      'Chiave API Gemini salvata su questo dispositivo.',
  'settings.geminiKeyClearedMsg':
      'Chiave API Gemini rimossa da questo dispositivo.',
  'settings.geminiKeyGuide':
      'Le funzioni IA richiedono la tua chiave API Gemini personale. Nessuna chiave ancora? Creane una in Google AI Studio, copiala, incollala qui e salvala.',
  'settings.geminiKeyCreateBtn': 'Crea una chiave in Google AI Studio',
  'settings.openSetupTitle': 'Schermata di configurazione iniziale',
  'settings.openSetupSubtitle':
      'Torna alla schermata di configurazione iniziale per scegliere o generare un tema e iniziare un nuovo sito',
  'settings.openSetupBtn': 'Apri schermata di configurazione',
  'settings.deleteDataTitle': 'Elimina e reimposta i dati del sito',
  'settings.deleteDataSubtitle':
      'Cancella tutti i contenuti, articoli e impostazioni correnti per reimpostare il sito',
  'settings.deleteDataBtn': 'Elimina dati del sito',
  'settings.deleteDataConfirmTitle': 'Conferma eliminazione dati',
  'settings.deleteDataConfirmDesc':
      'Questa azione è irreversibile. Tutti i contenuti del sito verranno cancellati. Digita "delete data" qui sotto per confermare:',
  'settings.deleteDataConfirmAction': 'Elimina dati in modo permanente',
  'settings.deleteDataSuccess':
      'I dati del sito sono stati eliminati e reimpostati correttamente.',
  'settings.deleteDataCacheFailed':
      'I dati del sito sono stati eliminati, ma la pulizia della cache del browser non è riuscita. Ricarica e riprova.',
  'settings.importThemeSampleTitle': 'Importa dati di esempio del tema',
  'settings.importThemeSampleSubtitle':
      'Carica pagine di esempio, articoli e contenuti campione inclusi nel tema attivo corrente',
  'settings.importThemeSampleBtn': 'Importa dati di esempio del tema',
  'settings.importThemeSampleConfirmTitle':
      'Importare i contenuti di esempio del tema?',
  'settings.importThemeSampleConfirmDesc':
      'Verranno caricati i dati di esempio del tema attivo ({theme}). Le modifiche non salvate verranno sostituite dal set dimostrativo del tema. Vuoi continuare?',
  'settings.importThemeSampleSuccess':
      'I dati di esempio del tema sono stati caricati correttamente.',
  'settings.importThemeSampleFailed':
      'Nessun dato di esempio trovato per questo tema.',
  'settings.importFromRepoLabel': 'Repository GitHub',
  'settings.importFromRepoHint': 'es. arashashrafii/asan-starter-theme',
  'settings.importSourceActiveTheme': 'Repository del tema attivo',
  'settings.importSourceCustomRepo':
      'Repository GitHub personalizzato / importato',
  'settings.importLangLabel': 'Lingua dei contenuti di esempio',
  'settings.importLangEn': 'Inglese (predefinito)',
  'settings.importLangFa': 'Persiano (فارسی)',
  'themePanel.title': 'Temi',
  'themePanel.subtitle': 'Cambia tema o creane uno nuovo con l’IA.',
  'themePanel.activeBadge': 'Attivo',
  'themePanel.installedBadge': 'Installato',
  'themePanel.availableBadge': 'Disponibile',
  'themePanel.applyButton': 'Applica tema',
  'themePanel.installButton': 'Installa e applica',
  'themePanel.refreshCatalog': 'Aggiorna catalogo',
  'themePanel.createWithAi': 'Crea nuovo tema con IA',
  'themePanel.importCustom': 'Importa tema (ZIP / GitHub)',
  'themePanel.switchedLog': 'Tema del sito cambiato in {name}',
  'themePanel.appliedSuccess': 'Il tema "{name}" è ora attivo.',
  'themePanel.installFirstError': 'Installa il tema prima di attivarlo.',
  'themePanel.installedReady':
      'Tema "{name}" verificato e installato. Fai clic su Applica tema per attivarlo.',
  'themePanel.catalogDetected': '{count} tema/i rilevato/i ({names}).',
  'themePanel.invalidConfigWarning':
      'La configurazione del tema va aggiornata. Fai clic su Applica tema per correggerla; i tuoi contenuti restano al sicuro.',
  'themeImport.dialogTitle': 'Importa tema',
  'themeImport.dialogSubtitle':
      'Importa un tema Asan Studio da GitHub o da un file .zip locale.',
  'themeImport.tabGitHub': 'Repository GitHub',
  'themeImport.tabZip': 'File .zip locale',
  'themeImport.privateGitHubHint':
      'I repository pubblici non richiedono l’accesso — digita owner/repo qui sotto per importare. Accedi solo per sfogliare i tuoi repository, inclusi quelli privati.',
  'themeImport.signInUnavailableHint':
      'L’accesso a GitHub non è disponibile in questa build. I repository pubblici possono essere importati digitando owner/repo qui sotto — senza accedere. Per i repository privati, accedi da una build configurata, aggiungi un token GitHub nelle Impostazioni o usa la scheda ZIP.',
  'themeImport.privateRepoAccessError':
      'Impossibile accedere a quel repository. Potrebbe essere privato, oppure il nome owner/repo potrebbe essere errato. Accedi, aggiungi un token GitHub nelle Impostazioni, oppure controlla il nome e riprova.',
  'themeImport.refreshRepos': 'Aggiorna',
  'themeImport.filterRepos': 'Filtra repository...',
  'themeImport.privateBadge': 'Privato',
  'themeImport.repoLabel': 'Repository GitHub (owner/repo o URL)',
  'themeImport.branchLabel': 'Branch (facoltativo)',
  'themeImport.subdirLabel': 'Sottodirectory (facoltativa)',
  'themeImport.subdirHint': 'es. themes/my-theme',
  'themeImport.zipContractHint':
      'Scegli un archivio .zip contenente theme.json (studioContractVersion: "1"), configurazione Hugo e layouts/.',
  'themeImport.pickZipBtn': 'Scegli archivio .zip e importa',
  'themeImport.applyImmediately': 'Attiva subito il tema importato',
  'themeImport.importing':
      'Convalida del contratto del tema e compilazione con Hugo...',
  'themeImport.importGitHubBtn': 'Importa da GitHub',
  'themeImport.importedLog': 'Tema personalizzato "{name}" importato',
  'themeImport.importedMessage':
      'Tema personalizzato "{name}" importato e verificato!',
  'themeImport.starterDemoTitle':
      'Caricare anche i contenuti demo di AsanStarter?',
  'themeImport.starterDemoDesc':
      'Questo è il tema ufficiale AsanStarter. Puoi importare solo il tema, oppure caricare anche i suoi contenuti demo (sezione principale della home, pagine, progetti di esempio e immagini), esattamente come sul sito demo pubblico. Il caricamento dei contenuti demo sostituisce i contenuti attuali del tuo sito.',
  'themeImport.repositoryContentOptIn':
      'Importa anche i contenuti del repository (sostituisci il sito attuale)',
  'themeImport.repositoryContentTitle':
      'Importare tutto il sito del repository?',
  'themeImport.repositoryContentDesc': 'Contenuti e immagini convalidati della versione selezionata sostituiranno pagine, raccolte e impostazioni. I media locali restano; i conflitti sono rifiutati.',
  'themeImport.themeOnlyBtn': 'Importa solo il tema',
  'themeImport.withDemoBtn': 'Importa tema + contenuti demo',

  // Preview & Hugo Diagnostics
  'preview.title': 'Anteprima del sito',
  'preview.hugoError': 'Errore anteprima Hugo: {error}',
  'preview.subtitle':
      'Compila e ispeziona il tuo sito statico offline con il motore Hugo WASM incorporato.',
  'preview.rebuildButton': 'Ricostruisci anteprima',
  'preview.downloadZipButton': 'Esporta ZIP statico',
  'preview.openFullscreen': 'Apri a schermo intero',
  'preview.noBuildYet':
      'Nessuna anteprima compilata ancora. Fai clic su Ricostruisci anteprima per compilare il sito.',
  'preview.buildSummary': '{files} file, {routes} route HTML',
  'preview.offlineReady': 'Compilazione Hugo offline pronta ({count} file).',
  'preview.zipReady': 'L’archivio ZIP del sito statico è pronto.',
  'preview.engineUnavailable':
      'Motore Hugo integrato non disponibile: anteprima, esportazione ZIP e pubblicazione richiedono il motore Hugo integrato, mancante o non caricabile in questa build. Reinstalla l’app; per le build di sviluppo locali, compila il motore con tool/build_hugo_engine.sh.',
  'preview.engineFailed': 'Compilazione Hugo integrata non riuscita: {error}',
  'preview.usingHugo': 'Motore Hugo incorporato attivo',

  // Publish Screen & Fallback Hosting
  'publish.title': 'Compila e pubblica',
  'publish.subtitle': 'Pubblica il tuo sito online o scaricalo come file ZIP.',
  'publish.staticExportTitle': 'Build statica offline e ZIP',
  'publish.buildNow': 'Compila output statico',
  'publish.downloadZip': 'Scarica ZIP statico',
  'publish.providersTitle': 'Destinazioni di hosting',
  'publish.providerCloudflare': 'Cloudflare Pages',
  'publish.providerGitHub': 'GitHub Pages',
  'publish.providerArvan': 'ArvanCloud Object Storage',
  'publish.providerFtp': 'Server FTP / FTPS',
  'publish.connected': 'Connesso',
  'publish.notConnected': 'Non configurato',
  'publish.connectToken': 'Connetti con token API',
  'publish.tokenLabel': 'Token API',
  'publish.disconnect': 'Disconnetti',
  'publish.publishProduction': 'Pubblica produzione',
  'publish.publishPreview': 'Pubblica anteprima',
  'publish.githubRepoLabel': 'Nome repository (facoltativo)',
  'publish.githubBranchLabel': 'Branch',
  'publish.publishGitHub': 'Pubblica su GitHub Pages',
  'publish.ghPagesRequirementsTitle': 'Requisiti di GitHub Pages',
  'publish.ghPagesRootSite':
      'Sito principale: un repository chiamato <owner>.github.io pubblica su https://<owner>.github.io/.',
  'publish.ghPagesProjectSite':
      'Sito di progetto: il repository {repo} pubblica dal ramo {branch} su https://<owner>.github.io/<repo>/.',
  'publish.ghPagesEnableHint':
      'GitHub Pages deve essere abilitato per il repository. Asan Studio lo abilita automaticamente quando il tuo account GitHub è autorizzato.',
  'publish.arvanAccessKey': 'Chiave di accesso',
  'publish.arvanSecretKey': 'Chiave segreta',
  'publish.arvanBucket': 'Nome bucket',
  'publish.arvanRegion': 'Area',
  'publish.arvanEndpoint': 'URL endpoint',
  'publish.connectArvan': 'Verifica e connetti ArvanCloud',
  'publish.publishArvan': 'Pubblica su ArvanCloud',
  'publish.ftpHost': 'Host FTP',
  'publish.ftpPort': 'Porta',
  'publish.ftpUser': 'Nome utente',
  'publish.ftpPass': 'Password',
  'publish.ftpPath': 'Directory remota',
  'publish.ftpTls': 'Usa FTPS (TLS)',
  'publish.connectFtp': 'Salva e verifica FTP',
  'publish.publishFtp': 'Carica via FTP',
  'publish.openLiveUrl': 'Apri sito live',
  'publish.fallbackCardTitle': 'Pubblicazione rapida',
  'publish.fallbackCardSubtitle':
      'Pubblica direttamente con il tuo account Google — nessuna configurazione necessaria.',
  'publish.fallbackCloudflareBtn': 'Pubblica su Cloudflare con account Google',
  'publish.fallbackGitHubBtn': 'Pubblica su GitHub con account Google',
  'publish.fallbackSignedInAs': 'Accesso eseguito come: {email}',
  'publish.fallbackSignInFirst': 'Accedi con Google per pubblicare',
  'publish.fallbackNotConfigured':
      'La pubblicazione automatica sul server non è ancora configurata qui. Puoi comunque scaricare il file ZIP statico in qualsiasi momento.',

  // AI Features (1-6)
  'ai.badge': 'Gemini AI',
  'ai.fieldButtonTooltip': 'Assistente IA per contenuti e immagini',
  'ai.chatTitle': 'Assistente IA per contenuti e immagini',
  'ai.chatSubtitle':
      'Chiedi a Gemini di scrivere, migliorare, tradurre o generare un’illustrazione per "{field}".',
  'ai.modeText': 'Scrivi e rifinisci testo',
  'ai.modeImage': 'Genera illustrazione',
  'ai.promptHint':
      'Chiedi all’IA di bozzare, riscrivere, accorciare o descrivere un’immagine...',
  'ai.send': 'Invia',
  'ai.thinking': 'Sto pensando...',
  'ai.generatingImage': 'Generazione illustrazione...',
  'ai.applyText': 'Applica al campo',
  'ai.insertImage': 'Carica e inserisci immagine',
  'ai.emptyChatHint':
      'Prova: "Scrivi una bio calorosa in 2 paragrafi" oppure passa a Genera illustrazione per creare un’immagine direttamente in questo campo.',
  'ai.imageStyleLabel': 'Stile visivo',
  'ai.imageStyleEditorial': 'Illustrazione editoriale',
  'ai.imageStyleMinimalist': 'Architettura minimalista',
  'ai.imageStyleBotanical': 'Illustrazione botanica d’arte',
  'ai.imageStyleGeometric': 'Poster geometrico moderno',
  'ai.imagePromptLabel': 'Descrivi l’immagine da generare',
  'ai.imagePromptHint':
      'es. Vaso minimalista in ceramica calda su tavolo di lino, luce editoriale del sole',
  'ai.generateImageBtn': 'Genera illustrazione',
  'ai.imagePreviewReady':
      'Anteprima illustrazione pronta — fai clic sotto per salvare e inserire.',
  'ai.themeDialogTitle': 'Crea nuovo tema con IA',
  'ai.themeDialogSubtitle':
      'Descrivi stile visivo, colori, tipografia e atmosfera. Gemini genererà un bundle di tema Hugo del Contratto Tema v1 di Asan Studio.',
  'ai.themePromptHint':
      'es. Portfolio architettonico minimalista in bianco osso caldo, inchiostro carbone, accento terracotta, titoli serif',
  'ai.themeGenerating': 'Progettazione e convalida del bundle tema Hugo...',
  'ai.themeSuccess': 'Nuovo tema IA "{name}" creato e applicato!',
  'ai.themeBackupTitle': 'Tema creato — Salva sorgente e dati su GitHub',
  'ai.themeBackupDesc':
      'Il tuo tema personalizzato "{name}" è pronto. Esegui il backup dei file sorgente del tema e dei dati del sito su GitHub per preservare design e contenuti in sicurezza.',
  'ai.themeBackupToGitHub': 'Salva tema e dati su GitHub',
  'ai.themeBackupConnecting':
      'Backup di sorgente del tema e dati del sito su GitHub...',
  'ai.themeBackupSuccess':
      'Sorgente del tema e dati del sito salvati su GitHub ({repo}).',
  'ai.themeConnectGitHubPrompt':
      'Inserisci il tuo nome utente GitHub per eseguire automaticamente il backup di sorgente del tema personalizzato e dati del sito.',
  'ai.themeConnectAndBackup': 'Connetti GitHub e salva',
  'ai.themeDownloadSourceZip': 'Scarica sorgente del tema (.zip)',
  'ai.themeSourceZipReady': 'ZIP della sorgente del tema scaricato.',
  'ai.themeBackupDone': 'Fatto',
  'ai.pageDialogTitle': 'Crea pagina con IA',
  'ai.pageDialogSubtitle':
      'Descrivi argomento e sezioni della pagina. Gemini creerà una pagina ContentV2 completa con blocchi.',
  'ai.pagePromptHint':
      'es. Pagina Chi siamo e Processo dello Studio con introduzione, storia visiva e link alla nostra raccolta portfolio',
  'ai.pageGenerateImages':
      'Genera anche illustrazioni IA per le sezioni immagine',
  'ai.pageGenerating': 'Costruzione di struttura e blocchi della pagina...',
  'ai.pageSuccess': 'Pagina "{title}" creata!',
  'ai.collectionDialogTitle': 'Crea o importa raccolte con IA',
  'ai.collectionModeCreate': 'Descrivi nuove raccolte',
  'ai.collectionModeImport': 'Importa dati grezzi (JSON / CSV / Testo)',
  'ai.collectionPromptHint':
      'es. Crea una raccolta Mostre con 4 esposizioni recenti e una raccolta Articoli stampa con 3 recensioni',
  'ai.collectionImportHint':
      'Incolla qui JSON, CSV, elenco Markdown o note non strutturate...',
  'ai.collectionGenerateImages':
      'Genera illustrazioni di copertina per gli elementi',
  'ai.collectionGenerating': 'Strutturazione di raccolte ed elementi...',
  'ai.collectionSuccess':
      'Aggiunte {collections} raccolta/e e {items} elemento/i.',
  'ai.helpGlobalTooltip': 'Guida e aiuto IA',
  'ai.helpGlobalTitle': 'Guida Asan Studio e Assistente IA',
  'ai.helpGlobalDescription':
      'Leggi la guida completa passo passo qui sotto oppure chiedi all’IA qualsiasi cosa su creare pagine, raccolte, temi, anteprima offline o pubblicazione.',
  'help.completeGuideTitle': 'Guida completa Asan Studio',
  'ai.helpAskTitle': 'Chiedi all’Assistente IA',
  'ai.helpAskHint': 'Fai una domanda su Asan Studio...',

  // Validators & Messages
  'val.siteNameRequired': 'Inserisci il nome del sito.',
  'val.emailInvalid': 'L’indirizzo email non è valido.',
  'val.tooManyEntries':
      'Il totale di pagine ed elementi di raccolta supera il limite (500).',
  'val.duplicateId': 'ID duplicato trovato.',
  'val.duplicatePath': 'Il percorso ({path}) è già usato da {owner}.',
  'val.pageTitleRequired': 'Inserisci il titolo della pagina.',
  'val.pageSlugInvalid': 'Lo slug URL della pagina non è valido o è riservato.',
  'val.collectionNameRequired': 'Inserisci il nome della raccolta.',
  'val.collectionSlugInvalid':
      'Lo slug URL della raccolta non è valido o è riservato.',
  'val.contentMasonryUnsupported':
      'Il layout Masonry non è supportato per le raccolte di contenuti.',
  'val.galleryListUnsupported':
      'Per le gallerie di immagini scegli layout Griglia o Masonry.',
  'val.itemCollectionLangMismatch':
      'La lingua dell’elemento ({itemLanguage}) non corrisponde a quella della sua collezione ({collectionLanguage}).',
  'val.collectionMissing': 'Raccolta di questo elemento non trovata.',
  'val.itemSlugInvalid':
      'Lo slug dell’elemento può contenere solo lettere minuscole inglesi, cifre e trattini.',
  'val.itemTitleRequired': 'Inserisci un titolo per questo elemento.',
  'val.galleryImageRequired':
      'Aggiungi almeno un’immagine prima di pubblicare un elemento di galleria.',
  'val.coverInvalid': 'Il percorso dell’immagine di copertina non è valido.',
  'val.linkInvalid':
      'Il link deve essere un percorso relativo o un URL http/https/mailto/tel.',
  'val.defaultLangInvalid':
      'Tag della lingua di contenuto predefinita non valido: {tag}.',
  'val.contentLangInvalid': 'Tag della lingua di contenuto non valido: {tag}.',
  'val.duplicateContentLang': 'Tag di lingua di contenuto duplicati.',
  'val.defaultLangNotEnabled':
      'La lingua di contenuto predefinita {language} non è tra le lingue attivate.',
  'val.recordLangInvalid': 'Tag di lingua non valido: {tag}.',
  'val.recordLangNotEnabled':
      'La lingua {language} non è una lingua di contenuto attivata.',
  'val.duplicateVariant':
      'Variante duplicata per il gruppo di traduzione {group} nella lingua {language}.',
  'val.slugCollidesLangPrefix':
      'Lo slug {slug} è in conflitto con un prefisso di lingua di contenuto.',
  'settings.contentLangsTitle': 'Lingue di contenuto',
  'settings.contentLangsSubtitle':
      'Scegli la lingua predefinita e le lingue che questo sito può contenere. I contenuti esistenti mantengono i loro indirizzi attuali.',
  'settings.defaultContentLang': 'Lingua di contenuto predefinita',
  'settings.enabledContentLangs': 'Lingue di contenuto attivate',
  'settings.contentLangDisableBlockedDefault':
      'La lingua di contenuto predefinita deve restare attivata.',
  'settings.contentLangDisableBlockedRecords':
      'Impossibile disattivare {language}: {count} record di contenuto usano ancora questa lingua. Elimina prima quei record.',
  'settings.contentLangsHint':
      'Qui si possono selezionare solo le lingue del registro dell’app (v1). I tag di lingua personalizzati non sono ancora supportati.',
  'contentLang.editingLabel': 'Lingua di modifica',
  'contentLang.missingBadge': 'Traduzione mancante: {language}',
  'contentLang.createTranslation': 'Crea traduzione',
  'migration.reviewButton': 'Rivedi le vecchie traduzioni ({count})',
  'migration.reviewHint':
      'I contenuti importati prima dell’etichettatura della lingua possono contenere copie tradotte non collegate (come le pagine in persiano in /about-fa/). Rivedi le coppie proposte per collegarle correttamente.',
  'migration.dialogTitle': 'Collega le vecchie traduzioni',
  'migration.dialogDesc':
      'Ogni coppia qui sotto sembra due copie dello stesso contenuto in lingue diverse, importate prima che le lingue venissero registrate. Collegarle assegna alla copia con suffisso la sua lingua e la unisce all’altra copia. I record collegati passano a indirizzi con prefisso di lingua (per esempio /about-fa/ diventa /fa/about/); i vecchi indirizzi con suffisso smetteranno di funzionare e non verranno creati reindirizzamenti per essi.',
  'migration.ambiguousBadge': 'Da rivedere',
  'migration.ambiguousHint':
      'Questo abbinamento non è sicuro. Selezionalo solo se sei sicuro che questi record siano traduzioni l’uno dell’altro.',
  'migration.applyButton': 'Collega selezionati ({count})',
  'migration.applyFailed': 'Nessuna modifica. {error}',
  'migration.appliedSuccess': 'Collegate {count} vecchie coppie di traduzione.',
  'migration.collectionLangMismatch':
      'Un elemento collegato non ha una collezione nella sua lingua. Collega anche la coppia di collezioni corrispondente e riprova.',
  'migration.logApplied': 'Vecchie traduzioni collegate ({count})',
  'msg.savedLocal': 'Modifiche salvate su questo dispositivo.',
  'msg.noExampleDataInRepo':
      'Nessun dato di esempio trovato nel repository selezionato.',
  'msg.saveFailed': 'Salvataggio su dispositivo non riuscito ({error}).',
  'msg.discarded': 'Modifiche non salvate annullate.',
  'msg.contentNotLoaded': 'Contenuto non caricato.',
  'msg.changesSavedLog': 'Modifiche salvate',
  'msg.saveBeforeZip': 'Salvato prima dell’esportazione ZIP',
  'msg.saveBeforePublish': 'Salvato prima della pubblicazione',
  'msg.offlineOutputLog': 'Output statico compilato sul dispositivo',
  'msg.exportZipLog': 'ZIP del sito statico scaricato',
  'msg.backupDownloadLog': 'File di backup scaricato',
  'msg.backupRestoreLog': 'File di backup ripristinato',
  'msg.cfConnectedToken': 'Account Cloudflare connesso con token API.',
  'msg.cfDisconnected': 'Account Cloudflare disconnesso.',
  'msg.cfProjectCreated':
      'Progetto "{name}" creato e selezionato in Cloudflare Pages.',
  'msg.cfPublishedVerified': 'Sito pubblicato e verificato correttamente.',
  'msg.cfPublishedUploaded': 'File del sito caricati.',
  'msg.ghConnected': 'Account GitHub connesso correttamente.',
  'msg.ghDisconnected': 'Account GitHub disconnesso.',
  'msg.ghPublished': 'Sito pubblicato su GitHub Pages correttamente.',
  'msg.arvanConnected': 'ArvanCloud Object Storage verificato e connesso.',
  'msg.arvanDisconnected': 'ArvanCloud disconnesso.',
  'msg.arvanPublished': 'Sito pubblicato su ArvanCloud correttamente.',
  'msg.ftpConnected': 'Connessione FTP verificata e salvata.',
  'msg.ftpDisconnected': 'Credenziali FTP cancellate.',
  'msg.ftpPublished': 'Sito caricato via FTP correttamente.',

  // Extended Screen UI Strings
  'app.menuTooltip': 'Menu',
  'app.lightModeTooltip': 'Modalità chiara',
  'app.darkModeTooltip': 'Modalità scura',
  'app.themeModeAuto': 'Sistema',
  'app.themeModeLight': 'Chiara',
  'app.themeModeDark': 'Scura',
  'app.show': 'Mostra',
  'app.hide': 'Nascondi',
  'app.all': 'Tutto',
  'setup.defaultSiteName': 'Il mio Studio',
  'setup.searchTheme': 'Cerca temi',
  'setup.loadingThemes': 'Caricamento temi Hugo…',
  'setup.themePreviewSemantic': 'Anteprima di {name}',
  'nav.studioLoading': 'Caricamento dello studio…',
  'nav.backToOverviewTooltip': 'Torna alla panoramica',
  'nav.saveTooltip': 'Salva modifiche (Ctrl+S)',
  'nav.discardTooltip': 'Annulla modifiche non salvate',
  'nav.backTooltip': 'Indietro',
  'nav.addPageTooltip': 'Aggiungi nuova pagina',
  'nav.backToPagesTooltip': 'Torna all’elenco delle pagine',
  'nav.deletePageTooltip': 'Elimina pagina',
  'nav.addBlockTooltip': 'Aggiungi blocco di contenuto',
  'nav.addCollectionTooltip': 'Aggiungi nuova raccolta',
  'nav.backToCollectionsTooltip': 'Torna alle raccolte',
  'nav.cancelCollectionTooltip': 'Annulla creazione raccolta',
  'nav.saveCollectionTooltip': 'Salva e crea raccolta',
  'nav.editCollectionTooltip': 'Modifica impostazioni e tag della raccolta',
  'nav.addItemTooltip': 'Aggiungi nuovo elemento',
  'nav.backToItemsTooltip': 'Torna agli elementi della raccolta',
  'nav.deleteCollectionTooltip': 'Elimina raccolta',
  'nav.deleteItemTooltip': 'Elimina elemento',
  'nav.rebuildTooltip': 'Ricostruisci output locale',
  'nav.rebuildLabel': 'Ricostruisci',
  'overview.welcomeTitle': 'Benvenuto in Asan Studio ({name})',
  'overview.pagesCardSubtitle': 'Pagine a blocchi personalizzabili',
  'overview.collectionsCardSubtitle': '{count} elementi registrati',
  'overview.mediaCardSubtitle': '{mb} MB memorizzati',
  'overview.kpiWords': 'Parole totali',
  'overview.kpiPublished': 'Elementi pubblicati',
  'overview.kpiDrafts': 'Bozze',
  'overview.kpiAvgWords': 'Parole medie / elemento',
  'overview.eventsBadge': '{count} eventi',
  'pages.countSubtitle': '{count} pagine nella struttura del sito',
  'pages.emptyTitle': 'Nessuna pagina creata ancora',
  'pages.slugHelpTitle': 'Guida allo slug URL',
  'pages.slugHelpDesc':
      'Usa lettere minuscole inglesi, numeri e trattini per formare l’URL della pagina (es. about-us).',
  'pageEditor.editFallbackTitle': 'Modifica pagina',
  'pageEditor.notFoundDesc':
      'Questa pagina potrebbe essere stata eliminata o spostata.',
  'pageEditor.detailsSubtitle':
      'Titolo e stato di pubblicazione; espandi sotto per slug URL e impostazioni SEO',
  'pageEditor.draftHint': 'Se disattivata, questa pagina resta una bozza.',
  'pageEditor.urlSeoHeader': 'Impostazioni URL e SEO',
  'pageEditor.metaDescHelpTitle': 'Meta Description',
  'pageEditor.metaDescHelpDesc':
      'Breve riepilogo per motori di ricerca e anteprime link; generato automaticamente se lasciato vuoto.',
  'pageEditor.addBlockBtn': 'Aggiungi blocco',
  'pageEditor.emptyBlocksTitle': 'Questa pagina non ha ancora blocchi',
  'pageEditor.emptyBlocksDesc':
      'Usa Aggiungi blocco qui sopra o la barra inferiore per aggiungere la prima sezione.',
  'pageEditor.galleryLayout': 'Layout galleria',
  'pageEditor.altText': 'Testo alternativo',
  'pageEditor.imageCaption': 'Didascalia immagine',
  'pageEditor.changeImage': 'Cambia immagine',
  'pageEditor.displayTargetLabel': 'Mostra intera raccolta o singolo elemento',
  'pageEditor.displayAllItems': 'Mostra elenco di elementi della raccolta',
  'collections.countSubtitle': '{count} raccolte definite nel sito',
  'collections.emptyTitle': 'Nessuna raccolta creata ancora',
  'collections.createSubtitle':
      'Scegli il tipo di raccolta e come gli elementi vengono presentati sul sito.',
  'collections.detailsTitle': 'Dettagli raccolta',
  'collections.slugAutoHelp':
      'Se lasciato vuoto, lo slug URL viene generato automaticamente dal nome della raccolta.',
  'collections.kindHelpTitle': 'Guida al tipo di raccolta',
  'collections.kindHelpDesc':
      'Le raccolte di contenuti sono adatte ad articoli, lavori e note con testo formattato e immagini di copertina. Le raccolte galleria sono ottimizzate per griglie foto o layout masonry.',
  'collections.notFoundDesc':
      'Questa raccolta potrebbe essere stata eliminata.',
  'collections.emptyItemsTitle': 'Nessun elemento ancora in "{name}"',
  'collections.emptyItemsDesc':
      'Crea il primo elemento in questa raccolta e aggiungi il suo contenuto.',
  'collections.settingsPageTitle': 'Impostazioni di {name}',
  'collections.settingsPageSubtitle': '/{route}/  ·  Struttura, layout e tag',
  'collections.basicSettingsTitle': 'Impostazioni di base e visualizzazione',
  'collections.pageSizeLabel': 'Elementi per pagina',
  'collections.excerptSourceLabel': 'Campo sorgente per estratto automatico',
  'collections.excerptNoAuto': 'Nessuna sorgente automatica',
  'collections.tagsSubtitle':
      'Usato per etichettare e filtrare gli elementi di questa raccolta.',
  'collections.noTagsYet': 'Nessun tag definito ancora.',
  'collections.tagSuggestions': 'Suggerimenti da altre raccolte:',
  'collections.fieldsSubtitle':
      'Campi compilati per ogni elemento di questa raccolta.',
  'collections.fieldsHelpDesc':
      'I campi di testo (semplice o formattato), link, tag e galleria definiscono la struttura dell’editor di elementi di questa raccolta.',
  'collections.noFieldsYet': 'Nessun campo personalizzato definito ancora.',
  'collections.deleteField': 'Elimina campo',
  'collections.textFormatLabel': 'Formato testo',
  'collections.textFormatPlain': 'Semplice',
  'collections.textFormatRich': 'Formattato',
  'itemEditor.notFoundDesc':
      'Questo elemento o la sua raccolta potrebbe essere stato eliminato.',
  'itemEditor.generalDetails': 'Dettagli generali ({name})',
  'itemEditor.imageTitleOptional': 'Titolo immagine (facoltativo)',
  'itemEditor.coverAndExcerpt': 'Immagine di copertina ed estratto',
  'itemEditor.chooseFromGallery': 'Scegli dalla galleria',
  'itemEditor.chooseCoverDialogTitle':
      'Scegli immagine di copertina dalla galleria',
  'itemEditor.addGalleryImagesFirst':
      'Aggiungi prima immagini alla galleria di questo elemento.',
  'itemEditor.autoExcerptFallback':
      'L’estratto viene generato automaticamente dal testo principale.',
  'itemEditor.defineTagsBtn': 'Definisci tag',
  'settings.readFileFailed': 'Impossibile leggere il file selezionato.',
  'settings.appearanceTitle': 'Aspetto app (Modalità chiara / scura)',
  'settings.appearanceSubtitle':
      'Cambia il tema del pannello di amministrazione senza influire sul sito esportato.',
  'settings.appearanceFooter':
      'La preferenza di aspetto è salvata localmente su questo dispositivo.',
  'settings.langCodeHelpTitle': 'Guida al codice lingua',
  'settings.langCodeHelpDesc':
      'Codice lingua HTML standard di due lettere (es. en per inglese, fa per persiano) aggiunto al sito esportato.',
  'preview.subtitleWithTheme':
      'Output Hugo live ({theme}); ispeziona pagine e route offline.',
  'preview.viewportDesktop': 'Vista desktop',
  'preview.viewportTablet': 'Vista tablet (768px)',
  'preview.viewportMobile': 'Vista mobile (390px)',
  'preview.buildingHugo': 'Compilazione anteprima Hugo reale…',
  'preview.buildButton': 'Compila anteprima Hugo',
  'publish.cfSubtitle':
      'Distribuzione statica incrementale diretta su Cloudflare Pages',
  'publish.activeAccount': 'Account attivo: {name} ({mode})',
  'publish.cfAccountLabel': 'Account Cloudflare',
  'publish.cfProjectLabel': 'Nome progetto Cloudflare Pages',
  'publish.cfProjectHint': 'my-site (lettere minuscole, cifre, trattini)',
  'publish.cfTokenGuideTitle':
      'Guida token API Cloudflare (indipendente dal dominio)',
  'publish.cfTokenStep1':
      '1. Nella pagina Token API, fai clic su "Create Token" poi su "Create Custom Token".',
  'publish.cfTokenStep2':
      '2. Aggiungi due autorizzazioni: Account -> Cloudflare Pages -> Edit e Account -> Account Settings -> Read.',
  'publish.cfTokenStep3':
      '3. Copia il token generato e incollalo nel campo sopra.',
  'publish.cfCreateTokenLink': 'Crea token in Cloudflare',
  'publish.cfLiveUrlLabel': 'URL live del sito su Cloudflare Pages',
  'publish.cfPendingTitle': 'Progetto pronto da creare: {name}',
  'publish.cfPendingDesc':
      'Alla prima pubblicazione, il progetto Cloudflare viene creato e il suo URL live appare qui.',
  'publish.cfTokenRequired': 'Inserisci il tuo token API Cloudflare.',
  'publish.cfTokenHint': 'Token API Cloudflare',
  'publish.advancedOptions': 'Opzioni avanzate',
  'publish.hideOptions': 'Nascondi opzioni',
  'publish.ghSubtitle':
      'Inserisci il tuo nome utente GitHub per pubblicare il sito su GitHub Pages',
  'publish.ghConnectedAccount': 'Account connesso: {name}',
  'publish.ghUsernameLabel': 'Nome utente GitHub',
  'publish.ghUsernameHint': 'es. il-tuo-utente',
  'publish.ghUsernameRequired': 'Inserisci il tuo nome utente GitHub.',
  'publish.ghConnectBtn': 'Connetti GitHub',
  'publish.ghLiveUrlLabel': 'URL live del sito su GitHub Pages',
  'publish.ghPendingTitle':
      'Repository pronto da creare: {target} (branch: {branch})',
  'publish.ghPendingDesc':
      'Alla prima pubblicazione, repository e GitHub Pages vengono creati automaticamente e l’URL live appare qui.',
  'publish.arvanSubtitle':
      'Caricamento statico incrementale su ArvanCloud Object Storage con hosting web statico',
  'publish.arvanConnectedKey': 'Chiave connessa: {key}',
  'publish.arvanKeysRequired':
      'Sono richieste chiave di accesso e chiave segreta ArvanCloud.',
  'publish.arvanGuideTitle': 'Guida alle chiavi ArvanCloud',
  'publish.arvanStep1': '1. Apri il pannello ArvanCloud Object Storage.',
  'publish.arvanStep2':
      '2. Crea chiave di accesso e chiave segreta in Chiavi di accesso e inseriscile sopra.',
  'publish.arvanPanelLink': 'Apri pannello ArvanCloud',
  'publish.arvanCustomRegion': 'URL endpoint personalizzato',
  'publish.arvanLiveUrlLabel': 'URL live del sito su ArvanCloud',
  'publish.arvanPendingTitle': 'Bucket pronto da creare: {bucket} ({endpoint})',
  'publish.arvanPendingDesc':
      'Alla prima pubblicazione, bucket e hosting web statico vengono configurati automaticamente.',
  'publish.ftpSubtitle':
      'Sincronizzazione incrementale diretta con hosting condiviso o server privati',
  'publish.ftpConfiguredServer': 'Server attivo: {host}:{port} ({path})',
  'publish.ftpConfiguredBadge': 'Configurato',
  'publish.ftpRequired': 'Host, nome utente e password FTP sono richiesti.',
  'publish.ftpPassUpdate': 'Password FTP (inserisci per cambiare)',
  'publish.ftpPublicUrlLabel': 'URL pubblico del sito (facoltativo)',
  'publish.ftpLiveUrlLabel': 'URL live del sito su FTP',
  'publish.resultDestination': 'Destinazione: {name}',
  'publish.resultTitle': 'Risultato pubblicazione',
  'publish.resultDefaultMsg': 'Sito pubblicato correttamente.',
  'publish.backupAfterPublishTitle': 'Backup privato GitHub',
  'publish.backupAfterPublishSuccess':
      'Snapshot del progetto salvato su {repo} dopo la pubblicazione.',
  'publish.backupAfterPublishUnchanged':
      'Snapshot del progetto invariato dall’ultimo backup riuscito; nessun file aggiuntivo scritto.',
  'publish.backupAfterPublishFailed':
      'Il sito è stato pubblicato, ma il backup privato GitHub non è stato completato. Risolvi il problema qui sotto e riprova solo il backup — il sito non verrà pubblicato di nuovo.',
  'publish.backupRetryBtn': 'Riprova solo backup',
  'publish.statTotal': 'File totali: {count}',
  'publish.statUploaded': 'Caricati: {count}',
  'publish.statUnchanged': 'Invariati: {count}',
  'publish.statDeleted': 'Eliminati: {count}',
  'publish.ghSignInBtn': 'Accedi con GitHub',
  'publish.ghModeOAuth': 'Accesso rapido (OAuth)',
  'publish.ghModeToken': 'Token di accesso',
  'publish.ghModeUsername': 'Nome utente pubblico',
  'publish.ghTokenLabel': 'Token di accesso personale GitHub',
  'publish.ghTokenHint': 'github_pat_... o ghp_...',
  'publish.ghTokenRequired':
      'Inserisci il tuo token di accesso personale GitHub.',
  'publish.ghSelectRepoTitle': 'Seleziona repository',
  'publish.ghSearchReposHint': 'Cerca i tuoi repository...',
  'publish.ghNoReposMatch': 'Nessun repository corrispondente trovato.',
  'publish.ghPublicBadge': 'Pubblico',
  'publish.ghNewRepoBtn': 'Nuovo repository',
  'publish.ghCreateRepoTitle': 'Crea repository GitHub',
  'publish.ghCreateRepoNameLabel': 'Nome repository',
  'publish.ghCreateRepoPrivateLabel': 'Repository privato',
  'publish.ghCreateRepoSubmit': 'Crea e seleziona',
  'publish.ghOAuthNotConfiguredHint':
      'Per abilitare l’accesso GitHub in 1 clic su questo server, imposta GITHUB_OAUTH_CLIENT_ID e GITHUB_OAUTH_CLIENT_SECRET con questo URL di callback di autorizzazione:',
  'publish.ghPublicUsernameReadOnlyNote':
      'Connesso solo con nome utente pubblico — puoi sfogliare repository pubblici. Accedi con GitHub o usa un token di accesso per repository privati e pubblicare direttamente.',

  // AI Workflow Chat Intros & Actions
  'ai.themeWorkflowIntro':
      'Descrivi stile visivo, colori, tipografia e atmosfera di layout del tema del sito. Rifinirò la specifica con te prima di costruire.',
  'ai.buildThemeAction': 'Costruisci e applica tema',
  'ai.pageWorkflowIntro':
      'Dimmi lo scopo di questa pagina e le sezioni necessarie. Pianificherò layout e blocchi con te.',
  'ai.buildPageAction': 'Crea pagina ora',
  'ai.collectionWorkflowIntro':
      'Descrivi le raccolte desiderate (es. Progetti, Articoli, Galleria) oppure incolla JSON/CSV/note grezze in modalità Importa.',
  'ai.buildCollectionAction': 'Crea raccolte',

  // AI-Studio-Style GitHub Connection & Push/Update/Pull Sync
  'github.syncSectionTitle': 'Sincronizzazione sorgente e dati GitHub',
  'github.syncSectionSubtitle':
      'Invia sorgente del tema e dati del sito a GitHub, conferma aggiornamenti o scarica modifiche remote in qualsiasi momento.',
  'github.syncBranchLabel': 'Branch di sincronizzazione sorgente',
  'github.commitMsgLabel': 'Messaggio di commit (facoltativo)',
  'github.commitMsgHint':
      'Aggiorna sorgente tema e dati del sito via Asan Studio',
  'github.pushUpdateBtn': 'Invia / Aggiorna su GitHub',
  'github.pullBtn': 'Scarica da GitHub',
  'github.checkSyncBtn': 'Verifica stato sincronizzazione',
  'github.statusUpToDate': 'Sincronizzato con GitHub ({count} file invariati)',
  'github.statusChangesReady':
      '{count} modifica/e locale/i pronta/e da inviare',
  'github.statusNewRepo': 'Il repository "{repo}" verrà creato al primo invio',
  'github.statusNewBranch':
      'Il branch "{branch}" verrà inizializzato al primo invio',
  'github.lastCommitInfo': 'Ultimo commit su {branch}: {msg}',
  'github.createPrivateRepoOnPush': 'Crea come repository privato se nuovo',
  'github.pullConfirmTitle': 'Scaricare modifiche da GitHub?',
  'github.pullConfirmDesc':
      'Recupera la sorgente tema e i contenuti del sito più recenti da {repo} ({branch}) e aggiorna il tuo studio locale.',
  'github.pullConfirmAction': 'Scarica e applica',
  'github.pullSuccess':
      'Sorgente tema e dati del sito più recenti scaricati da {repo} ({branch}).',
  'github.pullEmptyError':
      'Nessun tema Asan Studio o dato di backup trovato nel branch GitHub selezionato.',
  'github.createTokenLink': 'Crea token GitHub (scope precompilati)',
  'github.copyCallbackUrl': 'Copia URL di callback',
  'github.callbackCopied': 'URL di callback copiata.',
  'github.openRepoLink': 'Apri su GitHub',
  'github.syncPushPullHint':
      'Accedi con GitHub o connetti un token di accesso per inviare aggiornamenti, scaricare modifiche e pubblicare repository privati o pubblici.',
  'github.includesBothHint':
      'Include tema attivo ({theme}) + pagine, raccolte e media.',
  'github.tabPush': 'Invia / Aggiorna',
  'github.tabPull': 'Scarica modifiche',
  'github.panelTitle': 'Sincronizzazione GitHub',
  'github.signInHeading': 'Accedi a GitHub',
  'github.signInBody':
      'Accedere a GitHub offre archiviazione organizzata per temi e dati del sito, sincronizzazione fluida e pubblicazione con un clic su GitHub Pages.',
  'github.signInContinueBtn': 'Accedi a GitHub per continuare',
  'github.grantAccessBtn': 'Concedi accesso ai repository',
  'github.manageAccessBtn': 'Gestisci accesso ai repository',
  'github.accountLabel': 'Account GitHub',
  'github.switchAccount': 'Cambia account',
  'github.repositoriesLabel': 'Repository',
  'github.backupDestinationHint':
      'Scegli un repository per i backup. Il backup richiede un repository privato in cui il tuo account abbia accesso in scrittura.',
  'github.backupViaSettingsBtn': 'Configura backup privato nelle Impostazioni',
  'github.newRepoNameLabel': 'Nome nuovo repository',
  'github.createRepoBtn': 'Crea repository',
  'github.syncHeading': 'Sincronizza su GitHub',
  'github.bidirectionalNote':
      'Le modifiche da Asan Studio verranno sincronizzate su GitHub, e viceversa.',
  'github.manualOAuthTitle': 'Completa accesso GitHub',
  'github.manualOAuthDesc':
      'Se hai approvato l’accesso GitHub nel browser ma non sei tornato automaticamente, incolla qui sotto il link di callback:',
  'github.manualOAuthLabel': 'Link di callback GitHub',
  'github.manualOAuthBtn': 'Completa accesso',
  'github.repositoryDnsError': 'Impossibile risolvere l’indirizzo GitHub. Controlla DNS o VPN e riprova.',
  'github.repositoryNetworkError': 'Impossibile connettersi a GitHub. Controlla la connessione o la VPN e riprova.',
  'github.repositoryTimeoutError': 'La richiesta a GitHub è scaduta. Controlla la connessione e riprova.',
  'github.repositoryRateLimitError': 'Limite di richieste GitHub raggiunto. Attendi prima di riprovare.',
  'github.repositoryHttpError': 'GitHub ha restituito HTTP {status}. Riprova più tardi.',
  'github.repositoryInvalidResponse': 'GitHub ha restituito una risposta inattesa. Controlla il repository e riprova.',
  'github.signInNetworkError': 'Impossibile raggiungere GitHub. Controlla la connessione Internet o VPN e accedi di nuovo.',
  'github.deviceTitle': 'Connetti GitHub',
  'github.deviceInstructions':
      'Apri GitHub e inserisci questo codice monouso per autorizzare Asan Studio:',
  'github.copyDeviceCode': 'Copia codice',
  'github.deviceCodeCopied': 'Codice di verifica GitHub copiato.',
  'github.openVerificationPage': 'Apri GitHub',
  'github.deviceLaunchFailed':
      'Impossibile aprire GitHub. Copia il codice e apri manualmente la pagina di verifica.',
  'github.repoCreatedMsg': 'Repository "{repo}" creato e selezionato.',
  'githubSource.createTitle': 'Crea nuova origine',
  'githubSource.selectedSummary':
      'Selezionato: {repo} · ramo predefinito {branch}',
  'githubSource.empty': 'Nessun repository trovato per questo account.',
  'githubSource.noPrivateRepos':
      'Nessun repository privato con accesso in scrittura trovato. Creane uno qui sotto.',
  'githubSource.createFailed': 'Impossibile creare il repository.',
  'githubSource.themeSourceBadge': 'Origine del tema',
  'githubSource.backupEmpty':
      'Nessun repository trovato per questo account. Crea un repository privato qui sotto per eseguire il backup del sito.',
  'githubSource.backupRepoUnusable':
      '"{repo}" non può essere usato per il backup. Scegli un repository privato con accesso in scrittura o creane uno qui sotto.',
  'githubSource.repoScopeWarning':
      'L’app OAuth di GitHub non ha ricevuto l’ambito repo. Alcuni repository privati potrebbero non comparire. Ricollega l’account e autorizza l’accesso ai repository.',
  'githubSource.ssoWarning':
      'GitHub segnala restrizioni SSO dell’organizzazione. Autorizza l’accesso tramite SSO per visualizzare i repository dell’organizzazione.',
  'githubSource.appPendingOrgApprovalWarning':
      'Se la tua organizzazione richiede un’approvazione, chiedi a un proprietario di approvare l’installazione di Asan Studio su GitHub. Poi torna qui e aggiorna l’elenco.',
  'githubSource.appNotInstalledWarning':
      'L’app GitHub di Asan Studio non è installata per questo account. Installala, concedi l’accesso ai repository e aggiorna l’elenco. I token GitHub App non usano l’ambito OAuth repo.',
  'githubSource.appInstallationUnverifiedWarning':
      'GitHub non ha potuto verificare l’installazione. Controlla che l’app sia installata per questo account e abbia i permessi di lettura di Metadata e scrittura di Contents.',
  'githubSource.appRepositoryAccessWarning':
      'L’app GitHub non vede repository privati con accesso in scrittura. Controlla i repository selezionati per l’installazione e autorizza la lettura di Metadata e la scrittura di Contents.',
};
