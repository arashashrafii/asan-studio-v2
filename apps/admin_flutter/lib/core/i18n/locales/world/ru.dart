// Russian (ru) translations for Asan Studio dashboard.
// Based on en.dart (717 keys) plus 3 account.google* keys used by
// account_signin_dialog.dart. Terminology follows the earlier partial
// map in world_locales.dart.
const Map<String, String> ruStrings = {
  // App & Branding
  'app.title': 'Asan Studio',
  'app.adminTitle': 'Asan Studio · Панель администратора',
  'app.offlineEngine': 'Офлайн-CMS и движок Hugo',
  'app.loading': 'Загрузка...',
  'app.saveChanges': 'Сохранить изменения',
  'app.saving': 'Сохранение...',
  'app.discard': 'Отменить',
  'app.cancel': 'Отмена',
  'app.confirm': 'Подтвердить',
  'app.delete': 'Удалить',
  'app.edit': 'Редактировать',
  'app.create': 'Создать',
  'app.add': 'Добавить',
  'app.close': 'Закрыть',
  'app.apply': 'Применить',
  'app.retry': 'Повторить',
  'app.back': 'Назад',
  'app.yes': 'Да',
  'app.no': 'Нет',
  'app.published': 'Опубликовано',
  'app.draft': 'Черновик',
  'app.defaultTag': 'Теги',
  'app.defaultCategory': 'Общее',
  'list.showMore': 'Показать ещё 10',

  // Language Selector
  'lang.selectLabel': 'Язык',
  'lang.tooltip': 'Сменить язык интерфейса',
  'lang.settingsTitle': 'Язык интерфейса',
  'lang.settingsSubtitle':
      'Смените язык интерфейса администрирования на всех экранах. По умолчанию — английский.',
  'lang.changedTo': 'Язык изменён на {name}.',

  // Account / Google Username Session & Connections
  'account.signIn': 'Войти',
  'account.signedInAs': 'Выполнен вход как {email}',
  'account.dialogTitle': 'Сеанс аккаунта Google',
  'account.dialogSubtitle':
      'Введите адрес электронной почты Google, чтобы подключить аккаунт для публикации в один клик. Функции ИИ используют ваш сохранённый ключ Gemini API.',
  'account.aiKeyContinueBtn': 'Продолжить с сохранённым ключом',
  'account.aiKeyOnlyTitle': 'Использовать ИИ со своим ключом API',
  'account.aiKeyOnlyPrompt':
      'Сохраните собственный ключ API Gemini, чтобы использовать функции ИИ. Он хранится только на этом устройстве — вход через Google не требуется.',
  'account.emailLabel': 'Электронная почта Google / Имя пользователя',
  'account.emailHint': 'name@gmail.com',
  'account.emailInvalid':
      'Введите действительный адрес электронной почты Google.',
  'account.signOut': 'Выйти',
  'account.saveAccount': 'Продолжить с Google',
  'account.requiredForPublish':
      'Сначала войдите со своим адресом электронной почты Google, чтобы опубликовать.',
  'account.backupNowBtn': 'Сделать резервную копию темы и данных на GitHub',
  'account.connectedAs': 'Подключено ({name})',
  'account.notConnectedYet': 'Ещё не подключено',
  // Keys missing from en.dart (derived from account_signin_dialog.dart)
  'account.googleSignInFailed':
      'Не удалось войти через Google. Попробуйте ещё раз.',
  'account.googleSigningIn': 'Вход через Google...',
  'account.switchGoogleAccount': 'Сменить аккаунт Google',

  // Setup Screen
  'setup.title': 'Настройка Asan Studio',
  'setup.heroTitle': 'Создайте свой сайт офлайн',
  'setup.heroSubtitle':
      'Выберите тему ниже, введите название сайта и начните создавать полностью офлайн.',
  'setup.signInGoogleBtn': 'Войти через Google',
  'setup.siteNameLabel': 'Название сайта',
  'setup.siteNameHint': 'например, Studio Asan',
  'setup.themeSectionTitle': 'Выберите тему сайта',
  'setup.themeSectionSubtitle':
      'Выберите тему, импортируйте с GitHub или из .zip, или создайте тему с помощью ИИ.',
  'setup.createEmpty': 'Пустой сайт',
  'setup.createSample': 'Демо-данные',
  'setup.startWithTheme': 'Начать с темы',
  'setup.siteInitActivity': 'Первоначальная настройка сайта',
  'setup.siteCreatedMessage':
      'Сайт инициализирован локально на этом устройстве.',
  'setup.bundledStarterSampleMessage':
      'GitHub недоступен. Ваш сайт был создан с включённым образцом AsanStarter.',
  'setup.starterSampleUnavailable':
      'Образец AsanStarter недоступен. Подключитесь к GitHub и попробуйте снова.',
  'setup.noThemesHint': 'Будет использована тема AsanStarter по умолчанию.',
  'setup.githubSourceTitle': 'Импорт темы из GitHub',
  'setup.githubSourceSubtitle':
      'Выберите один из своих репозиториев (приватный или публичный), чтобы импортировать его тему.',
  'setup.githubImportSelectedBtn': 'Импортировать выбранную тему',

  // Navigation & Breadcrumbs
  'nav.overview': 'Обзор',
  'nav.pages': 'Страницы',
  'nav.collections': 'Коллекции',
  'nav.preview': 'Предпросмотр',
  'nav.publish': 'Публикация',
  'nav.settings': 'Настройки',
  'nav.breadcrumbHome': 'Главная',
  'nav.breadcrumbEditPage': 'Редактировать страницу',
  'nav.breadcrumbNewCollection': 'Новая коллекция',
  'nav.breadcrumbCollection': 'Коллекция',
  'nav.breadcrumbCollectionSettings': 'Настройки и теги',
  'nav.breadcrumbEditItem': 'Редактировать элемент',
  'nav.darkModeTooltip': 'Переключить светлую / тёмную тему',
  'nav.previewTooltip': 'Открыть живой предпросмотр сайта',
  'nav.dirtyBadge': 'Несохранённые правки',
  'nav.savedBadge': 'Сохранено локально',

  // Overview Screen
  'overview.title': 'Обзор',
  'overview.subtitle':
      'Редактируйте страницы, управляйте коллекциями, просматривайте офлайн и публикуйте сайт.',
  'overview.kpiPages': 'Страницы',
  'overview.kpiCollections': 'Коллекции',
  'overview.kpiItems': 'Элементы',
  'overview.kpiMedia': 'Медиафайлы',
  'overview.quickActions': 'Быстрые действия',
  'overview.actionNewPage': 'Создать страницу',
  'overview.actionAiPage': 'Создать страницу с ИИ',
  'overview.actionNewCollection': 'Создать коллекцию',
  'overview.actionAiTheme': 'Создать тему с ИИ',
  'overview.actionPreview': 'Живой предпросмотр',
  'overview.actionPublish': 'Сборка и публикация',
  'overview.activityChartTitle': 'Активность редактирования за 7 дней',
  'overview.recentActivityTitle': 'Последняя активность',
  'overview.noActivity': 'Последняя активность ещё не зафиксирована.',
  'overview.backupSectionTitle': 'Офлайн-резервная копия и восстановление',
  'overview.downloadBackup': 'Скачать полную резервную копию (.zip)',
  'overview.restoreBackup': 'Восстановить резервную копию (.zip / .json)',
  'overview.backupReady': 'Полная резервная копия (.zip) подготовлена.',
  'overview.backupRestored': 'Резервная копия успешно восстановлена.',
  'overview.backupInvalid': 'Неверный формат файла резервной копии.',

  // Search
  'search.placeholder': 'Поиск страниц, коллекций или элементов...',
  'search.noResults': 'Совпадающих результатов не найдено.',
  'search.typePage': 'Страница',
  'search.typeCollection': 'Коллекция',
  'search.typeItem': 'Элемент',

  // Pages & Page Editor
  'pages.title': 'Страницы',
  'pages.subtitle':
      'Создавайте и организуйте статические страницы и разделы главной страницы.',
  'pages.newPage': 'Новая страница',
  'pages.aiCreatePage': 'Создать страницу с ИИ',
  'pages.empty':
      'Страниц ещё нет. Создайте вручную или сгенерируйте с помощью ИИ.',
  'pages.blocksCount': 'Блоков: {count}',
  'pages.deleteTitle': 'Удалить страницу',
  'pages.deleteConfirm':
      'Удалить страницу «{title}»? Это действие можно отменить до сохранения.',
  'pages.createDialogTitle': 'Создать новую страницу',
  'pages.titleLabel': 'Заголовок страницы',
  'pages.slugLabel': 'URL-slug',
  'pages.activityCreate': 'Страница «{title}» создана',
  'pages.activityDelete': 'Страница «{title}» удалена',
  'pages.notFound': 'Страница не найдена.',
  'pageEditor.pageDetails': 'Сведения о странице',
  'pageEditor.seoDescription': 'SEO-описание',
  'pageEditor.seoAutoHint':
      'Создаётся автоматически из содержания, если не введён текст вручную.',
  'pageEditor.seoManual': 'Ручное SEO-описание',
  'pageEditor.seoAuto': 'Автоматическое SEO-описание',
  'pageEditor.publishSwitch': 'Опубликовать страницу на живом сайте',
  'pageEditor.blocksTitle': 'Блоки содержимого страницы',
  'pageEditor.addRichText': 'Добавить форматированный текст',
  'pageEditor.addImage': 'Добавить изображение',
  'pageEditor.addGallery': 'Добавить галерею',
  'pageEditor.addCollectionView': 'Добавить представление коллекции',
  'pageEditor.blockRichText': 'Блок форматированного текста',
  'pageEditor.blockImage': 'Блок изображения',
  'pageEditor.blockGallery': 'Блок галереи',
  'pageEditor.blockCollectionView': 'Блок представления коллекции',
  'pageEditor.chooseImage': 'Выбрать изображение',
  'pageEditor.align': 'Выравнивание',
  'pageEditor.size': 'Размер',
  'pageEditor.alignStart': 'По началу',
  'pageEditor.alignCenter': 'По центру',
  'pageEditor.alignEnd': 'По концу',
  'pageEditor.sizeSmall': 'Маленький',
  'pageEditor.sizeMedium': 'Средний',
  'pageEditor.sizeLarge': 'Большой',
  'pageEditor.viewStyle': 'Макет',
  'pageEditor.sortOrder': 'Порядок сортировки',
  'pageEditor.limitCount': 'Макс. элементов',
  'pageEditor.sortManual': 'Вручную',
  'pageEditor.sortNewest': 'Сначала новые',
  'pageEditor.sortTitle': 'Заголовок',
  'pageEditor.selectCollection': 'Выбрать коллекцию',
  'pageEditor.moveUp': 'Переместить вверх',
  'pageEditor.moveDown': 'Переместить вниз',
  'pageEditor.removeBlock': 'Убрать блок',

  // Collections & Items
  'collections.title': 'Коллекции',
  'collections.subtitle':
      'Организуйте статьи, портфолио, выставки и фотогалереи.',
  'collections.newCollection': 'Новая коллекция',
  'collections.aiCreateOrImport': 'Создать / импортировать с ИИ',
  'collections.empty':
      'Коллекций ещё нет. Создайте или импортируйте коллекции, чтобы начать.',
  'collections.itemsCount': 'Элементов: {count}',
  'collections.kindContent': 'Контент / Статьи',
  'collections.kindGallery': 'Фотогалерея',
  'collections.openItems': 'Управление элементами',
  'collections.openSettings': 'Настройки',
  'collections.createTitle': 'Создать коллекцию',
  'collections.nameLabel': 'Название коллекции',
  'collections.slugLabel': 'Slug коллекции',
  'collections.kindLabel': 'Тип коллекции',
  'collections.layoutLabel': 'Макет списка',
  'collections.loadingLabel': 'Режим постраничной навигации',
  'collections.layoutGrid': 'Сетка',
  'collections.layoutList': 'Список',
  'collections.layoutMasonry': 'Masonry',
  'collections.loadingShowMore': 'Кнопка «Показать ещё»',
  'collections.loadingPagination': 'Номера страниц',
  'collections.activityCreate': 'Коллекция «{name}» создана',
  'collections.activityDelete': 'Коллекция «{name}» удалена',
  'collections.notFound': 'Коллекция не найдена.',
  'collections.deleteTitle': 'Удалить коллекцию',
  'collections.deleteConfirm': 'Удалить коллекцию «{name}»?',
  'collections.itemsTitle': 'Элементы',
  'collections.addItem': 'Добавить элемент',
  'collections.noItems': 'В этой коллекции элементов ещё нет.',
  'collections.settingsTitle': 'Настройки коллекции и теги',
  'collections.tagsTitle': 'Теги',
  'collections.addTagHint': 'Название нового тега',
  'collections.addTagButton': 'Добавить тег',
  'collections.fieldsTitle': 'Пользовательские поля',
  'collections.addFieldButton': 'Добавить поле',
  'collections.fieldLabel': 'Метка поля',
  'collections.fieldType': 'Тип поля',
  'collections.fieldTextPlain': 'Обычный текст',
  'collections.fieldTextRich': 'Форматированный текст',
  'collections.fieldGallery': 'Галерея',
  'collections.fieldLink': 'Ссылка',
  'collections.deleteCollectionBtn': 'Удалить коллекцию',
  'collections.activityAddItem': 'Элемент добавлен в «{name}»',
  'collections.activityDeleteItem': 'Элемент «{name}» удалён',
  'itemEditor.title': 'Редактировать элемент',
  'itemEditor.notFound': 'Элемент не найден.',
  'itemEditor.itemTitleLabel': 'Заголовок',
  'itemEditor.itemSlugLabel': 'URL-slug',
  'itemEditor.publishItem': 'Опубликовать этот элемент',
  'itemEditor.coverImage': 'Обложка',
  'itemEditor.setCoverImage': 'Загрузить обложку',
  'itemEditor.removeCoverImage': 'Убрать обложку',
  'itemEditor.excerptLabel': 'Аннотация / Краткое описание',
  'itemEditor.excerptAuto': 'Автоматическая аннотация из основного текста',
  'itemEditor.excerptManual': 'Ручная аннотация',
  'itemEditor.deleteItem': 'Удалить элемент',
  'itemEditor.deleteConfirm': 'Удалить элемент «{name}»?',
  'itemEditor.noTagsAvailable': 'В этой коллекции теги не настроены.',
  'itemEditor.linkLabel': 'Метка ссылки',
  'itemEditor.linkHref': 'URL ссылки',

  // Rich Document & Media Editors
  'richEditor.paragraph': 'Абзац',
  'richEditor.heading2': 'Заголовок 2',
  'richEditor.heading3': 'Заголовок 3',
  'richEditor.heading4': 'Заголовок 4',
  'richEditor.addParagraph': 'Абзац',
  'richEditor.addHeading': 'Заголовок',
  'richEditor.addGallery': 'Галерея',
  'richEditor.insertImage': 'Вставить изображение',
  'richEditor.aiAssist': 'ИИ-текст и изображения',
  'richEditor.bold': 'Жирный',
  'richEditor.italic': 'Курсив',
  'richEditor.small': 'Маленький',
  'richEditor.normal': 'Обычный',
  'richEditor.large': 'Большой',
  'richEditor.placeholder': 'Пишите здесь...',
  'mediaGallery.addImage': 'Добавить изображение',
  'mediaGallery.aiImage': 'Сгенерировать изображение с ИИ',
  'mediaGallery.empty': 'Изображения ещё не добавлены.',
  'mediaGallery.altLabel': 'Альтернативный текст / Подпись',
  'mediaGallery.placementInline': 'В строке',
  'mediaGallery.placementWrapStart': 'Обтекание в начале',
  'mediaGallery.placementWrapEnd': 'Обтекание в конце',
  'mediaGallery.placementBlockStart': 'Блок в начале',
  'mediaGallery.placementBlockCenter': 'Блок по центру',
  'mediaGallery.placementBlockEnd': 'Блок в конце',
  'mediaGallery.remove': 'Убрать изображение',

  // Settings & Theme Panel
  'settings.title': 'Настройки',
  'settings.subtitle':
      'Управляйте названием сайта, темой, языком и резервными копиями.',
  'settings.siteInfoTitle': 'Информация о сайте',
  'settings.siteName': 'Название сайта',
  'settings.siteTagline': 'Слоган / Подзаголовок',
  'settings.siteEmail': 'Контактный адрес электронной почты',
  'settings.sitePhone': 'Номер телефона',
  'settings.siteContentLang': 'Язык генерируемого сайта',
  'settings.siteContentDir': 'Направление генерируемого сайта',
  'settings.dirLtr': 'Слева направо (LTR)',
  'settings.dirRtl': 'Справа налево (RTL)',
  'settings.themeSectionTitle': 'Тема и оформление сайта',
  'settings.backupSectionTitle': 'Резервная копия и переносимость данных',
  'settings.geminiKeyTitle': 'Ключ API Gemini',
  'settings.geminiKeySubtitle':
      'Используйте собственный ключ API Gemini для генерации тем и контента с помощью ИИ. Он хранится только на этом устройстве.',
  'settings.geminiKeyLabel': 'Ключ API Gemini',
  'settings.geminiKeyHint': 'AIza...',
  'settings.geminiKeySaved': 'Персональный ключ сохранён на этом устройстве.',
  'settings.geminiKeySaveBtn': 'Сохранить ключ',
  'settings.geminiKeyClearBtn': 'Удалить ключ',
  'settings.geminiKeySavedMsg': 'Ключ API Gemini сохранён на этом устройстве.',
  'settings.geminiKeyClearedMsg': 'Ключ API Gemini удалён с этого устройства.',
  'settings.geminiKeyGuide':
      'Для функций ИИ нужен ваш собственный ключ Gemini API. Ключа ещё нет? Создайте его в Google AI Studio, скопируйте, вставьте сюда и сохраните.',
  'settings.geminiKeyCreateBtn': 'Создать ключ в Google AI Studio',
  'settings.openSetupTitle': 'Экран первоначальной настройки',
  'settings.openSetupSubtitle':
      'Вернуться к экрану первоначальной настройки, чтобы выбрать или сгенерировать тему и начать новый сайт',
  'settings.openSetupBtn': 'Открыть экран настройки',
  'settings.deleteDataTitle': 'Удалить и сбросить данные сайта',
  'settings.deleteDataSubtitle':
      'Стереть всё текущее содержание, статьи и настройки, чтобы сбросить сайт',
  'settings.deleteDataBtn': 'Удалить данные сайта',
  'settings.deleteDataConfirmTitle': 'Подтверждение удаления данных',
  'settings.deleteDataConfirmDesc':
      'Это действие необратимо. Всё содержание сайта будет стёрто. Введите «delete data» ниже для подтверждения:',
  'settings.deleteDataConfirmAction': 'Удалить данные навсегда',
  'settings.deleteDataSuccess': 'Данные сайта успешно удалены и сброшены.',
  'settings.deleteDataCacheFailed':
      'Данные сайта удалены, но очистка кэша браузера не удалась. Перезагрузите и попробуйте снова.',
  'settings.importThemeSampleTitle': 'Импортировать примерные данные темы',
  'settings.importThemeSampleSubtitle':
      'Загрузить примеры страниц, статей и образцового содержания, включённого в текущую активную тему',
  'settings.importThemeSampleBtn': 'Импортировать примерные данные темы',
  'settings.importThemeSampleConfirmTitle':
      'Импортировать примерное содержание темы?',
  'settings.importThemeSampleConfirmDesc':
      'Будут загружены примерные данные активной темы ({theme}). Все несохранённые правки будут заменены демонстрационным набором темы. Продолжить?',
  'settings.importThemeSampleSuccess':
      'Примерные данные темы успешно загружены.',
  'settings.importThemeSampleFailed':
      'Для этой темы примерные данные не найдены.',
  'settings.importFromRepoLabel': 'Репозиторий на GitHub',
  'settings.importFromRepoHint': 'например, arashashrafii/asan-starter-theme',
  'settings.importSourceActiveTheme': 'Репозиторий активной темы',
  'settings.importSourceCustomRepo':
      'Пользовательский / импортированный репозиторий GitHub',
  'settings.importLangLabel': 'Язык примерного содержания',
  'settings.importLangEn': 'Английский (по умолчанию)',
  'settings.importLangFa': 'Персидский (فارسی)',
  'themePanel.title': 'Темы',
  'themePanel.subtitle': 'Смените тему или создайте новую с помощью ИИ.',
  'themePanel.activeBadge': 'Активна',
  'themePanel.installedBadge': 'Установлена',
  'themePanel.availableBadge': 'Доступна',
  'themePanel.applyButton': 'Применить тему',
  'themePanel.installButton': 'Установить и применить',
  'themePanel.refreshCatalog': 'Обновить каталог',
  'themePanel.createWithAi': 'Создать тему с ИИ',
  'themePanel.importCustom': 'Импортировать тему (ZIP / GitHub)',
  'themePanel.switchedLog': 'Тема сайта изменена на {name}',
  'themePanel.appliedSuccess': 'Тема «{name}» теперь активна.',
  'themePanel.installFirstError':
      'Сначала установите тему, а затем активируйте её.',
  'themePanel.installedReady':
      'Тема «{name}» проверена и установлена. Нажмите «Применить тему», чтобы активировать её.',
  'themePanel.catalogDetected': 'Обнаружено тем: {count} ({names}).',
  'themePanel.invalidConfigWarning':
      'Конфигурацию темы нужно обновить. Нажмите «Применить тему», чтобы исправить; ваше содержание останется в безопасности.',
  'themeImport.dialogTitle': 'Импорт темы',
  'themeImport.dialogSubtitle':
      'Импортируйте тему Asan Studio с GitHub или из локального файла .zip.',
  'themeImport.tabGitHub': 'Репозиторий на GitHub',
  'themeImport.tabZip': 'Локальный файл .zip',
  'themeImport.privateGitHubHint':
      'Публичным репозиториям вход не требуется — введите ниже owner/repo для импорта. Входите только для просмотра собственных репозиториев, включая приватные.',
  'themeImport.signInUnavailableHint':
      'Вход в GitHub недоступен в этой сборке. Публичные репозитории можно импортировать, введя ниже owner/repo, — без входа. Для приватных репозиториев войдите из настроенной сборки, добавьте токен GitHub в настройках или используйте вкладку ZIP.',
  'themeImport.privateRepoAccessError':
      'Не удалось получить доступ к этому репозиторию. Он может быть приватным, либо имя owner/repo указано неверно. Войдите, добавьте токен GitHub в настройках или проверьте имя и попробуйте снова.',
  'themeImport.refreshRepos': 'Обновить',
  'themeImport.filterRepos': 'Фильтровать репозитории...',
  'themeImport.privateBadge': 'Приватный',
  'themeImport.repoLabel': 'Репозиторий на GitHub (owner/repo или URL)',
  'themeImport.branchLabel': 'Ветка (необязательно)',
  'themeImport.subdirLabel': 'Подкаталог (необязательно)',
  'themeImport.subdirHint': 'например, themes/my-theme',
  'themeImport.zipContractHint':
      'Выберите архив .zip, содержащий theme.json (studioContractVersion: «1»), конфигурацию Hugo и layouts/.',
  'themeImport.pickZipBtn': 'Выбрать архив .zip и импортировать',
  'themeImport.applyImmediately': 'Сразу активировать импортированную тему',
  'themeImport.importing': 'Проверка контракта темы и компиляция с Hugo...',
  'themeImport.importGitHubBtn': 'Импортировать с GitHub',
  'themeImport.importedLog': 'Импортирована пользовательская тема «{name}»',
  'themeImport.importedMessage':
      'Пользовательская тема «{name}» импортирована и проверена!',
  'themeImport.starterDemoTitle': 'Также загрузить демо-контент AsanStarter?',
  'themeImport.starterDemoDesc':
      'Это официальная тема AsanStarter. Вы можете импортировать только тему или также загрузить её демо-контент (главный экран, страницы, примеры проектов и изображения) — точно как на публичном демо-сайте. Загрузка демо-контента заменит текущее содержимое вашего сайта.',
  'themeImport.repositoryContentOptIn':
      'Импортировать также содержимое репозитория (заменить текущий сайт)',
  'themeImport.repositoryContentTitle': 'Импортировать весь сайт репозитория?',
  'themeImport.repositoryContentDesc': 'Проверенные данные и изображения выбранной версии заменят страницы, коллекции и настройки. Локальные медиа сохраняются; конфликты отклоняются.',
  'themeImport.themeOnlyBtn': 'Импортировать только тему',
  'themeImport.withDemoBtn': 'Импортировать тему + демо-контент',

  // Preview & Hugo Diagnostics
  'preview.title': 'Предпросмотр сайта',
  'preview.hugoError': 'Ошибка предпросмотра Hugo: {error}',
  'preview.subtitle':
      'Собирайте и проверяйте свой статический сайт офлайн со встроенным движком Hugo WASM.',
  'preview.rebuildButton': 'Пересобрать предпросмотр',
  'preview.downloadZipButton': 'Экспортировать статический ZIP',
  'preview.openFullscreen': 'Открыть на весь экран',
  'preview.noBuildYet':
      'Предпросмотр ещё не собран. Нажмите «Пересобрать предпросмотр», чтобы скомпилировать сайт.',
  'preview.buildSummary': 'Файлов: {files}, HTML-маршрутов: {routes}',
  'preview.offlineReady': 'Офлайн-сборка Hugo готова ({count} файлов).',
  'preview.zipReady': 'Статический ZIP-архив сайта готов.',
  'preview.engineUnavailable':
      'Встроенный движок Hugo недоступен: для предпросмотра, экспорта ZIP и публикации требуется встроенный движок Hugo, который отсутствует в этой сборке или не удалось загрузить. Переустановите приложение; для локальных сборок для разработки соберите движок с помощью tool/build_hugo_engine.sh.',
  'preview.engineFailed': 'Ошибка сборки встроенным Hugo: {error}',
  'preview.usingHugo': 'Активен встроенный движок Hugo',

  // Publish Screen & Fallback Hosting
  'publish.title': 'Сборка и публикация',
  'publish.subtitle': 'Опубликуйте сайт онлайн или скачайте его как ZIP-файл.',
  'publish.staticExportTitle': 'Офлайн-статическая сборка и ZIP',
  'publish.buildNow': 'Собрать статический вывод',
  'publish.downloadZip': 'Скачать статический ZIP',
  'publish.providersTitle': 'Направления хостинга',
  'publish.providerCloudflare': 'Cloudflare Pages',
  'publish.providerGitHub': 'GitHub Pages',
  'publish.providerArvan': 'ArvanCloud Object Storage',
  'publish.providerFtp': 'Сервер FTP / FTPS',
  'publish.connected': 'Подключено',
  'publish.notConnected': 'Не настроено',
  'publish.connectToken': 'Подключить по API-токену',
  'publish.tokenLabel': 'Токен API',
  'publish.disconnect': 'Отключить',
  'publish.publishProduction': 'Опубликовать в продакшн',
  'publish.publishPreview': 'Опубликовать предпросмотр',
  'publish.githubRepoLabel': 'Название репозитория (необязательно)',
  'publish.githubBranchLabel': 'Ветка',
  'publish.publishGitHub': 'Опубликовать на GitHub Pages',
  'publish.ghPagesRequirementsTitle': 'Требования GitHub Pages',
  'publish.ghPagesRootSite':
      'Корневой сайт: репозиторий с именем <owner>.github.io публикуется по адресу https://<owner>.github.io/.',
  'publish.ghPagesProjectSite':
      'Сайт проекта: репозиторий {repo} публикуется из ветки {branch} по адресу https://<owner>.github.io/<repo>/.',
  'publish.ghPagesEnableHint':
      'GitHub Pages должен быть включён для репозитория. Asan Studio включает его автоматически, если ваша учётная запись GitHub имеет на это право.',
  'publish.arvanAccessKey': 'Ключ доступа',
  'publish.arvanSecretKey': 'Секретный ключ',
  'publish.arvanBucket': 'Название бакета',
  'publish.arvanRegion': 'Регион',
  'publish.arvanEndpoint': 'URL конечной точки',
  'publish.connectArvan': 'Проверить и подключить ArvanCloud',
  'publish.publishArvan': 'Опубликовать на ArvanCloud',
  'publish.ftpHost': 'Хост FTP',
  'publish.ftpPort': 'Порт',
  'publish.ftpUser': 'Имя пользователя',
  'publish.ftpPass': 'Пароль',
  'publish.ftpPath': 'Удалённый каталог',
  'publish.ftpTls': 'Использовать FTPS (TLS)',
  'publish.connectFtp': 'Сохранить и проверить FTP',
  'publish.publishFtp': 'Загрузить по FTP',
  'publish.openLiveUrl': 'Открыть живой сайт',
  'publish.fallbackCardTitle': 'Быстрая публикация',
  'publish.fallbackCardSubtitle':
      'Публикуйте напрямую со своим аккаунтом Google — настройка не требуется.',
  'publish.fallbackCloudflareBtn':
      'Опубликовать на Cloudflare через аккаунт Google',
  'publish.fallbackGitHubBtn': 'Опубликовать на GitHub через аккаунт Google',
  'publish.fallbackSignedInAs': 'Выполнен вход как: {email}',
  'publish.fallbackSignInFirst': 'Войдите через Google, чтобы опубликовать',
  'publish.fallbackNotConfigured':
      'Автоматическая серверная публикация здесь ещё не настроена. Вы по-прежнему можете в любой момент скачать статический ZIP-файл.',

  // AI Features (1-6)
  'ai.badge': 'Gemini AI',
  'ai.fieldButtonTooltip': 'ИИ-ассистент для контента и изображений',
  'ai.chatTitle': 'ИИ-ассистент по контенту и изображениям',
  'ai.chatSubtitle':
      'Попросите Gemini написать, улучшить, перевести или сгенерировать иллюстрацию для «{field}».',
  'ai.modeText': 'Писать и дорабатывать текст',
  'ai.modeImage': 'Сгенерировать иллюстрацию',
  'ai.promptHint':
      'Попросите ИИ набросать, переписать, сократить или описать изображение...',
  'ai.send': 'Отправить',
  'ai.thinking': 'Думаю...',
  'ai.generatingImage': 'Генерация иллюстрации...',
  'ai.applyText': 'Применить к полю',
  'ai.insertImage': 'Загрузить и вставить изображение',
  'ai.emptyChatHint':
      'Попробуйте: «Напишите тёплую биографию в 2 абзаца» или переключитесь на «Сгенерировать иллюстрацию», чтобы создать изображение прямо в этом поле.',
  'ai.imageStyleLabel': 'Визуальный стиль',
  'ai.imageStyleEditorial': 'Редакторская иллюстрация',
  'ai.imageStyleMinimalist': 'Минималистичная архитектура',
  'ai.imageStyleBotanical': 'Ботаническая графика',
  'ai.imageStyleGeometric': 'Современный геометрический плакат',
  'ai.imagePromptLabel': 'Опишите изображение для генерации',
  'ai.imagePromptHint':
      'например, Минималистичная тёплая керамическая ваза на льняном столе, редакционный солнечный свет',
  'ai.generateImageBtn': 'Сгенерировать иллюстрацию',
  'ai.imagePreviewReady':
      'Предпросмотр иллюстрации готов — нажмите ниже, чтобы сохранить и вставить.',
  'ai.themeDialogTitle': 'Создать новую тему с ИИ',
  'ai.themeDialogSubtitle':
      'Опишите визуальный стиль, цвета, типографику и настроение. Gemini сгенерирует пакет темы Hugo по Контракту темы Asan Studio v1.',
  'ai.themePromptHint':
      'например, Минималистичное архитектурное портфолио в тёплом костяном белом, угольно-чёрном, терракотовом акценте, с засечками в заголовках',
  'ai.themeGenerating': 'Проектирование и проверка пакета темы Hugo...',
  'ai.themeSuccess': 'Новая ИИ-тема «{name}» создана и применена!',
  'ai.themeBackupTitle': 'Тема создана — Сохраните исходник и данные на GitHub',
  'ai.themeBackupDesc':
      'Ваша пользовательская тема «{name}» готова. Сделайте резервную копию файлов исходника темы и данных сайта на GitHub, чтобы дизайн и содержание были в безопасности.',
  'ai.themeBackupToGitHub': 'Сохранить тему и данные на GitHub',
  'ai.themeBackupConnecting':
      'Резервное копирование исходника темы и данных сайта на GitHub...',
  'ai.themeBackupSuccess':
      'Исходник темы и данные сайта сохранены на GitHub ({repo}).',
  'ai.themeConnectGitHubPrompt':
      'Введите имя пользователя GitHub, чтобы автоматически сделать резервную копию исходника пользовательской темы и данных сайта.',
  'ai.themeConnectAndBackup': 'Подключить GitHub и сделать копию',
  'ai.themeDownloadSourceZip': 'Скачать исходник темы (.zip)',
  'ai.themeSourceZipReady': 'ZIP с исходником темы скачан.',
  'ai.themeBackupDone': 'Готово',
  'ai.pageDialogTitle': 'Создать страницу с ИИ',
  'ai.pageDialogSubtitle':
      'Опишите тему страницы и разделы. Gemini создаст полную страницу ContentV2 с блоками.',
  'ai.pagePromptHint':
      'например, Страница «О нас и процессе студии» с вводной частью, визуальной историей и ссылкой на нашу коллекцию портфолио',
  'ai.pageGenerateImages':
      'Также сгенерировать ИИ-иллюстрации для разделов с изображениями',
  'ai.pageGenerating': 'Создание структуры страницы и блоков...',
  'ai.pageSuccess': 'Страница «{title}» создана!',
  'ai.collectionDialogTitle': 'Создать или импортировать коллекции с ИИ',
  'ai.collectionModeCreate': 'Описать новую(ые) коллекцию(и)',
  'ai.collectionModeImport':
      'Импортировать необработанные данные (JSON / CSV / Текст)',
  'ai.collectionPromptHint':
      'например, Создать коллекцию «Выставки» с 4 недавними выставками и коллекцию «Статьи прессы» с 3 рецензиями',
  'ai.collectionImportHint':
      'Вставьте сюда JSON, CSV, список Markdown или неструктурированные заметки...',
  'ai.collectionGenerateImages': 'Сгенерировать обложки для элементов',
  'ai.collectionGenerating': 'Структурирование коллекций и элементов...',
  'ai.collectionSuccess':
      'Добавлено коллекций: {collections}, элементов: {items}.',
  'ai.helpGlobalTooltip': 'Руководство и ИИ-помощь',
  'ai.helpGlobalTitle': 'Руководство Asan Studio и ИИ-ассистент',
  'ai.helpGlobalDescription':
      'Прочитайте полное пошаговое руководство ниже или спросите ИИ о чём угодно: создании страниц, коллекций, тем, офлайн-предпросмотре или публикации.',
  'help.completeGuideTitle': 'Полное руководство Asan Studio',
  'ai.helpAskTitle': 'Спросить ИИ-ассистента',
  'ai.helpAskHint': 'Задайте вопрос об Asan Studio...',

  // Validators & Messages
  'val.siteNameRequired': 'Введите название сайта.',
  'val.emailInvalid': 'Адрес электронной почты недействителен.',
  'val.tooManyEntries':
      'Общее число страниц и элементов коллекций превышает лимит (500).',
  'val.duplicateId': 'Найден дублирующийся ID.',
  'val.duplicatePath': 'Путь ({path}) уже используется: {owner}.',
  'val.pageTitleRequired': 'Введите заголовок страницы.',
  'val.pageSlugInvalid': 'URL-slug страницы недействителен или зарезервирован.',
  'val.collectionNameRequired': 'Введите название коллекции.',
  'val.collectionSlugInvalid':
      'URL-slug коллекции недействителен или зарезервирован.',
  'val.contentMasonryUnsupported':
      'Макет Masonry не поддерживается для контентных коллекций.',
  'val.galleryListUnsupported':
      'Для фотогалерей выберите макет «Сетка» или Masonry.',
  'val.itemCollectionLangMismatch':
      'Язык элемента ({itemLanguage}) не совпадает с языком его коллекции ({collectionLanguage}).',
  'val.collectionMissing': 'Коллекция для этого элемента не найдена.',
  'val.itemSlugInvalid':
      'Slug элемента может содержать только строчные английские буквы, цифры и дефисы.',
  'val.itemTitleRequired': 'Введите заголовок этого элемента.',
  'val.galleryImageRequired':
      'Добавьте хотя бы одно изображение перед публикацией элемента галереи.',
  'val.coverInvalid': 'Недействительный путь к изображению обложки.',
  'val.linkInvalid':
      'Ссылка должна быть относительным путём или URL http/https/mailto/tel.',
  'val.defaultLangInvalid':
      'Недопустимый тег языка контента по умолчанию: {tag}.',
  'val.contentLangInvalid': 'Недопустимый тег языка контента: {tag}.',
  'val.duplicateContentLang': 'Дублирующиеся теги языков контента.',
  'val.defaultLangNotEnabled':
      'Язык контента по умолчанию {language} отсутствует в списке включённых языков.',
  'val.recordLangInvalid': 'Недопустимый тег языка: {tag}.',
  'val.recordLangNotEnabled':
      'Язык {language} не является включённым языком контента.',
  'val.duplicateVariant':
      'Дублирующий вариант для группы переводов {group} на языке {language}.',
  'val.slugCollidesLangPrefix':
      'Слаг {slug} конфликтует с префиксом языка контента.',
  'settings.contentLangsTitle': 'Языки контента',
  'settings.contentLangsSubtitle':
      'Выберите язык по умолчанию и языки, которые может содержать этот сайт. Существующий контент сохраняет свои текущие адреса.',
  'settings.defaultContentLang': 'Язык контента по умолчанию',
  'settings.enabledContentLangs': 'Включённые языки контента',
  'settings.contentLangDisableBlockedDefault':
      'Язык контента по умолчанию должен оставаться включённым.',
  'settings.contentLangDisableBlockedRecords':
      'Нельзя отключить {language}: {count} записей контента по-прежнему используют этот язык. Сначала удалите эти записи.',
  'settings.contentLangsHint':
      'Здесь можно выбрать только языки из реестра приложения (v1). Пользовательские теги языка пока не поддерживаются.',
  'contentLang.editingLabel': 'Язык редактирования',
  'contentLang.missingBadge': 'Нет перевода: {language}',
  'contentLang.createTranslation': 'Создать перевод',
  'migration.reviewButton': 'Проверить старые переводы ({count})',
  'migration.reviewHint':
      'Импортированный контент до языковых меток может содержать несвязанные переведённые копии (например, персидские страницы по адресу /about-fa/). Проверьте предложенные пары, чтобы связать их правильно.',
  'migration.dialogTitle': 'Связать старые переводы',
  'migration.dialogDesc':
      'Каждая пара ниже выглядит как две копии одного контента на разных языках, импортированные до отслеживания языков. Связывание помечает копию с суффиксом её языком и соединяет её с другой копией. Связанные записи переходят на адреса с языковым префиксом (например, /about-fa/ становится /fa/about/); старые адреса с суффиксом перестанут работать, и перенаправления для них создаваться не будут.',
  'migration.ambiguousBadge': 'Требует проверки',
  'migration.ambiguousHint':
      'Эта пара неочевидна. Отметьте её только если уверены, что эти записи являются переводами друг друга.',
  'migration.applyButton': 'Связать выбранное ({count})',
  'migration.applyFailed': 'Ничего не изменено. {error}',
  'migration.appliedSuccess': 'Связано старых переводных пар: {count}.',
  'migration.collectionLangMismatch':
      'У связанного элемента нет коллекции на его языке. Свяжите также соответствующую пару коллекций и попробуйте снова.',
  'migration.logApplied': 'Старые переводы связаны ({count})',
  'msg.savedLocal': 'Изменения сохранены на этом устройстве.',
  'msg.noExampleDataInRepo':
      'Примерные данные в выбранном репозитории не найдены.',
  'msg.saveFailed': 'Не удалось сохранить на устройстве ({error}).',
  'msg.discarded': 'Несохранённые правки отменены.',
  'msg.contentNotLoaded': 'Содержание не загружено.',
  'msg.changesSavedLog': 'Сохранённые изменения',
  'msg.saveBeforeZip': 'Сохранено перед экспортом ZIP',
  'msg.saveBeforePublish': 'Сохранено перед публикацией',
  'msg.offlineOutputLog': 'Статический вывод собран на устройстве',
  'msg.exportZipLog': 'Статический ZIP сайта скачан',
  'msg.backupDownloadLog': 'Файл резервной копии скачан',
  'msg.backupRestoreLog': 'Файл резервной копии восстановлен',
  'msg.cfConnectedToken': 'Аккаунт Cloudflare подключён по токену API.',
  'msg.cfDisconnected': 'Аккаунт Cloudflare отключён.',
  'msg.cfProjectCreated': 'Проект «{name}» создан и выбран в Cloudflare Pages.',
  'msg.cfPublishedVerified': 'Сайт успешно опубликован и проверен.',
  'msg.cfPublishedUploaded': 'Файлы сайта загружены.',
  'msg.ghConnected': 'Аккаунт GitHub успешно подключён.',
  'msg.ghDisconnected': 'Аккаунт GitHub отключён.',
  'msg.ghPublished': 'Сайт успешно опубликован на GitHub Pages.',
  'msg.arvanConnected': 'ArvanCloud Object Storage проверен и подключён.',
  'msg.arvanDisconnected': 'ArvanCloud отключён.',
  'msg.arvanPublished': 'Сайт успешно опубликован на ArvanCloud.',
  'msg.ftpConnected': 'Соединение FTP проверено и сохранено.',
  'msg.ftpDisconnected': 'Учётные данные FTP очищены.',
  'msg.ftpPublished': 'Сайт успешно загружен по FTP.',

  // Extended Screen UI Strings
  'app.menuTooltip': 'Меню',
  'app.lightModeTooltip': 'Светлый режим',
  'app.darkModeTooltip': 'Тёмный режим',
  'app.themeModeAuto': 'Система',
  'app.themeModeLight': 'Светлая',
  'app.themeModeDark': 'Тёмная',
  'app.show': 'Показать',
  'app.hide': 'Скрыть',
  'app.all': 'Всё',
  'setup.defaultSiteName': 'Моя студия',
  'setup.searchTheme': 'Поиск тем',
  'setup.loadingThemes': 'Загрузка тем Hugo…',
  'setup.themePreviewSemantic': 'Предпросмотр: {name}',
  'nav.studioLoading': 'Загрузка студии…',
  'nav.backToOverviewTooltip': 'Назад к обзору',
  'nav.saveTooltip': 'Сохранить изменения (Ctrl+S)',
  'nav.discardTooltip': 'Отменить несохранённые изменения',
  'nav.backTooltip': 'Назад',
  'nav.addPageTooltip': 'Добавить новую страницу',
  'nav.backToPagesTooltip': 'Назад к списку страниц',
  'nav.deletePageTooltip': 'Удалить страницу',
  'nav.addBlockTooltip': 'Добавить блок содержания',
  'nav.addCollectionTooltip': 'Добавить новую коллекцию',
  'nav.backToCollectionsTooltip': 'Назад к коллекциям',
  'nav.cancelCollectionTooltip': 'Отменить создание коллекции',
  'nav.saveCollectionTooltip': 'Сохранить и создать коллекцию',
  'nav.editCollectionTooltip': 'Редактировать настройки и теги коллекции',
  'nav.addItemTooltip': 'Добавить новый элемент',
  'nav.backToItemsTooltip': 'Назад к элементам коллекции',
  'nav.deleteCollectionTooltip': 'Удалить коллекцию',
  'nav.deleteItemTooltip': 'Удалить элемент',
  'nav.rebuildTooltip': 'Пересобрать локальный вывод',
  'nav.rebuildLabel': 'Пересобрать',
  'overview.welcomeTitle': 'Добро пожаловать в Asan Studio ({name})',
  'overview.pagesCardSubtitle': 'Настраиваемые страницы из блоков',
  'overview.collectionsCardSubtitle': 'Записано элементов: {count}',
  'overview.mediaCardSubtitle': 'Хранится: {mb} МБ',
  'overview.kpiWords': 'Всего слов',
  'overview.kpiPublished': 'Опубликованные элементы',
  'overview.kpiDrafts': 'Черновики',
  'overview.kpiAvgWords': 'Сред. слов / элемент',
  'overview.eventsBadge': 'Событий: {count}',
  'pages.countSubtitle': 'Страниц в структуре сайта: {count}',
  'pages.emptyTitle': 'Страницы ещё не созданы',
  'pages.slugHelpTitle': 'Руководство по URL-slug',
  'pages.slugHelpDesc':
      'Используйте строчные английские буквы, цифры и дефисы для формирования URL страницы (например, about-us).',
  'pageEditor.editFallbackTitle': 'Редактировать страницу',
  'pageEditor.notFoundDesc':
      'Возможно, эта страница была удалена или перемещена.',
  'pageEditor.detailsSubtitle':
      'Заголовок и статус публикации; разверните ниже для URL-slug и SEO-настроек',
  'pageEditor.draftHint': 'Когда выключено, эта страница остаётся черновиком.',
  'pageEditor.urlSeoHeader': 'Настройки URL и SEO',
  'pageEditor.metaDescHelpTitle': 'Meta Description',
  'pageEditor.metaDescHelpDesc':
      'Краткое описание для поисковых систем и предпросмотра ссылок; создаётся автоматически, если оставить пустым.',
  'pageEditor.addBlockBtn': 'Добавить блок',
  'pageEditor.emptyBlocksTitle': 'У этой страницы блоков ещё нет',
  'pageEditor.emptyBlocksDesc':
      'Используйте «Добавить блок» выше или нижнюю панель, чтобы добавить первый раздел.',
  'pageEditor.galleryLayout': 'Макет галереи',
  'pageEditor.altText': 'Альтернативный текст',
  'pageEditor.imageCaption': 'Подпись изображения',
  'pageEditor.changeImage': 'Сменить изображение',
  'pageEditor.displayTargetLabel': 'Показывать всю коллекцию или один элемент',
  'pageEditor.displayAllItems': 'Показывать список элементов коллекции',
  'collections.countSubtitle': 'В сайте определено коллекций: {count}',
  'collections.emptyTitle': 'Коллекции ещё не созданы',
  'collections.createSubtitle':
      'Выберите тип коллекции и то, как элементы представлены на сайте.',
  'collections.detailsTitle': 'Сведения о коллекции',
  'collections.slugAutoHelp':
      'Если оставить пустым, URL-slug создаётся автоматически из названия коллекции.',
  'collections.kindHelpTitle': 'Руководство по типам коллекций',
  'collections.kindHelpDesc':
      'Контентные коллекции подходят для статей, работ и заметок с форматированным текстом и обложками. Галерейные коллекции оптимизированы для фотсеток или макетов masonry.',
  'collections.notFoundDesc': 'Возможно, эта коллекция была удалена.',
  'collections.emptyItemsTitle': 'В «{name}» элементов ещё нет',
  'collections.emptyItemsDesc':
      'Создайте первый элемент в этой коллекции и добавьте его содержание.',
  'collections.settingsPageTitle': 'Настройки: {name}',
  'collections.settingsPageSubtitle': '/{route}/  ·  Структура, макет и теги',
  'collections.basicSettingsTitle': 'Основные настройки и отображение',
  'collections.pageSizeLabel': 'Элементов на странице',
  'collections.excerptSourceLabel': 'Поле-источник автоаннотации',
  'collections.excerptNoAuto': 'Без автоисточника',
  'collections.tagsSubtitle':
      'Используется для тегирования и фильтрации элементов этой коллекции.',
  'collections.noTagsYet': 'Теги ещё не определены.',
  'collections.tagSuggestions': 'Предложения из других коллекций:',
  'collections.fieldsSubtitle':
      'Поля, заполняемые для каждого элемента этой коллекции.',
  'collections.fieldsHelpDesc':
      'Текстовые (обычный или форматированный), теговые, ссылочные поля и поля галереи определяют структуру редактора элементов этой коллекции.',
  'collections.noFieldsYet': 'Пользовательские поля ещё не определены.',
  'collections.deleteField': 'Удалить поле',
  'collections.textFormatLabel': 'Формат текста',
  'collections.textFormatPlain': 'Обычный',
  'collections.textFormatRich': 'Форматированный',
  'itemEditor.notFoundDesc':
      'Возможно, этот элемент или его коллекция были удалены.',
  'itemEditor.generalDetails': 'Общие сведения ({name})',
  'itemEditor.imageTitleOptional': 'Заголовок изображения (необязательно)',
  'itemEditor.coverAndExcerpt': 'Обложка и аннотация',
  'itemEditor.chooseFromGallery': 'Выбрать из галереи',
  'itemEditor.chooseCoverDialogTitle': 'Выбрать обложку из галереи',
  'itemEditor.addGalleryImagesFirst':
      'Сначала добавьте изображения в галерею этого элемента.',
  'itemEditor.autoExcerptFallback':
      'Аннотация создаётся автоматически из основного текста.',
  'itemEditor.defineTagsBtn': 'Определить теги',
  'settings.readFileFailed': 'Не удалось прочитать выбранный файл.',
  'settings.appearanceTitle': 'Оформление приложения (светлый / тёмный режим)',
  'settings.appearanceSubtitle':
      'Меняет тему панели администратора, не влияя на экспортированный сайт.',
  'settings.appearanceFooter':
      'Настройка оформления сохраняется локально на этом устройстве.',
  'settings.langCodeHelpTitle': 'Руководство по коду языка',
  'settings.langCodeHelpDesc':
      'Стандартный двухбуквенный код языка HTML (например, en для английского, fa для персидского), добавляемый в ваш экспортированный сайт.',
  'preview.subtitleWithTheme':
      'Живой вывод Hugo ({theme}); проверяйте страницы и маршруты офлайн.',
  'preview.viewportDesktop': 'Вид для компьютера',
  'preview.viewportTablet': 'Вид для планшета (768px)',
  'preview.viewportMobile': 'Вид для мобильного (390px)',
  'preview.buildingHugo': 'Сборка настоящего предпросмотра Hugo…',
  'preview.buildButton': 'Собрать предпросмотр Hugo',
  'publish.cfSubtitle':
      'Прямое инкрементное статическое развёртывание на Cloudflare Pages',
  'publish.activeAccount': 'Активный аккаунт: {name} ({mode})',
  'publish.cfAccountLabel': 'Аккаунт Cloudflare',
  'publish.cfProjectLabel': 'Название проекта Cloudflare Pages',
  'publish.cfProjectHint': 'my-site (строчные буквы, цифры, дефисы)',
  'publish.cfTokenGuideTitle':
      'Руководство по токену API Cloudflare (независимое от домена)',
  'publish.cfTokenStep1':
      '1. На странице токенов API нажмите «Create Token», затем «Create Custom Token».',
  'publish.cfTokenStep2':
      '2. Добавьте два разрешения: Account -> Cloudflare Pages -> Edit и Account -> Account Settings -> Read.',
  'publish.cfTokenStep3':
      '3. Скопируйте сгенерированный токен и вставьте его в поле выше.',
  'publish.cfCreateTokenLink': 'Создать токен в Cloudflare',
  'publish.cfLiveUrlLabel': 'Живой URL сайта на Cloudflare Pages',
  'publish.cfPendingTitle': 'Проект готов к созданию: {name}',
  'publish.cfPendingDesc':
      'При первой публикации проект Cloudflare создаётся, и его живой URL появляется здесь.',
  'publish.cfTokenRequired': 'Введите свой токен API Cloudflare.',
  'publish.cfTokenHint': 'Токен API Cloudflare',
  'publish.advancedOptions': 'Расширенные параметры',
  'publish.hideOptions': 'Скрыть параметры',
  'publish.ghSubtitle':
      'Введите имя пользователя GitHub, чтобы опубликовать сайт на GitHub Pages',
  'publish.ghConnectedAccount': 'Подключённый аккаунт: {name}',
  'publish.ghUsernameLabel': 'Имя пользователя GitHub',
  'publish.ghUsernameHint': 'например, your-username',
  'publish.ghUsernameRequired': 'Введите своё имя пользователя GitHub.',
  'publish.ghConnectBtn': 'Подключить GitHub',
  'publish.ghLiveUrlLabel': 'Живой URL сайта на GitHub Pages',
  'publish.ghPendingTitle':
      'Репозиторий готов к созданию: {target} (ветка: {branch})',
  'publish.ghPendingDesc':
      'При первой публикации репозиторий и GitHub Pages создаются автоматически, и живой URL появляется здесь.',
  'publish.arvanSubtitle':
      'Инкрементная статическая загрузка в ArvanCloud Object Storage со статическим веб-хостингом',
  'publish.arvanConnectedKey': 'Подключённый ключ: {key}',
  'publish.arvanKeysRequired':
      'Требуются ключ доступа и секретный ключ ArvanCloud.',
  'publish.arvanGuideTitle': 'Руководство по ключам ArvanCloud',
  'publish.arvanStep1': '1. Откройте панель ArvanCloud Object Storage.',
  'publish.arvanStep2':
      '2. Создайте ключ доступа и секретный ключ в разделе «Ключи доступа» и введите их выше.',
  'publish.arvanPanelLink': 'Открыть панель ArvanCloud',
  'publish.arvanCustomRegion': 'Пользовательский URL конечной точки',
  'publish.arvanLiveUrlLabel': 'Живой URL сайта на ArvanCloud',
  'publish.arvanPendingTitle': 'Бакет готов к созданию: {bucket} ({endpoint})',
  'publish.arvanPendingDesc':
      'При первой публикации бакет и статический веб-хостинг настраиваются автоматически.',
  'publish.ftpSubtitle':
      'Прямая инкрементная синхронизация с общим хостингом или частными серверами',
  'publish.ftpConfiguredServer': 'Активный сервер: {host}:{port} ({path})',
  'publish.ftpConfiguredBadge': 'Настроено',
  'publish.ftpRequired': 'Требуются хост FTP, имя пользователя и пароль.',
  'publish.ftpPassUpdate': 'Пароль FTP (введите, чтобы изменить)',
  'publish.ftpPublicUrlLabel': 'Публичный URL сайта (необязательно)',
  'publish.ftpLiveUrlLabel': 'Живой URL сайта на FTP',
  'publish.resultDestination': 'Назначение: {name}',
  'publish.resultTitle': 'Результат публикации',
  'publish.resultDefaultMsg': 'Сайт успешно опубликован.',
  'publish.backupAfterPublishTitle': 'Приватная резервная копия на GitHub',
  'publish.backupAfterPublishSuccess':
      'Снимок проекта сохранён в {repo} после публикации.',
  'publish.backupAfterPublishUnchanged':
      'Снимок проекта не изменился с последней успешной резервной копии; дополнительные файлы не записаны.',
  'publish.backupAfterPublishFailed':
      'Сайт опубликован, но приватная резервная копия на GitHub не завершена. Исправьте проблему ниже и повторите только резервную копию — сайт повторно опубликован не будет.',
  'publish.backupRetryBtn': 'Повторить только резервную копию',
  'publish.statTotal': 'Всего файлов: {count}',
  'publish.statUploaded': 'Загружено: {count}',
  'publish.statUnchanged': 'Без изменений: {count}',
  'publish.statDeleted': 'Удалено: {count}',
  'publish.ghSignInBtn': 'Войти через GitHub',
  'publish.ghModeOAuth': 'Быстрый вход (OAuth)',
  'publish.ghModeToken': 'Токен доступа',
  'publish.ghModeUsername': 'Публичное имя пользователя',
  'publish.ghTokenLabel': 'Персональный токен доступа GitHub',
  'publish.ghTokenHint': 'github_pat_... или ghp_...',
  'publish.ghTokenRequired': 'Введите свой персональный токен доступа GitHub.',
  'publish.ghSelectRepoTitle': 'Выбрать репозиторий',
  'publish.ghSearchReposHint': 'Поиск по своим репозиториям...',
  'publish.ghNoReposMatch': 'Совпадающих репозиториев не найдено.',
  'publish.ghPublicBadge': 'Публичный',
  'publish.ghNewRepoBtn': 'Новый репозиторий',
  'publish.ghCreateRepoTitle': 'Создать репозиторий на GitHub',
  'publish.ghCreateRepoNameLabel': 'Название репозитория',
  'publish.ghCreateRepoPrivateLabel': 'Приватный репозиторий',
  'publish.ghCreateRepoSubmit': 'Создать и выбрать',
  'publish.ghOAuthNotConfiguredHint':
      'Чтобы включить вход в GitHub в 1 клик на этом сервере, задайте GITHUB_OAUTH_CLIENT_ID и GITHUB_OAUTH_CLIENT_SECRET с этим обратным URL авторизации:',
  'publish.ghPublicUsernameReadOnlyNote':
      'Подключено только по публичному имени пользователя — вы можете просматривать публичные репозитории. Войдите через GitHub или используйте токен доступа для приватных репозиториев и прямой публикации.',

  // AI Workflow Chat Intros & Actions
  'ai.themeWorkflowIntro':
      'Опишите визуальный стиль, цвета, типографику и настроение макета темы вашего сайта. Я доработаю спецификацию вместе с вами перед сборкой.',
  'ai.buildThemeAction': 'Собрать и применить тему',
  'ai.pageWorkflowIntro':
      'Расскажите о назначении этой страницы и нужных разделах. Я спланирую макет и блоки вместе с вами.',
  'ai.buildPageAction': 'Создать страницу сейчас',
  'ai.collectionWorkflowIntro':
      'Опишите нужные коллекции (например, Проекты, Статьи, Галерея) или вставьте необработанные JSON/CSV/заметки в режиме импорта.',
  'ai.buildCollectionAction': 'Создать коллекции',

  // AI-Studio-Style GitHub Connection & Push/Update/Pull Sync
  'github.syncSectionTitle': 'Синхронизация исходника и данных на GitHub',
  'github.syncSectionSubtitle':
      'Отправляйте исходник темы и данные сайта на GitHub, фиксируйте обновления или в любое время скачивайте удалённые изменения.',
  'github.syncBranchLabel': 'Ветка синхронизации исходника',
  'github.commitMsgLabel': 'Сообщение коммита (необязательно)',
  'github.commitMsgHint':
      'Обновить исходник темы и данные сайта через Asan Studio',
  'github.pushUpdateBtn': 'Отправить / обновить на GitHub',
  'github.pullBtn': 'Скачать с GitHub',
  'github.checkSyncBtn': 'Проверить статус синхронизации',
  'github.statusUpToDate':
      'Синхронизировано с GitHub ({count} файлов без изменений)',
  'github.statusChangesReady': 'Готово к отправке локальных изменений: {count}',
  'github.statusNewRepo':
      'Репозиторий «{repo}» будет создан при первой отправке',
  'github.statusNewBranch':
      'Ветка «{branch}» будет инициализирована при первой отправке',
  'github.lastCommitInfo': 'Последний коммит в {branch}: {msg}',
  'github.createPrivateRepoOnPush':
      'Создать как приватный репозиторий, если новый',
  'github.pullConfirmTitle': 'Скачать изменения с GitHub?',
  'github.pullConfirmDesc':
      'Будут получены последние исходник темы и содержание сайта из {repo} ({branch}) и обновлена ваша локальная студия.',
  'github.pullConfirmAction': 'Скачать и применить',
  'github.pullSuccess':
      'Последние исходник темы и данные сайта скачаны из {repo} ({branch}).',
  'github.pullEmptyError':
      'В выбранной ветке GitHub тема Asan Studio или данные резервной копии не найдены.',
  'github.createTokenLink': 'Создать токен GitHub (с предзаполненными правами)',
  'github.copyCallbackUrl': 'Копировать обратный URL',
  'github.callbackCopied': 'Обратный URL скопирован.',
  'github.openRepoLink': 'Открыть на GitHub',
  'github.syncPushPullHint':
      'Войдите через GitHub или подключите токен доступа, чтобы отправлять обновления, скачивать изменения и публиковать приватные или публичные репозитории.',
  'github.includesBothHint':
      'Включает активную тему ({theme}) + страницы, коллекции и медиа.',
  'github.tabPush': 'Отправить / Обновить',
  'github.tabPull': 'Скачать изменения',
  'github.panelTitle': 'Синхронизация с GitHub',
  'github.signInHeading': 'Войти в GitHub',
  'github.signInBody':
      'Вход в GitHub даёт организованное хранилище для тем и данных сайта, бесшовную синхронизацию и публикацию в один клик на GitHub Pages.',
  'github.signInContinueBtn': 'Войти в GitHub, чтобы продолжить',
  'github.grantAccessBtn': 'Предоставить доступ к репозиториям',
  'github.manageAccessBtn': 'Управлять доступом к репозиториям',
  'github.accountLabel': 'Аккаунт GitHub',
  'github.switchAccount': 'Сменить аккаунт',
  'github.repositoriesLabel': 'Репозиторий',
  'github.backupDestinationHint':
      'Выберите репозиторий для резервных копий. Для резервного копирования нужен приватный репозиторий, где у вашей учётной записи есть право записи.',
  'github.backupViaSettingsBtn':
      'Настроить приватную резервную копию в настройках',
  'github.newRepoNameLabel': 'Название нового репозитория',
  'github.createRepoBtn': 'Создать репозиторий',
  'github.syncHeading': 'Синхронизировать с GitHub',
  'github.bidirectionalNote':
      'Изменения из Asan Studio будут синхронизированы с GitHub и наоборот.',
  'github.manualOAuthTitle': 'Завершить вход в GitHub',
  'github.manualOAuthDesc':
      'Если вы одобрили доступ к GitHub в браузере, но не вернулись автоматически, вставьте обратную ссылку ниже:',
  'github.manualOAuthLabel': 'Обратная ссылка GitHub',
  'github.manualOAuthBtn': 'Завершить вход',
  'github.repositoryDnsError': 'Не удалось определить адрес GitHub. Проверьте DNS или VPN и повторите попытку.',
  'github.repositoryNetworkError': 'Не удалось подключиться к GitHub. Проверьте соединение или VPN и повторите попытку.',
  'github.repositoryTimeoutError': 'Истекло время ожидания запроса GitHub. Проверьте соединение и повторите попытку.',
  'github.repositoryRateLimitError': 'Достигнут лимит запросов GitHub. Подождите перед повторной попыткой.',
  'github.repositoryHttpError': 'GitHub вернул HTTP {status}. Повторите попытку позже.',
  'github.repositoryInvalidResponse': 'GitHub вернул неожиданный ответ. Проверьте репозиторий и повторите попытку.',
  'github.signInNetworkError': 'Не удалось подключиться к GitHub. Проверьте интернет-соединение или VPN и войдите снова.',
  'github.deviceTitle': 'Подключить GitHub',
  'github.deviceInstructions':
      'Откройте GitHub и введите этот одноразовый код, чтобы авторизовать Asan Studio:',
  'github.copyDeviceCode': 'Копировать код',
  'github.deviceCodeCopied': 'Код подтверждения GitHub скопирован.',
  'github.openVerificationPage': 'Открыть GitHub',
  'github.deviceLaunchFailed':
      'Не удалось открыть GitHub. Скопируйте код и откройте страницу подтверждения вручную.',
  'github.repoCreatedMsg': 'Репозиторий «{repo}» создан и выбран.',
  'githubSource.createTitle': 'Создать новый источник',
  'githubSource.selectedSummary':
      'Выбрано: {repo} · ветка по умолчанию {branch}',
  'githubSource.empty':
      'Для этой учётной записи пока не найдено ни одного репозитория.',
  'githubSource.noPrivateRepos':
      'Не найдено приватного репозитория с правом записи. Создайте его ниже.',
  'githubSource.createFailed': 'Не удалось создать репозиторий.',
  'githubSource.themeSourceBadge': 'Источник темы',
  'githubSource.backupEmpty':
      'Для этой учётной записи репозитории не найдены. Создайте ниже приватный репозиторий, чтобы сохранить резервную копию сайта.',
  'githubSource.backupRepoUnusable':
      '«{repo}» нельзя использовать для резервной копии. Выберите приватный репозиторий с правом записи или создайте новый ниже.',
  'githubSource.repoScopeWarning':
      'Приложение GitHub OAuth не получило область доступа repo. Приватные репозитории могут не отображаться. Подключите аккаунт повторно и разрешите доступ к репозиториям.',
  'githubSource.ssoWarning':
      'GitHub сообщает об ограничениях SSO организации. Разрешите доступ через SSO, чтобы увидеть её репозитории.',
  'githubSource.appPendingOrgApprovalWarning':
      'Если требуется одобрение организации, попросите её владельца одобрить установку Asan Studio на GitHub. Затем вернитесь и обновите список.',
  'githubSource.appNotInstalledWarning':
      'Приложение Asan Studio для GitHub не установлено для этого аккаунта. Установите его, предоставьте доступ к репозиториям и обновите список. Токены GitHub App не используют область OAuth repo.',
  'githubSource.appInstallationUnverifiedWarning':
      'GitHub не удалось проверить установку. Убедитесь, что приложение установлено для этого аккаунта и имеет права на чтение Metadata и запись Contents.',
  'githubSource.appRepositoryAccessWarning':
      'Приложению GitHub не видно ни одного приватного репозитория с правом записи. Проверьте выбранные при установке репозитории и разрешите чтение Metadata и запись Contents.',
};
