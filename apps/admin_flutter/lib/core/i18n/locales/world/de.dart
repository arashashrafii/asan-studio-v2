// German (de) translations for the Asan Studio dashboard.
// Complete map: every key in en.dart plus the 3 account.google* keys
// missing from en.dart (derived from account_signin_dialog.dart usage).
// Terminology follows the former partial map in world_locales.dart
// (e.g. «Einstellungen», «Übersicht», «Theme», «Sammlungen», «KI»),
// corrected where the partial text had drifted from the current
// English source. Formal «Sie» register as in the partial map.

const Map<String, String> deStrings = {
  // App & Branding
  'app.title': 'Asan Studio',
  'app.adminTitle': 'Asan Studio · Admin-Bereich',
  'app.offlineEngine': 'Offline-CMS & Hugo-Engine',
  'app.loading': 'Wird geladen...',
  'app.saveChanges': 'Änderungen speichern',
  'app.saving': 'Speichern...',
  'app.discard': 'Verwerfen',
  'app.cancel': 'Abbrechen',
  'app.confirm': 'Bestätigen',
  'app.delete': 'Löschen',
  'app.edit': 'Bearbeiten',
  'app.create': 'Erstellen',
  'app.add': 'Hinzufügen',
  'app.close': 'Schließen',
  'app.apply': 'Anwenden',
  'app.retry': 'Erneut versuchen',
  'app.back': 'Zurück',
  'app.yes': 'Ja',
  'app.no': 'Nein',
  'app.published': 'Veröffentlicht',
  'app.draft': 'Entwurf',
  'app.defaultTag': 'Tags',
  'app.defaultCategory': 'Allgemein',
  'list.showMore': '10 weitere anzeigen',

  // Language Selector
  'lang.selectLabel': 'Sprache',
  'lang.tooltip': 'Sprache der Oberfläche ändern',
  'lang.settingsTitle': 'Oberflächensprache',
  'lang.settingsSubtitle':
      'Wechseln Sie die Sprache des Admin-Bereichs auf allen Bildschirmen. Standard ist Englisch.',
  'lang.changedTo': 'Oberflächensprache auf {name} geändert.',

  // Account / Google Username Session & Connections
  'account.signIn': 'Anmelden',
  'account.signedInAs': 'Angemeldet als {email}',
  'account.dialogTitle': 'Google-Konto-Sitzung',
  'account.dialogSubtitle':
      'Geben Sie Ihre Google-E-Mail ein, um Ihr Konto für Veröffentlichungen mit einem Klick zu verbinden. KI-Funktionen verwenden Ihren gespeicherten Gemini-API-Schlüssel.',
  'account.aiKeyContinueBtn': 'Mit gespeichertem Schlüssel fortfahren',
  'account.aiKeyOnlyTitle': 'KI mit Ihrem API-Schlüssel nutzen',
  'account.aiKeyOnlyPrompt':
      'Speichern Sie Ihren eigenen Gemini-API-Schlüssel, um KI-Funktionen zu nutzen. Er wird nur auf diesem Gerät gespeichert — keine Google-Anmeldung erforderlich.',
  'account.emailLabel': 'Google-E-Mail / Benutzername',
  'account.emailHint': 'name@gmail.com',
  'account.emailInvalid':
      'Bitte geben Sie eine gültige Google-E-Mail-Adresse ein.',
  'account.signOut': 'Abmelden',
  'account.saveAccount': 'Mit Google fortfahren',
  'account.requiredForPublish':
      'Melden Sie sich zuerst mit Ihrer Google-E-Mail an, um zu veröffentlichen.',
  'account.backupNowBtn': 'Theme & Daten auf GitHub sichern',
  'account.connectedAs': 'Verbunden ({name})',
  'account.notConnectedYet': 'Noch nicht verbunden',
  // Keys missing from en.dart; English derived from
  // widgets/account_signin_dialog.dart usage:
  // googleSignInFailed = fallback error text,
  // googleSigningIn = loading button label,
  // switchGoogleAccount = button label when already signed in.
  'account.googleSignInFailed': 'Google-Anmeldung fehlgeschlagen.',
  'account.googleSigningIn': 'Anmeldung mit Google…',
  'account.switchGoogleAccount': 'Google-Konto wechseln',

  // Setup Screen
  'setup.title': 'Asan Studio einrichten',
  'setup.heroTitle': 'Erstellen Sie Ihre Website offline',
  'setup.heroSubtitle':
      'Wählen Sie unten ein Theme, geben Sie den Namen Ihrer Website ein und beginnen Sie vollständig offline.',
  'setup.signInGoogleBtn': 'Mit Google anmelden',
  'setup.siteNameLabel': 'Website-Name',
  'setup.siteNameHint': 'z. B. Studio Asan',
  'setup.themeSectionTitle': 'Website-Theme wählen',
  'setup.themeSectionSubtitle':
      'Wählen Sie ein Theme, importieren Sie es von GitHub oder als .zip oder erstellen Sie eines mit KI.',
  'setup.createEmpty': 'Leere Website',
  'setup.createSample': 'Beispieldaten',
  'setup.startWithTheme': 'Mit Theme beginnen',
  'setup.siteInitActivity': 'Erste Einrichtung der Website',
  'setup.siteCreatedMessage': 'Website lokal auf diesem Gerät initialisiert.',
  'setup.bundledStarterSampleMessage':
      'GitHub ist nicht erreichbar. Ihre Website wurde mit dem enthaltenen AsanStarter-Beispiel erstellt.',
  'setup.starterSampleUnavailable':
      'Das AsanStarter-Beispiel ist nicht verfügbar. Verbinden Sie sich erneut mit GitHub und versuchen Sie es noch einmal.',
  'setup.noThemesHint': 'Das Standard-Theme AsanStarter wird verwendet.',
  'setup.githubSourceTitle': 'Theme von GitHub importieren',
  'setup.githubSourceSubtitle':
      'Wähle eines deiner Repositories (privat oder öffentlich), um dessen Theme zu importieren.',
  'setup.githubImportSelectedBtn': 'Ausgewähltes Theme importieren',

  // Navigation & Breadcrumbs
  'nav.overview': 'Übersicht',
  'nav.pages': 'Seiten',
  'nav.collections': 'Sammlungen',
  'nav.preview': 'Vorschau',
  'nav.publish': 'Veröffentlichen',
  'nav.settings': 'Einstellungen',
  'nav.breadcrumbHome': 'Start',
  'nav.breadcrumbEditPage': 'Seite bearbeiten',
  'nav.breadcrumbNewCollection': 'Neue Sammlung',
  'nav.breadcrumbCollection': 'Sammlung',
  'nav.breadcrumbCollectionSettings': 'Einstellungen & Tags',
  'nav.breadcrumbEditItem': 'Element bearbeiten',
  'nav.darkModeTooltip': 'Helles / dunkles Theme umschalten',
  'nav.previewTooltip': 'Live-Vorschau der Website öffnen',
  'nav.dirtyBadge': 'Nicht gespeicherte Änderungen',
  'nav.savedBadge': 'Lokal gespeichert',

  // Overview Screen
  'overview.title': 'Übersicht',
  'overview.subtitle':
      'Bearbeiten Sie Seiten, verwalten Sie Sammlungen, sehen Sie sich offline eine Vorschau an und veröffentlichen Sie Ihre Website.',
  'overview.kpiPages': 'Seiten',
  'overview.kpiCollections': 'Sammlungen',
  'overview.kpiItems': 'Elemente',
  'overview.kpiMedia': 'Mediendateien',
  'overview.quickActions': 'Schnellaktionen',
  'overview.actionNewPage': 'Seite erstellen',
  'overview.actionAiPage': 'Seite mit KI erstellen',
  'overview.actionNewCollection': 'Sammlung erstellen',
  'overview.actionAiTheme': 'Theme mit KI erstellen',
  'overview.actionPreview': 'Live-Vorschau',
  'overview.actionPublish': 'Bauen & veröffentlichen',
  'overview.activityChartTitle': '7-Tage-Aktivität',
  'overview.recentActivityTitle': 'Letzte Aktivität',
  'overview.noActivity': 'Noch keine letzte Aktivität aufgezeichnet.',
  'overview.backupSectionTitle': 'Offline-Backup & Wiederherstellung',
  'overview.downloadBackup': 'Vollständiges Backup herunterladen (.zip)',
  'overview.restoreBackup': 'Backup wiederherstellen (.zip / .json)',
  'overview.backupReady': 'Vollständiges Backup-Archiv (.zip) vorbereitet.',
  'overview.backupRestored': 'Backup erfolgreich wiederhergestellt.',
  'overview.backupInvalid': 'Das Dateiformat des Backups ist ungültig.',

  // Search
  'search.placeholder': 'Seiten, Sammlungen oder Elemente suchen...',
  'search.noResults': 'Keine übereinstimmenden Ergebnisse gefunden.',
  'search.typePage': 'Seite',
  'search.typeCollection': 'Sammlung',
  'search.typeItem': 'Element',

  // Pages & Page Editor
  'pages.title': 'Seiten',
  'pages.subtitle':
      'Erstellen und organisieren Sie statische Seiten und Abschnitte der Startseite.',
  'pages.newPage': 'Neue Seite',
  'pages.aiCreatePage': 'Seite mit KI erstellen',
  'pages.empty':
      'Noch keine Seiten. Erstellen Sie eine manuell oder generieren Sie eine mit KI.',
  'pages.blocksCount': '{count} Blöcke',
  'pages.deleteTitle': 'Seite löschen',
  'pages.deleteConfirm':
      'Seite "{title}" löschen? Diese Aktion kann vor dem Speichern rückgängig gemacht werden.',
  'pages.createDialogTitle': 'Neue Seite erstellen',
  'pages.titleLabel': 'Seitentitel',
  'pages.slugLabel': 'URL-Slug',
  'pages.activityCreate': 'Seite "{title}" erstellt',
  'pages.activityDelete': 'Seite "{title}" gelöscht',
  'pages.notFound': 'Seite nicht gefunden.',
  'pageEditor.pageDetails': 'Seitendetails',
  'pageEditor.seoDescription': 'SEO-Beschreibung',
  'pageEditor.seoAutoHint':
      'Wird automatisch aus dem Inhalt generiert, sofern kein manueller Text eingegeben wird.',
  'pageEditor.seoManual': 'Manuelle SEO-Beschreibung',
  'pageEditor.seoAuto': 'Automatische SEO-Beschreibung',
  'pageEditor.publishSwitch': 'Seite auf der Live-Website veröffentlichen',
  'pageEditor.blocksTitle': 'Blöcke des Seiteninhalts',
  'pageEditor.addRichText': 'Rich Text hinzufügen',
  'pageEditor.addImage': 'Bild hinzufügen',
  'pageEditor.addGallery': 'Galerie hinzufügen',
  'pageEditor.addCollectionView': 'Sammlungsansicht hinzufügen',
  'pageEditor.blockRichText': 'Rich-Text-Block',
  'pageEditor.blockImage': 'Bildblock',
  'pageEditor.blockGallery': 'Galerieblock',
  'pageEditor.blockCollectionView': 'Block für Sammlungsansicht',
  'pageEditor.chooseImage': 'Bild wählen',
  'pageEditor.align': 'Ausrichtung',
  'pageEditor.size': 'Größe',
  'pageEditor.alignStart': 'Start',
  'pageEditor.alignCenter': 'Mitte',
  'pageEditor.alignEnd': 'Ende',
  'pageEditor.sizeSmall': 'Klein',
  'pageEditor.sizeMedium': 'Mittel',
  'pageEditor.sizeLarge': 'Groß',
  'pageEditor.viewStyle': 'Layout',
  'pageEditor.sortOrder': 'Sortierreihenfolge',
  'pageEditor.limitCount': 'Max. Elemente',
  'pageEditor.sortManual': 'Manuell',
  'pageEditor.sortNewest': 'Neueste',
  'pageEditor.sortTitle': 'Titel',
  'pageEditor.selectCollection': 'Sammlung wählen',
  'pageEditor.moveUp': 'Nach oben',
  'pageEditor.moveDown': 'Nach unten',
  'pageEditor.removeBlock': 'Block entfernen',

  // Collections & Items
  'collections.title': 'Sammlungen',
  'collections.subtitle':
      'Organisieren Sie Artikel, Portfolios, Ausstellungen und Bildergalerien.',
  'collections.newCollection': 'Neue Sammlung',
  'collections.aiCreateOrImport': 'KI erstellen / importieren',
  'collections.empty':
      'Noch keine Sammlungen. Erstellen oder importieren Sie Sammlungen, um zu beginnen.',
  'collections.itemsCount': '{count} Elemente',
  'collections.kindContent': 'Inhalt / Artikel',
  'collections.kindGallery': 'Bildergalerie',
  'collections.openItems': 'Elemente verwalten',
  'collections.openSettings': 'Einstellungen',
  'collections.createTitle': 'Sammlung erstellen',
  'collections.nameLabel': 'Sammlungsname',
  'collections.slugLabel': 'Sammlungs-Slug',
  'collections.kindLabel': 'Sammlungstyp',
  'collections.layoutLabel': 'Listenlayout',
  'collections.loadingLabel': 'Paginierungsmodus',
  'collections.layoutGrid': 'Raster',
  'collections.layoutList': 'Liste',
  'collections.layoutMasonry': 'Masonry',
  'collections.loadingShowMore': '„Mehr anzeigen“-Schaltfläche',
  'collections.loadingPagination': 'Seitenzahlen',
  'collections.activityCreate': 'Sammlung "{name}" erstellt',
  'collections.activityDelete': 'Sammlung "{name}" gelöscht',
  'collections.notFound': 'Sammlung nicht gefunden.',
  'collections.deleteTitle': 'Sammlung löschen',
  'collections.deleteConfirm': 'Sammlung "{name}" löschen?',
  'collections.itemsTitle': 'Elemente',
  'collections.addItem': 'Element hinzufügen',
  'collections.noItems': 'Noch keine Elemente in dieser Sammlung.',
  'collections.settingsTitle': 'Sammlungseinstellungen & Tags',
  'collections.tagsTitle': 'Tags',
  'collections.addTagHint': 'Name des neuen Tags',
  'collections.addTagButton': 'Tag hinzufügen',
  'collections.fieldsTitle': 'Benutzerdefinierte Felder',
  'collections.addFieldButton': 'Feld hinzufügen',
  'collections.fieldLabel': 'Feldbezeichnung',
  'collections.fieldType': 'Feldtyp',
  'collections.fieldTextPlain': 'Klartext',
  'collections.fieldTextRich': 'Rich Text',
  'collections.fieldGallery': 'Galerie',
  'collections.fieldLink': 'Link',
  'collections.deleteCollectionBtn': 'Sammlung löschen',
  'collections.activityAddItem': 'Element zu "{name}" hinzugefügt',
  'collections.activityDeleteItem': 'Element "{name}" gelöscht',
  'itemEditor.title': 'Element bearbeiten',
  'itemEditor.notFound': 'Element nicht gefunden.',
  'itemEditor.itemTitleLabel': 'Titel',
  'itemEditor.itemSlugLabel': 'URL-Slug',
  'itemEditor.publishItem': 'Dieses Element veröffentlichen',
  'itemEditor.coverImage': 'Titelbild',
  'itemEditor.setCoverImage': 'Titelbild hochladen',
  'itemEditor.removeCoverImage': 'Titelbild entfernen',
  'itemEditor.excerptLabel': 'Auszug / Zusammenfassung',
  'itemEditor.excerptAuto': 'Automatischer Auszug aus dem Haupttext',
  'itemEditor.excerptManual': 'Manueller Auszug',
  'itemEditor.deleteItem': 'Element löschen',
  'itemEditor.deleteConfirm': 'Element "{name}" löschen?',
  'itemEditor.noTagsAvailable':
      'In dieser Sammlung sind keine Tags konfiguriert.',
  'itemEditor.linkLabel': 'Linkbeschriftung',
  'itemEditor.linkHref': 'Link-URL',

  // Rich Document & Media Editors
  'richEditor.paragraph': 'Absatz',
  'richEditor.heading2': 'Überschrift 2',
  'richEditor.heading3': 'Überschrift 3',
  'richEditor.heading4': 'Überschrift 4',
  'richEditor.addParagraph': 'Absatz',
  'richEditor.addHeading': 'Überschrift',
  'richEditor.addGallery': 'Galerie',
  'richEditor.insertImage': 'Bild einfügen',
  'richEditor.aiAssist': 'Mit KI schreiben & Bild',
  'richEditor.bold': 'Fett',
  'richEditor.italic': 'Kursiv',
  'richEditor.small': 'Klein',
  'richEditor.normal': 'Normal',
  'richEditor.large': 'Groß',
  'richEditor.placeholder': 'Hier schreiben...',
  'mediaGallery.addImage': 'Bild hinzufügen',
  'mediaGallery.aiImage': 'Bild mit KI generieren',
  'mediaGallery.empty': 'Noch keine Bilder hinzugefügt.',
  'mediaGallery.altLabel': 'Alt-Text / Bildunterschrift',
  'mediaGallery.placementInline': 'Inline',
  'mediaGallery.placementWrapStart': 'Umbruch am Anfang',
  'mediaGallery.placementWrapEnd': 'Umbruch am Ende',
  'mediaGallery.placementBlockStart': 'Block am Anfang',
  'mediaGallery.placementBlockCenter': 'Block mittig',
  'mediaGallery.placementBlockEnd': 'Block am Ende',
  'mediaGallery.remove': 'Bild entfernen',

  // Settings & Theme Panel
  'settings.title': 'Einstellungen',
  'settings.subtitle':
      'Verwalten Sie Ihren Website-Namen, Ihr Theme, Ihre Sprache und Ihre Backups.',
  'settings.siteInfoTitle': 'Website-Informationen',
  'settings.siteName': 'Website-Name',
  'settings.siteTagline': 'Slogan / Untertitel',
  'settings.siteEmail': 'Kontakt-E-Mail',
  'settings.sitePhone': 'Telefonnummer',
  'settings.siteContentLang': 'Sprache der generierten Website',
  'settings.siteContentDir': 'Ausrichtung der generierten Website',
  'settings.dirLtr': 'Von links nach rechts (LTR)',
  'settings.dirRtl': 'Von rechts nach links (RTL)',
  'settings.themeSectionTitle': 'Website-Theme & Design',
  'settings.backupSectionTitle': 'Backup & Datenportabilität',
  'settings.geminiKeyTitle': 'Gemini-API-Schlüssel',
  'settings.geminiKeySubtitle':
      'Nutzen Sie Ihren eigenen Gemini-API-Schlüssel für die KI-Generierung von Themes und Inhalten. Er wird nur auf diesem Gerät gespeichert.',
  'settings.geminiKeyLabel': 'Gemini-API-Schlüssel',
  'settings.geminiKeyHint': 'AIza...',
  'settings.geminiKeySaved':
      'Auf diesem Gerät ist ein persönlicher Schlüssel gespeichert.',
  'settings.geminiKeySaveBtn': 'Schlüssel speichern',
  'settings.geminiKeyClearBtn': 'Schlüssel entfernen',
  'settings.geminiKeySavedMsg':
      'Gemini-API-Schlüssel auf diesem Gerät gespeichert.',
  'settings.geminiKeyClearedMsg':
      'Gemini-API-Schlüssel von diesem Gerät entfernt.',
  'settings.geminiKeyGuide':
      'KI-Funktionen benötigen Ihren eigenen Gemini-API-Schlüssel. Noch kein Schlüssel? Erstellen Sie einen in Google AI Studio, kopieren Sie ihn, fügen Sie ihn hier ein und speichern Sie ihn.',
  'settings.geminiKeyCreateBtn': 'Schlüssel in Google AI Studio erstellen',
  'settings.openSetupTitle': 'Bildschirm für die Erste Einrichtung',
  'settings.openSetupSubtitle':
      'Kehren Sie zum Bildschirm der Ersteinrichtung zurück, um ein Theme zu wählen oder zu generieren und eine neue Website zu starten',
  'settings.openSetupBtn': 'Einrichtungsbildschirm öffnen',
  'settings.deleteDataTitle': 'Website-Daten löschen & zurücksetzen',
  'settings.deleteDataSubtitle':
      'Löscht alle aktuellen Inhalte, Artikel und Einstellungen, um die Website zurückzusetzen',
  'settings.deleteDataBtn': 'Website-Daten löschen',
  'settings.deleteDataConfirmTitle': 'Datenlöschung bestätigen',
  'settings.deleteDataConfirmDesc':
      'Diese Aktion ist unumkehrbar. Alle Inhalte der Website werden gelöscht. Geben Sie unten "delete data" ein, um zu bestätigen:',
  'settings.deleteDataConfirmAction': 'Daten dauerhaft löschen',
  'settings.deleteDataSuccess':
      'Die Website-Daten wurden erfolgreich gelöscht und zurückgesetzt.',
  'settings.deleteDataCacheFailed':
      'Die Website-Daten wurden gelöscht, aber die Bereinigung des Browser-Cache ist fehlgeschlagen. Laden Sie neu und versuchen Sie es erneut.',
  'settings.importThemeSampleTitle': 'Beispiel-Daten des Themes importieren',
  'settings.importThemeSampleSubtitle':
      'Lädt Beispiel-Seiten, Artikel und Beispiel-Inhalte, die mit dem aktuell aktiven Theme gebündelt sind',
  'settings.importThemeSampleBtn': 'Beispiel-Daten des Themes importieren',
  'settings.importThemeSampleConfirmTitle':
      'Beispiel-Inhalte des Themes importieren?',
  'settings.importThemeSampleConfirmDesc':
      'Dies lädt die Beispiel-Daten für das aktive Theme ({theme}). Alle nicht gespeicherten Änderungen werden durch den Demo-Datensatz des Themes ersetzt. Möchten Sie fortfahren?',
  'settings.importThemeSampleSuccess':
      'Die Beispiel-Daten des Themes wurden erfolgreich geladen.',
  'settings.importThemeSampleFailed':
      'Für dieses Theme wurden keine Beispiel-Daten gefunden.',
  'settings.importFromRepoLabel': 'GitHub-Repository',
  'settings.importFromRepoHint': 'z. B. arashashrafii/asan-starter-theme',
  'settings.importSourceActiveTheme': 'Repository des aktiven Themes',
  'settings.importSourceCustomRepo':
      'Benutzerdefiniertes / importiertes GitHub-Repository',
  'settings.importLangLabel': 'Sprache der Beispiel-Inhalte',
  'settings.importLangEn': 'Englisch (Standard)',
  'settings.importLangFa': 'Persisch (فارسی)',
  'themePanel.title': 'Themes',
  'themePanel.subtitle':
      'Wechseln Sie Themes oder erstellen Sie ein neues mit KI.',
  'themePanel.activeBadge': 'Aktiv',
  'themePanel.installedBadge': 'Installiert',
  'themePanel.availableBadge': 'Verfügbar',
  'themePanel.applyButton': 'Theme anwenden',
  'themePanel.installButton': 'Installieren & anwenden',
  'themePanel.refreshCatalog': 'Katalog aktualisieren',
  'themePanel.createWithAi': 'Theme mit KI erstellen',
  'themePanel.importCustom': 'Theme importieren (ZIP / GitHub)',
  'themePanel.switchedLog': 'Website-Theme auf {name} gewechselt',
  'themePanel.appliedSuccess': 'Das Theme "{name}" ist jetzt aktiv.',
  'themePanel.installFirstError':
      'Installieren Sie das Theme, bevor Sie es aktivieren.',
  'themePanel.installedReady':
      'Theme "{name}" geprüft & installiert. Klicken Sie auf „Theme anwenden“, um es zu aktivieren.',
  'themePanel.catalogDetected': '{count} Theme(s) erkannt ({names}).',
  'themePanel.invalidConfigWarning':
      'Die Theme-Konfiguration muss aktualisiert werden. Klicken Sie auf „Theme anwenden“, um sie zu korrigieren; Ihre Inhalte bleiben sicher.',
  'themeImport.dialogTitle': 'Theme importieren',
  'themeImport.dialogSubtitle':
      'Importieren Sie ein Asan Studio Theme von GitHub oder aus einer lokalen .zip-Datei.',
  'themeImport.tabGitHub': 'GitHub-Repository',
  'themeImport.tabZip': 'Lokale .zip-Datei',
  'themeImport.privateGitHubHint':
      'Öffentliche Repositories benötigen keine Anmeldung — geben Sie unten owner/repo zum Importieren ein. Melden Sie sich nur an, um Ihre eigenen Repositories zu durchsuchen, auch private.',
  'themeImport.signInUnavailableHint':
      'GitHub-Anmeldung ist in dieser Build nicht verfügbar. Öffentliche Repositories können importiert werden, indem Sie unten owner/repo eingeben — ohne Anmeldung. Für private Repositories melden Sie sich aus einer konfigurierten Build an, fügen Sie ein GitHub-Token in den Einstellungen hinzu oder verwenden Sie die ZIP-Registerkarte.',
  'themeImport.privateRepoAccessError':
      'Auf dieses Repository konnte nicht zugegriffen werden. Es ist möglicherweise privat, oder der owner/repo-Name ist falsch. Melden Sie sich an, fügen Sie ein GitHub-Token in den Einstellungen hinzu, oder prüfen Sie den Namen und versuchen Sie es erneut.',
  'themeImport.refreshRepos': 'Aktualisieren',
  'themeImport.filterRepos': 'Repositories filtern...',
  'themeImport.privateBadge': 'Privat',
  'themeImport.repoLabel': 'GitHub-Repository (owner/repo oder URL)',
  'themeImport.branchLabel': 'Branchname (optional)',
  'themeImport.subdirLabel': 'Unterverzeichnis (optional)',
  'themeImport.subdirHint': 'z. B. themes/mein-theme',
  'themeImport.zipContractHint':
      'Wählen Sie ein .zip-Archiv mit theme.json (studioContractVersion: "1"), Hugo-Konfiguration und layouts/.',
  'themeImport.pickZipBtn': '.zip-Archiv wählen & importieren',
  'themeImport.applyImmediately': 'Importiertes Theme sofort aktivieren',
  'themeImport.importing':
      'Theme-Vertrag wird geprüft und mit Hugo kompiliert...',
  'themeImport.importGitHubBtn': 'Von GitHub importieren',
  'themeImport.importedLog': 'Benutzerdefiniertes Theme "{name}" importiert',
  'themeImport.importedMessage':
      'Benutzerdefiniertes Theme "{name}" importiert & geprüft!',
  'themeImport.starterDemoTitle': 'AsanStarter-Demo-Inhalte auch laden?',
  'themeImport.starterDemoDesc':
      'Dies ist das offizielle AsanStarter-Theme. Sie können nur das Theme importieren oder auch dessen Demo-Inhalte laden (Startbereich, Seiten, Beispielprojekte und Bilder) — genau wie auf der öffentlichen Demo-Website. Das Laden der Demo-Inhalte ersetzt die aktuellen Inhalte Ihrer Website.',
  'themeImport.repositoryContentOptIn':
      'Auch Repository-Inhalte importieren (aktuelle Website ersetzen)',
  'themeImport.repositoryContentTitle':
      'Gesamte Repository-Website importieren?',
  'themeImport.repositoryContentDesc': 'Geprüfte Inhalte und Bilder der ausgewählten Version ersetzen Seiten, Sammlungen und Einstellungen. Lokale Medien bleiben erhalten; Konflikte werden abgelehnt.',
  'themeImport.themeOnlyBtn': 'Nur Theme importieren',
  'themeImport.withDemoBtn': 'Theme + Demo-Inhalte importieren',

  // Preview & Hugo Diagnostics
  'preview.title': 'Website-Vorschau',
  'preview.hugoError': 'Hugo-Vorschaufehler: {error}',
  'preview.subtitle':
      'Erstellen und prüfen Sie Ihre statische Website offline mit der eingebetteten Hugo-WASM-Engine.',
  'preview.rebuildButton': 'Vorschau neu erstellen',
  'preview.downloadZipButton': 'Statisches ZIP exportieren',
  'preview.openFullscreen': 'Vollbild öffnen',
  'preview.noBuildYet':
      'Noch kein Vorschau-Build. Klicken Sie auf „Vorschau neu erstellen“, um Ihre Website zu kompilieren.',
  'preview.buildSummary': '{files} Dateien, {routes} HTML-Routen',
  'preview.offlineReady': 'Offline-Hugo-Build bereit ({count} Dateien).',
  'preview.zipReady': 'Das ZIP-Archiv der statischen Website ist bereit.',
  'preview.engineUnavailable':
      'Eingebettete Hugo-Engine nicht verfügbar: Vorschau, ZIP-Export und Veröffentlichung benötigen die eingebaute Hugo-Engine, die in diesem Build fehlt oder nicht geladen werden konnte. Installieren Sie die App neu; für lokale Entwicklungs-Builds erstellen Sie die Engine mit tool/build_hugo_engine.sh.',
  'preview.engineFailed':
      'Hugo-Build mit eingebetteter Engine fehlgeschlagen: {error}',
  'preview.usingHugo': 'Eingebettete Hugo-Engine aktiv',

  // Publish Screen & Fallback Hosting
  'publish.title': 'Bauen & veröffentlichen',
  'publish.subtitle':
      'Veröffentlichen Sie Ihre Website online oder laden Sie sie als ZIP-Datei herunter.',
  'publish.staticExportTitle': 'Statischer Offline-Build & ZIP',
  'publish.buildNow': 'Statische Ausgabe bauen',
  'publish.downloadZip': 'Statisches ZIP herunterladen',
  'publish.providersTitle': 'Hosting-Ziele',
  'publish.providerCloudflare': 'Cloudflare Pages',
  'publish.providerGitHub': 'GitHub Pages',
  'publish.providerArvan': 'ArvanCloud Object Storage',
  'publish.providerFtp': 'FTP / FTPS-Server',
  'publish.connected': 'Verbunden',
  'publish.notConnected': 'Nicht konfiguriert',
  'publish.connectToken': 'Mit API-Token verbinden',
  'publish.tokenLabel': 'API-Token',
  'publish.disconnect': 'Trennen',
  'publish.publishProduction': 'Produktion veröffentlichen',
  'publish.publishPreview': 'Vorschau veröffentlichen',
  'publish.githubRepoLabel': 'Repository-Name (optional)',
  'publish.githubBranchLabel': 'Branch',
  'publish.publishGitHub': 'Auf GitHub Pages veröffentlichen',
  'publish.ghPagesRequirementsTitle': 'Voraussetzungen für GitHub Pages',
  'publish.ghPagesRootSite':
      'Root-Website: Ein Repository namens <owner>.github.io veröffentlicht unter https://<owner>.github.io/.',
  'publish.ghPagesProjectSite':
      'Projekt-Website: Das Repository {repo} veröffentlicht aus dem Branch {branch} unter https://<owner>.github.io/<repo>/.',
  'publish.ghPagesEnableHint':
      'GitHub Pages muss für das Repository aktiviert sein. Asan Studio aktiviert es automatisch, wenn Ihr GitHub-Konto dazu berechtigt ist.',
  'publish.arvanAccessKey': 'Zugriffsschlüssel',
  'publish.arvanSecretKey': 'Geheimer Schlüssel',
  'publish.arvanBucket': 'Bucket-Name',
  'publish.arvanRegion': 'Region',
  'publish.arvanEndpoint': 'Endpoint-URL',
  'publish.connectArvan': 'ArvanCloud prüfen & verbinden',
  'publish.publishArvan': 'Auf ArvanCloud veröffentlichen',
  'publish.ftpHost': 'FTP-Host',
  'publish.ftpPort': 'Port',
  'publish.ftpUser': 'Benutzername',
  'publish.ftpPass': 'Passwort',
  'publish.ftpPath': 'Remote-Verzeichnis',
  'publish.ftpTls': 'FTPS verwenden (TLS)',
  'publish.connectFtp': 'FTP speichern & testen',
  'publish.publishFtp': 'Über FTP hochladen',
  'publish.openLiveUrl': 'Live-Website öffnen',
  'publish.fallbackCardTitle': 'Schnell veröffentlichen',
  'publish.fallbackCardSubtitle':
      'Veröffentlichen Sie direkt mit Ihrem Google-Konto — keine Einrichtung nötig.',
  'publish.fallbackCloudflareBtn':
      'Über Google-Konto auf Cloudflare veröffentlichen',
  'publish.fallbackGitHubBtn': 'Über Google-Konto auf GitHub veröffentlichen',
  'publish.fallbackSignedInAs': 'Angemeldet als: {email}',
  'publish.fallbackSignInFirst':
      'Melden Sie sich mit Google an, um zu veröffentlichen',
  'publish.fallbackNotConfigured':
      'Das automatische Veröffentlichen über den Server ist hier noch nicht konfiguriert. Sie können die statische ZIP-Datei jederzeit herunterladen.',

  // AI Features (1-6)
  'ai.badge': 'Gemini KI',
  'ai.fieldButtonTooltip': 'KI-Assistent für Inhalt & Bild',
  'ai.chatTitle': 'KI-Assistent für Inhalt & Bild',
  'ai.chatSubtitle':
      'Bitten Sie Gemini, für "{field}" zu schreiben, zu verbessern, zu übersetzen oder eine Illustration zu generieren.',
  'ai.modeText': 'Text schreiben & verfeinern',
  'ai.modeImage': 'Kunstwerk generieren',
  'ai.promptHint':
      'Bitten Sie die KI, einen Text zu entwerfen, umzuschreiben, zu kürzen oder ein Bild zu beschreiben...',
  'ai.send': 'Senden',
  'ai.thinking': 'Denken...',
  'ai.generatingImage': 'Kunstwerk wird generiert...',
  'ai.applyText': 'Auf Feld anwenden',
  'ai.insertImage': 'Bild hochladen & einfügen',
  'ai.emptyChatHint':
      'Versuchen Sie: „Schreibe eine warme Bio in 2 Absätzen“ oder wechseln Sie zu „Kunstwerk generieren“, um ein Bild direkt in dieses Feld zu erstellen.',
  'ai.imageStyleLabel': 'Visueller Stil',
  'ai.imageStyleEditorial': 'Redaktionelle Illustration',
  'ai.imageStyleMinimalist': 'Minimalistische Architektur',
  'ai.imageStyleBotanical': 'Botanik als Fine Art',
  'ai.imageStyleGeometric': 'Modernes geometrisches Plakat',
  'ai.imagePromptLabel': 'Beschreiben Sie das zu generierende Bild',
  'ai.imagePromptHint':
      'z. B. Minimalistische warme Keramikvase auf Leinentisch, redaktionelles Sonnenlicht',
  'ai.generateImageBtn': 'Kunstwerk generieren',
  'ai.imagePreviewReady':
      'Kunstwerk-Vorschau bereit — klicken Sie unten, um zu speichern & einzufügen.',
  'ai.themeDialogTitle': 'Neues Theme mit KI erstellen',
  'ai.themeDialogSubtitle':
      'Beschreiben Sie den visuellen Stil, die Farben, Typografie und Stimmung. Gemini generiert ein Asan Studio Theme Contract v1 Hugo-Theme-Bundle.',
  'ai.themePromptHint':
      'z. B. Minimalistisches Architektur-Portfolio in warmem Knochenweiß, Anthrazit-Tinte, Terrakotta-Akzent, Serif-Überschriften',
  'ai.themeGenerating': 'Hugo-Theme-Bundle wird entworfen und geprüft...',
  'ai.themeSuccess': 'Neues KI-Theme "{name}" erstellt und angewendet!',
  'ai.themeBackupTitle': 'Theme erstellt — Quelle & Daten auf GitHub sichern',
  'ai.themeBackupDesc':
      'Ihr benutzerdefiniertes Theme "{name}" ist bereit. Sichern Sie seine Theme-Quelldateien und Ihre Website-Daten auf GitHub, damit Design und Inhalte sicher erhalten bleiben.',
  'ai.themeBackupToGitHub': 'Theme & Daten auf GitHub sichern',
  'ai.themeBackupConnecting':
      'Theme-Quelle und Website-Daten werden auf GitHub gesichert...',
  'ai.themeBackupSuccess':
      'Theme-Quelle und Website-Daten auf GitHub gesichert ({repo}).',
  'ai.themeConnectGitHubPrompt':
      'Geben Sie Ihren GitHub-Benutzernamen ein, um Ihre benutzerdefinierte Theme-Quelle und Ihre Website-Daten automatisch zu sichern.',
  'ai.themeConnectAndBackup': 'GitHub verbinden & sichern',
  'ai.themeDownloadSourceZip': 'Theme-Quelle herunterladen (.zip)',
  'ai.themeSourceZipReady': 'Theme-Quellcode-ZIP heruntergeladen.',
  'ai.themeBackupDone': 'Fertig',
  'ai.pageDialogTitle': 'Seite mit KI erstellen',
  'ai.pageDialogSubtitle':
      'Beschreiben Sie Thema und Abschnitte der Seite. Gemini erstellt eine vollständige ContentV2-Seite mit Blöcken.',
  'ai.pagePromptHint':
      'z. B. Eine „Über uns & Studio-Prozess“-Seite mit Einleitung, visueller Geschichte und Link zu unserer Portfolio-Sammlung',
  'ai.pageGenerateImages':
      'Auch KI-Illustrationen für Bildabschnitte generieren',
  'ai.pageGenerating': 'Seitenstruktur und -blöcke werden erstellt...',
  'ai.pageSuccess': 'Seite "{title}" erstellt!',
  'ai.collectionDialogTitle': 'Sammlungen mit KI erstellen oder importieren',
  'ai.collectionModeCreate': 'Neue Sammlung(en) beschreiben',
  'ai.collectionModeImport': 'Rohdaten importieren (JSON / CSV / Text)',
  'ai.collectionPromptHint':
      'z. B. Erstellen Sie eine Sammlungen „Ausstellungen“ mit 4 aktuellen Shows und eine Sammlung „Presseartikel“ mit 3 Rezensionen',
  'ai.collectionImportHint':
      'Fügen Sie hier JSON, CSV, eine Markdown-Liste oder unstrukturierte Notizen ein...',
  'ai.collectionGenerateImages': 'Titelbilder für Elemente generieren',
  'ai.collectionGenerating': 'Sammlungen und Elemente werden strukturiert...',
  'ai.collectionSuccess':
      '{collections} Sammlung(en) und {items} Element(e) hinzugefügt.',
  'ai.helpGlobalTooltip': 'Anleitung & KI-Hilfe',
  'ai.helpGlobalTitle': 'Asan Studio Anleitung & KI-Assistent',
  'ai.helpGlobalDescription':
      'Lesen Sie unten die vollständige Schritt-für-Schritt-Anleitung oder fragen Sie die KI alles über das Erstellen von Seiten, Sammlungen und Themes, die Offline-Vorschau oder das Veröffentlichen.',
  'help.completeGuideTitle': 'Vollständige Asan Studio Anleitung',
  'ai.helpAskTitle': 'KI-Assistent fragen',
  'ai.helpAskHint': 'Fragen Sie etwas über Asan Studio...',

  // Validators & Messages
  'val.siteNameRequired': 'Bitte geben Sie einen Website-Namen ein.',
  'val.emailInvalid': 'Die E-Mail-Adresse ist ungültig.',
  'val.tooManyEntries':
      'Die Gesamtzahl der Seiten und Sammlungs-Elemente überschreitet das Limit (500).',
  'val.duplicateId': 'Doppelte ID gefunden.',
  'val.duplicatePath': 'Der Pfad ({path}) wird bereits von {owner} verwendet.',
  'val.pageTitleRequired': 'Bitte geben Sie einen Seitentitel ein.',
  'val.pageSlugInvalid': 'Der URL-Slug der Seite ist ungültig oder reserviert.',
  'val.collectionNameRequired': 'Bitte geben Sie einen Sammlungsnamen ein.',
  'val.collectionSlugInvalid':
      'Der URL-Slug der Sammlung ist ungültig oder reserviert.',
  'val.contentMasonryUnsupported':
      'Das Masonry-Layout wird für Inhaltssammlungen nicht unterstützt.',
  'val.galleryListUnsupported':
      'Wählen Sie für Bildergalerien das Raster- oder Masonry-Layout.',
  'val.itemCollectionLangMismatch':
      'Die Eintragssprache {itemLanguage} stimmt nicht mit der Sammlungssprache {collectionLanguage} überein.',
  'val.collectionMissing':
      'Die Sammlung für dieses Element wurde nicht gefunden.',
  'val.itemSlugInvalid':
      'Der Element-Slug darf nur Kleinbuchstaben, Ziffern und Bindestriche enthalten.',
  'val.itemTitleRequired':
      'Bitte geben Sie einen Titel für dieses Element ein.',
  'val.galleryImageRequired':
      'Fügen Sie mindestens ein Bild hinzu, bevor Sie ein Galerie-Element veröffentlichen.',
  'val.coverInvalid': 'Der Pfad des Titelbilds ist ungültig.',
  'val.linkInvalid':
      'Der Link muss ein relativer Pfad oder eine http/https/mailto/tel-URL sein.',
  'val.defaultLangInvalid':
      'Ungültiges Tag für die Standard-Content-Sprache: {tag}.',
  'val.contentLangInvalid': 'Ungültiges Tag für die Content-Sprache: {tag}.',
  'val.duplicateContentLang': 'Doppelte Content-Sprach-Tags.',
  'val.defaultLangNotEnabled':
      'Die Standard-Content-Sprache {language} ist nicht in den aktivierten Sprachen enthalten.',
  'val.recordLangInvalid': 'Ungültiges Sprach-Tag: {tag}.',
  'val.recordLangNotEnabled':
      'Die Sprache {language} ist keine aktivierte Content-Sprache.',
  'val.duplicateVariant':
      'Doppelte Variante für die Übersetzungsgruppe {group} in der Sprache {language}.',
  'val.slugCollidesLangPrefix':
      'Der Slug {slug} kollidiert mit einem Content-Sprach-Präfix.',
  'settings.contentLangsTitle': 'Content-Sprachen',
  'settings.contentLangsSubtitle':
      'Wählen Sie die Standardsprache und die Sprachen, die diese Website enthalten kann. Bestehende Inhalte behalten ihre aktuellen Adressen.',
  'settings.defaultContentLang': 'Standard-Content-Sprache',
  'settings.enabledContentLangs': 'Aktivierte Content-Sprachen',
  'settings.contentLangDisableBlockedDefault':
      'Die Standard-Content-Sprache muss aktiviert bleiben.',
  'settings.contentLangDisableBlockedRecords':
      '{language} kann nicht deaktiviert werden: {count} Content-Datensatz/-datensätze verwenden diese Sprache noch. Löschen Sie diese Datensätze zuerst.',
  'settings.contentLangsHint':
      'Hier können nur Sprachen aus der App-Registry ausgewählt werden (v1). Eigene Sprach-Tags werden noch nicht unterstützt.',
  'contentLang.editingLabel': 'Bearbeitungssprache',
  'contentLang.missingBadge': 'Übersetzung fehlt: {language}',
  'contentLang.createTranslation': 'Übersetzung erstellen',
  'migration.reviewButton': 'Legacy-Übersetzungen prüfen ({count})',
  'migration.reviewHint':
      'Importierte Inhalte aus der Zeit vor der Sprachkennzeichnung können unverknüpfte übersetzte Kopien enthalten (zum Beispiel persische Seiten unter /about-fa/). Prüfen Sie die vorgeschlagenen Paare, um sie korrekt zu verknüpfen.',
  'migration.dialogTitle': 'Legacy-Übersetzungen verknüpfen',
  'migration.dialogDesc':
      'Jedes Paar unten sieht aus wie zwei Kopien desselben Inhalts in verschiedenen Sprachen, die vor der Sprach-Tags importiert wurden. Beim Verknüpfen erhält die Kopie mit Suffix die passende Sprache und wird mit der anderen Kopie verbunden. Verknüpfte Datensätze wechseln zu sprachpräfixierten Adressen (zum Beispiel wird /about-fa/ zu /fa/about/); alte Adressen mit Suffix funktionieren dann nicht mehr, und es werden keine Weiterleitungen für sie erstellt.',
  'migration.ambiguousBadge': 'Prüfung nötig',
  'migration.ambiguousHint':
      'Diese Paarung ist nicht sicher. Aktivieren Sie sie nur, wenn Sie sicher sind, dass diese Datensätze Übersetzungen voneinander sind.',
  'migration.applyButton': 'Ausgewählte verknüpfen ({count})',
  'migration.applyFailed': 'Es wurde nichts geändert. {error}',
  'migration.appliedSuccess': '{count} Legacy-Übersetzungspaar(e) verknüpft.',
  'migration.collectionLangMismatch':
      'Ein verknüpftes Element hat keine Sammlung in seiner Sprache. Verknüpfen Sie auch das passende Sammlungspaar und versuchen Sie es erneut.',
  'migration.logApplied': 'Legacy-Übersetzungen verknüpft ({count})',
  'msg.savedLocal': 'Änderungen auf diesem Gerät gespeichert.',
  'msg.noExampleDataInRepo':
      'Im ausgewählten Repository wurden keine Beispieldaten gefunden.',
  'msg.saveFailed': 'Speichern auf dem Gerät fehlgeschlagen ({error}).',
  'msg.discarded': 'Nicht gespeicherte Änderungen verworfen.',
  'msg.contentNotLoaded': 'Inhalt ist nicht geladen.',
  'msg.changesSavedLog': 'Änderungen gespeichert',
  'msg.saveBeforeZip': 'Vor ZIP-Export gespeichert',
  'msg.saveBeforePublish': 'Vor dem Veröffentlichen gespeichert',
  'msg.offlineOutputLog': 'Statische Ausgabe auf dem Gerät gebaut',
  'msg.exportZipLog': 'Statisches Website-ZIP heruntergeladen',
  'msg.backupDownloadLog': 'Backup-Datei heruntergeladen',
  'msg.backupRestoreLog': 'Backup-Datei wiederhergestellt',
  'msg.cfConnectedToken': 'Cloudflare-Konto mit API-Token verbunden.',
  'msg.cfDisconnected': 'Cloudflare-Konto wurde getrennt.',
  'msg.cfProjectCreated':
      'Projekt "{name}" in Cloudflare Pages erstellt und ausgewählt.',
  'msg.cfPublishedVerified': 'Website erfolgreich veröffentlicht und geprüft.',
  'msg.cfPublishedUploaded': 'Website-Dateien hochgeladen.',
  'msg.ghConnected': 'GitHub-Konto erfolgreich verbunden.',
  'msg.ghDisconnected': 'GitHub-Konto getrennt.',
  'msg.ghPublished': 'Website erfolgreich auf GitHub Pages veröffentlicht.',
  'msg.arvanConnected': 'ArvanCloud Object Storage geprüft und verbunden.',
  'msg.arvanDisconnected': 'ArvanCloud getrennt.',
  'msg.arvanPublished': 'Website erfolgreich auf ArvanCloud veröffentlicht.',
  'msg.ftpConnected': 'FTP-Verbindung geprüft und gespeichert.',
  'msg.ftpDisconnected': 'FTP-Zugangsdaten gelöscht.',
  'msg.ftpPublished': 'Website erfolgreich über FTP hochgeladen.',

  // Extended Screen UI Strings
  'app.menuTooltip': 'Menü',
  'app.lightModeTooltip': 'Heller Modus',
  'app.darkModeTooltip': 'Dunkler Modus',
  'app.themeModeAuto': 'System',
  'app.themeModeLight': 'Hell',
  'app.themeModeDark': 'Dunkel',
  'app.show': 'Anzeigen',
  'app.hide': 'Ausblenden',
  'app.all': 'Alle',
  'setup.defaultSiteName': 'Mein Studio',
  'setup.searchTheme': 'Themes suchen',
  'setup.loadingThemes': 'Hugo-Themes werden geladen…',
  'setup.themePreviewSemantic': 'Vorschau von {name}',
  'nav.studioLoading': 'Studio wird geladen…',
  'nav.backToOverviewTooltip': 'Zurück zur Übersicht',
  'nav.saveTooltip': 'Änderungen speichern (Ctrl+S)',
  'nav.discardTooltip': 'Nicht gespeicherte Änderungen verwerfen',
  'nav.backTooltip': 'Zurückgehen',
  'nav.addPageTooltip': 'Neue Seite hinzufügen',
  'nav.backToPagesTooltip': 'Zurück zur Seitenliste',
  'nav.deletePageTooltip': 'Seite löschen',
  'nav.addBlockTooltip': 'Inhaltsblock hinzufügen',
  'nav.addCollectionTooltip': 'Neue Sammlung hinzufügen',
  'nav.backToCollectionsTooltip': 'Zurück zu den Sammlungen',
  'nav.cancelCollectionTooltip': 'Sammlungserstellung abbrechen',
  'nav.saveCollectionTooltip': 'Sammlung speichern und erstellen',
  'nav.editCollectionTooltip': 'Sammlungseinstellungen & Tags bearbeiten',
  'nav.addItemTooltip': 'Neues Element hinzufügen',
  'nav.backToItemsTooltip': 'Zurück zu den Sammlungs-Elementen',
  'nav.deleteCollectionTooltip': 'Sammlung löschen',
  'nav.deleteItemTooltip': 'Element löschen',
  'nav.rebuildTooltip': 'Lokale Ausgabe neu bauen',
  'nav.rebuildLabel': 'Neu bauen',
  'overview.welcomeTitle': 'Willkommen bei Asan Studio ({name})',
  'overview.pagesCardSubtitle': 'Anpassbare blockbasierte Seiten',
  'overview.collectionsCardSubtitle': '{count} Elemente aufgezeichnet',
  'overview.mediaCardSubtitle': '{mb} MB gespeichert',
  'overview.kpiWords': 'Wörter gesamt',
  'overview.kpiPublished': 'Veröffentlichte Elemente',
  'overview.kpiDrafts': 'Entwürfe',
  'overview.kpiAvgWords': 'Ø Wörter / Element',
  'overview.eventsBadge': '{count} Ereignisse',
  'pages.countSubtitle': '{count} Seiten in der Website-Struktur',
  'pages.emptyTitle': 'Noch keine Seiten erstellt',
  'pages.slugHelpTitle': 'URL-Slug-Anleitung',
  'pages.slugHelpDesc':
      'Verwenden Sie Kleinbuchstaben, Ziffern und Bindestriche für die Seiten-URL (z. B. about-us).',
  'pageEditor.editFallbackTitle': 'Seite bearbeiten',
  'pageEditor.notFoundDesc':
      'Diese Seite wurde möglicherweise gelöscht oder verschoben.',
  'pageEditor.detailsSubtitle':
      'Titel und Veröffentlichungsstatus; unten erweitern für URL-Slug und SEO-Einstellungen',
  'pageEditor.draftHint': 'Wenn deaktiviert, bleibt diese Seite ein Entwurf.',
  'pageEditor.urlSeoHeader': 'URL- & SEO-Einstellungen',
  'pageEditor.metaDescHelpTitle': 'Meta-Beschreibung',
  'pageEditor.metaDescHelpDesc':
      'Kurze Zusammenfassung für Suchmaschinen und Link-Vorschauen; wird automatisch generiert, wenn sie leer bleibt.',
  'pageEditor.addBlockBtn': 'Block hinzufügen',
  'pageEditor.emptyBlocksTitle': 'Diese Seite hat noch keine Blöcke',
  'pageEditor.emptyBlocksDesc':
      'Verwenden Sie „Block hinzufügen“ oben oder die untere Leiste, um Ihren ersten Abschnitt hinzuzufügen.',
  'pageEditor.galleryLayout': 'Galerie-Layout',
  'pageEditor.altText': 'Alt-Text',
  'pageEditor.imageCaption': 'Bildunterschrift',
  'pageEditor.changeImage': 'Bild ändern',
  'pageEditor.displayTargetLabel':
      'Gesamte Sammlung oder einzelnes Element anzeigen',
  'pageEditor.displayAllItems': 'Liste der Sammlungs-Elemente anzeigen',
  'collections.countSubtitle': '{count} Sammlungen auf der Website definiert',
  'collections.emptyTitle': 'Noch keine Sammlungen erstellt',
  'collections.createSubtitle':
      'Wählen Sie den Sammlungstyp und die Darstellung der Elemente auf Ihrer Website.',
  'collections.detailsTitle': 'Sammlungsdetails',
  'collections.slugAutoHelp':
      'Wenn leer, wird der URL-Slug automatisch aus dem Sammlungsnamen generiert.',
  'collections.kindHelpTitle': 'Anleitung zum Sammlungstyp',
  'collections.kindHelpDesc':
      'Inhaltssammlungen eignen sich für Artikel, Werke und Notizen mit Rich Text und Titelbildern. Galeriesammlungen sind für Foto-Raster oder Masonry-Layouts optimiert.',
  'collections.notFoundDesc': 'Diese Sammlung wurde möglicherweise gelöscht.',
  'collections.emptyItemsTitle': 'Noch keine Elemente in "{name}"',
  'collections.emptyItemsDesc':
      'Erstellen Sie Ihr erstes Element in dieser Sammlung und fügen Sie dessen Inhalt hinzu.',
  'collections.settingsPageTitle': 'Einstellungen für {name}',
  'collections.settingsPageSubtitle': '/{route}/  ·  Struktur, Layout und Tags',
  'collections.basicSettingsTitle': 'Basis- & Anzeige-Einstellungen',
  'collections.pageSizeLabel': 'Elemente pro Seite',
  'collections.excerptSourceLabel': 'Quellfeld für automatischen Auszug',
  'collections.excerptNoAuto': 'Keine automatische Quelle',
  'collections.tagsSubtitle':
      'Zum Taggen und Filtern von Elementen in dieser Sammlung.',
  'collections.noTagsYet': 'Noch keine Tags definiert.',
  'collections.tagSuggestions': 'Vorschläge aus anderen Sammlungen:',
  'collections.fieldsSubtitle':
      'Felder, die für jedes Element in dieser Sammlung ausgefüllt werden.',
  'collections.fieldsHelpDesc':
      'Text- (klar oder Rich), Link-, Tag- und Galeriefelder definieren die Struktur des Element-Editors für diese Sammlung.',
  'collections.noFieldsYet': 'Noch keine benutzerdefinierten Felder definiert.',
  'collections.deleteField': 'Feld löschen',
  'collections.textFormatLabel': 'Textformat',
  'collections.textFormatPlain': 'Klar',
  'collections.textFormatRich': 'Rich',
  'itemEditor.notFoundDesc':
      'Dieses Element oder seine Sammlung wurde möglicherweise gelöscht.',
  'itemEditor.generalDetails': 'Allgemeine Details ({name})',
  'itemEditor.imageTitleOptional': 'Bildtitel (optional)',
  'itemEditor.coverAndExcerpt': 'Titelbild & Auszug',
  'itemEditor.chooseFromGallery': 'Aus Galerie wählen',
  'itemEditor.chooseCoverDialogTitle': 'Titelbild aus Galerie wählen',
  'itemEditor.addGalleryImagesFirst':
      'Fügen Sie zuerst Bilder zur Galerie dieses Elements hinzu.',
  'itemEditor.autoExcerptFallback':
      'Der Auszug wird automatisch aus dem Haupttext generiert.',
  'itemEditor.defineTagsBtn': 'Tags definieren',
  'settings.readFileFailed': 'Die gewählte Datei konnte nicht gelesen werden.',
  'settings.appearanceTitle':
      'Erscheinungsbild der App (Heller / Dunkler Modus)',
  'settings.appearanceSubtitle':
      'Ändert das Theme des Admin-Bereichs, ohne Ihre exportierte Website zu beeinflussen.',
  'settings.appearanceFooter':
      'Die Erscheinungsbild-Einstellung wird lokal auf diesem Gerät gespeichert.',
  'settings.langCodeHelpTitle': 'Anleitung zu Sprachcodes',
  'settings.langCodeHelpDesc':
      'Zweistelliger standardmäßiger HTML-Sprachcode (z. B. en für Englisch, fa für Persisch) für Ihre exportierte Website.',
  'preview.subtitleWithTheme':
      'Live-Hugo-Ausgabe ({theme}); prüfen Sie Seiten und Routen offline.',
  'preview.viewportDesktop': 'Desktop-Ansicht',
  'preview.viewportTablet': 'Tablet-Ansicht (768px)',
  'preview.viewportMobile': 'Mobile Ansicht (390px)',
  'preview.buildingHugo': 'Echte Hugo-Vorschau wird gebaut…',
  'preview.buildButton': 'Hugo-Vorschau bauen',
  'publish.cfSubtitle':
      'Direkte inkrementelle statische Bereitstellung auf Cloudflare Pages',
  'publish.activeAccount': 'Aktives Konto: {name} ({mode})',
  'publish.cfAccountLabel': 'Cloudflare-Konto',
  'publish.cfProjectLabel': 'Name des Cloudflare Pages-Projekts',
  'publish.cfProjectHint':
      'meine-site (Kleinbuchstaben, Ziffern, Bindestriche)',
  'publish.cfTokenGuideTitle':
      'Anleitung zum Cloudflare-API-Token (domänenunabhängig)',
  'publish.cfTokenStep1':
      '1. Klicken Sie auf der Seite „API Tokens“ auf „Create Token“ und dann auf „Create Custom Token“.',
  'publish.cfTokenStep2':
      '2. Fügen Sie zwei Berechtigungen hinzu: Account -> Cloudflare Pages -> Edit und Account -> Account Settings -> Read.',
  'publish.cfTokenStep3':
      '3. Kopieren Sie den generierten Token und fügen Sie ihn in das Feld oben ein.',
  'publish.cfCreateTokenLink': 'Token in Cloudflare erstellen',
  'publish.cfLiveUrlLabel': 'Live-URL der Website auf Cloudflare Pages',
  'publish.cfPendingTitle': 'Projekt bereit zur Erstellung: {name}',
  'publish.cfPendingDesc':
      'Bei der ersten Veröffentlichung wird das Cloudflare-Projekt erstellt und seine Live-URL erscheint hier.',
  'publish.cfTokenRequired': 'Bitte geben Sie Ihren Cloudflare-API-Token ein.',
  'publish.cfTokenHint': 'Cloudflare-API-Token',
  'publish.advancedOptions': 'Erweiterte Optionen',
  'publish.hideOptions': 'Optionen ausblenden',
  'publish.ghSubtitle':
      'Geben Sie Ihren GitHub-Benutzernamen ein, um Ihre Website auf GitHub Pages zu veröffentlichen',
  'publish.ghConnectedAccount': 'Verbundenes Konto: {name}',
  'publish.ghUsernameLabel': 'GitHub-Benutzername',
  'publish.ghUsernameHint': 'z. B. ihr-benutzername',
  'publish.ghUsernameRequired':
      'Bitte geben Sie Ihren GitHub-Benutzernamen ein.',
  'publish.ghConnectBtn': 'GitHub verbinden',
  'publish.ghLiveUrlLabel': 'Live-URL der Website auf GitHub Pages',
  'publish.ghPendingTitle':
      'Repository bereit zur Erstellung: {target} (Branch: {branch})',
  'publish.ghPendingDesc':
      'Bei der ersten Veröffentlichung werden das Repository und GitHub Pages automatisch erstellt und die Live-URL erscheint hier.',
  'publish.arvanSubtitle':
      'Inkrementeller statischer Upload auf ArvanCloud Object Storage mit statischem Website-Hosting',
  'publish.arvanConnectedKey': 'Verbundener Schlüssel: {key}',
  'publish.arvanKeysRequired':
      'ArvanCloud-Zugriffsschlüssel und geheimer Schlüssel sind erforderlich.',
  'publish.arvanGuideTitle': 'Anleitung zu ArvanCloud-Schlüsseln',
  'publish.arvanStep1':
      '1. Öffnen Sie das ArvanCloud Object Storage-Dashboard.',
  'publish.arvanStep2':
      '2. Erstellen Sie unter Zugriffsschlüssel einen Zugriffsschlüssel und einen geheimen Schlüssel und geben Sie sie oben ein.',
  'publish.arvanPanelLink': 'ArvanCloud-Panel öffnen',
  'publish.arvanCustomRegion': 'Benutzerdefinierte Endpoint-URL',
  'publish.arvanLiveUrlLabel': 'Live-URL der Website auf ArvanCloud',
  'publish.arvanPendingTitle':
      'Bucket bereit zur Erstellung: {bucket} ({endpoint})',
  'publish.arvanPendingDesc':
      'Bei der ersten Veröffentlichung werden Bucket und statisches Web-Hosting automatisch konfiguriert.',
  'publish.ftpSubtitle':
      'Direkte inkrementelle Synchronisierung mit Shared Hosting oder privaten Servern',
  'publish.ftpConfiguredServer': 'Aktiver Server: {host}:{port} ({path})',
  'publish.ftpConfiguredBadge': 'Konfiguriert',
  'publish.ftpRequired':
      'FTP-Host, Benutzername und Passwort sind erforderlich.',
  'publish.ftpPassUpdate': 'FTP-Passwort (eingeben zum Ändern)',
  'publish.ftpPublicUrlLabel': 'Öffentliche Website-URL (optional)',
  'publish.ftpLiveUrlLabel': 'Live-URL der Website über FTP',
  'publish.resultDestination': 'Ziel: {name}',
  'publish.resultTitle': 'Veröffentlichungsergebnis',
  'publish.resultDefaultMsg': 'Website erfolgreich veröffentlicht.',
  'publish.backupAfterPublishTitle': 'Privates GitHub-Backup',
  'publish.backupAfterPublishSuccess':
      'Projekt-Snapshot nach der Veröffentlichung auf {repo} gesichert.',
  'publish.backupAfterPublishUnchanged':
      'Der Projekt-Snapshot ist seit dem letzten erfolgreichen Backup unverändert; es wurden keine zusätzlichen Dateien geschrieben.',
  'publish.backupAfterPublishFailed':
      'Die Website wurde veröffentlicht, aber das private GitHub-Backup wurde nicht abgeschlossen. Beheben Sie das Problem unten und wiederholen Sie nur das Backup — die Website wird nicht erneut veröffentlicht.',
  'publish.backupRetryBtn': 'Nur Backup wiederholen',
  'publish.statTotal': 'Dateien gesamt: {count}',
  'publish.statUploaded': 'Hochgeladen: {count}',
  'publish.statUnchanged': 'Unverändert: {count}',
  'publish.statDeleted': 'Gelöscht: {count}',
  'publish.ghSignInBtn': 'Mit GitHub anmelden',
  'publish.ghModeOAuth': 'Schnell-Anmeldung (OAuth)',
  'publish.ghModeToken': 'Zugriffstoken',
  'publish.ghModeUsername': 'Öffentlicher Benutzername',
  'publish.ghTokenLabel': 'Persönliches GitHub-Zugriffstoken',
  'publish.ghTokenHint': 'github_pat_... oder ghp_...',
  'publish.ghTokenRequired':
      'Bitte geben Sie Ihr GitHub Personal Access Token ein.',
  'publish.ghSelectRepoTitle': 'Repository wählen',
  'publish.ghSearchReposHint': 'Ihre Repositories durchsuchen...',
  'publish.ghNoReposMatch': 'Keine übereinstimmenden Repositories gefunden.',
  'publish.ghPublicBadge': 'Öffentlich',
  'publish.ghNewRepoBtn': 'Neues Repository',
  'publish.ghCreateRepoTitle': 'GitHub-Repository erstellen',
  'publish.ghCreateRepoNameLabel': 'Repository-Name',
  'publish.ghCreateRepoPrivateLabel': 'Privates Repository',
  'publish.ghCreateRepoSubmit': 'Erstellen & wählen',
  'publish.ghOAuthNotConfiguredHint':
      'Um die 1-Klick-GitHub-Anmeldung auf diesem Server zu aktivieren, setzen Sie GITHUB_OAUTH_CLIENT_ID und GITHUB_OAUTH_CLIENT_SECRET mit dieser Autorisierungs-Callback-URL:',
  'publish.ghPublicUsernameReadOnlyNote':
      'Nur mit öffentlichem Benutzernamen verbunden — Sie können öffentliche Repositories durchsuchen. Melden Sie sich mit GitHub an oder verwenden Sie ein Zugriffstoken, um auf private Repositories zuzugreifen und direkt zu veröffentlichen.',

  // AI Workflow Chat Intros & Actions
  'ai.themeWorkflowIntro':
      'Beschreiben Sie den visuellen Stil, die Farben, Typografie und Layout-Stimmung für Ihr Website-Theme. Ich werde die Spezifikation mit Ihnen verfeinern, bevor ich baue.',
  'ai.buildThemeAction': 'Theme bauen & anwenden',
  'ai.pageWorkflowIntro':
      'Sagen Sie mir den Zweck dieser Seite und welche Abschnitte sie braucht. Ich plane das Layout und die Blöcke mit Ihnen.',
  'ai.buildPageAction': 'Seite jetzt erstellen',
  'ai.collectionWorkflowIntro':
      'Beschreiben Sie die gewünschten Sammlungen (z. B. Projekte, Artikel, Galerie) oder fügen Sie im Import-Modus rohes JSON/CSV/Notizen ein.',
  'ai.buildCollectionAction': 'Sammlungen erstellen',

  // AI-Studio-Style GitHub Connection & Push/Update/Pull Sync
  'github.syncSectionTitle': 'GitHub Quelle & Daten-Sync',
  'github.syncSectionSubtitle':
      'Pushen Sie Ihre Theme-Quelle und Website-Daten zu GitHub, committen Sie Updates oder ziehen Sie jederzeit Remote-Änderungen.',
  'github.syncBranchLabel': 'Sync-Branch der Quelle',
  'github.commitMsgLabel': 'Commit-Nachricht (optional)',
  'github.commitMsgHint':
      'Theme-Quelle & Website-Daten über Asan Studio aktualisieren',
  'github.pushUpdateBtn': 'Zu GitHub pushen / aktualisieren',
  'github.pullBtn': 'Von GitHub ziehen',
  'github.checkSyncBtn': 'Sync-Status prüfen',
  'github.statusUpToDate':
      'Mit GitHub synchronisiert ({count} Dateien unverändert)',
  'github.statusChangesReady': '{count} lokale Änderung(en) bereit zum Pushen',
  'github.statusNewRepo': 'Repository "{repo}" wird beim ersten Push erstellt',
  'github.statusNewBranch':
      'Branch "{branch}" wird beim ersten Push initialisiert',
  'github.lastCommitInfo': 'Letzter Commit auf {branch}: {msg}',
  'github.createPrivateRepoOnPush':
      'Bei Neuem als privates Repository erstellen',
  'github.pullConfirmTitle': 'Änderungen von GitHub ziehen?',
  'github.pullConfirmDesc':
      'Dies holt die neueste Theme-Quelle und Website-Inhalte von {repo} ({branch}) und aktualisiert Ihr lokales Studio.',
  'github.pullConfirmAction': 'Ziehen & anwenden',
  'github.pullSuccess':
      'Neueste Theme-Quelle & Website-Daten von {repo} ({branch}) gezogen.',
  'github.pullEmptyError':
      'Kein Asan Studio Theme oder Backup-Daten im gewählten GitHub-Branch gefunden.',
  'github.createTokenLink': 'GitHub-Token erstellen (vorausgewählte Scopes)',
  'github.copyCallbackUrl': 'Callback-URL kopieren',
  'github.callbackCopied': 'Callback-URL kopiert.',
  'github.openRepoLink': 'Auf GitHub öffnen',
  'github.syncPushPullHint':
      'Melden Sie sich mit GitHub an oder verbinden Sie ein Zugriffstoken, um Updates zu pushen, Änderungen zu ziehen und private oder öffentliche Repositories zu veröffentlichen.',
  'github.includesBothHint':
      'Enthält aktives Theme ({theme}) + Seiten, Sammlungen & Medien.',
  'github.tabPush': 'Pushen / Aktualisieren',
  'github.tabPull': 'Änderungen ziehen',
  'github.panelTitle': 'GitHub-Sync',
  'github.signInHeading': 'Bei GitHub anmelden',
  'github.signInBody':
      'Die Anmeldung bei GitHub gibt Ihnen organisierten Speicher für Ihre Themes und Website-Daten, nahtlose Synchronisierung und Veröffentlichen mit einem Klick auf GitHub Pages.',
  'github.signInContinueBtn': 'Bei GitHub anmelden, um fortzufahren',
  'github.grantAccessBtn': 'Zugriff auf Repositorys gewähren',
  'github.manageAccessBtn': 'Repository-Zugriff verwalten',
  'github.accountLabel': 'GitHub-Konto',
  'github.switchAccount': 'Konto wechseln',
  'github.repositoriesLabel': 'Repository',
  'github.backupDestinationHint':
      'Wähle ein Repository für Backups. Für Backups ist ein privates Repository erforderlich, in dem dein Konto Schreibzugriff hat.',
  'github.backupViaSettingsBtn':
      'Privates Backup in den Einstellungen konfigurieren',
  'github.newRepoNameLabel': 'Name des neuen Repositorys',
  'github.createRepoBtn': 'Repository erstellen',
  'github.syncHeading': 'Zu GitHub synchronisieren',
  'github.bidirectionalNote':
      'Änderungen aus Asan Studio werden mit GitHub synchronisiert und umgekehrt.',
  'github.manualOAuthTitle': 'GitHub-Anmeldung abschließen',
  'github.manualOAuthDesc':
      'Wenn Sie den GitHub-Zugriff in Ihrem Browser genehmigt haben, aber nicht automatisch zurückgekehrt sind, fügen Sie den Callback-Link unten ein:',
  'github.manualOAuthLabel': 'GitHub-Callback-Link',
  'github.manualOAuthBtn': 'Anmeldung abschließen',
  'github.repositoryDnsError': 'Die GitHub-Adresse konnte nicht aufgelöst werden. Prüfe DNS oder VPN und versuche es erneut.',
  'github.repositoryNetworkError': 'Keine Verbindung zu GitHub. Prüfe deine Verbindung oder dein VPN und versuche es erneut.',
  'github.repositoryTimeoutError': 'Zeitüberschreitung bei der GitHub-Anfrage. Prüfe die Verbindung und versuche es erneut.',
  'github.repositoryRateLimitError': 'Das GitHub-Anfragelimit ist erreicht. Warte, bevor du es erneut versuchst.',
  'github.repositoryHttpError': 'GitHub meldet HTTP {status}. Versuche es später erneut.',
  'github.repositoryInvalidResponse': 'GitHub hat unerwartet geantwortet. Prüfe das Repository und versuche es erneut.',
  'github.signInNetworkError': 'GitHub ist nicht erreichbar. Prüfe deine Internet- oder VPN-Verbindung und melde dich erneut an.',
  'github.deviceTitle': 'GitHub verbinden',
  'github.deviceInstructions':
      'Öffnen Sie GitHub und geben Sie diesen einmaligen Code ein, um Asan Studio zu autorisieren:',
  'github.copyDeviceCode': 'Code kopieren',
  'github.deviceCodeCopied': 'GitHub-Bestätigungscode kopiert.',
  'github.openVerificationPage': 'GitHub öffnen',
  'github.deviceLaunchFailed':
      'GitHub konnte nicht geöffnet werden. Kopieren Sie den Code und öffnen Sie die Bestätigungsseite manuell.',
  'github.repoCreatedMsg': 'Repository "{repo}" erstellt und ausgewählt.',
  'githubSource.createTitle': 'Neue Quelle erstellen',
  'githubSource.selectedSummary':
      'Ausgewählt: {repo} · Standardbranch {branch}',
  'githubSource.empty':
      'Für dieses Konto wurden noch keine Repositories gefunden.',
  'githubSource.noPrivateRepos':
      'Kein privates Repository mit Schreibzugriff gefunden. Erstellen Sie unten eines.',
  'githubSource.createFailed': 'Repository konnte nicht erstellt werden.',
  'githubSource.themeSourceBadge': 'Theme-Quelle',
  'githubSource.backupEmpty':
      'Für dieses Konto wurden keine Repositories gefunden. Erstelle unten ein privates Repository, um deine Website zu sichern.',
  'githubSource.backupRepoUnusable':
      '"{repo}" kann nicht für Backups verwendet werden. Wähle ein privates Repository mit Schreibzugriff oder erstelle unten eines.',
  'githubSource.repoScopeWarning':
      'Die GitHub-OAuth-App hat den Scope „repo“ nicht erhalten. Private Repositories können fehlen. Verbinde das Konto erneut und genehmige den Repository-Zugriff.',
  'githubSource.ssoWarning':
      'GitHub meldet SSO-Einschränkungen der Organisation. Autorisiere den SSO-Zugriff, um deren Repositories anzuzeigen.',
  'githubSource.appPendingOrgApprovalWarning':
      'Falls deine Organisation eine Genehmigung verlangt, bitte einen Organisationsinhaber, die Installation von Asan Studio auf GitHub zu genehmigen. Kehre dann zurück und aktualisiere die Liste.',
  'githubSource.appNotInstalledWarning':
      'Die GitHub-App Asan Studio ist für dieses Konto nicht installiert. Installiere sie, gewähre Repository-Zugriff und aktualisiere die Liste. GitHub-App-Tokens verwenden den OAuth-Scope „repo“ nicht.',
  'githubSource.appInstallationUnverifiedWarning':
      'GitHub konnte die App-Installation nicht prüfen. Überprüfe, ob die App für dieses Konto installiert ist und Leserechte für Metadata sowie Schreibrechte für Contents hat.',
  'githubSource.appRepositoryAccessWarning':
      'Die GitHub-App sieht kein privates Repository mit Schreibzugriff. Prüfe die Repository-Auswahl der Installation und genehmige Leserechte für Metadata und Schreibrechte für Contents.',
};
