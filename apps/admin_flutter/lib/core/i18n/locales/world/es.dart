// Spanish (es) translations for the Asan Studio dashboard.
// Complete map: every key in en.dart plus the 3 account.google* keys
// missing from en.dart (derived from account_signin_dialog.dart usage).
// Terminology follows the former partial map in world_locales.dart
// (e.g. «Ajustes», «Colecciones», «tema», «IA»), corrected where the
// partial text had drifted from the current English source.

const Map<String, String> esStrings = {
  // App & Branding
  'app.title': 'Asan Studio',
  'app.adminTitle': 'Asan Studio · Panel de administración',
  'app.offlineEngine': 'CMS sin conexión y motor Hugo',
  'app.loading': 'Cargando...',
  'app.saveChanges': 'Guardar cambios',
  'app.saving': 'Guardando...',
  'app.discard': 'Descartar',
  'app.cancel': 'Cancelar',
  'app.confirm': 'Confirmar',
  'app.delete': 'Eliminar',
  'app.edit': 'Editar',
  'app.create': 'Crear',
  'app.add': 'Añadir',
  'app.close': 'Cerrar',
  'app.apply': 'Aplicar',
  'app.retry': 'Reintentar',
  'app.back': 'Atrás',
  'app.yes': 'Sí',
  'app.no': 'No',
  'app.published': 'Publicado',
  'app.draft': 'Borrador',
  'app.defaultTag': 'Etiquetas',
  'app.defaultCategory': 'General',
  'list.showMore': 'Mostrar 10 más',

  // Language Selector
  'lang.selectLabel': 'Idioma',
  'lang.tooltip': 'Cambiar idioma de la interfaz',
  'lang.settingsTitle': 'Idioma de la interfaz',
  'lang.settingsSubtitle':
      'Cambia el idioma del panel de administración en todas las pantallas. El idioma predeterminado es inglés.',
  'lang.changedTo': 'Idioma de la interfaz cambiado a {name}.',

  // Account / Google Username Session & Connections
  'account.signIn': 'Iniciar sesión',
  'account.signedInAs': 'Conectado como {email}',
  'account.dialogTitle': 'Sesión de cuenta de Google',
  'account.dialogSubtitle':
      'Introduce tu correo de Google para conectar tu cuenta para publicar con un clic. Las funciones de IA usan tu clave API de Gemini guardada.',
  'account.aiKeyContinueBtn': 'Continuar con la clave guardada',
  'account.aiKeyOnlyTitle': 'Usar la IA con tu clave API',
  'account.aiKeyOnlyPrompt':
      'Guarda tu propia clave API de Gemini para usar las funciones de IA. Se guarda solo en este dispositivo, sin necesidad de iniciar sesión con Google.',
  'account.emailLabel': 'Correo / Usuario de Google',
  'account.emailHint': 'name@gmail.com',
  'account.emailInvalid': 'Introduce una dirección de correo de Google válida.',
  'account.signOut': 'Cerrar sesión',
  'account.saveAccount': 'Continuar con Google',
  'account.requiredForPublish':
      'Primero inicia sesión con tu correo de Google para publicar.',
  'account.backupNowBtn': 'Respaldar tema y datos en GitHub',
  'account.connectedAs': 'Conectado ({name})',
  'account.notConnectedYet': 'Aún no hay conexión',
  // Keys missing from en.dart; English derived from
  // widgets/account_signin_dialog.dart usage:
  // googleSignInFailed = fallback error text,
  // googleSigningIn = loading button label,
  // switchGoogleAccount = button label when already signed in.
  'account.googleSignInFailed': 'Error al iniciar sesión con Google.',
  'account.googleSigningIn': 'Iniciando sesión con Google…',
  'account.switchGoogleAccount': 'Cambiar cuenta de Google',

  // Setup Screen
  'setup.title': 'Configurar Asan Studio',
  'setup.heroTitle': 'Crea tu sitio web sin conexión',
  'setup.heroSubtitle':
      'Elige un tema abajo, escribe el nombre de tu sitio y empieza a construirlo totalmente sin conexión.',
  'setup.signInGoogleBtn': 'Iniciar sesión con Google',
  'setup.siteNameLabel': 'Nombre del sitio web',
  'setup.siteNameHint': 'p. ej. Studio Asan',
  'setup.themeSectionTitle': 'Elegir tema del sitio web',
  'setup.themeSectionSubtitle':
      'Elige un tema, impórtalo desde GitHub o un archivo .zip, o crea uno con IA.',
  'setup.createEmpty': 'Sitio vacío',
  'setup.createSample': 'Datos de ejemplo',
  'setup.startWithTheme': 'Empezar con un tema',
  'setup.siteInitActivity': 'Configuración inicial del sitio',
  'setup.siteCreatedMessage':
      'Sitio web inicializado localmente en este dispositivo.',
  'setup.bundledStarterSampleMessage':
      'GitHub no es accesible. Tu sitio se creó con el ejemplo AsanStarter incluido.',
  'setup.starterSampleUnavailable':
      'El ejemplo AsanStarter no está disponible. Vuelve a conectarte a GitHub e inténtalo de nuevo.',
  'setup.noThemesHint': 'Se usará el tema predeterminado AsanStarter.',
  'setup.githubSourceTitle': 'Importar tema desde GitHub',
  'setup.githubSourceSubtitle':
      'Elige uno de tus repositorios (privado o público) para importar su tema.',
  'setup.githubImportSelectedBtn': 'Importar tema seleccionado',

  // Navigation & Breadcrumbs
  'nav.overview': 'Resumen',
  'nav.pages': 'Páginas',
  'nav.collections': 'Colecciones',
  'nav.preview': 'Vista previa',
  'nav.publish': 'Publicar',
  'nav.settings': 'Ajustes',
  'nav.breadcrumbHome': 'Inicio',
  'nav.breadcrumbEditPage': 'Editar página',
  'nav.breadcrumbNewCollection': 'Nueva colección',
  'nav.breadcrumbCollection': 'Colección',
  'nav.breadcrumbCollectionSettings': 'Ajustes y etiquetas',
  'nav.breadcrumbEditItem': 'Editar elemento',
  'nav.darkModeTooltip': 'Alternar tema claro / oscuro',
  'nav.previewTooltip': 'Abrir vista previa en directo del sitio',
  'nav.dirtyBadge': 'Cambios sin guardar',
  'nav.savedBadge': 'Guardado localmente',

  // Overview Screen
  'overview.title': 'Resumen',
  'overview.subtitle':
      'Edita páginas, gestiona colecciones, obtén la vista previa sin conexión y publica tu sitio.',
  'overview.kpiPages': 'Páginas',
  'overview.kpiCollections': 'Colecciones',
  'overview.kpiItems': 'Elementos',
  'overview.kpiMedia': 'Archivos multimedia',
  'overview.quickActions': 'Acciones rápidas',
  'overview.actionNewPage': 'Crear página',
  'overview.actionAiPage': 'Crear página con IA',
  'overview.actionNewCollection': 'Crear colección',
  'overview.actionAiTheme': 'Generar tema con IA',
  'overview.actionPreview': 'Vista previa en directo',
  'overview.actionPublish': 'Compilar y publicar',
  'overview.activityChartTitle': 'Actividad de los últimos 7 días',
  'overview.recentActivityTitle': 'Actividad reciente',
  'overview.noActivity': 'Aún no se ha registrado actividad reciente.',
  'overview.backupSectionTitle':
      'Copia de seguridad y restauración sin conexión',
  'overview.downloadBackup': 'Descargar copia completa (.zip)',
  'overview.restoreBackup': 'Restaurar copia (.zip / .json)',
  'overview.backupReady': 'Archivo de copia completa (.zip) preparado.',
  'overview.backupRestored': 'Copia de seguridad restaurada correctamente.',
  'overview.backupInvalid': 'El formato del archivo de copia no es válido.',

  // Search
  'search.placeholder': 'Buscar páginas, colecciones o elementos...',
  'search.noResults': 'No se encontraron resultados.',
  'search.typePage': 'Página',
  'search.typeCollection': 'Colección',
  'search.typeItem': 'Elemento',

  // Pages & Page Editor
  'pages.title': 'Páginas',
  'pages.subtitle':
      'Crea y organiza páginas estáticas y secciones de la página de inicio.',
  'pages.newPage': 'Nueva página',
  'pages.aiCreatePage': 'Crear página con IA',
  'pages.empty':
      'Aún no hay páginas. Crea una manualmente o genera una con IA.',
  'pages.blocksCount': '{count} bloques',
  'pages.deleteTitle': 'Eliminar página',
  'pages.deleteConfirm':
      '¿Eliminar la página "{title}"? Esta acción puede deshacerse antes de guardar.',
  'pages.createDialogTitle': 'Crear nueva página',
  'pages.titleLabel': 'Título de la página',
  'pages.slugLabel': 'Slug de la URL',
  'pages.activityCreate': 'Página creada "{title}"',
  'pages.activityDelete': 'Página eliminada "{title}"',
  'pages.notFound': 'Página no encontrada.',
  'pageEditor.pageDetails': 'Detalles de la página',
  'pageEditor.seoDescription': 'Descripción SEO',
  'pageEditor.seoAutoHint':
      'Se genera automáticamente desde el contenido salvo que introduzcas texto manual.',
  'pageEditor.seoManual': 'Descripción SEO manual',
  'pageEditor.seoAuto': 'Descripción SEO automática',
  'pageEditor.publishSwitch': 'Publicar página en el sitio web en directo',
  'pageEditor.blocksTitle': 'Bloques de contenido de la página',
  'pageEditor.addRichText': 'Añadir texto enriquecido',
  'pageEditor.addImage': 'Añadir imagen',
  'pageEditor.addGallery': 'Añadir galería',
  'pageEditor.addCollectionView': 'Añadir vista de colección',
  'pageEditor.blockRichText': 'Bloque de texto enriquecido',
  'pageEditor.blockImage': 'Bloque de imagen',
  'pageEditor.blockGallery': 'Bloque de galería',
  'pageEditor.blockCollectionView': 'Bloque de vista de colección',
  'pageEditor.chooseImage': 'Elegir imagen',
  'pageEditor.align': 'Alineación',
  'pageEditor.size': 'Tamaño',
  'pageEditor.alignStart': 'Inicio',
  'pageEditor.alignCenter': 'Centro',
  'pageEditor.alignEnd': 'Fin',
  'pageEditor.sizeSmall': 'Pequeño',
  'pageEditor.sizeMedium': 'Mediano',
  'pageEditor.sizeLarge': 'Grande',
  'pageEditor.viewStyle': 'Diseño',
  'pageEditor.sortOrder': 'Orden de clasificación',
  'pageEditor.limitCount': 'Máx. de elementos',
  'pageEditor.sortManual': 'Manual',
  'pageEditor.sortNewest': 'Más recientes',
  'pageEditor.sortTitle': 'Título',
  'pageEditor.selectCollection': 'Seleccionar colección',
  'pageEditor.moveUp': 'Mover arriba',
  'pageEditor.moveDown': 'Mover abajo',
  'pageEditor.removeBlock': 'Eliminar bloque',

  // Collections & Items
  'collections.title': 'Colecciones',
  'collections.subtitle':
      'Organiza artículos, portfolios, exposiciones y galerías de imágenes.',
  'collections.newCollection': 'Nueva colección',
  'collections.aiCreateOrImport': 'Crear / importar con IA',
  'collections.empty':
      'Aún no hay colecciones. Crea o importa colecciones para empezar.',
  'collections.itemsCount': '{count} elementos',
  'collections.kindContent': 'Contenido / Artículos',
  'collections.kindGallery': 'Galería de imágenes',
  'collections.openItems': 'Gestionar elementos',
  'collections.openSettings': 'Ajustes',
  'collections.createTitle': 'Crear colección',
  'collections.nameLabel': 'Nombre de la colección',
  'collections.slugLabel': 'Slug de la colección',
  'collections.kindLabel': 'Tipo de colección',
  'collections.layoutLabel': 'Diseño de la lista',
  'collections.loadingLabel': 'Modo de paginación',
  'collections.layoutGrid': 'Cuadrícula',
  'collections.layoutList': 'Lista',
  'collections.layoutMasonry': 'Masonry',
  'collections.loadingShowMore': 'Botón «Mostrar más»',
  'collections.loadingPagination': 'Números de página',
  'collections.activityCreate': 'Colección creada "{name}"',
  'collections.activityDelete': 'Colección eliminada "{name}"',
  'collections.notFound': 'Colección no encontrada.',
  'collections.deleteTitle': 'Eliminar colección',
  'collections.deleteConfirm': '¿Eliminar la colección "{name}"?',
  'collections.itemsTitle': 'Elementos',
  'collections.addItem': 'Añadir elemento',
  'collections.noItems': 'Aún no hay elementos en esta colección.',
  'collections.settingsTitle': 'Ajustes y etiquetas de la colección',
  'collections.tagsTitle': 'Etiquetas',
  'collections.addTagHint': 'Nombre de la nueva etiqueta',
  'collections.addTagButton': 'Añadir etiqueta',
  'collections.fieldsTitle': 'Campos personalizados',
  'collections.addFieldButton': 'Añadir campo',
  'collections.fieldLabel': 'Etiqueta del campo',
  'collections.fieldType': 'Tipo de campo',
  'collections.fieldTextPlain': 'Texto plano',
  'collections.fieldTextRich': 'Texto enriquecido',
  'collections.fieldGallery': 'Galería',
  'collections.fieldLink': 'Enlace',
  'collections.deleteCollectionBtn': 'Eliminar colección',
  'collections.activityAddItem': 'Elemento añadido a "{name}"',
  'collections.activityDeleteItem': 'Elemento eliminado "{name}"',
  'itemEditor.title': 'Editar elemento',
  'itemEditor.notFound': 'Elemento no encontrado.',
  'itemEditor.itemTitleLabel': 'Título',
  'itemEditor.itemSlugLabel': 'Slug de la URL',
  'itemEditor.publishItem': 'Publicar este elemento',
  'itemEditor.coverImage': 'Imagen de portada',
  'itemEditor.setCoverImage': 'Subir imagen de portada',
  'itemEditor.removeCoverImage': 'Eliminar portada',
  'itemEditor.excerptLabel': 'Resumen / Extracto',
  'itemEditor.excerptAuto': 'Resumen automático del texto principal',
  'itemEditor.excerptManual': 'Resumen manual',
  'itemEditor.deleteItem': 'Eliminar elemento',
  'itemEditor.deleteConfirm': '¿Eliminar el elemento "{name}"?',
  'itemEditor.noTagsAvailable':
      'No hay etiquetas configuradas en esta colección.',
  'itemEditor.linkLabel': 'Texto del enlace',
  'itemEditor.linkHref': 'URL del enlace',

  // Rich Document & Media Editors
  'richEditor.paragraph': 'Párrafo',
  'richEditor.heading2': 'Encabezado 2',
  'richEditor.heading3': 'Encabezado 3',
  'richEditor.heading4': 'Encabezado 4',
  'richEditor.addParagraph': 'Párrafo',
  'richEditor.addHeading': 'Encabezado',
  'richEditor.addGallery': 'Galería',
  'richEditor.insertImage': 'Insertar imagen',
  'richEditor.aiAssist': 'Escritura e imagen con IA',
  'richEditor.bold': 'Negrita',
  'richEditor.italic': 'Cursiva',
  'richEditor.small': 'Pequeño',
  'richEditor.normal': 'Normal',
  'richEditor.large': 'Grande',
  'richEditor.placeholder': 'Escribe aquí...',
  'mediaGallery.addImage': 'Añadir imagen',
  'mediaGallery.aiImage': 'Generar imagen con IA',
  'mediaGallery.empty': 'Aún no se ha añadido ninguna imagen.',
  'mediaGallery.altLabel': 'Texto alternativo / Leyenda',
  'mediaGallery.placementInline': 'En línea',
  'mediaGallery.placementWrapStart': 'Ajuste inicial',
  'mediaGallery.placementWrapEnd': 'Ajuste final',
  'mediaGallery.placementBlockStart': 'Bloque inicial',
  'mediaGallery.placementBlockCenter': 'Bloque centrado',
  'mediaGallery.placementBlockEnd': 'Bloque final',
  'mediaGallery.remove': 'Eliminar imagen',

  // Settings & Theme Panel
  'settings.title': 'Ajustes',
  'settings.subtitle':
      'Gestiona el nombre de tu sitio, el tema, el idioma y las copias de seguridad.',
  'settings.siteInfoTitle': 'Información del sitio web',
  'settings.siteName': 'Nombre del sitio',
  'settings.siteTagline': 'Eslogan / Subtítulo',
  'settings.siteEmail': 'Correo de contacto',
  'settings.sitePhone': 'Número de teléfono',
  'settings.siteContentLang': 'Idioma del sitio generado',
  'settings.siteContentDir': 'Dirección del sitio generado',
  'settings.dirLtr': 'De izquierda a derecha (LTR)',
  'settings.dirRtl': 'De derecha a izquierda (RTL)',
  'settings.themeSectionTitle': 'Tema y diseño del sitio web',
  'settings.backupSectionTitle': 'Copia de seguridad y portabilidad de datos',
  'settings.geminiKeyTitle': 'Clave API de Gemini',
  'settings.geminiKeySubtitle':
      'Usa tu propia clave API de Gemini para generar temas y contenido con IA. Se guarda solo en este dispositivo.',
  'settings.geminiKeyLabel': 'Clave API de Gemini',
  'settings.geminiKeyHint': 'AIza...',
  'settings.geminiKeySaved':
      'Hay una clave personal guardada en este dispositivo.',
  'settings.geminiKeySaveBtn': 'Guardar clave',
  'settings.geminiKeyClearBtn': 'Eliminar clave',
  'settings.geminiKeySavedMsg':
      'Clave API de Gemini guardada en este dispositivo.',
  'settings.geminiKeyClearedMsg':
      'Clave API de Gemini eliminada de este dispositivo.',
  'settings.geminiKeyGuide':
      'Las funciones de IA necesitan tu propia clave API de Gemini. ¿Aún no tienes una? Crea una en Google AI Studio, cópiala, pégala aquí y guárdala.',
  'settings.geminiKeyCreateBtn': 'Crear una clave en Google AI Studio',
  'settings.openSetupTitle': 'Pantalla de configuración inicial',
  'settings.openSetupSubtitle':
      'Vuelve a la pantalla de configuración inicial para elegir o generar un tema y crear un sitio nuevo',
  'settings.openSetupBtn': 'Abrir pantalla de configuración',
  'settings.deleteDataTitle': 'Eliminar y restablecer los datos del sitio',
  'settings.deleteDataSubtitle':
      'Borra todo el contenido, los artículos y los ajustes actuales para restablecer el sitio',
  'settings.deleteDataBtn': 'Eliminar datos del sitio',
  'settings.deleteDataConfirmTitle': 'Confirmar eliminación de datos',
  'settings.deleteDataConfirmDesc':
      'Esta acción es irreversible. Se borrará todo el contenido del sitio. Escribe "delete data" abajo para confirmar:',
  'settings.deleteDataConfirmAction': 'Eliminar datos permanentemente',
  'settings.deleteDataSuccess':
      'Los datos del sitio se eliminaron y restablecieron correctamente.',
  'settings.deleteDataCacheFailed':
      'Los datos del sitio se eliminaron, pero falló la limpieza de la caché del navegador. Recarga e inténtalo de nuevo.',
  'settings.importThemeSampleTitle': 'Importar datos de ejemplo del tema',
  'settings.importThemeSampleSubtitle':
      'Carga las páginas de ejemplo, los artículos y el contenido de muestra incluidos con el tema activo actual',
  'settings.importThemeSampleBtn': 'Importar datos de ejemplo del tema',
  'settings.importThemeSampleConfirmTitle':
      '¿Importar el contenido de ejemplo del tema?',
  'settings.importThemeSampleConfirmDesc':
      'Esto cargará los datos de ejemplo del tema activo ({theme}). Cualquier cambio sin guardar se reemplazará por el conjunto de demostración del tema. ¿Quieres continuar?',
  'settings.importThemeSampleSuccess':
      'Los datos de ejemplo del tema se cargaron correctamente.',
  'settings.importThemeSampleFailed':
      'No se encontraron datos de ejemplo para este tema.',
  'settings.importFromRepoLabel': 'Repositorio de GitHub',
  'settings.importFromRepoHint': 'p. ej. arashashrafii/asan-starter-theme',
  'settings.importSourceActiveTheme': 'Repositorio del tema activo',
  'settings.importSourceCustomRepo':
      'Repositorio de GitHub personalizado / importado',
  'settings.importLangLabel': 'Idioma del contenido de ejemplo',
  'settings.importLangEn': 'Inglés (predeterminado)',
  'settings.importLangFa': 'Persa (فارسی)',
  'themePanel.title': 'Temas',
  'themePanel.subtitle': 'Cambia de tema o crea uno nuevo con IA.',
  'themePanel.activeBadge': 'Activo',
  'themePanel.installedBadge': 'Instalado',
  'themePanel.availableBadge': 'Disponible',
  'themePanel.applyButton': 'Aplicar tema',
  'themePanel.installButton': 'Instalar y aplicar',
  'themePanel.refreshCatalog': 'Actualizar catálogo',
  'themePanel.createWithAi': 'Crear tema con IA',
  'themePanel.importCustom': 'Importar tema (ZIP / GitHub)',
  'themePanel.switchedLog': 'Tema del sitio cambiado a {name}',
  'themePanel.appliedSuccess': 'El tema "{name}" ya está activo.',
  'themePanel.installFirstError': 'Instala el tema antes de activarlo.',
  'themePanel.installedReady':
      'Tema "{name}" verificado e instalado. Haz clic en Aplicar tema para activarlo.',
  'themePanel.catalogDetected': 'Se detectaron {count} tema(s) ({names}).',
  'themePanel.invalidConfigWarning':
      'La configuración del tema necesita actualizarse. Haz clic en Aplicar tema para corregirla; tu contenido permanece seguro.',
  'themeImport.dialogTitle': 'Importar tema',
  'themeImport.dialogSubtitle':
      'Importa un tema de Asan Studio desde GitHub o un archivo .zip local.',
  'themeImport.tabGitHub': 'Repositorio de GitHub',
  'themeImport.tabZip': 'Archivo .zip local',
  'themeImport.privateGitHubHint':
      'Los repositorios públicos no necesitan iniciar sesión: escribe owner/repo abajo para importar. Inicia sesión solo para explorar tus propios repositorios, incluidos los privados.',
  'themeImport.signInUnavailableHint':
      'El inicio de sesión en GitHub no está disponible en esta compilación. Los repositorios públicos se pueden importar escribiendo owner/repo abajo, sin iniciar sesión. Para repositorios privados, inicia sesión desde una compilación configurada, añade un token de GitHub en Ajustes o usa la pestaña ZIP.',
  'themeImport.privateRepoAccessError':
      'No se pudo acceder a ese repositorio. Puede ser privado o el nombre owner/repo puede ser incorrecto. Inicia sesión, añade un token de GitHub en Ajustes o comprueba el nombre y vuelve a intentarlo.',
  'themeImport.refreshRepos': 'Actualizar',
  'themeImport.filterRepos': 'Filtrar repositorios...',
  'themeImport.privateBadge': 'Privado',
  'themeImport.repoLabel':
      'Repositorio de GitHub (propietario/repositorio o URL)',
  'themeImport.branchLabel': 'Rama (opcional)',
  'themeImport.subdirLabel': 'Subdirectorio (opcional)',
  'themeImport.subdirHint': 'p. ej. themes/mi-tema',
  'themeImport.zipContractHint':
      'Elige un archivo .zip que contenga theme.json (studioContractVersion: "1"), la configuración de Hugo y layouts/.',
  'themeImport.pickZipBtn': 'Elegir archivo .zip e importar',
  'themeImport.applyImmediately': 'Activar el tema importado de inmediato',
  'themeImport.importing':
      'Validando el contrato del tema y compilando con Hugo...',
  'themeImport.importGitHubBtn': 'Importar desde GitHub',
  'themeImport.importedLog': 'Tema personalizado importado "{name}"',
  'themeImport.importedMessage':
      '¡Tema personalizado "{name}" importado y verificado!',
  'themeImport.starterDemoTitle':
      '¿Cargar también el contenido de demostración de AsanStarter?',
  'themeImport.starterDemoDesc':
      'Este es el tema oficial de AsanStarter. Puedes importar solo el tema o cargar también su contenido de demostración (portada principal, páginas, proyectos de ejemplo e imágenes), exactamente como en el sitio de demostración público. Cargar el contenido de demostración reemplaza el contenido actual de tu sitio.',
  'themeImport.repositoryContentOptIn': 'Importar también el contenido del repositorio (reemplazar el sitio actual)',
  'themeImport.repositoryContentTitle':
      '¿Importar el sitio completo del repositorio?',
  'themeImport.repositoryContentDesc': 'El contenido y las imágenes validados de la versión seleccionada reemplazarán páginas, colecciones y ajustes. Se conservarán los medios locales y se rechazarán conflictos.',
  'themeImport.themeOnlyBtn': 'Importar solo el tema',
  'themeImport.withDemoBtn': 'Importar tema + contenido de demo',

  // Preview & Hugo Diagnostics
  'preview.title': 'Vista previa del sitio',
  'preview.hugoError': 'Error de vista previa de Hugo: {error}',
  'preview.subtitle':
      'Compila e inspecciona tu sitio web estático sin conexión con el motor Hugo WASM integrado.',
  'preview.rebuildButton': 'Reconstruir vista previa',
  'preview.downloadZipButton': 'Exportar ZIP estático',
  'preview.openFullscreen': 'Abrir a pantalla completa',
  'preview.noBuildYet':
      'Aún no hay una compilación de vista previa. Haz clic en Reconstruir vista previa para compilar tu sitio.',
  'preview.buildSummary': '{files} archivos, {routes} rutas HTML',
  'preview.offlineReady':
      'Compilación Hugo sin conexión lista ({count} archivos).',
  'preview.zipReady': 'El archivo ZIP del sitio estático está listo.',
  'preview.engineUnavailable':
      'Motor Hugo integrado no disponible: la vista previa, la exportación ZIP y la publicación necesitan el motor Hugo integrado, que falta o no se pudo cargar en esta compilación. Reinstala la aplicación; para compilaciones locales de desarrollo, compila el motor con tool/build_hugo_engine.sh.',
  'preview.engineFailed':
      'Error en la compilación con el motor Hugo integrado: {error}',
  'preview.usingHugo': 'Motor Hugo integrado activo',

  // Publish Screen & Fallback Hosting
  'publish.title': 'Compilar y publicar',
  'publish.subtitle':
      'Publica tu sitio en línea o descárgalo como archivo ZIP.',
  'publish.staticExportTitle': 'Compilación estática sin conexión y ZIP',
  'publish.buildNow': 'Compilar salida estática',
  'publish.downloadZip': 'Descargar ZIP estático',
  'publish.providersTitle': 'Destinos de alojamiento',
  'publish.providerCloudflare': 'Cloudflare Pages',
  'publish.providerGitHub': 'GitHub Pages',
  'publish.providerArvan': 'Almacenamiento de objetos ArvanCloud',
  'publish.providerFtp': 'Servidor FTP / FTPS',
  'publish.connected': 'Conectado',
  'publish.notConnected': 'No configurado',
  'publish.connectToken': 'Conectar con token API',
  'publish.tokenLabel': 'Token API',
  'publish.disconnect': 'Desconectar',
  'publish.publishProduction': 'Publicar producción',
  'publish.publishPreview': 'Publicar vista previa',
  'publish.githubRepoLabel': 'Nombre del repositorio (opcional)',
  'publish.githubBranchLabel': 'Rama',
  'publish.publishGitHub': 'Publicar en GitHub Pages',
  'publish.ghPagesRequirementsTitle': 'Requisitos de GitHub Pages',
  'publish.ghPagesRootSite':
      'Sitio raíz: un repositorio llamado <owner>.github.io se publica en https://<owner>.github.io/.',
  'publish.ghPagesProjectSite':
      'Sitio de proyecto: el repositorio {repo} se publica desde la rama {branch} en https://<owner>.github.io/<repo>/.',
  'publish.ghPagesEnableHint':
      'GitHub Pages debe estar activado en el repositorio. Asan Studio lo activa automáticamente cuando tu cuenta de GitHub tiene permiso.',
  'publish.arvanAccessKey': 'Clave de acceso',
  'publish.arvanSecretKey': 'Clave secreta',
  'publish.arvanBucket': 'Nombre del bucket',
  'publish.arvanRegion': 'Región',
  'publish.arvanEndpoint': 'URL del endpoint',
  'publish.connectArvan': 'Verificar y conectar ArvanCloud',
  'publish.publishArvan': 'Publicar en ArvanCloud',
  'publish.ftpHost': 'Host FTP',
  'publish.ftpPort': 'Puerto',
  'publish.ftpUser': 'Nombre de usuario',
  'publish.ftpPass': 'Contraseña',
  'publish.ftpPath': 'Directorio remoto',
  'publish.ftpTls': 'Usar FTPS (TLS)',
  'publish.connectFtp': 'Guardar y probar FTP',
  'publish.publishFtp': 'Subir vía FTP',
  'publish.openLiveUrl': 'Abrir sitio en directo',
  'publish.fallbackCardTitle': 'Publicación rápida',
  'publish.fallbackCardSubtitle':
      'Publica directamente con tu cuenta de Google, sin configuración.',
  'publish.fallbackCloudflareBtn':
      'Publicar en Cloudflare con tu cuenta de Google',
  'publish.fallbackGitHubBtn': 'Publicar en GitHub con tu cuenta de Google',
  'publish.fallbackSignedInAs': 'Sesión iniciada como: {email}',
  'publish.fallbackSignInFirst': 'Inicia sesión con Google para publicar',
  'publish.fallbackNotConfigured':
      'La publicación automática en servidor aún no está configurada aquí. Aun así, puedes descargar el archivo ZIP estático cuando quieras.',

  // AI Features (1-6)
  'ai.badge': 'Gemini AI',
  'ai.fieldButtonTooltip': 'Asistente de IA para contenido e imagen',
  'ai.chatTitle': 'Asistente de IA de contenido e imagen',
  'ai.chatSubtitle':
      'Pide a Gemini que escriba, mejore, traduzca o genere una ilustración para "{field}".',
  'ai.modeText': 'Escribir y refinar texto',
  'ai.modeImage': 'Generar ilustración',
  'ai.promptHint':
      'Pide a la IA que redacte, reescriba, acorte o describa una imagen...',
  'ai.send': 'Enviar',
  'ai.thinking': 'Pensando...',
  'ai.generatingImage': 'Generando ilustración...',
  'ai.applyText': 'Aplicar al campo',
  'ai.insertImage': 'Subir e insertar imagen',
  'ai.emptyChatHint':
      'Prueba: "Escribe una bio cálida de 2 párrafos" o cambia a Generar ilustración para crear una imagen directamente en este campo.',
  'ai.imageStyleLabel': 'Estilo visual',
  'ai.imageStyleEditorial': 'Ilustración editorial',
  'ai.imageStyleMinimalist': 'Arquitectura minimalista',
  'ai.imageStyleBotanical': 'Ilustración botánica de arte',
  'ai.imageStyleGeometric': 'Póster geométrico moderno',
  'ai.imagePromptLabel': 'Describe la imagen a generar',
  'ai.imagePromptHint':
      'p. ej. Jarrón minimalista de cerámica cálida sobre mesa de lino, luz editorial',
  'ai.generateImageBtn': 'Generar ilustración',
  'ai.imagePreviewReady':
      'Vista previa de la ilustración lista: haz clic abajo para guardar e insertar.',
  'ai.themeDialogTitle': 'Crear nuevo tema con IA',
  'ai.themeDialogSubtitle':
      'Describe el estilo visual, los colores, la tipografía y el ambiente. Gemini generará un paquete de tema Hugo con el contrato de tema v1 de Asan Studio.',
  'ai.themePromptHint':
      'p. ej. Portfolio arquitectónico minimalista en blanco hueso cálido, tinta carbón, acento terracota, títulos serif',
  'ai.themeGenerating': 'Diseñando y validando el paquete del tema Hugo...',
  'ai.themeSuccess': '¡Nuevo tema de IA "{name}" creado y aplicado!',
  'ai.themeBackupTitle': 'Tema creado: guarda el código y los datos en GitHub',
  'ai.themeBackupDesc':
      'Tu tema personalizado "{name}" está listo. Respalda los archivos de código del tema y los datos de tu sitio en GitHub para preservar tu diseño y contenido de forma segura.',
  'ai.themeBackupToGitHub': 'Respaldar tema y datos en GitHub',
  'ai.themeBackupConnecting':
      'Respaldando el código del tema y los datos del sitio en GitHub...',
  'ai.themeBackupSuccess':
      'Código del tema y datos del sitio respaldados en GitHub ({repo}).',
  'ai.themeConnectGitHubPrompt':
      'Introduce tu nombre de usuario de GitHub para respaldar automáticamente el código de tu tema personalizado y los datos de tu sitio.',
  'ai.themeConnectAndBackup': 'Conectar GitHub y respaldar',
  'ai.themeDownloadSourceZip': 'Descargar código del tema (.zip)',
  'ai.themeSourceZipReady': 'ZIP del código del tema descargado.',
  'ai.themeBackupDone': 'Listo',
  'ai.pageDialogTitle': 'Crear página con IA',
  'ai.pageDialogSubtitle':
      'Describe el tema y las secciones de la página. Gemini creará una página ContentV2 completa con bloques.',
  'ai.pagePromptHint':
      'p. ej. Una página «Acerca de y proceso del estudio» con una introducción, una historia visual y un enlace a nuestra colección de portfolio',
  'ai.pageGenerateImages':
      'Generar también ilustraciones de IA para las secciones de imagen',
  'ai.pageGenerating': 'Creando la estructura y los bloques de la página...',
  'ai.pageSuccess': '¡Página "{title}" creada!',
  'ai.collectionDialogTitle': 'Crear o importar colecciones con IA',
  'ai.collectionModeCreate': 'Describir colección(es) nueva(s)',
  'ai.collectionModeImport': 'Importar datos sin procesar (JSON / CSV / Texto)',
  'ai.collectionPromptHint':
      'p. ej. Crea una colección Exposiciones con 4 muestras recientes y una colección Artículos de prensa con 3 reseñas',
  'ai.collectionImportHint':
      'Pega aquí JSON, CSV, una lista Markdown o notas sin estructura...',
  'ai.collectionGenerateImages':
      'Generar ilustraciones de portada para los elementos',
  'ai.collectionGenerating': 'Estructurando colecciones y elementos...',
  'ai.collectionSuccess':
      'Se añadieron {collections} colección(es) y {items} elemento(s).',
  'ai.helpGlobalTooltip': 'Guía y ayuda de la IA',
  'ai.helpGlobalTitle': 'Guía de Asan Studio y asistente de IA',
  'ai.helpGlobalDescription':
      'Lee la guía completa paso a paso abajo o pregunta a la IA cualquier cosa sobre crear páginas, colecciones y temas, obtener la vista previa sin conexión o publicar.',
  'help.completeGuideTitle': 'Guía completa de Asan Studio',
  'ai.helpAskTitle': 'Preguntar al asistente de IA',
  'ai.helpAskHint': 'Haz una pregunta sobre Asan Studio...',

  // Validators & Messages
  'val.siteNameRequired': 'Introduce el nombre de un sitio.',
  'val.emailInvalid': 'La dirección de correo no es válida.',
  'val.tooManyEntries':
      'El total de páginas y elementos de colección supera el límite (500).',
  'val.duplicateId': 'ID duplicado encontrado.',
  'val.duplicatePath': 'La ruta ({path}) ya la usa {owner}.',
  'val.pageTitleRequired': 'Introduce un título para la página.',
  'val.pageSlugInvalid':
      'El slug de la URL de la página no es válido o está reservado.',
  'val.collectionNameRequired': 'Introduce el nombre de una colección.',
  'val.collectionSlugInvalid':
      'El slug de la URL de la colección no es válido o está reservado.',
  'val.contentMasonryUnsupported':
      'El diseño masonry no es compatible con colecciones de contenido.',
  'val.galleryListUnsupported':
      'Para galerías de imágenes, elige el diseño en cuadrícula o masonry.',
  'val.itemCollectionLangMismatch':
      'El idioma del elemento ({itemLanguage}) no coincide con el de su colección ({collectionLanguage}).',
  'val.collectionMissing': 'No se encontró la colección de este elemento.',
  'val.itemSlugInvalid':
      'El slug del elemento solo puede contener letras minúsculas en inglés, dígitos y guiones.',
  'val.itemTitleRequired': 'Introduce un título para este elemento.',
  'val.galleryImageRequired':
      'Añade al menos una imagen antes de publicar un elemento de galería.',
  'val.coverInvalid': 'La ruta de la imagen de portada no es válida.',
  'val.linkInvalid':
      'El enlace debe ser una ruta relativa o una URL http/https/mailto/tel.',
  'val.defaultLangInvalid':
      'Etiqueta de idioma de contenido predeterminado no válida: {tag}.',
  'val.contentLangInvalid': 'Etiqueta de idioma de contenido no válida: {tag}.',
  'val.duplicateContentLang': 'Etiquetas de idioma de contenido duplicadas.',
  'val.defaultLangNotEnabled':
      'El idioma de contenido predeterminado {language} no está en los idiomas activados.',
  'val.recordLangInvalid': 'Etiqueta de idioma no válida: {tag}.',
  'val.recordLangNotEnabled':
      'El idioma {language} no es un idioma de contenido activado.',
  'val.duplicateVariant':
      'Variante duplicada para el grupo de traducción {group} en el idioma {language}.',
  'val.slugCollidesLangPrefix':
      'El slug {slug} entra en conflicto con un prefijo de idioma de contenido.',
  'settings.contentLangsTitle': 'Idiomas de contenido',
  'settings.contentLangsSubtitle':
      'Elige el idioma predeterminado y los idiomas que este sitio puede contener. El contenido existente conserva sus direcciones actuales.',
  'settings.defaultContentLang': 'Idioma de contenido predeterminado',
  'settings.enabledContentLangs': 'Idiomas de contenido activados',
  'settings.contentLangDisableBlockedDefault':
      'El idioma de contenido predeterminado debe permanecer activado.',
  'settings.contentLangDisableBlockedRecords':
      'No se puede desactivar {language}: {count} registro(s) de contenido aún usan este idioma. Elimina esos registros primero.',
  'settings.contentLangsHint':
      'Aquí solo se pueden seleccionar idiomas del registro de la app (v1). Las etiquetas de idioma personalizadas aún no son compatibles.',
  'contentLang.editingLabel': 'Idioma de edición',
  'contentLang.missingBadge': 'Falta traducción: {language}',
  'contentLang.createTranslation': 'Crear traducción',
  'migration.reviewButton': 'Revisar traducciones antiguas ({count})',
  'migration.reviewHint':
      'El contenido importado antes de las etiquetas de idioma puede contener copias traducidas sin vincular (como páginas en persa en /about-fa/). Revise los pares propuestos para vincularlos correctamente.',
  'migration.dialogTitle': 'Vincular traducciones antiguas',
  'migration.dialogDesc':
      'Cada par siguiente parece dos copias del mismo contenido en idiomas distintos, importadas antes de que se registraran los idiomas. Al vincularlas, la copia con sufijo recibe su idioma y se une a la otra copia. Los registros vinculados pasan a direcciones con prefijo de idioma (por ejemplo, /about-fa/ se convierte en /fa/about/); las direcciones antiguas con sufijo dejarán de funcionar y no se crearán redirecciones para ellas.',
  'migration.ambiguousBadge': 'Necesita revisión',
  'migration.ambiguousHint':
      'Esta vinculación no es segura. Márcala solo si estás seguro de que estos registros son traducciones entre sí.',
  'migration.applyButton': 'Vincular seleccionados ({count})',
  'migration.applyFailed': 'No se cambió nada. {error}',
  'migration.appliedSuccess':
      'Se vincularon {count} par(es) de traducción antigua.',
  'migration.collectionLangMismatch':
      'Un elemento vinculado no tiene una colección en su idioma. Vincula también el par de colección correspondiente e inténtalo de nuevo.',
  'migration.logApplied': 'Traducciones antiguas vinculadas ({count})',
  'msg.savedLocal': 'Cambios guardados en este dispositivo.',
  'msg.noExampleDataInRepo':
      'No se encontraron datos de ejemplo en el repositorio seleccionado.',
  'msg.saveFailed': 'Error al guardar en el dispositivo ({error}).',
  'msg.discarded': 'Cambios sin guardar descartados.',
  'msg.contentNotLoaded': 'El contenido no está cargado.',
  'msg.changesSavedLog': 'Cambios guardados',
  'msg.saveBeforeZip': 'Guardado antes de exportar el ZIP',
  'msg.saveBeforePublish': 'Guardado antes de publicar',
  'msg.offlineOutputLog': 'Salida estática compilada en el dispositivo',
  'msg.exportZipLog': 'ZIP estático del sitio descargado',
  'msg.backupDownloadLog': 'Archivo de copia de seguridad descargado',
  'msg.backupRestoreLog': 'Archivo de copia de seguridad restaurado',
  'msg.cfConnectedToken': 'Cuenta de Cloudflare conectada con token API.',
  'msg.cfDisconnected': 'Cuenta de Cloudflare desconectada.',
  'msg.cfProjectCreated':
      'Proyecto "{name}" creado y seleccionado en Cloudflare Pages.',
  'msg.cfPublishedVerified': 'Sitio publicado y verificado correctamente.',
  'msg.cfPublishedUploaded': 'Archivos del sitio subidos.',
  'msg.ghConnected': 'Cuenta de GitHub conectada correctamente.',
  'msg.ghDisconnected': 'Cuenta de GitHub desconectada.',
  'msg.ghPublished': 'Sitio publicado en GitHub Pages correctamente.',
  'msg.arvanConnected':
      'Almacenamiento de objetos ArvanCloud verificado y conectado.',
  'msg.arvanDisconnected': 'ArvanCloud desconectado.',
  'msg.arvanPublished': 'Sitio publicado en ArvanCloud correctamente.',
  'msg.ftpConnected': 'Conexión FTP verificada y guardada.',
  'msg.ftpDisconnected': 'Credenciales FTP eliminadas.',
  'msg.ftpPublished': 'Sitio subido vía FTP correctamente.',

  // Extended Screen UI Strings
  'app.menuTooltip': 'Menú',
  'app.lightModeTooltip': 'Modo claro',
  'app.darkModeTooltip': 'Modo oscuro',
  'app.themeModeAuto': 'Sistema',
  'app.themeModeLight': 'Claro',
  'app.themeModeDark': 'Oscuro',
  'app.show': 'Mostrar',
  'app.hide': 'Ocultar',
  'app.all': 'Todo',
  'setup.defaultSiteName': 'Mi estudio',
  'setup.searchTheme': 'Buscar temas',
  'setup.loadingThemes': 'Cargando temas de Hugo…',
  'setup.themePreviewSemantic': 'Vista previa de {name}',
  'nav.studioLoading': 'Cargando el estudio…',
  'nav.backToOverviewTooltip': 'Volver al resumen',
  'nav.saveTooltip': 'Guardar cambios (Ctrl+S)',
  'nav.discardTooltip': 'Descartar cambios sin guardar',
  'nav.backTooltip': 'Volver atrás',
  'nav.addPageTooltip': 'Añadir página nueva',
  'nav.backToPagesTooltip': 'Volver a la lista de páginas',
  'nav.deletePageTooltip': 'Eliminar página',
  'nav.addBlockTooltip': 'Añadir bloque de contenido',
  'nav.addCollectionTooltip': 'Añadir colección nueva',
  'nav.backToCollectionsTooltip': 'Volver a las colecciones',
  'nav.cancelCollectionTooltip': 'Cancelar la creación de la colección',
  'nav.saveCollectionTooltip': 'Guardar y crear la colección',
  'nav.editCollectionTooltip': 'Editar ajustes y etiquetas de la colección',
  'nav.addItemTooltip': 'Añadir elemento nuevo',
  'nav.backToItemsTooltip': 'Volver a los elementos de la colección',
  'nav.deleteCollectionTooltip': 'Eliminar colección',
  'nav.deleteItemTooltip': 'Eliminar elemento',
  'nav.rebuildTooltip': 'Reconstruir salida local',
  'nav.rebuildLabel': 'Reconstruir',
  'overview.welcomeTitle': 'Bienvenido a Asan Studio ({name})',
  'overview.pagesCardSubtitle': 'Páginas personalizables basadas en bloques',
  'overview.collectionsCardSubtitle': '{count} elementos registrados',
  'overview.mediaCardSubtitle': '{mb} MB almacenados',
  'overview.kpiWords': 'Total de palabras',
  'overview.kpiPublished': 'Elementos publicados',
  'overview.kpiDrafts': 'Borradores',
  'overview.kpiAvgWords': 'Palabras medias / elemento',
  'overview.eventsBadge': '{count} eventos',
  'pages.countSubtitle': '{count} páginas en la estructura del sitio',
  'pages.emptyTitle': 'Aún no se han creado páginas',
  'pages.slugHelpTitle': 'Guía del slug de la URL',
  'pages.slugHelpDesc':
      'Usa letras minúsculas en inglés, números y guiones para formar la URL de la página (p. ej. about-us).',
  'pageEditor.editFallbackTitle': 'Editar página',
  'pageEditor.notFoundDesc':
      'Es posible que esta página se haya eliminado o movido.',
  'pageEditor.detailsSubtitle':
      'Título y estado de publicación; expande abajo para ver el slug de la URL y los ajustes SEO',
  'pageEditor.draftHint':
      'Cuando está desactivado, esta página permanece como borrador.',
  'pageEditor.urlSeoHeader': 'Ajustes de URL y SEO',
  'pageEditor.metaDescHelpTitle': 'Meta descripción',
  'pageEditor.metaDescHelpDesc':
      'Resumen breve para buscadores y vistas previas de enlaces; se genera automáticamente si se deja en blanco.',
  'pageEditor.addBlockBtn': 'Añadir bloque',
  'pageEditor.emptyBlocksTitle': 'Esta página aún no tiene bloques',
  'pageEditor.emptyBlocksDesc':
      'Usa Añadir bloque arriba o la barra inferior para agregar tu primera sección.',
  'pageEditor.galleryLayout': 'Diseño de la galería',
  'pageEditor.altText': 'Texto alternativo',
  'pageEditor.imageCaption': 'Leyenda de la imagen',
  'pageEditor.changeImage': 'Cambiar imagen',
  'pageEditor.displayTargetLabel':
      'Mostrar toda la colección o un elemento concreto',
  'pageEditor.displayAllItems': 'Mostrar la lista de elementos de la colección',
  'collections.countSubtitle': '{count} colecciones definidas en el sitio',
  'collections.emptyTitle': 'Aún no se han creado colecciones',
  'collections.createSubtitle':
      'Elige el tipo de colección y cómo se presentan los elementos en tu sitio.',
  'collections.detailsTitle': 'Detalles de la colección',
  'collections.slugAutoHelp':
      'Si se deja en blanco, el slug de la URL se genera automáticamente desde el nombre de la colección.',
  'collections.kindHelpTitle': 'Guía del tipo de colección',
  'collections.kindHelpDesc':
      'Las colecciones de contenido encajan con artículos, trabajos y notas con texto enriquecido e imágenes de portada. Las colecciones de galería están optimizadas para cuadrículas de fotos o diseños masonry.',
  'collections.notFoundDesc':
      'Es posible que esta colección se haya eliminado.',
  'collections.emptyItemsTitle': 'Aún no hay elementos en "{name}"',
  'collections.emptyItemsDesc':
      'Crea tu primer elemento en esta colección y añade su contenido.',
  'collections.settingsPageTitle': 'Ajustes de {name}',
  'collections.settingsPageSubtitle':
      '/{route}/  ·  Estructura, diseño y etiquetas',
  'collections.basicSettingsTitle': 'Ajustes básicos y de visualización',
  'collections.pageSizeLabel': 'Elementos por página',
  'collections.excerptSourceLabel': 'Campo de origen del resumen automático',
  'collections.excerptNoAuto': 'Sin origen automático',
  'collections.tagsSubtitle':
      'Se usan para etiquetar y filtrar elementos de esta colección.',
  'collections.noTagsYet': 'Aún no hay etiquetas definidas.',
  'collections.tagSuggestions': 'Sugerencias de otras colecciones:',
  'collections.fieldsSubtitle':
      'Campos que se rellenan para cada elemento de esta colección.',
  'collections.fieldsHelpDesc':
      'Los campos de texto (plano o enriquecido), enlace, etiqueta y galería definen la estructura del editor de elementos de esta colección.',
  'collections.noFieldsYet': 'Aún no hay campos personalizados definidos.',
  'collections.deleteField': 'Eliminar campo',
  'collections.textFormatLabel': 'Formato de texto',
  'collections.textFormatPlain': 'Plano',
  'collections.textFormatRich': 'Enriquecido',
  'itemEditor.notFoundDesc':
      'Es posible que este elemento o su colección se hayan eliminado.',
  'itemEditor.generalDetails': 'Detalles generales ({name})',
  'itemEditor.imageTitleOptional': 'Título de la imagen (opcional)',
  'itemEditor.coverAndExcerpt': 'Imagen de portada y resumen',
  'itemEditor.chooseFromGallery': 'Elegir de la galería',
  'itemEditor.chooseCoverDialogTitle': 'Elegir imagen de portada de la galería',
  'itemEditor.addGalleryImagesFirst':
      'Primero añade imágenes a la galería de este elemento.',
  'itemEditor.autoExcerptFallback':
      'El resumen se genera automáticamente desde el texto principal.',
  'itemEditor.defineTagsBtn': 'Definir etiquetas',
  'settings.readFileFailed': 'No se pudo leer el archivo seleccionado.',
  'settings.appearanceTitle':
      'Apariencia de la aplicación (Modo claro / oscuro)',
  'settings.appearanceSubtitle':
      'Cambia el tema del panel de administración sin afectar tu sitio web exportado.',
  'settings.appearanceFooter':
      'La preferencia de apariencia se guarda localmente en este dispositivo.',
  'settings.langCodeHelpTitle': 'Guía de códigos de idioma',
  'settings.langCodeHelpDesc':
      'Código estándar de idioma HTML de dos letras (p. ej. en para inglés, fa para persa) añadido a tu sitio web exportado.',
  'preview.subtitleWithTheme':
      'Salida Hugo en directo ({theme}); inspecciona páginas y rutas sin conexión.',
  'preview.viewportDesktop': 'Vista de escritorio',
  'preview.viewportTablet': 'Vista de tableta (768px)',
  'preview.viewportMobile': 'Vista móvil (390px)',
  'preview.buildingHugo': 'Compilando la vista previa real de Hugo…',
  'preview.buildButton': 'Compilar vista previa Hugo',
  'publish.cfSubtitle':
      'Despliegue estático incremental directo en Cloudflare Pages',
  'publish.activeAccount': 'Cuenta activa: {name} ({mode})',
  'publish.cfAccountLabel': 'Cuenta de Cloudflare',
  'publish.cfProjectLabel': 'Nombre del proyecto de Cloudflare Pages',
  'publish.cfProjectHint': 'mi-sitio (letras minúsculas, dígitos, guiones)',
  'publish.cfTokenGuideTitle':
      'Guía del token API de Cloudflare (independiente del dominio)',
  'publish.cfTokenStep1':
      '1. En la página de tokens API, haz clic en "Create Token" y luego en "Create Custom Token".',
  'publish.cfTokenStep2':
      '2. Añade dos permisos: Account -> Cloudflare Pages -> Edit y Account -> Account Settings -> Read.',
  'publish.cfTokenStep3':
      '3. Copia el token generado y pégalo en el campo de arriba.',
  'publish.cfCreateTokenLink': 'Crear token en Cloudflare',
  'publish.cfLiveUrlLabel': 'URL en directo del sitio en Cloudflare Pages',
  'publish.cfPendingTitle': 'Proyecto listo para crear: {name}',
  'publish.cfPendingDesc':
      'En la primera publicación, se crea el proyecto de Cloudflare y su URL en directo aparece aquí mismo.',
  'publish.cfTokenRequired': 'Introduce tu token API de Cloudflare.',
  'publish.cfTokenHint': 'Token API de Cloudflare',
  'publish.advancedOptions': 'Opciones avanzadas',
  'publish.hideOptions': 'Ocultar opciones',
  'publish.ghSubtitle':
      'Introduce tu nombre de usuario de GitHub para publicar tu sitio en GitHub Pages',
  'publish.ghConnectedAccount': 'Cuenta conectada: {name}',
  'publish.ghUsernameLabel': 'Nombre de usuario de GitHub',
  'publish.ghUsernameHint': 'p. ej. tu-usuario',
  'publish.ghUsernameRequired': 'Introduce tu nombre de usuario de GitHub.',
  'publish.ghConnectBtn': 'Conectar GitHub',
  'publish.ghLiveUrlLabel': 'URL en directo del sitio en GitHub Pages',
  'publish.ghPendingTitle':
      'Repositorio listo para crear: {target} (rama: {branch})',
  'publish.ghPendingDesc':
      'En la primera publicación, el repositorio y GitHub Pages se crean automáticamente y la URL en directo aparece aquí.',
  'publish.arvanSubtitle':
      'Subida estática incremental a ArvanCloud Object Storage con alojamiento web estático',
  'publish.arvanConnectedKey': 'Clave conectada: {key}',
  'publish.arvanKeysRequired':
      'Se requieren la clave de acceso y la clave secreta de ArvanCloud.',
  'publish.arvanGuideTitle': 'Guía de claves de ArvanCloud',
  'publish.arvanStep1': '1. Abre el panel de ArvanCloud Object Storage.',
  'publish.arvanStep2':
      '2. Crea una clave de acceso y una clave secreta en Claves de acceso e introdúcelas arriba.',
  'publish.arvanPanelLink': 'Abrir el panel de ArvanCloud',
  'publish.arvanCustomRegion': 'URL de endpoint personalizada',
  'publish.arvanLiveUrlLabel': 'URL en directo del sitio en ArvanCloud',
  'publish.arvanPendingTitle': 'Bucket listo para crear: {bucket} ({endpoint})',
  'publish.arvanPendingDesc':
      'En la primera publicación, el bucket y el alojamiento web estático se configuran automáticamente.',
  'publish.ftpSubtitle':
      'Sincronización incremental directa con alojamiento compartido o servidores privados',
  'publish.ftpConfiguredServer': 'Servidor activo: {host}:{port} ({path})',
  'publish.ftpConfiguredBadge': 'Configurado',
  'publish.ftpRequired':
      'Se requieren el host FTP, el nombre de usuario y la contraseña.',
  'publish.ftpPassUpdate': 'Contraseña FTP (introdúcela para cambiarla)',
  'publish.ftpPublicUrlLabel': 'URL pública del sitio (opcional)',
  'publish.ftpLiveUrlLabel': 'URL en directo del sitio por FTP',
  'publish.resultDestination': 'Destino: {name}',
  'publish.resultTitle': 'Resultado de la publicación',
  'publish.resultDefaultMsg': 'Sitio publicado correctamente.',
  'publish.backupAfterPublishTitle': 'Copia privada en GitHub',
  'publish.backupAfterPublishSuccess':
      'Instantánea del proyecto respaldada en {repo} tras publicar.',
  'publish.backupAfterPublishUnchanged':
      'La instantánea del proyecto no ha cambiado desde la última copia correcta; no se escribió ningún archivo adicional.',
  'publish.backupAfterPublishFailed':
      'El sitio se publicó, pero la copia privada en GitHub no se completó. Corrige el problema abajo y reintenta solo la copia: el sitio no se volverá a publicar.',
  'publish.backupRetryBtn': 'Reintentar solo la copia',
  'publish.statTotal': 'Total de archivos: {count}',
  'publish.statUploaded': 'Subidos: {count}',
  'publish.statUnchanged': 'Sin cambios: {count}',
  'publish.statDeleted': 'Eliminados: {count}',
  'publish.ghSignInBtn': 'Iniciar sesión con GitHub',
  'publish.ghModeOAuth': 'Inicio rápido (OAuth)',
  'publish.ghModeToken': 'Token de acceso',
  'publish.ghModeUsername': 'Nombre de usuario público',
  'publish.ghTokenLabel': 'Token de acceso personal de GitHub',
  'publish.ghTokenHint': 'github_pat_... o ghp_...',
  'publish.ghTokenRequired': 'Introduce tu token de acceso personal de GitHub.',
  'publish.ghSelectRepoTitle': 'Seleccionar repositorio',
  'publish.ghSearchReposHint': 'Buscar en tus repositorios...',
  'publish.ghNoReposMatch': 'No se encontraron repositorios coincidentes.',
  'publish.ghPublicBadge': 'Público',
  'publish.ghNewRepoBtn': 'Nuevo repositorio',
  'publish.ghCreateRepoTitle': 'Crear repositorio de GitHub',
  'publish.ghCreateRepoNameLabel': 'Nombre del repositorio',
  'publish.ghCreateRepoPrivateLabel': 'Repositorio privado',
  'publish.ghCreateRepoSubmit': 'Crear y seleccionar',
  'publish.ghOAuthNotConfiguredHint':
      'Para activar el inicio en 1 clic con GitHub en este servidor, define GITHUB_OAUTH_CLIENT_ID y GITHUB_OAUTH_CLIENT_SECRET con esta URL de callback de autorización:',
  'publish.ghPublicUsernameReadOnlyNote':
      'Conectado solo con nombre de usuario público: puedes explorar repositorios públicos. Inicia sesión con GitHub o usa un token de acceso para acceder a repositorios privados y publicar directamente.',

  // AI Workflow Chat Intros & Actions
  'ai.themeWorkflowIntro':
      'Describe el estilo visual, los colores, la tipografía y el ambiente de diseño de tu tema. Refinaré la especificación contigo antes de compilar.',
  'ai.buildThemeAction': 'Compilar y aplicar tema',
  'ai.pageWorkflowIntro':
      'Cuéntame el propósito de esta página y qué secciones necesita. Planificaré el diseño y los bloques contigo.',
  'ai.buildPageAction': 'Crear página ahora',
  'ai.collectionWorkflowIntro':
      'Describe las colecciones que quieres (p. ej. Proyectos, Artículos, Galería) o pega JSON/CSV/notas sin procesar al usar el modo Importar.',
  'ai.buildCollectionAction': 'Crear colecciones',

  // AI-Studio-Style GitHub Connection & Push/Update/Pull Sync
  'github.syncSectionTitle': 'Código y datos: sincronización con GitHub',
  'github.syncSectionSubtitle':
      'Envía el código de tu tema y los datos de tu sitio a GitHub, confirma actualizaciones o descarga cambios remotos cuando quieras.',
  'github.syncBranchLabel': 'Rama de sincronización del código',
  'github.commitMsgLabel': 'Mensaje de commit (opcional)',
  'github.commitMsgHint':
      'Actualización del código del tema y los datos del sitio vía Asan Studio',
  'github.pushUpdateBtn': 'Enviar / actualizar a GitHub',
  'github.pullBtn': 'Descargar desde GitHub',
  'github.checkSyncBtn': 'Comprobar estado de sincronización',
  'github.statusUpToDate':
      'Sincronizado con GitHub ({count} archivos sin cambios)',
  'github.statusChangesReady':
      '{count} cambio(s) local(es) listo(s) para enviar',
  'github.statusNewRepo':
      'El repositorio "{repo}" se creará en el primer envío',
  'github.statusNewBranch':
      'La rama "{branch}" se inicializará en el primer envío',
  'github.lastCommitInfo': 'Último commit en {branch}: {msg}',
  'github.createPrivateRepoOnPush':
      'Crear como repositorio privado si es nuevo',
  'github.pullConfirmTitle': '¿Descargar cambios desde GitHub?',
  'github.pullConfirmDesc':
      'Esto obtiene el código del tema y el contenido del sitio más recientes desde {repo} ({branch}) y actualiza tu estudio local.',
  'github.pullConfirmAction': 'Descargar y aplicar',
  'github.pullSuccess':
      'Código del tema y datos del sitio más recientes descargados desde {repo} ({branch}).',
  'github.pullEmptyError':
      'No se encontraron un tema de Asan Studio ni datos de copia en la rama de GitHub seleccionada.',
  'github.createTokenLink': 'Crear token de GitHub (ámbitos predefinidos)',
  'github.copyCallbackUrl': 'Copiar URL de callback',
  'github.callbackCopied': 'URL de callback copiada.',
  'github.openRepoLink': 'Abrir en GitHub',
  'github.syncPushPullHint':
      'Inicia sesión con GitHub o conecta un token de acceso para enviar actualizaciones, descargar cambios y publicar repositorios privados o públicos.',
  'github.includesBothHint':
      'Incluye el tema activo ({theme}) + páginas, colecciones y medios.',
  'github.tabPush': 'Enviar / actualizar',
  'github.tabPull': 'Descargar cambios',
  'github.panelTitle': 'Sincronización con GitHub',
  'github.signInHeading': 'Iniciar sesión en GitHub',
  'github.signInBody':
      'Iniciar sesión en GitHub te da almacenamiento organizado para tus temas y datos del sitio, sincronización fluida y publicación en un clic en GitHub Pages.',
  'github.signInContinueBtn': 'Iniciar sesión en GitHub para continuar',
  'github.grantAccessBtn': 'Dar acceso a los repositorios',
  'github.manageAccessBtn': 'Gestionar el acceso a los repositorios',
  'github.accountLabel': 'Cuenta de GitHub',
  'github.switchAccount': 'Cambiar cuenta',
  'github.repositoriesLabel': 'Repositorio',
  'github.backupDestinationHint':
      'Elige un repositorio para las copias de seguridad. La copia requiere un repositorio privado donde tu cuenta tenga permiso de escritura.',
  'github.backupViaSettingsBtn': 'Configurar copia privada en Ajustes',
  'github.newRepoNameLabel': 'Nombre del nuevo repositorio',
  'github.createRepoBtn': 'Crear repositorio',
  'github.syncHeading': 'Sincronizar con GitHub',
  'github.bidirectionalNote':
      'Los cambios de Asan Studio se sincronizarán con GitHub y viceversa.',
  'github.manualOAuthTitle': 'Completar inicio de sesión en GitHub',
  'github.manualOAuthDesc':
      'Si aprobaste el acceso a GitHub en tu navegador pero no volviste automáticamente, pega el enlace de callback abajo:',
  'github.manualOAuthLabel': 'Enlace de callback de GitHub',
  'github.manualOAuthBtn': 'Completar inicio de sesión',
  'github.repositoryDnsError': 'No se pudo resolver la dirección de GitHub. Revisa el DNS o la VPN y vuelve a intentarlo.',
  'github.repositoryNetworkError': 'No se pudo conectar con GitHub. Revisa la conexión o la VPN y vuelve a intentarlo.',
  'github.repositoryTimeoutError': 'La solicitud a GitHub agotó el tiempo de espera. Revisa la conexión e inténtalo de nuevo.',
  'github.repositoryRateLimitError': 'Se alcanzó el límite de solicitudes de GitHub. Espera antes de volver a intentarlo.',
  'github.repositoryHttpError': 'GitHub devolvió el error HTTP {status}. Inténtalo más tarde.',
  'github.repositoryInvalidResponse': 'GitHub devolvió una respuesta inesperada. Revisa el repositorio y vuelve a intentarlo.',
  'github.signInNetworkError': 'No se pudo conectar con GitHub. Revisa tu conexión a Internet o VPN y vuelve a iniciar sesión.',
  'github.deviceTitle': 'Conectar GitHub',
  'github.deviceInstructions':
      'Abre GitHub e introduce este código único para autorizar Asan Studio:',
  'github.copyDeviceCode': 'Copiar código',
  'github.deviceCodeCopied': 'Código de verificación de GitHub copiado.',
  'github.openVerificationPage': 'Abrir GitHub',
  'github.deviceLaunchFailed':
      'No se pudo abrir GitHub. Copia el código y abre la página de verificación manualmente.',
  'github.repoCreatedMsg': 'Repositorio "{repo}" creado y seleccionado.',
  'githubSource.createTitle': 'Crear fuente nueva',
  'githubSource.selectedSummary':
      'Seleccionado: {repo} · rama predeterminada {branch}',
  'githubSource.empty':
      'Todavía no se encontraron repositorios para esta cuenta.',
  'githubSource.noPrivateRepos':
      'No se encontró ningún repositorio privado con permiso de escritura. Crea uno abajo.',
  'githubSource.createFailed': 'No se pudo crear el repositorio.',
  'githubSource.themeSourceBadge': 'Origen del tema',
  'githubSource.backupEmpty':
      'No se encontraron repositorios para esta cuenta. Crea un repositorio privado abajo para hacer copia de seguridad de tu sitio.',
  'githubSource.backupRepoUnusable':
      '"{repo}" no se puede usar para la copia de seguridad. Elige un repositorio privado donde tengas permiso de escritura o crea uno abajo.',
  'githubSource.repoScopeWarning':
      'La aplicación OAuth de GitHub no recibió el permiso repo. Es posible que falten repositorios privados. Vuelve a conectar la cuenta y autoriza el acceso.',
  'githubSource.ssoWarning':
      'GitHub informa de restricciones de SSO de la organización. Autoriza el acceso mediante SSO para ver sus repositorios.',
  'githubSource.appPendingOrgApprovalWarning':
      'Si tu organización requiere aprobación, pide a un propietario que apruebe la instalación de Asan Studio en GitHub. Luego vuelve y actualiza la lista.',
  'githubSource.appNotInstalledWarning':
      'La aplicación de GitHub de Asan Studio no está instalada en esta cuenta. Instálala, concede acceso a los repositorios y actualiza la lista. Los tokens de GitHub App no usan el permiso OAuth repo.',
  'githubSource.appInstallationUnverifiedWarning':
      'GitHub no pudo verificar la instalación. Comprueba que la aplicación esté instalada en esta cuenta y tenga permisos de lectura de Metadata y escritura de Contents.',
  'githubSource.appRepositoryAccessWarning':
      'La aplicación de GitHub no puede ver ningún repositorio privado con acceso de escritura. Revisa los repositorios seleccionados para la instalación y autoriza la lectura de Metadata y la escritura de Contents.',
};
