// French (fr) translations for the Asan Studio dashboard.
// Complete map: every key in en.dart plus the 3 account.google* keys
// missing from en.dart (derived from account_signin_dialog.dart usage).
// Terminology follows the former partial map in world_locales.dart
// (e.g. «Paramètres», «Aperçu», «thème», «IA»), corrected where the
// partial text had drifted from the current English source.
// Apostrophes use the typographic ’ so single-quoted Dart strings are safe.

const Map<String, String> frStrings = {
  // App & Branding
  'app.title': 'Asan Studio',
  'app.adminTitle': 'Asan Studio · Panneau d’administration',
  'app.offlineEngine': 'CMS hors ligne & moteur Hugo',
  'app.loading': 'Chargement...',
  'app.saveChanges': 'Enregistrer les modifications',
  'app.saving': 'Enregistrement...',
  'app.discard': 'Ignorer',
  'app.cancel': 'Annuler',
  'app.confirm': 'Confirmer',
  'app.delete': 'Supprimer',
  'app.edit': 'Modifier',
  'app.create': 'Créer',
  'app.add': 'Ajouter',
  'app.close': 'Fermer',
  'app.apply': 'Appliquer',
  'app.retry': 'Réessayer',
  'app.back': 'Retour',
  'app.yes': 'Oui',
  'app.no': 'Non',
  'app.published': 'Publié',
  'app.draft': 'Brouillon',
  'app.defaultTag': 'Étiquettes',
  'app.defaultCategory': 'Général',
  'list.showMore': 'Afficher 10 de plus',

  // Language Selector
  'lang.selectLabel': 'Langue',
  'lang.tooltip': 'Changer la langue de l’interface',
  'lang.settingsTitle': 'Langue de l’interface',
  'lang.settingsSubtitle':
      'Changez la langue du panneau d’administration sur tous les écrans. L’anglais est la langue par défaut.',
  'lang.changedTo': 'Langue de l’interface changée en {name}.',

  // Account / Google Username Session & Connections
  'account.signIn': 'Se connecter',
  'account.signedInAs': 'Connecté en tant que {email}',
  'account.dialogTitle': 'Session compte Google',
  'account.dialogSubtitle':
      'Saisissez votre e-mail Google pour connecter votre compte pour une publication en un clic. Les fonctionnalités IA utilisent votre clé API Gemini enregistrée.',
  'account.aiKeyContinueBtn': 'Continuer avec la clé enregistrée',
  'account.aiKeyOnlyTitle': 'Utiliser l’IA avec votre clé API',
  'account.aiKeyOnlyPrompt':
      'Enregistrez votre propre clé API Gemini pour utiliser les fonctionnalités IA. Elle est stockée uniquement sur cet appareil — aucune connexion Google requise.',
  'account.emailLabel': 'E-mail / Identifiant Google',
  'account.emailHint': 'name@gmail.com',
  'account.emailInvalid': 'Veuillez saisir une adresse e-mail Google valide.',
  'account.signOut': 'Se déconnecter',
  'account.saveAccount': 'Continuer avec Google',
  'account.requiredForPublish':
      'Connectez-vous d’abord avec votre e-mail Google pour publier.',
  'account.backupNowBtn': 'Sauvegarder le thème et les données sur GitHub',
  'account.connectedAs': 'Connecté ({name})',
  'account.notConnectedYet': 'Pas encore connecté',
  // Keys missing from en.dart; English derived from
  // widgets/account_signin_dialog.dart usage:
  // googleSignInFailed = fallback error text,
  // googleSigningIn = loading button label,
  // switchGoogleAccount = button label when already signed in.
  'account.googleSignInFailed': 'Échec de la connexion Google.',
  'account.googleSigningIn': 'Connexion avec Google…',
  'account.switchGoogleAccount': 'Changer de compte Google',

  // Setup Screen
  'setup.title': 'Configurer Asan Studio',
  'setup.heroTitle': 'Créez votre site web hors ligne',
  'setup.heroSubtitle':
      'Choisissez un thème ci-dessous, saisissez le nom de votre site et commencez à construire entièrement hors ligne.',
  'setup.signInGoogleBtn': 'Se connecter avec Google',
  'setup.siteNameLabel': 'Nom du site web',
  'setup.siteNameHint': 'ex. : Studio Asan',
  'setup.themeSectionTitle': 'Choisir le thème du site web',
  'setup.themeSectionSubtitle':
      'Choisissez un thème, importez-le depuis GitHub ou un fichier .zip, ou créez-en un avec l’IA.',
  'setup.createEmpty': 'Site vide',
  'setup.createSample': 'Données exemple',
  'setup.startWithTheme': 'Commencer avec un thème',
  'setup.siteInitActivity': 'Configuration initiale du site',
  'setup.siteCreatedMessage':
      'Site web initialisé localement sur cet appareil.',
  'setup.bundledStarterSampleMessage':
      'GitHub est inaccessible. Votre site a été créé avec l’exemple AsanStarter inclus.',
  'setup.starterSampleUnavailable':
      'L’exemple AsanStarter est indisponible. Reconnectez-vous à GitHub et réessayez.',
  'setup.noThemesHint': 'Le thème AsanStarter par défaut sera utilisé.',
  'setup.githubSourceTitle': 'Importer un thème depuis GitHub',
  'setup.githubSourceSubtitle':
      'Choisissez l’un de vos dépôts (privé ou public) pour importer son thème.',
  'setup.githubImportSelectedBtn': 'Importer le thème sélectionné',

  // Navigation & Breadcrumbs
  'nav.overview': 'Aperçu',
  'nav.pages': 'Pages',
  'nav.collections': 'Collections',
  'nav.preview': 'Aperçu',
  'nav.publish': 'Publier',
  'nav.settings': 'Paramètres',
  'nav.breadcrumbHome': 'Accueil',
  'nav.breadcrumbEditPage': 'Modifier la page',
  'nav.breadcrumbNewCollection': 'Nouvelle collection',
  'nav.breadcrumbCollection': 'Collection',
  'nav.breadcrumbCollectionSettings': 'Paramètres et étiquettes',
  'nav.breadcrumbEditItem': 'Modifier l’élément',
  'nav.darkModeTooltip': 'Basculer le thème clair / sombre',
  'nav.previewTooltip': 'Ouvrir l’aperçu en direct du site',
  'nav.dirtyBadge': 'Modifications non enregistrées',
  'nav.savedBadge': 'Enregistré localement',

  // Overview Screen
  'overview.title': 'Aperçu',
  'overview.subtitle':
      'Modifiez des pages, gérez des collections, prévisualisez hors ligne et publiez votre site.',
  'overview.kpiPages': 'Pages',
  'overview.kpiCollections': 'Collections',
  'overview.kpiItems': 'Éléments',
  'overview.kpiMedia': 'Fichiers médias',
  'overview.quickActions': 'Actions rapides',
  'overview.actionNewPage': 'Créer une page',
  'overview.actionAiPage': 'Créer une page avec l’IA',
  'overview.actionNewCollection': 'Créer une collection',
  'overview.actionAiTheme': 'Générer un thème avec l’IA',
  'overview.actionPreview': 'Aperçu en direct',
  'overview.actionPublish': 'Générer et publier',
  'overview.activityChartTitle': 'Activité sur 7 jours',
  'overview.recentActivityTitle': 'Activité récente',
  'overview.noActivity': 'Aucune activité récente enregistrée pour le moment.',
  'overview.backupSectionTitle': 'Sauvegarde et restauration hors ligne',
  'overview.downloadBackup': 'Télécharger la sauvegarde complète (.zip)',
  'overview.restoreBackup': 'Restaurer une sauvegarde (.zip / .json)',
  'overview.backupReady': 'Archive de sauvegarde complète (.zip) prête.',
  'overview.backupRestored': 'Sauvegarde restaurée avec succès.',
  'overview.backupInvalid':
      'Le format du fichier de sauvegarde n’est pas valide.',

  // Search
  'search.placeholder': 'Rechercher des pages, collections ou éléments...',
  'search.noResults': 'Aucun résultat correspondant.',
  'search.typePage': 'Page',
  'search.typeCollection': 'Collection',
  'search.typeItem': 'Élément',

  // Pages & Page Editor
  'pages.title': 'Pages',
  'pages.subtitle':
      'Créez et organisez des pages statiques et des sections de la page d’accueil.',
  'pages.newPage': 'Nouvelle page',
  'pages.aiCreatePage': 'Créer une page avec l’IA',
  'pages.empty':
      'Aucune page pour le moment. Créez-en une manuellement ou générez-en une avec l’IA.',
  'pages.blocksCount': '{count} blocs',
  'pages.deleteTitle': 'Supprimer la page',
  'pages.deleteConfirm':
      'Supprimer la page « {title} » ? Cette action peut être annulée avant l’enregistrement.',
  'pages.createDialogTitle': 'Créer une nouvelle page',
  'pages.titleLabel': 'Titre de la page',
  'pages.slugLabel': 'Slug de l’URL',
  'pages.activityCreate': 'Page créée « {title} »',
  'pages.activityDelete': 'Page supprimée « {title} »',
  'pages.notFound': 'Page introuvable.',
  'pageEditor.pageDetails': 'Détails de la page',
  'pageEditor.seoDescription': 'Description SEO',
  'pageEditor.seoAutoHint':
      'Générée automatiquement à partir du contenu sauf si un texte manuel est saisi.',
  'pageEditor.seoManual': 'Description SEO manuelle',
  'pageEditor.seoAuto': 'Description SEO automatique',
  'pageEditor.publishSwitch': 'Publier la page sur le site en direct',
  'pageEditor.blocksTitle': 'Blocs de contenu de la page',
  'pageEditor.addRichText': 'Ajouter un texte riche',
  'pageEditor.addImage': 'Ajouter une image',
  'pageEditor.addGallery': 'Ajouter une galerie',
  'pageEditor.addCollectionView': 'Ajouter une vue de collection',
  'pageEditor.blockRichText': 'Bloc de texte riche',
  'pageEditor.blockImage': 'Bloc d’image',
  'pageEditor.blockGallery': 'Bloc de galerie',
  'pageEditor.blockCollectionView': 'Bloc de vue de collection',
  'pageEditor.chooseImage': 'Choisir une image',
  'pageEditor.align': 'Alignement',
  'pageEditor.size': 'Taille',
  'pageEditor.alignStart': 'Début',
  'pageEditor.alignCenter': 'Centre',
  'pageEditor.alignEnd': 'Fin',
  'pageEditor.sizeSmall': 'Petite',
  'pageEditor.sizeMedium': 'Moyenne',
  'pageEditor.sizeLarge': 'Grande',
  'pageEditor.viewStyle': 'Mise en page',
  'pageEditor.sortOrder': 'Ordre de tri',
  'pageEditor.limitCount': 'Éléments max.',
  'pageEditor.sortManual': 'Manuel',
  'pageEditor.sortNewest': 'Plus récents',
  'pageEditor.sortTitle': 'Titre',
  'pageEditor.selectCollection': 'Sélectionner une collection',
  'pageEditor.moveUp': 'Monter',
  'pageEditor.moveDown': 'Descendre',
  'pageEditor.removeBlock': 'Retirer le bloc',

  // Collections & Items
  'collections.title': 'Collections',
  'collections.subtitle':
      'Organisez articles, portfolios, expositions et galeries d’images.',
  'collections.newCollection': 'Nouvelle collection',
  'collections.aiCreateOrImport': 'Créer / importer avec l’IA',
  'collections.empty':
      'Aucune collection pour le moment. Créez ou importez des collections pour commencer.',
  'collections.itemsCount': '{count} éléments',
  'collections.kindContent': 'Contenu / Articles',
  'collections.kindGallery': 'Galerie d’images',
  'collections.openItems': 'Gérer les éléments',
  'collections.openSettings': 'Paramètres',
  'collections.createTitle': 'Créer une collection',
  'collections.nameLabel': 'Nom de la collection',
  'collections.slugLabel': 'Slug de la collection',
  'collections.kindLabel': 'Type de collection',
  'collections.layoutLabel': 'Mise en page de la liste',
  'collections.loadingLabel': 'Mode de pagination',
  'collections.layoutGrid': 'Grille',
  'collections.layoutList': 'Liste',
  'collections.layoutMasonry': 'Masonry',
  'collections.loadingShowMore': 'Bouton « Afficher plus »',
  'collections.loadingPagination': 'Numéros de page',
  'collections.activityCreate': 'Collection créée « {name} »',
  'collections.activityDelete': 'Collection supprimée « {name} »',
  'collections.notFound': 'Collection introuvable.',
  'collections.deleteTitle': 'Supprimer la collection',
  'collections.deleteConfirm': 'Supprimer la collection « {name} » ?',
  'collections.itemsTitle': 'Éléments',
  'collections.addItem': 'Ajouter un élément',
  'collections.noItems': 'Aucun élément dans cette collection pour le moment.',
  'collections.settingsTitle': 'Paramètres et étiquettes de la collection',
  'collections.tagsTitle': 'Étiquettes',
  'collections.addTagHint': 'Nom de la nouvelle étiquette',
  'collections.addTagButton': 'Ajouter une étiquette',
  'collections.fieldsTitle': 'Champs personnalisés',
  'collections.addFieldButton': 'Ajouter un champ',
  'collections.fieldLabel': 'Libellé du champ',
  'collections.fieldType': 'Type de champ',
  'collections.fieldTextPlain': 'Texte brut',
  'collections.fieldTextRich': 'Texte riche',
  'collections.fieldGallery': 'Galerie',
  'collections.fieldLink': 'Lien',
  'collections.deleteCollectionBtn': 'Supprimer la collection',
  'collections.activityAddItem': 'Élément ajouté à « {name} »',
  'collections.activityDeleteItem': 'Élément supprimé « {name} »',
  'itemEditor.title': 'Modifier l’élément',
  'itemEditor.notFound': 'Élément introuvable.',
  'itemEditor.itemTitleLabel': 'Titre',
  'itemEditor.itemSlugLabel': 'Slug de l’URL',
  'itemEditor.publishItem': 'Publier cet élément',
  'itemEditor.coverImage': 'Image de couverture',
  'itemEditor.setCoverImage': 'Téléverser une image de couverture',
  'itemEditor.removeCoverImage': 'Retirer la couverture',
  'itemEditor.excerptLabel': 'Extrait / Résumé',
  'itemEditor.excerptAuto': 'Extrait automatique du texte principal',
  'itemEditor.excerptManual': 'Extrait manuel',
  'itemEditor.deleteItem': 'Supprimer l’élément',
  'itemEditor.deleteConfirm': 'Supprimer l’élément « {name} » ?',
  'itemEditor.noTagsAvailable':
      'Aucune étiquette configurée dans cette collection.',
  'itemEditor.linkLabel': 'Libellé du lien',
  'itemEditor.linkHref': 'URL du lien',

  // Rich Document & Media Editors
  'richEditor.paragraph': 'Paragraphe',
  'richEditor.heading2': 'Titre 2',
  'richEditor.heading3': 'Titre 3',
  'richEditor.heading4': 'Titre 4',
  'richEditor.addParagraph': 'Paragraphe',
  'richEditor.addHeading': 'Titre',
  'richEditor.addGallery': 'Galerie',
  'richEditor.insertImage': 'Insérer une image',
  'richEditor.aiAssist': 'Écriture et image IA',
  'richEditor.bold': 'Gras',
  'richEditor.italic': 'Italique',
  'richEditor.small': 'Petit',
  'richEditor.normal': 'Normal',
  'richEditor.large': 'Grand',
  'richEditor.placeholder': 'Écrivez ici...',
  'mediaGallery.addImage': 'Ajouter une image',
  'mediaGallery.aiImage': 'Générer une image avec l’IA',
  'mediaGallery.empty': 'Aucune image ajoutée pour le moment.',
  'mediaGallery.altLabel': 'Texte alternatif / Légende',
  'mediaGallery.placementInline': 'En ligne',
  'mediaGallery.placementWrapStart': 'Habillage début',
  'mediaGallery.placementWrapEnd': 'Habillage fin',
  'mediaGallery.placementBlockStart': 'Bloc au début',
  'mediaGallery.placementBlockCenter': 'Bloc centré',
  'mediaGallery.placementBlockEnd': 'Bloc à la fin',
  'mediaGallery.remove': 'Retirer l’image',

  // Settings & Theme Panel
  'settings.title': 'Paramètres',
  'settings.subtitle':
      'Gérez le nom de votre site, le thème, la langue et les sauvegardes.',
  'settings.siteInfoTitle': 'Informations du site web',
  'settings.siteName': 'Nom du site',
  'settings.siteTagline': 'Slogan / Sous-titre',
  'settings.siteEmail': 'E-mail de contact',
  'settings.sitePhone': 'Numéro de téléphone',
  'settings.siteContentLang': 'Langue du site généré',
  'settings.siteContentDir': 'Orientation du site généré',
  'settings.dirLtr': 'De gauche à droite (LTR)',
  'settings.dirRtl': 'De droite à gauche (RTL)',
  'settings.themeSectionTitle': 'Thème et design du site web',
  'settings.backupSectionTitle': 'Sauvegarde et portabilité des données',
  'settings.geminiKeyTitle': 'Clé API Gemini',
  'settings.geminiKeySubtitle':
      'Utilisez votre propre clé API Gemini pour la génération de thèmes et de contenu IA. Elle est stockée uniquement sur cet appareil.',
  'settings.geminiKeyLabel': 'Clé API Gemini',
  'settings.geminiKeyHint': 'AIza...',
  'settings.geminiKeySaved':
      'Une clé personnelle est enregistrée sur cet appareil.',
  'settings.geminiKeySaveBtn': 'Enregistrer la clé',
  'settings.geminiKeyClearBtn': 'Supprimer la clé',
  'settings.geminiKeySavedMsg': 'Clé API Gemini enregistrée sur cet appareil.',
  'settings.geminiKeyClearedMsg': 'Clé API Gemini supprimée de cet appareil.',
  'settings.geminiKeyGuide':
      'Les fonctionnalités IA nécessitent votre propre clé API Gemini. Pas encore de clé ? Créez-en une dans Google AI Studio, copiez-la, collez-la ici et enregistrez-la.',
  'settings.geminiKeyCreateBtn': 'Créer une clé dans Google AI Studio',
  'settings.openSetupTitle': 'Écran de configuration initiale',
  'settings.openSetupSubtitle':
      'Revenez à l’écran de configuration initiale pour choisir ou générer un thème et démarrer un nouveau site',
  'settings.openSetupBtn': 'Ouvrir l’écran de configuration',
  'settings.deleteDataTitle': 'Supprimer et réinitialiser les données du site',
  'settings.deleteDataSubtitle':
      'Effacez tout le contenu, les articles et les paramètres actuels pour réinitialiser le site',
  'settings.deleteDataBtn': 'Supprimer les données du site',
  'settings.deleteDataConfirmTitle': 'Confirmer la suppression des données',
  'settings.deleteDataConfirmDesc':
      'Cette action est irréversible. Tout le contenu du site sera effacé. Saisissez « delete data » ci-dessous pour confirmer :',
  'settings.deleteDataConfirmAction': 'Supprimer définitivement les données',
  'settings.deleteDataSuccess':
      'Les données du site ont été supprimées et réinitialisées avec succès.',
  'settings.deleteDataCacheFailed':
      'Les données du site ont été supprimées, mais le nettoyage du cache du navigateur a échoué. Rechargez et réessayez.',
  'settings.importThemeSampleTitle': 'Importer les données d’exemple du thème',
  'settings.importThemeSampleSubtitle':
      'Chargez les pages d’exemple, les articles et le contenu de démonstration fournis avec le thème actif actuel',
  'settings.importThemeSampleBtn': 'Importer les données d’exemple du thème',
  'settings.importThemeSampleConfirmTitle':
      'Importer le contenu d’exemple du thème ?',
  'settings.importThemeSampleConfirmDesc':
      'Cela chargera les données d’exemple du thème actif ({theme}). Toute modification non enregistrée sera remplacée par l’ensemble de démonstration du thème. Voulez-vous continuer ?',
  'settings.importThemeSampleSuccess':
      'Les données d’exemple du thème ont été chargées avec succès.',
  'settings.importThemeSampleFailed':
      'Aucune donnée d’exemple trouvée pour ce thème.',
  'settings.importFromRepoLabel': 'Dépôt GitHub',
  'settings.importFromRepoHint': 'ex. : arashashrafii/asan-starter-theme',
  'settings.importSourceActiveTheme': 'Dépôt du thème actif',
  'settings.importSourceCustomRepo': 'Dépôt GitHub personnalisé / importé',
  'settings.importLangLabel': 'Langue du contenu d’exemple',
  'settings.importLangEn': 'Anglais (par défaut)',
  'settings.importLangFa': 'Persan (فارسی)',
  'themePanel.title': 'Thèmes',
  'themePanel.subtitle': 'Changez de thème ou créez-en un nouveau avec l’IA.',
  'themePanel.activeBadge': 'Actif',
  'themePanel.installedBadge': 'Installé',
  'themePanel.availableBadge': 'Disponible',
  'themePanel.applyButton': 'Appliquer le thème',
  'themePanel.installButton': 'Installer et appliquer',
  'themePanel.refreshCatalog': 'Actualiser le catalogue',
  'themePanel.createWithAi': 'Créer un thème avec l’IA',
  'themePanel.importCustom': 'Importer un thème (ZIP / GitHub)',
  'themePanel.switchedLog': 'Thème du site changé en {name}',
  'themePanel.appliedSuccess': 'Le thème « {name} » est maintenant actif.',
  'themePanel.installFirstError': 'Installez le thème avant de l’activer.',
  'themePanel.installedReady':
      'Thème « {name} » vérifié et installé. Cliquez sur Appliquer le thème pour l’activer.',
  'themePanel.catalogDetected': '{count} thème(s) détecté(s) ({names}).',
  'themePanel.invalidConfigWarning':
      'La configuration du thème doit être mise à jour. Cliquez sur Appliquer le thème pour la corriger ; votre contenu reste en sécurité.',
  'themeImport.dialogTitle': 'Importer un thème',
  'themeImport.dialogSubtitle':
      'Importez un thème Asan Studio depuis GitHub ou un fichier .zip local.',
  'themeImport.tabGitHub': 'Dépôt GitHub',
  'themeImport.tabZip': 'Fichier .zip local',
  'themeImport.privateGitHubHint':
      'Les dépôts publics ne nécessitent pas de connexion — saisissez owner/repo ci-dessous pour importer. Connectez-vous uniquement pour parcourir vos propres dépôts, y compris les privés.',
  'themeImport.signInUnavailableHint':
      'La connexion GitHub n’est pas disponible dans cette version. Les dépôts publics peuvent être importés en saisissant owner/repo ci-dessous — sans connexion. Pour les dépôts privés, connectez-vous depuis une version configurée, ajoutez un jeton GitHub dans les Paramètres ou utilisez l’onglet ZIP.',
  'themeImport.privateRepoAccessError':
      'Impossible d’accéder à ce dépôt. Il est peut-être privé, ou le nom owner/repo est incorrect. Connectez-vous, ajoutez un jeton GitHub dans les Paramètres, ou vérifiez le nom et réessayez.',
  'themeImport.refreshRepos': 'Actualiser',
  'themeImport.filterRepos': 'Filtrer les dépôts...',
  'themeImport.privateBadge': 'Privé',
  'themeImport.repoLabel': 'Dépôt GitHub (owner/repo ou URL)',
  'themeImport.branchLabel': 'Branche (optionnel)',
  'themeImport.subdirLabel': 'Sous-répertoire (optionnel)',
  'themeImport.subdirHint': 'ex. : themes/mon-theme',
  'themeImport.zipContractHint':
      'Choisissez une archive .zip contenant theme.json (studioContractVersion : « 1 »), la configuration Hugo et layouts/.',
  'themeImport.pickZipBtn': 'Choisir une archive .zip et importer',
  'themeImport.applyImmediately': 'Activer immédiatement le thème importé',
  'themeImport.importing':
      'Validation du contrat du thème et compilation avec Hugo...',
  'themeImport.importGitHubBtn': 'Importer depuis GitHub',
  'themeImport.importedLog': 'Thème personnalisé importé « {name} »',
  'themeImport.importedMessage':
      'Thème personnalisé « {name} » importé et vérifié !',
  'themeImport.starterDemoTitle':
      'Charger aussi le contenu de démonstration AsanStarter ?',
  'themeImport.starterDemoDesc':
      'Il s’agit du thème officiel AsanStarter. Vous pouvez importer uniquement le thème, ou aussi charger son contenu de démonstration (section d’accueil, pages, projets d’exemple et images), exactement comme sur le site de démonstration public. Le chargement du contenu de démonstration remplace le contenu actuel de votre site.',
  'themeImport.repositoryContentOptIn':
      'Importer aussi le contenu du dépôt (remplacer le site actuel)',
  'themeImport.repositoryContentTitle': 'Importer le site complet du dépôt ?',
  'themeImport.repositoryContentDesc': 'Le contenu et les images validés de la version choisie remplaceront les pages, collections et paramètres. Les médias locaux sont conservés et les conflits refusés.',
  'themeImport.themeOnlyBtn': 'Importer le thème uniquement',
  'themeImport.withDemoBtn': 'Importer thème + contenu de démo',

  // Preview & Hugo Diagnostics
  'preview.title': 'Aperçu du site',
  'preview.hugoError': 'Erreur d’aperçu Hugo : {error}',
  'preview.subtitle':
      'Générez et inspectez votre site web statique hors ligne avec le moteur Hugo WASM intégré.',
  'preview.rebuildButton': 'Reconstruire l’aperçu',
  'preview.downloadZipButton': 'Exporter le ZIP statique',
  'preview.openFullscreen': 'Ouvrir en plein écran',
  'preview.noBuildYet':
      'Aucun aperçu généré pour le moment. Cliquez sur Reconstruire l’aperçu pour compiler votre site.',
  'preview.buildSummary': '{files} fichiers, {routes} routes HTML',
  'preview.offlineReady':
      'Génération Hugo hors ligne prête ({count} fichiers).',
  'preview.zipReady': 'L’archive ZIP du site statique est prête.',
  'preview.engineUnavailable':
      'Moteur Hugo intégré indisponible : l’aperçu, l’export ZIP et la publication nécessitent le moteur Hugo intégré, absent ou impossible à charger dans cette version. Réinstallez l’application ; pour les builds de développement locaux, compilez le moteur avec tool/build_hugo_engine.sh.',
  'preview.engineFailed':
      'Échec de la compilation avec le moteur Hugo intégré : {error}',
  'preview.usingHugo': 'Moteur Hugo intégré actif',

  // Publish Screen & Fallback Hosting
  'publish.title': 'Générer et publier',
  'publish.subtitle':
      'Publiez votre site en ligne ou téléchargez-le au format ZIP.',
  'publish.staticExportTitle': 'Génération statique hors ligne et ZIP',
  'publish.buildNow': 'Générer la sortie statique',
  'publish.downloadZip': 'Télécharger le ZIP statique',
  'publish.providersTitle': 'Destinations d’hébergement',
  'publish.providerCloudflare': 'Cloudflare Pages',
  'publish.providerGitHub': 'GitHub Pages',
  'publish.providerArvan': 'Stockage objet ArvanCloud',
  'publish.providerFtp': 'Serveur FTP / FTPS',
  'publish.connected': 'Connecté',
  'publish.notConnected': 'Non configuré',
  'publish.connectToken': 'Se connecter avec un jeton API',
  'publish.tokenLabel': 'Token API',
  'publish.disconnect': 'Déconnecter',
  'publish.publishProduction': 'Publier en production',
  'publish.publishPreview': 'Publier un aperçu',
  'publish.githubRepoLabel': 'Nom du dépôt (optionnel)',
  'publish.githubBranchLabel': 'Branche',
  'publish.publishGitHub': 'Publier sur GitHub Pages',
  'publish.ghPagesRequirementsTitle': 'Prérequis GitHub Pages',
  'publish.ghPagesRootSite':
      'Site racine : un dépôt nommé <owner>.github.io est publié sur https://<owner>.github.io/.',
  'publish.ghPagesProjectSite':
      'Site de projet : le dépôt {repo} est publié depuis la branche {branch} sur https://<owner>.github.io/<repo>/.',
  'publish.ghPagesEnableHint':
      'GitHub Pages doit être activé pour le dépôt. Asan Studio l’active automatiquement lorsque votre compte GitHub y est autorisé.',
  'publish.arvanAccessKey': 'Clé d’accès',
  'publish.arvanSecretKey': 'Clé secrète',
  'publish.arvanBucket': 'Nom du bucket',
  'publish.arvanRegion': 'Région',
  'publish.arvanEndpoint': 'URL de l’endpoint',
  'publish.connectArvan': 'Vérifier et connecter ArvanCloud',
  'publish.publishArvan': 'Publier sur ArvanCloud',
  'publish.ftpHost': 'Hôte FTP',
  'publish.ftpPort': 'Port',
  'publish.ftpUser': 'Nom d’utilisateur',
  'publish.ftpPass': 'Mot de passe',
  'publish.ftpPath': 'Répertoire distant',
  'publish.ftpTls': 'Utiliser FTPS (TLS)',
  'publish.connectFtp': 'Enregistrer et tester le FTP',
  'publish.publishFtp': 'Téléverser via FTP',
  'publish.openLiveUrl': 'Ouvrir le site en direct',
  'publish.fallbackCardTitle': 'Publication rapide',
  'publish.fallbackCardSubtitle':
      'Publiez directement avec votre compte Google — aucune configuration requise.',
  'publish.fallbackCloudflareBtn':
      'Publier sur Cloudflare via un compte Google',
  'publish.fallbackGitHubBtn': 'Publier sur GitHub via un compte Google',
  'publish.fallbackSignedInAs': 'Connecté en tant que : {email}',
  'publish.fallbackSignInFirst': 'Connectez-vous avec Google pour publier',
  'publish.fallbackNotConfigured':
      'La publication automatique sur serveur n’est pas encore configurée ici. Vous pouvez toujours télécharger le fichier ZIP statique à tout moment.',

  // AI Features (1-6)
  'ai.badge': 'Gemini AI',
  'ai.fieldButtonTooltip': 'Assistant IA pour le contenu et l’image',
  'ai.chatTitle': 'Assistant IA de contenu et d’image',
  'ai.chatSubtitle':
      'Demandez à Gemini d’écrire, d’améliorer, de traduire ou de générer une illustration pour « {field} ».',
  'ai.modeText': 'Écrire et affiner le texte',
  'ai.modeImage': 'Générer une illustration',
  'ai.promptHint':
      'Demandez à l’IA de rédiger, réécrire, raccourcir ou décrire une image...',
  'ai.send': 'Envoyer',
  'ai.thinking': 'Réflexion...',
  'ai.generatingImage': 'Génération de l’illustration...',
  'ai.applyText': 'Appliquer au champ',
  'ai.insertImage': 'Téléverser et insérer une image',
  'ai.emptyChatHint':
      'Essayez : « Écrivez une bio chaleureuse en 2 paragraphes » ou passez à Générer une illustration pour créer une image directement dans ce champ.',
  'ai.imageStyleLabel': 'Style visuel',
  'ai.imageStyleEditorial': 'Illustration éditoriale',
  'ai.imageStyleMinimalist': 'Architecture minimaliste',
  'ai.imageStyleBotanical': 'Illustration botanique d’art',
  'ai.imageStyleGeometric': 'Affiche géométrique moderne',
  'ai.imagePromptLabel': 'Décrivez l’image à générer',
  'ai.imagePromptHint':
      'ex. : Vase en céramique chaleureux minimaliste sur table en lin, lumière éditoriale',
  'ai.generateImageBtn': 'Générer une illustration',
  'ai.imagePreviewReady':
      'Aperçu de l’illustration prêt — cliquez ci-dessous pour enregistrer et insérer.',
  'ai.themeDialogTitle': 'Créer un nouveau thème avec l’IA',
  'ai.themeDialogSubtitle':
      'Décrivez le style visuel, les couleurs, la typographie et l’ambiance. Gemini générera un bundle de thème Hugo au contrat de thème v1 d’Asan Studio.',
  'ai.themePromptHint':
      'ex. : Portfolio d’architecture minimaliste en blanc os chaleureux, encre charbon, accent terracotta, titres serif',
  'ai.themeGenerating': 'Conception et validation du bundle de thème Hugo...',
  'ai.themeSuccess': 'Nouveau thème IA « {name} » créé et appliqué !',
  'ai.themeBackupTitle':
      'Thème créé — Enregistrez les sources et les données sur GitHub',
  'ai.themeBackupDesc':
      'Votre thème personnalisé « {name} » est prêt. Sauvegardez ses fichiers sources et les données de votre site sur GitHub afin que votre design et votre contenu soient conservés en sécurité.',
  'ai.themeBackupToGitHub': 'Sauvegarder le thème et les données sur GitHub',
  'ai.themeBackupConnecting':
      'Sauvegarde des sources du thème et des données du site sur GitHub...',
  'ai.themeBackupSuccess':
      'Sources du thème et données du site sauvegardées sur GitHub ({repo}).',
  'ai.themeConnectGitHubPrompt':
      'Saisissez votre nom d’utilisateur GitHub pour sauvegarder automatiquement les sources de votre thème personnalisé et les données de votre site.',
  'ai.themeConnectAndBackup': 'Connecter GitHub et sauvegarder',
  'ai.themeDownloadSourceZip': 'Télécharger les sources du thème (.zip)',
  'ai.themeSourceZipReady': 'ZIP des sources du thème téléchargé.',
  'ai.themeBackupDone': 'Terminé',
  'ai.pageDialogTitle': 'Créer une page avec l’IA',
  'ai.pageDialogSubtitle':
      'Décrivez le sujet et les sections de la page. Gemini construira une page ContentV2 complète avec des blocs.',
  'ai.pagePromptHint':
      'ex. : Une page « À propos et processus du studio » avec une introduction, un récit visuel et un lien vers notre collection de portfolios',
  'ai.pageGenerateImages':
      'Générer aussi des illustrations IA pour les sections d’image',
  'ai.pageGenerating':
      'Construction de la structure et des blocs de la page...',
  'ai.pageSuccess': 'Page « {title} » créée !',
  'ai.collectionDialogTitle': 'Créer ou importer des collections avec l’IA',
  'ai.collectionModeCreate': 'Décrire une ou plusieurs nouvelles collections',
  'ai.collectionModeImport': 'Importer des données brutes (JSON / CSV / Texte)',
  'ai.collectionPromptHint':
      'ex. : Créez une collection Expositions avec 4 spectacles récents et une collection Articles de presse avec 3 critiques',
  'ai.collectionImportHint':
      'Collez ici du JSON, du CSV, une liste Markdown ou des notes non structurées...',
  'ai.collectionGenerateImages':
      'Générer une illustration de couverture pour les éléments',
  'ai.collectionGenerating': 'Structuration des collections et des éléments...',
  'ai.collectionSuccess':
      '{collections} collection(s) et {items} élément(s) ajoutés.',
  'ai.helpGlobalTooltip': 'Guide et aide IA',
  'ai.helpGlobalTitle': 'Guide Asan Studio et assistant IA',
  'ai.helpGlobalDescription':
      'Lisez le guide complet étape par étape ci-dessous ou demandez à l’IA tout ce qui concerne la création de pages, de collections et de thèmes, la prévisualisation hors ligne ou la publication.',
  'help.completeGuideTitle': 'Guide complet Asan Studio',
  'ai.helpAskTitle': 'Demander à l’assistant IA',
  'ai.helpAskHint': 'Posez une question sur Asan Studio...',

  // Validators & Messages
  'val.siteNameRequired': 'Veuillez saisir le nom d’un site.',
  'val.emailInvalid': 'L’adresse e-mail n’est pas valide.',
  'val.tooManyEntries':
      'Le total des pages et des éléments de collection dépasse la limite (500).',
  'val.duplicateId': 'ID en double détecté.',
  'val.duplicatePath': 'Le chemin ({path}) est déjà utilisé par {owner}.',
  'val.pageTitleRequired': 'Veuillez saisir un titre de page.',
  'val.pageSlugInvalid': 'Le slug d’URL de la page est invalide ou réservé.',
  'val.collectionNameRequired': 'Veuillez saisir le nom d’une collection.',
  'val.collectionSlugInvalid':
      'Le slug d’URL de la collection est invalide ou réservé.',
  'val.contentMasonryUnsupported':
      'La mise en page masonry n’est pas prise en charge pour les collections de contenu.',
  'val.galleryListUnsupported':
      'Pour les galeries d’images, choisissez la mise en page grille ou masonry.',
  'val.itemCollectionLangMismatch':
      'La langue de l’élément ({itemLanguage}) ne correspond pas à celle de sa collection ({collectionLanguage}).',
  'val.collectionMissing': 'Collection de cet élément introuvable.',
  'val.itemSlugInvalid':
      'Le slug de l’élément ne peut contenir que des lettres anglaises minuscules, des chiffres et des tirets.',
  'val.itemTitleRequired': 'Veuillez saisir un titre pour cet élément.',
  'val.galleryImageRequired':
      'Ajoutez au moins une image avant de publier un élément de galerie.',
  'val.coverInvalid': 'Le chemin de l’image de couverture n’est pas valide.',
  'val.linkInvalid':
      'Le lien doit être un chemin relatif ou une URL http/https/mailto/tel.',
  'val.defaultLangInvalid':
      'Balise de langue de contenu par défaut invalide : {tag}.',
  'val.contentLangInvalid': 'Balise de langue de contenu invalide : {tag}.',
  'val.duplicateContentLang': 'Balises de langue de contenu en double.',
  'val.defaultLangNotEnabled':
      'La langue de contenu par défaut {language} ne figure pas parmi les langues activées.',
  'val.recordLangInvalid': 'Balise de langue invalide : {tag}.',
  'val.recordLangNotEnabled':
      'La langue {language} n’est pas une langue de contenu activée.',
  'val.duplicateVariant':
      'Variante en double pour le groupe de traduction {group} dans la langue {language}.',
  'val.slugCollidesLangPrefix':
      'Le slug {slug} entre en conflit avec un préfixe de langue de contenu.',
  'settings.contentLangsTitle': 'Langues de contenu',
  'settings.contentLangsSubtitle':
      'Choisissez la langue par défaut et les langues que ce site peut contenir. Le contenu existant conserve ses adresses actuelles.',
  'settings.defaultContentLang': 'Langue de contenu par défaut',
  'settings.enabledContentLangs': 'Langues de contenu activées',
  'settings.contentLangDisableBlockedDefault':
      'La langue de contenu par défaut doit rester activée.',
  'settings.contentLangDisableBlockedRecords':
      'Impossible de désactiver {language} : {count} enregistrement(s) de contenu utilisent encore cette langue. Supprimez d’abord ces enregistrements.',
  'settings.contentLangsHint':
      'Seules les langues du registre de l’app peuvent être choisies ici (v1). Les balises de langue personnalisées ne sont pas encore prises en charge.',
  'contentLang.editingLabel': 'Langue d’édition',
  'contentLang.missingBadge': 'Traduction manquante : {language}',
  'contentLang.createTranslation': 'Créer la traduction',
  'migration.reviewButton': 'Examiner les anciennes traductions ({count})',
  'migration.reviewHint':
      'Le contenu importé avant le marquage des langues peut contenir des copies traduites non liées (par exemple des pages en persan sous /about-fa/). Examinez les paires proposées pour les lier correctement.',
  'migration.dialogTitle': 'Lier les anciennes traductions',
  'migration.dialogDesc':
      'Chaque paire ci-dessous ressemble à deux copies du même contenu dans des langues différentes, importées avant le suivi des langues. La liaison marque la copie avec suffixe dans sa langue et la relie à l’autre copie. Les enregistrements liés passent à des adresses avec préfixe de langue (par exemple /about-fa/ devient /fa/about/) ; les anciennes adresses avec suffixe ne fonctionneront plus et aucune redirection ne sera créée pour elles.',
  'migration.ambiguousBadge': 'À vérifier',
  'migration.ambiguousHint':
      'Cet appariement n’est pas certain. Cochez-le uniquement si vous êtes sûr que ces enregistrements sont des traductions les uns des autres.',
  'migration.applyButton': 'Lier la sélection ({count})',
  'migration.applyFailed': 'Aucune modification. {error}',
  'migration.appliedSuccess':
      '{count} ancienne(s) paire(s) de traduction liée(s).',
  'migration.collectionLangMismatch':
      'Un élément lié n’a pas de collection dans sa langue. Liez aussi la paire de collections correspondante, puis réessayez.',
  'migration.logApplied': 'Anciennes traductions liées ({count})',
  'msg.savedLocal': 'Modifications enregistrées sur cet appareil.',
  'msg.noExampleDataInRepo':
      'Aucune donnée d’exemple trouvée dans le dépôt sélectionné.',
  'msg.saveFailed': 'Échec de l’enregistrement sur l’appareil ({error}).',
  'msg.discarded': 'Modifications non enregistrées ignorées.',
  'msg.contentNotLoaded': 'Le contenu n’est pas chargé.',
  'msg.changesSavedLog': 'Modifications enregistrées',
  'msg.saveBeforeZip': 'Enregistré avant l’export ZIP',
  'msg.saveBeforePublish': 'Enregistré avant la publication',
  'msg.offlineOutputLog': 'Sortie statique générée sur l’appareil',
  'msg.exportZipLog': 'ZIP statique du site téléchargé',
  'msg.backupDownloadLog': 'Fichier de sauvegarde téléchargé',
  'msg.backupRestoreLog': 'Fichier de sauvegarde restauré',
  'msg.cfConnectedToken': 'Compte Cloudflare connecté avec un token API.',
  'msg.cfDisconnected': 'Compte Cloudflare déconnecté.',
  'msg.cfProjectCreated':
      'Projet « {name} » créé et sélectionné dans Cloudflare Pages.',
  'msg.cfPublishedVerified': 'Site publié et vérifié avec succès.',
  'msg.cfPublishedUploaded': 'Fichiers du site téléversés.',
  'msg.ghConnected': 'Compte GitHub connecté avec succès.',
  'msg.ghDisconnected': 'Compte GitHub déconnecté.',
  'msg.ghPublished': 'Site publié sur GitHub Pages avec succès.',
  'msg.arvanConnected': 'Stockage objet ArvanCloud vérifié et connecté.',
  'msg.arvanDisconnected': 'ArvanCloud déconnecté.',
  'msg.arvanPublished': 'Site publié sur ArvanCloud avec succès.',
  'msg.ftpConnected': 'Connexion FTP vérifiée et enregistrée.',
  'msg.ftpDisconnected': 'Identifiants FTP effacés.',
  'msg.ftpPublished': 'Site téléversé via FTP avec succès.',

  // Extended Screen UI Strings
  'app.menuTooltip': 'Menu',
  'app.lightModeTooltip': 'Mode clair',
  'app.darkModeTooltip': 'Mode sombre',
  'app.themeModeAuto': 'Système',
  'app.themeModeLight': 'Clair',
  'app.themeModeDark': 'Sombre',
  'app.show': 'Afficher',
  'app.hide': 'Masquer',
  'app.all': 'Tout',
  'setup.defaultSiteName': 'Mon studio',
  'setup.searchTheme': 'Rechercher des thèmes',
  'setup.loadingThemes': 'Chargement des thèmes Hugo…',
  'setup.themePreviewSemantic': 'Aperçu de {name}',
  'nav.studioLoading': 'Chargement du studio…',
  'nav.backToOverviewTooltip': 'Retour à l’aperçu',
  'nav.saveTooltip': 'Enregistrer les modifications (Ctrl+S)',
  'nav.discardTooltip': 'Ignorer les modifications non enregistrées',
  'nav.backTooltip': 'Revenir en arrière',
  'nav.addPageTooltip': 'Ajouter une nouvelle page',
  'nav.backToPagesTooltip': 'Retour à la liste des pages',
  'nav.deletePageTooltip': 'Supprimer la page',
  'nav.addBlockTooltip': 'Ajouter un bloc de contenu',
  'nav.addCollectionTooltip': 'Ajouter une nouvelle collection',
  'nav.backToCollectionsTooltip': 'Retour aux collections',
  'nav.cancelCollectionTooltip': 'Annuler la création de la collection',
  'nav.saveCollectionTooltip': 'Enregistrer et créer la collection',
  'nav.editCollectionTooltip':
      'Modifier les paramètres et étiquettes de la collection',
  'nav.addItemTooltip': 'Ajouter un nouvel élément',
  'nav.backToItemsTooltip': 'Retour aux éléments de la collection',
  'nav.deleteCollectionTooltip': 'Supprimer la collection',
  'nav.deleteItemTooltip': 'Supprimer l’élément',
  'nav.rebuildTooltip': 'Reconstruire la sortie locale',
  'nav.rebuildLabel': 'Reconstruire',
  'overview.welcomeTitle': 'Bienvenue dans Asan Studio ({name})',
  'overview.pagesCardSubtitle': 'Pages personnalisables basées sur des blocs',
  'overview.collectionsCardSubtitle': '{count} éléments enregistrés',
  'overview.mediaCardSubtitle': '{mb} Mo stockés',
  'overview.kpiWords': 'Total des mots',
  'overview.kpiPublished': 'Éléments publiés',
  'overview.kpiDrafts': 'Brouillons',
  'overview.kpiAvgWords': 'Moy. de mots / élément',
  'overview.eventsBadge': '{count} événements',
  'pages.countSubtitle': '{count} pages dans la structure du site',
  'pages.emptyTitle': 'Aucune page créée pour le moment',
  'pages.slugHelpTitle': 'Guide du slug d’URL',
  'pages.slugHelpDesc':
      'Utilisez des lettres anglaises minuscules, des chiffres et des tirets pour former l’URL de la page (ex. : about-us).',
  'pageEditor.editFallbackTitle': 'Modifier la page',
  'pageEditor.notFoundDesc':
      'Cette page a peut-être été supprimée ou déplacée.',
  'pageEditor.detailsSubtitle':
      'Titre et statut de publication ; développez ci-dessous pour le slug d’URL et les paramètres SEO',
  'pageEditor.draftHint': 'Désactivée, cette page reste un brouillon.',
  'pageEditor.urlSeoHeader': 'Paramètres d’URL et SEO',
  'pageEditor.metaDescHelpTitle': 'Meta description',
  'pageEditor.metaDescHelpDesc':
      'Résumé court pour les moteurs de recherche et les aperçus de liens ; généré automatiquement si le champ est laissé vide.',
  'pageEditor.addBlockBtn': 'Ajouter un bloc',
  'pageEditor.emptyBlocksTitle': 'Cette page n’a pas encore de blocs',
  'pageEditor.emptyBlocksDesc':
      'Utilisez Ajouter un bloc ci-dessus ou la barre inférieure pour ajouter votre première section.',
  'pageEditor.galleryLayout': 'Mise en page de la galerie',
  'pageEditor.altText': 'Texte alternatif',
  'pageEditor.imageCaption': 'Légende de l’image',
  'pageEditor.changeImage': 'Changer d’image',
  'pageEditor.displayTargetLabel':
      'Afficher toute la collection ou un élément unique',
  'pageEditor.displayAllItems':
      'Afficher la liste des éléments de la collection',
  'collections.countSubtitle': '{count} collections définies dans le site',
  'collections.emptyTitle': 'Aucune collection créée pour le moment',
  'collections.createSubtitle':
      'Choisissez le type de collection et la présentation des éléments sur votre site.',
  'collections.detailsTitle': 'Détails de la collection',
  'collections.slugAutoHelp':
      'Si le champ est laissé vide, le slug d’URL est généré automatiquement à partir du nom de la collection.',
  'collections.kindHelpTitle': 'Guide du type de collection',
  'collections.kindHelpDesc':
      'Les collections de contenu conviennent aux articles, travaux et notes avec texte riche et images de couverture. Les collections de galerie sont optimisées pour les grilles de photos ou les mises en page masonry.',
  'collections.notFoundDesc': 'Cette collection a peut-être été supprimée.',
  'collections.emptyItemsTitle': 'Aucun élément dans « {name} » pour le moment',
  'collections.emptyItemsDesc':
      'Créez votre premier élément dans cette collection et ajoutez son contenu.',
  'collections.settingsPageTitle': 'Paramètres de {name}',
  'collections.settingsPageSubtitle':
      '/{route}/  ·  Structure, mise en page et étiquettes',
  'collections.basicSettingsTitle': 'Paramètres de base et d’affichage',
  'collections.pageSizeLabel': 'Éléments par page',
  'collections.excerptSourceLabel': 'Champ source de l’extrait automatique',
  'collections.excerptNoAuto': 'Aucune source automatique',
  'collections.tagsSubtitle':
      'Utilisées pour étiqueter et filtrer les éléments de cette collection.',
  'collections.noTagsYet': 'Aucune étiquette définie pour le moment.',
  'collections.tagSuggestions': 'Suggestions d’autres collections :',
  'collections.fieldsSubtitle':
      'Champs remplis pour chaque élément de cette collection.',
  'collections.fieldsHelpDesc':
      'Les champs texte (brut ou riche), lien, étiquette et galerie définissent la structure de l’éditeur d’éléments de cette collection.',
  'collections.noFieldsYet': 'Aucun champ personnalisé défini pour le moment.',
  'collections.deleteField': 'Supprimer le champ',
  'collections.textFormatLabel': 'Format de texte',
  'collections.textFormatPlain': 'Brut',
  'collections.textFormatRich': 'Riche',
  'itemEditor.notFoundDesc':
      'Cet élément ou sa collection a peut-être été supprimé.',
  'itemEditor.generalDetails': 'Détails généraux ({name})',
  'itemEditor.imageTitleOptional': 'Titre de l’image (optionnel)',
  'itemEditor.coverAndExcerpt': 'Image de couverture et extrait',
  'itemEditor.chooseFromGallery': 'Choisir dans la galerie',
  'itemEditor.chooseCoverDialogTitle':
      'Choisir une image de couverture dans la galerie',
  'itemEditor.addGalleryImagesFirst':
      'Ajoutez d’abord des images à la galerie de cet élément.',
  'itemEditor.autoExcerptFallback':
      'L’extrait est généré automatiquement à partir du texte principal.',
  'itemEditor.defineTagsBtn': 'Définir les étiquettes',
  'settings.readFileFailed': 'Impossible de lire le fichier sélectionné.',
  'settings.appearanceTitle':
      'Apparence de l’application (Mode clair / sombre)',
  'settings.appearanceSubtitle':
      'Change le thème du panneau d’administration sans affecter votre site exporté.',
  'settings.appearanceFooter':
      'La préférence d’apparence est enregistrée localement sur cet appareil.',
  'settings.langCodeHelpTitle': 'Guide des codes de langue',
  'settings.langCodeHelpDesc':
      'Code de langue HTML standard à deux lettres (ex. : en pour l’anglais, fa pour le persan) ajouté à votre site exporté.',
  'preview.subtitleWithTheme':
      'Sortie Hugo en direct ({theme}) ; inspectez les pages et les routes hors ligne.',
  'preview.viewportDesktop': 'Vue bureau',
  'preview.viewportTablet': 'Vue tablette (768px)',
  'preview.viewportMobile': 'Vue mobile (390px)',
  'preview.buildingHugo': 'Génération de l’aperçu Hugo réel…',
  'preview.buildButton': 'Générer l’aperçu Hugo',
  'publish.cfSubtitle':
      'Déploiement statique incrémental direct sur Cloudflare Pages',
  'publish.activeAccount': 'Compte actif : {name} ({mode})',
  'publish.cfAccountLabel': 'Compte Cloudflare',
  'publish.cfProjectLabel': 'Nom du projet Cloudflare Pages',
  'publish.cfProjectHint': 'mon-site (lettres minuscules, chiffres, tirets)',
  'publish.cfTokenGuideTitle':
      'Guide du token API Cloudflare (indépendant du domaine)',
  'publish.cfTokenStep1':
      '1. Sur la page des tokens API, cliquez sur « Create Token » puis sur « Create Custom Token ».',
  'publish.cfTokenStep2':
      '2. Ajoutez deux autorisations : Account -> Cloudflare Pages -> Edit et Account -> Account Settings -> Read.',
  'publish.cfTokenStep3':
      '3. Copiez le token généré et collez-le dans le champ ci-dessus.',
  'publish.cfCreateTokenLink': 'Créer un token dans Cloudflare',
  'publish.cfLiveUrlLabel': 'URL en direct du site sur Cloudflare Pages',
  'publish.cfPendingTitle': 'Projet prêt à créer : {name}',
  'publish.cfPendingDesc':
      'À la première publication, le projet Cloudflare est créé et son URL en direct apparaît ici même.',
  'publish.cfTokenRequired': 'Veuillez saisir votre token API Cloudflare.',
  'publish.cfTokenHint': 'Jeton API Cloudflare',
  'publish.advancedOptions': 'Options avancées',
  'publish.hideOptions': 'Masquer les options',
  'publish.ghSubtitle':
      'Saisissez votre nom d’utilisateur GitHub pour publier votre site sur GitHub Pages',
  'publish.ghConnectedAccount': 'Compte connecté : {name}',
  'publish.ghUsernameLabel': 'Nom d’utilisateur GitHub',
  'publish.ghUsernameHint': 'ex. : votre-nom',
  'publish.ghUsernameRequired':
      'Veuillez saisir votre nom d’utilisateur GitHub.',
  'publish.ghConnectBtn': 'Connecter GitHub',
  'publish.ghLiveUrlLabel': 'URL en direct du site sur GitHub Pages',
  'publish.ghPendingTitle':
      'Dépôt prêt à créer : {target} (branche : {branch})',
  'publish.ghPendingDesc':
      'À la première publication, le dépôt et GitHub Pages sont créés automatiquement et l’URL en direct apparaît ici.',
  'publish.arvanSubtitle':
      'Envoi statique incrémental vers ArvanCloud Object Storage avec hébergement web statique',
  'publish.arvanConnectedKey': 'Clé connectée : {key}',
  'publish.arvanKeysRequired':
      'La clé d’accès et la clé secrète ArvanCloud sont requises.',
  'publish.arvanGuideTitle': 'Guide des clés ArvanCloud',
  'publish.arvanStep1':
      '1. Ouvrez le tableau de bord ArvanCloud Object Storage.',
  'publish.arvanStep2':
      '2. Créez une clé d’accès et une clé secrète sous Clés d’accès et saisissez-les ci-dessus.',
  'publish.arvanPanelLink': 'Ouvrir le panneau ArvanCloud',
  'publish.arvanCustomRegion': 'URL d’endpoint personnalisée',
  'publish.arvanLiveUrlLabel': 'URL en direct du site sur ArvanCloud',
  'publish.arvanPendingTitle': 'Bucket prêt à créer : {bucket} ({endpoint})',
  'publish.arvanPendingDesc':
      'À la première publication, le bucket et l’hébergement web statique sont configurés automatiquement.',
  'publish.ftpSubtitle':
      'Synchronisation incrémentale directe avec un hébergement partagé ou des serveurs privés',
  'publish.ftpConfiguredServer': 'Serveur actif : {host}:{port} ({path})',
  'publish.ftpConfiguredBadge': 'Configuré',
  'publish.ftpRequired':
      'L’hôte FTP, le nom d’utilisateur et le mot de passe sont requis.',
  'publish.ftpPassUpdate': 'Mot de passe FTP (saisissez pour modifier)',
  'publish.ftpPublicUrlLabel': 'URL publique du site (optionnel)',
  'publish.ftpLiveUrlLabel': 'URL en direct du site via FTP',
  'publish.resultDestination': 'Destination : {name}',
  'publish.resultTitle': 'Résultat de la publication',
  'publish.resultDefaultMsg': 'Site publié avec succès.',
  'publish.backupAfterPublishTitle': 'Sauvegarde privée GitHub',
  'publish.backupAfterPublishSuccess':
      'Instantané du projet sauvegardé sur {repo} après la publication.',
  'publish.backupAfterPublishUnchanged':
      'L’instantané du projet est inchangé depuis la dernière sauvegarde réussie ; aucun fichier supplémentaire n’a été écrit.',
  'publish.backupAfterPublishFailed':
      'Le site a été publié, mais la sauvegarde privée GitHub n’a pas abouti. Corrigez le problème ci-dessous et réessayez uniquement la sauvegarde — le site ne sera pas publié à nouveau.',
  'publish.backupRetryBtn': 'Réessayer uniquement la sauvegarde',
  'publish.statTotal': 'Total des fichiers : {count}',
  'publish.statUploaded': 'Téléversés : {count}',
  'publish.statUnchanged': 'Inchangés : {count}',
  'publish.statDeleted': 'Supprimés : {count}',
  'publish.ghSignInBtn': 'Se connecter avec GitHub',
  'publish.ghModeOAuth': 'Connexion rapide (OAuth)',
  'publish.ghModeToken': 'Token d’accès',
  'publish.ghModeUsername': 'Nom d’utilisateur public',
  'publish.ghTokenLabel': 'Token d’accès personnel GitHub',
  'publish.ghTokenHint': 'github_pat_... ou ghp_...',
  'publish.ghTokenRequired':
      'Veuillez saisir votre token d’accès personnel GitHub.',
  'publish.ghSelectRepoTitle': 'Sélectionner un dépôt',
  'publish.ghSearchReposHint': 'Rechercher dans vos dépôts...',
  'publish.ghNoReposMatch': 'Aucun dépôt correspondant trouvé.',
  'publish.ghPublicBadge': 'Public',
  'publish.ghNewRepoBtn': 'Nouveau dépôt',
  'publish.ghCreateRepoTitle': 'Créer un dépôt GitHub',
  'publish.ghCreateRepoNameLabel': 'Nom du dépôt',
  'publish.ghCreateRepoPrivateLabel': 'Dépôt privé',
  'publish.ghCreateRepoSubmit': 'Créer et sélectionner',
  'publish.ghOAuthNotConfiguredHint':
      'Pour activer la connexion GitHub en 1 clic sur ce serveur, définissez GITHUB_OAUTH_CLIENT_ID et GITHUB_OAUTH_CLIENT_SECRET avec cette URL de callback d’autorisation :',
  'publish.ghPublicUsernameReadOnlyNote':
      'Connecté avec un nom d’utilisateur public uniquement — vous pouvez parcourir les dépôts publics. Connectez-vous avec GitHub ou utilisez un token d’accès pour accéder aux dépôts privés et publier directement.',

  // AI Workflow Chat Intros & Actions
  'ai.themeWorkflowIntro':
      'Décrivez le style visuel, les couleurs, la typographie et l’ambiance de mise en page de votre thème. Je peaufinerai la spécification avec vous avant la génération.',
  'ai.buildThemeAction': 'Générer et appliquer le thème',
  'ai.pageWorkflowIntro':
      'Dites-moi l’objectif de cette page et les sections dont elle a besoin. Je planifierai la mise en page et les blocs avec vous.',
  'ai.buildPageAction': 'Créer la page maintenant',
  'ai.collectionWorkflowIntro':
      'Décrivez les collections souhaitées (ex. : Projets, Articles, Galerie) ou collez du JSON/CSV/notes brutes en mode Importer.',
  'ai.buildCollectionAction': 'Créer les collections',

  // AI-Studio-Style GitHub Connection & Push/Update/Pull Sync
  'github.syncSectionTitle': 'Sources et données : synchronisation GitHub',
  'github.syncSectionSubtitle':
      'Poussez les sources de votre thème et les données de votre site vers GitHub, validez des mises à jour ou récupérez des modifications distantes à tout moment.',
  'github.syncBranchLabel': 'Branche de synchronisation des sources',
  'github.commitMsgLabel': 'Message de commit (optionnel)',
  'github.commitMsgHint':
      'Mettre à jour les sources du thème et les données du site via Asan Studio',
  'github.pushUpdateBtn': 'Pousser / mettre à jour vers GitHub',
  'github.pullBtn': 'Récupérer depuis GitHub',
  'github.checkSyncBtn': 'Vérifier l’état de synchronisation',
  'github.statusUpToDate':
      'Synchronisé avec GitHub ({count} fichiers inchangés)',
  'github.statusChangesReady':
      '{count} modification(s) locale(s) prête(s) à pousser',
  'github.statusNewRepo': 'Le dépôt « {repo} » sera créé à la première poussée',
  'github.statusNewBranch':
      'La branche « {branch} » sera initialisée à la première poussée',
  'github.lastCommitInfo': 'Dernier commit sur {branch} : {msg}',
  'github.createPrivateRepoOnPush': 'Créer comme dépôt privé si nouveau',
  'github.pullConfirmTitle': 'Récupérer les modifications depuis GitHub ?',
  'github.pullConfirmDesc':
      'Cela récupère les dernières sources du thème et le contenu du site depuis {repo} ({branch}) et met à jour votre studio local.',
  'github.pullConfirmAction': 'Récupérer et appliquer',
  'github.pullSuccess':
      'Dernières sources du thème et données du site récupérées depuis {repo} ({branch}).',
  'github.pullEmptyError':
      'Aucun thème Asan Studio ni donnée de sauvegarde trouvé dans la branche GitHub sélectionnée.',
  'github.createTokenLink': 'Créer un token GitHub (portées prédéfinies)',
  'github.copyCallbackUrl': 'Copier l’URL de callback',
  'github.callbackCopied': 'URL de callback copiée.',
  'github.openRepoLink': 'Ouvrir sur GitHub',
  'github.syncPushPullHint':
      'Connectez-vous avec GitHub ou reliez un token d’accès pour pousser des mises à jour, récupérer des modifications et publier des dépôts privés ou publics.',
  'github.includesBothHint':
      'Comprend le thème actif ({theme}) + pages, collections et médias.',
  'github.tabPush': 'Pousser / mettre à jour',
  'github.tabPull': 'Récupérer les modifications',
  'github.panelTitle': 'Synchronisation GitHub',
  'github.signInHeading': 'Se connecter à GitHub',
  'github.signInBody':
      'Se connecter à GitHub vous offre un stockage organisé pour vos thèmes et les données de votre site, une synchronisation fluide et une publication en un clic sur GitHub Pages.',
  'github.signInContinueBtn': 'Se connecter à GitHub pour continuer',
  'github.grantAccessBtn': 'Autoriser l’accès aux dépôts',
  'github.manageAccessBtn': 'Gérer l’accès aux dépôts',
  'github.accountLabel': 'Compte GitHub',
  'github.switchAccount': 'Changer de compte',
  'github.repositoriesLabel': 'Dépôt',
  'github.backupDestinationHint':
      'Choisissez un dépôt pour les sauvegardes. La sauvegarde exige un dépôt privé sur lequel votre compte dispose d’un accès en écriture.',
  'github.backupViaSettingsBtn':
      'Configurer la sauvegarde privée dans les Paramètres',
  'github.newRepoNameLabel': 'Nom du nouveau dépôt',
  'github.createRepoBtn': 'Créer le dépôt',
  'github.syncHeading': 'Synchroniser vers GitHub',
  'github.bidirectionalNote':
      'Les modifications d’Asan Studio seront synchronisées vers GitHub, et inversement.',
  'github.manualOAuthTitle': 'Terminer la connexion GitHub',
  'github.manualOAuthDesc':
      'Si vous avez approuvé l’accès GitHub dans votre navigateur sans retour automatique, collez le lien de callback ci-dessous :',
  'github.manualOAuthLabel': 'Lien de callback GitHub',
  'github.manualOAuthBtn': 'Terminer la connexion',
  'github.repositoryDnsError': 'Impossible de résoudre l’adresse GitHub. Vérifiez le DNS ou le VPN, puis réessayez.',
  'github.repositoryNetworkError': 'Impossible de se connecter à GitHub. Vérifiez la connexion ou le VPN, puis réessayez.',
  'github.repositoryTimeoutError': 'Délai de la requête GitHub dépassé. Vérifiez la connexion, puis réessayez.',
  'github.repositoryRateLimitError': 'Limite de requêtes GitHub atteinte. Attendez avant de réessayer.',
  'github.repositoryHttpError': 'GitHub a renvoyé HTTP {status}. Réessayez plus tard.',
  'github.repositoryInvalidResponse': 'GitHub a renvoyé une réponse inattendue. Vérifiez le dépôt, puis réessayez.',
  'github.signInNetworkError': 'Impossible de joindre GitHub. Vérifiez votre connexion Internet ou VPN, puis reconnectez-vous.',
  'github.deviceTitle': 'Connecter GitHub',
  'github.deviceInstructions':
      'Ouvrez GitHub et saisissez ce code unique pour autoriser Asan Studio :',
  'github.copyDeviceCode': 'Copier le code',
  'github.deviceCodeCopied': 'Code de vérification GitHub copié.',
  'github.openVerificationPage': 'Ouvrir GitHub',
  'github.deviceLaunchFailed':
      'Impossible d’ouvrir GitHub. Copiez le code et ouvrez manuellement la page de vérification.',
  'github.repoCreatedMsg': 'Dépôt « {repo} » créé et sélectionné.',
  'githubSource.createTitle': 'Créer une nouvelle source',
  'githubSource.selectedSummary':
      'Sélectionné : {repo} · branche par défaut {branch}',
  'githubSource.empty': 'Aucun dépôt trouvé pour ce compte pour l’instant.',
  'githubSource.noPrivateRepos':
      'Aucun dépôt privé avec accès en écriture trouvé. Créez-en un ci-dessous.',
  'githubSource.createFailed': 'Impossible de créer le dépôt.',
  'githubSource.themeSourceBadge': 'Source du thème',
  'githubSource.backupEmpty':
      'Aucun dépôt trouvé pour ce compte. Créez un dépôt privé ci-dessous pour sauvegarder votre site.',
  'githubSource.backupRepoUnusable':
      '« {repo} » ne peut pas être utilisé pour la sauvegarde. Choisissez un dépôt privé avec accès en écriture, ou créez-en un ci-dessous.',
  'githubSource.repoScopeWarning':
      'L’application OAuth GitHub n’a pas reçu la portée repo. Des dépôts privés peuvent manquer. Reconnectez le compte et autorisez l’accès aux dépôts.',
  'githubSource.ssoWarning':
      'GitHub signale des restrictions SSO de l’organisation. Autorisez l’accès SSO pour afficher ses dépôts.',
  'githubSource.appPendingOrgApprovalWarning':
      'Si votre organisation exige une approbation, demandez à un propriétaire d’approuver l’installation d’Asan Studio sur GitHub. Revenez ensuite actualiser la liste.',
  'githubSource.appNotInstalledWarning':
      'L’application GitHub Asan Studio n’est pas installée sur ce compte. Installez-la, autorisez l’accès aux dépôts et actualisez la liste. Les jetons GitHub App n’utilisent pas la portée OAuth repo.',
  'githubSource.appInstallationUnverifiedWarning':
      'GitHub n’a pas pu vérifier l’installation. Vérifiez que l’application est installée sur ce compte et dispose des droits de lecture sur Metadata et d’écriture sur Contents.',
  'githubSource.appRepositoryAccessWarning':
      'L’application GitHub ne voit aucun dépôt privé accessible en écriture. Vérifiez les dépôts sélectionnés lors de l’installation et autorisez la lecture de Metadata et l’écriture de Contents.',
};
