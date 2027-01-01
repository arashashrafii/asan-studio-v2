// Turkish (tr) translations for Asan Studio dashboard.
// Based on en.dart (717 keys) plus 3 account.google* keys used by
// account_signin_dialog.dart. Terminology follows the earlier partial
// map in world_locales.dart.
// Typographic apostrophe ’ is used for Turkish suffix apostrophes
// so they never break single-quoted Dart strings.
const Map<String, String> trStrings = {
  // App & Branding
  'app.title': 'Asan Studio',
  'app.adminTitle': 'Asan Studio · Yönetim Paneli',
  'app.offlineEngine': 'Çevrimdışı CMS ve Hugo Motoru',
  'app.loading': 'Yükleniyor...',
  'app.saveChanges': 'Değişiklikleri kaydet',
  'app.saving': 'Kaydediliyor...',
  'app.discard': 'Vazgeç',
  'app.cancel': 'İptal',
  'app.confirm': 'Onayla',
  'app.delete': 'Sil',
  'app.edit': 'Düzenle',
  'app.create': 'Oluştur',
  'app.add': 'Ekle',
  'app.close': 'Kapat',
  'app.apply': 'Uygula',
  'app.retry': 'Tekrar dene',
  'app.back': 'Geri',
  'app.yes': 'Evet',
  'app.no': 'Hayır',
  'app.published': 'Yayında',
  'app.draft': 'Taslak',
  'app.defaultTag': 'Etiketler',
  'app.defaultCategory': 'Genel',
  'list.showMore': '10 tane daha göster',

  // Language Selector
  'lang.selectLabel': 'Dil',
  'lang.tooltip': 'Arayüz dilini değiştir',
  'lang.settingsTitle': 'Arayüz Dili',
  'lang.settingsSubtitle':
      'Yönetim arayüzü dilini tüm ekranlarda değiştirin. Varsayılan İngilizcedir.',
  'lang.changedTo': 'Arayüz dili {name} olarak değiştirildi.',

  // Account / Google Username Session & Connections
  'account.signIn': 'Giriş yap',
  'account.signedInAs': '{email} olarak giriş yapıldı',
  'account.dialogTitle': 'Google Hesabı Oturumu',
  'account.dialogSubtitle':
      'Tek tıkla yayınlamak için hesabınızı bağlamak üzere Google e-postanızı girin. Yapay zeka özellikleri kayıtlı Gemini API anahtarınızı kullanır.',
  'account.aiKeyContinueBtn': 'Kaydedilen Anahtarla Devam Et',
  'account.aiKeyOnlyTitle': 'Yapay Zekayı Kendi API Anahtarınızla Kullanın',
  'account.aiKeyOnlyPrompt':
      'Yapay zeka özelliklerini kullanmak için kendi Gemini API anahtarınızı kaydedin. Yalnızca bu cihazda saklanır — Google girişi gerekmez.',
  'account.emailLabel': 'Google E-postası / Kullanıcı Adı',
  'account.emailHint': 'name@gmail.com',
  'account.emailInvalid': 'Lütfen geçerli bir Google e-posta adresi girin.',
  'account.signOut': 'Çıkış yap',
  'account.saveAccount': 'Google ile devam et',
  'account.requiredForPublish':
      'Yayınlamak için önce Google e-postanızla giriş yapın.',
  'account.backupNowBtn': 'Temayı ve Verileri GitHub’a Yedekle',
  'account.connectedAs': 'Bağlandı ({name})',
  'account.notConnectedYet': 'Henüz bağlı değil',
  // Keys missing from en.dart (derived from account_signin_dialog.dart)
  'account.googleSignInFailed':
      'Google ile giriş başarısız oldu. Tekrar deneyin.',
  'account.googleSigningIn': 'Google ile giriş yapılıyor...',
  'account.switchGoogleAccount': 'Google Hesabını Değiştir',

  // Setup Screen
  'setup.title': 'Asan Studio Kurulumu',
  'setup.heroTitle': 'Web sitenizi çevrimdışı oluşturun',
  'setup.heroSubtitle':
      'Aşağıdan bir tema seçin, site adınızı yazın ve tamamen çevrimdışı oluşturmaya başlayın.',
  'setup.signInGoogleBtn': 'Google ile Giriş Yap',
  'setup.siteNameLabel': 'Web Sitesi Adı',
  'setup.siteNameHint': 'örn. Studio Asan',
  'setup.themeSectionTitle': 'Web Sitesi Teması Seç',
  'setup.themeSectionSubtitle':
      'Bir tema seçin, GitHub’dan veya .zip dosyasından içe aktarın ya da yapay zekayla bir tema oluşturun.',
  'setup.createEmpty': 'Boş Site',
  'setup.createSample': 'Örnek Veri',
  'setup.startWithTheme': 'Temayla Başla',
  'setup.siteInitActivity': 'İlk site kurulumu',
  'setup.siteCreatedMessage': 'Web sitesi bu cihazda yerel olarak başlatıldı.',
  'setup.bundledStarterSampleMessage':
      'GitHub’a ulaşılamıyor. Siteniz dahil edilen AsanStarter örneğiyle oluşturuldu.',
  'setup.starterSampleUnavailable':
      'AsanStarter örneği kullanılamıyor. GitHub’a yeniden bağlanın ve tekrar deneyin.',
  'setup.noThemesHint': 'Varsayılan AsanStarter teması kullanılacak.',
  'setup.githubSourceTitle': 'GitHub’dan tema içe aktar',
  'setup.githubSourceSubtitle':
      'Temasını içe aktarmak için depolardan birini (özel veya genel) seçin.',
  'setup.githubImportSelectedBtn': 'Seçili temayı içe aktar',

  // Navigation & Breadcrumbs
  'nav.overview': 'Genel Bakış',
  'nav.pages': 'Sayfalar',
  'nav.collections': 'Koleksiyonlar',
  'nav.preview': 'Önizleme',
  'nav.publish': 'Yayınla',
  'nav.settings': 'Ayarlar',
  'nav.breadcrumbHome': 'Ana Sayfa',
  'nav.breadcrumbEditPage': 'Sayfayı Düzenle',
  'nav.breadcrumbNewCollection': 'Yeni Koleksiyon',
  'nav.breadcrumbCollection': 'Koleksiyon',
  'nav.breadcrumbCollectionSettings': 'Ayarlar ve Etiketler',
  'nav.breadcrumbEditItem': 'Öğeyi Düzenle',
  'nav.darkModeTooltip': 'Açık / koyu temayı değiştir',
  'nav.previewTooltip': 'Canlı site önizlemesini aç',
  'nav.dirtyBadge': 'Kaydedilmemiş değişiklikler',
  'nav.savedBadge': 'Yerel olarak kaydedildi',

  // Overview Screen
  'overview.title': 'Genel Bakış',
  'overview.subtitle':
      'Sayfaları düzenleyin, koleksiyonları yönetin, çevrimdışı önizleyin ve sitenizi yayınlayın.',
  'overview.kpiPages': 'Sayfalar',
  'overview.kpiCollections': 'Koleksiyonlar',
  'overview.kpiItems': 'Öğeler',
  'overview.kpiMedia': 'Medya Dosyaları',
  'overview.quickActions': 'Hızlı İşlemler',
  'overview.actionNewPage': 'Sayfa Oluştur',
  'overview.actionAiPage': 'Yapay Zeka ile Sayfa Oluştur',
  'overview.actionNewCollection': 'Koleksiyon Oluştur',
  'overview.actionAiTheme': 'Yapay Zeka ile Tema Oluştur',
  'overview.actionPreview': 'Canlı Önizleme',
  'overview.actionPublish': 'Derle ve Yayınla',
  'overview.activityChartTitle': '7 Günlük Düzenleme Etkinliği',
  'overview.recentActivityTitle': 'Son Etkinlik',
  'overview.noActivity': 'Henüz son etkinlik kaydedilmedi.',
  'overview.backupSectionTitle': 'Çevrimdışı Yedekleme ve Geri Yükleme',
  'overview.downloadBackup': 'Tam Yedeği İndir (.zip)',
  'overview.restoreBackup': 'Yedeği Geri Yükle (.zip / .json)',
  'overview.backupReady': 'Tam yedek arşivi (.zip) hazırlandı.',
  'overview.backupRestored': 'Yedek başarıyla geri yüklendi.',
  'overview.backupInvalid': 'Yedek dosya biçimi geçerli değil.',

  // Search
  'search.placeholder': 'Sayfalar, koleksiyonlar veya öğeler içinde ara...',
  'search.noResults': 'Eşleşen sonuç bulunamadı.',
  'search.typePage': 'Sayfa',
  'search.typeCollection': 'Koleksiyon',
  'search.typeItem': 'Öğe',

  // Pages & Page Editor
  'pages.title': 'Sayfalar',
  'pages.subtitle':
      'Statik sayfalar ve ana sayfa bölümleri oluşturun ve düzenleyin.',
  'pages.newPage': 'Yeni Sayfa',
  'pages.aiCreatePage': 'Yapay Zeka ile Sayfa Oluştur',
  'pages.empty':
      'Henüz sayfa yok. Manuel olarak bir tane oluşturun veya yapay zekayla üretin.',
  'pages.blocksCount': '{count} blok',
  'pages.deleteTitle': 'Sayfayı Sil',
  'pages.deleteConfirm':
      '"{title}" sayfası silinsin mi? Bu işlem kaydetmeden önce geri alınabilir.',
  'pages.createDialogTitle': 'Yeni Sayfa Oluştur',
  'pages.titleLabel': 'Sayfa Başlığı',
  'pages.slugLabel': 'URL Kısa Adı',
  'pages.activityCreate': '"{title}" sayfası oluşturuldu',
  'pages.activityDelete': '"{title}" sayfası silindi',
  'pages.notFound': 'Sayfa bulunamadı.',
  'pageEditor.pageDetails': 'Sayfa Ayrıntıları',
  'pageEditor.seoDescription': 'SEO Açıklaması',
  'pageEditor.seoAutoHint':
      'Manuel metin girilmedikçe içerikten otomatik oluşturulur.',
  'pageEditor.seoManual': 'Manuel SEO açıklaması',
  'pageEditor.seoAuto': 'Otomatik SEO açıklaması',
  'pageEditor.publishSwitch': 'Sayfayı canlı web sitesinde yayınla',
  'pageEditor.blocksTitle': 'Sayfa İçerik Blokları',
  'pageEditor.addRichText': 'Zengin Metin Ekle',
  'pageEditor.addImage': 'Görsel Ekle',
  'pageEditor.addGallery': 'Galeri Ekle',
  'pageEditor.addCollectionView': 'Koleksiyon Görünümü Ekle',
  'pageEditor.blockRichText': 'Zengin Metin Bloğu',
  'pageEditor.blockImage': 'Görsel Bloğu',
  'pageEditor.blockGallery': 'Galeri Bloğu',
  'pageEditor.blockCollectionView': 'Koleksiyon Görünümü Bloğu',
  'pageEditor.chooseImage': 'Görsel Seç',
  'pageEditor.align': 'Hizalama',
  'pageEditor.size': 'Boyut',
  'pageEditor.alignStart': 'Başlangıç',
  'pageEditor.alignCenter': 'Orta',
  'pageEditor.alignEnd': 'Son',
  'pageEditor.sizeSmall': 'Küçük',
  'pageEditor.sizeMedium': 'Orta',
  'pageEditor.sizeLarge': 'Büyük',
  'pageEditor.viewStyle': 'Düzen',
  'pageEditor.sortOrder': 'Sıralama Düzeni',
  'pageEditor.limitCount': 'En Fazla Öğe',
  'pageEditor.sortManual': 'Manuel',
  'pageEditor.sortNewest': 'En Yeniler',
  'pageEditor.sortTitle': 'Başlık',
  'pageEditor.selectCollection': 'Koleksiyon Seç',
  'pageEditor.moveUp': 'Yukarı taşı',
  'pageEditor.moveDown': 'Aşağı taşı',
  'pageEditor.removeBlock': 'Bloğu kaldır',

  // Collections & Items
  'collections.title': 'Koleksiyonlar',
  'collections.subtitle':
      'Makaleler, portfolyolar, sergiler ve görsel galeriler düzenleyin.',
  'collections.newCollection': 'Yeni Koleksiyon',
  'collections.aiCreateOrImport': 'Yapay Zeka ile Oluştur / İçe Aktar',
  'collections.empty':
      'Henüz koleksiyon yok. Başlamak için koleksiyon oluşturun veya içe aktarın.',
  'collections.itemsCount': '{count} öğe',
  'collections.kindContent': 'İçerik / Makaleler',
  'collections.kindGallery': 'Görsel Galerisi',
  'collections.openItems': 'Öğeleri Yönet',
  'collections.openSettings': 'Ayarlar',
  'collections.createTitle': 'Koleksiyon Oluştur',
  'collections.nameLabel': 'Koleksiyon Adı',
  'collections.slugLabel': 'Koleksiyon Kısa Adı',
  'collections.kindLabel': 'Koleksiyon Türü',
  'collections.layoutLabel': 'Liste Düzeni',
  'collections.loadingLabel': 'Sayfalama Modu',
  'collections.layoutGrid': 'Izgara',
  'collections.layoutList': 'Liste',
  'collections.layoutMasonry': 'Masonry',
  'collections.loadingShowMore': 'Daha fazla göster düğmesi',
  'collections.loadingPagination': 'Sayfa numaraları',
  'collections.activityCreate': '"{name}" koleksiyonu oluşturuldu',
  'collections.activityDelete': '"{name}" koleksiyonu silindi',
  'collections.notFound': 'Koleksiyon bulunamadı.',
  'collections.deleteTitle': 'Koleksiyonu Sil',
  'collections.deleteConfirm': '"{name}" koleksiyonu silinsin mi?',
  'collections.itemsTitle': 'Öğeler',
  'collections.addItem': 'Öğe Ekle',
  'collections.noItems': 'Bu koleksiyonda henüz öğe yok.',
  'collections.settingsTitle': 'Koleksiyon Ayarları ve Etiketler',
  'collections.tagsTitle': 'Etiketler',
  'collections.addTagHint': 'Yeni etiket adı',
  'collections.addTagButton': 'Etiket Ekle',
  'collections.fieldsTitle': 'Özel Alanlar',
  'collections.addFieldButton': 'Alan Ekle',
  'collections.fieldLabel': 'Alan Etiketi',
  'collections.fieldType': 'Alan Türü',
  'collections.fieldTextPlain': 'Düz Metin',
  'collections.fieldTextRich': 'Zengin Metin',
  'collections.fieldGallery': 'Galeri',
  'collections.fieldLink': 'Bağlantı',
  'collections.deleteCollectionBtn': 'Koleksiyonu Sil',
  'collections.activityAddItem': '"{name}" koleksiyonuna öğe eklendi',
  'collections.activityDeleteItem': '"{name}" öğesi silindi',
  'itemEditor.title': 'Öğeyi Düzenle',
  'itemEditor.notFound': 'Öğe bulunamadı.',
  'itemEditor.itemTitleLabel': 'Başlık',
  'itemEditor.itemSlugLabel': 'URL Kısa Adı',
  'itemEditor.publishItem': 'Bu öğeyi yayınla',
  'itemEditor.coverImage': 'Kapak Görseli',
  'itemEditor.setCoverImage': 'Kapak Görseli Yükle',
  'itemEditor.removeCoverImage': 'Kapağı Kaldır',
  'itemEditor.excerptLabel': 'Özet / Kısa Açıklama',
  'itemEditor.excerptAuto': 'Ana metinden otomatik özet',
  'itemEditor.excerptManual': 'Manuel özet',
  'itemEditor.deleteItem': 'Öğeyi Sil',
  'itemEditor.deleteConfirm': '"{name}" öğesi silinsin mi?',
  'itemEditor.noTagsAvailable': 'Bu koleksiyonda etiket yapılandırılmadı.',
  'itemEditor.linkLabel': 'Bağlantı Etiketi',
  'itemEditor.linkHref': 'Bağlantı URL’si',

  // Rich Document & Media Editors
  'richEditor.paragraph': 'Paragraf',
  'richEditor.heading2': 'Başlık 2',
  'richEditor.heading3': 'Başlık 3',
  'richEditor.heading4': 'Başlık 4',
  'richEditor.addParagraph': 'Paragraf',
  'richEditor.addHeading': 'Başlık',
  'richEditor.addGallery': 'Galeri',
  'richEditor.insertImage': 'Görsel Ekle',
  'richEditor.aiAssist': 'Yapay Zeka ile Yazma ve Görsel',
  'richEditor.bold': 'Kalın',
  'richEditor.italic': 'İtalik',
  'richEditor.small': 'Küçük',
  'richEditor.normal': 'Normal',
  'richEditor.large': 'Büyük',
  'richEditor.placeholder': 'Buraya yazın...',
  'mediaGallery.addImage': 'Görsel Ekle',
  'mediaGallery.aiImage': 'Yapay Zeka ile Görsel Üret',
  'mediaGallery.empty': 'Henüz görsel eklenmedi.',
  'mediaGallery.altLabel': 'Alternatif metin / Açıklama',
  'mediaGallery.placementInline': 'Satır içi',
  'mediaGallery.placementWrapStart': 'Başa sar',
  'mediaGallery.placementWrapEnd': 'Sona sar',
  'mediaGallery.placementBlockStart': 'Blok başta',
  'mediaGallery.placementBlockCenter': 'Blok ortada',
  'mediaGallery.placementBlockEnd': 'Blok sonda',
  'mediaGallery.remove': 'Görseli kaldır',

  // Settings & Theme Panel
  'settings.title': 'Ayarlar',
  'settings.subtitle':
      'Site adınızı, temanızı, dilinizi ve yedeklerinizi yönetin.',
  'settings.siteInfoTitle': 'Web Sitesi Bilgileri',
  'settings.siteName': 'Site Adı',
  'settings.siteTagline': 'Slogan / Alt Başlık',
  'settings.siteEmail': 'İletişim E-postası',
  'settings.sitePhone': 'Telefon Numarası',
  'settings.siteContentLang': 'Üretilen Sitenin Dili',
  'settings.siteContentDir': 'Üretilen Sitenin Yönü',
  'settings.dirLtr': 'Soldan Sağa (LTR)',
  'settings.dirRtl': 'Sağdan Sola (RTL)',
  'settings.themeSectionTitle': 'Web Sitesi Teması ve Tasarımı',
  'settings.backupSectionTitle': 'Yedekleme ve Veri Taşınabilirliği',
  'settings.geminiKeyTitle': 'Gemini API Anahtarı',
  'settings.geminiKeySubtitle':
      'Yapay zeka ile tema ve içerik üretimi için kendi Gemini API anahtarınızı kullanın. Yalnızca bu cihazda saklanır.',
  'settings.geminiKeyLabel': 'Gemini API Anahtarı',
  'settings.geminiKeyHint': 'AIza...',
  'settings.geminiKeySaved': 'Kişisel bir anahtar bu cihazda kaydedildi.',
  'settings.geminiKeySaveBtn': 'Anahtarı Kaydet',
  'settings.geminiKeyClearBtn': 'Anahtarı Kaldır',
  'settings.geminiKeySavedMsg': 'Gemini API anahtarı bu cihazda kaydedildi.',
  'settings.geminiKeyClearedMsg': 'Gemini API anahtarı bu cihazdan kaldırıldı.',
  'settings.geminiKeyGuide':
      'Yapay zeka özellikleri kendi Gemini API anahtarınızı gerektirir. Henüz anahtarınız yok mu? Google AI Studio’da bir tane oluşturun, kopyalayın, buraya yapıştırın ve kaydedin.',
  'settings.geminiKeyCreateBtn': 'Google AI Studio’da anahtar oluştur',
  'settings.openSetupTitle': 'İlk Kurulum Ekranı',
  'settings.openSetupSubtitle':
      'Tema seçmek veya üretmek ve yeni site başlatmak için ilk kurulum ekranına dönün',
  'settings.openSetupBtn': 'Kurulum Ekranını Aç',
  'settings.deleteDataTitle': 'Site Verilerini Sil ve Sıfırla',
  'settings.deleteDataSubtitle':
      'Siteyi sıfırlamak için tüm geçerli içeriği, makaleleri ve ayarları silin',
  'settings.deleteDataBtn': 'Site Verilerini Sil',
  'settings.deleteDataConfirmTitle': 'Veri Silmeyi Onayla',
  'settings.deleteDataConfirmDesc':
      'Bu işlem geri alınamaz. Sitenin tüm içeriği silinecek. Onaylamak için aşağıya "delete data" yazın:',
  'settings.deleteDataConfirmAction': 'Verileri Kalıcı Olarak Sil',
  'settings.deleteDataSuccess':
      'Site verileri başarıyla silindi ve sıfırlandı.',
  'settings.deleteDataCacheFailed':
      'Site verileri silindi ancak tarayıcı önbelleği temizliği başarısız oldu. Yeniden yükleyin ve tekrar deneyin.',
  'settings.importThemeSampleTitle': 'Tema Örnek Verilerini İçe Aktar',
  'settings.importThemeSampleSubtitle':
      'Etkin temayla birlikte gelen örnek sayfaları, makaleleri ve örnek içeriği yükleyin',
  'settings.importThemeSampleBtn': 'Tema Örnek Verilerini İçe Aktar',
  'settings.importThemeSampleConfirmTitle':
      'Tema örnek içeriği içe aktarılsın mı?',
  'settings.importThemeSampleConfirmDesc':
      'Etkin tema ({theme}) için örnek veriler yüklenecek. Kaydedilmemiş tüm değişiklikler temanın demo veri kümesiyle değiştirilecek. Devam etmek istiyor musunuz?',
  'settings.importThemeSampleSuccess':
      'Tema örnek verileri başarıyla yüklendi.',
  'settings.importThemeSampleFailed': 'Bu tema için örnek veri bulunamadı.',
  'settings.importFromRepoLabel': 'GitHub Deposu',
  'settings.importFromRepoHint': 'örn. arashashrafii/asan-starter-theme',
  'settings.importSourceActiveTheme': 'Etkin Tema Deposu',
  'settings.importSourceCustomRepo': 'Özel / İçe Aktarılan GitHub Deposu',
  'settings.importLangLabel': 'Örnek İçerik Dili',
  'settings.importLangEn': 'İngilizce (Varsayılan)',
  'settings.importLangFa': 'Farsça (فارسی)',
  'themePanel.title': 'Temalar',
  'themePanel.subtitle':
      'Temaları değiştirin veya yapay zekayla yeni tema oluşturun.',
  'themePanel.activeBadge': 'Etkin',
  'themePanel.installedBadge': 'Kurulu',
  'themePanel.availableBadge': 'Kullanılabilir',
  'themePanel.applyButton': 'Temayı uygula',
  'themePanel.installButton': 'Kur ve Uygula',
  'themePanel.refreshCatalog': 'Kataloğu Yenile',
  'themePanel.createWithAi': 'Yapay Zeka ile Tema Oluştur',
  'themePanel.importCustom': 'Tema İçe Aktar (ZIP / GitHub)',
  'themePanel.switchedLog': 'Site teması {name} olarak değiştirildi',
  'themePanel.appliedSuccess': '"{name}" teması artık etkin.',
  'themePanel.installFirstError': 'Temayı etkinleştirmeden önce kurun.',
  'themePanel.installedReady':
      '"{name}" teması doğrulandı ve kuruldu. Etkinleştirmek için Temayı uygula düğmesine tıklayın.',
  'themePanel.catalogDetected': '{count} tema algılandı ({names}).',
  'themePanel.invalidConfigWarning':
      'Tema yapılandırmasının güncellenmesi gerekiyor. Düzeltmek için Temayı uygula düğmesine tıklayın; içeriğiniz güvende kalır.',
  'themeImport.dialogTitle': 'Tema İçe Aktar',
  'themeImport.dialogSubtitle':
      'Bir Asan Studio temasını GitHub’dan veya yerel bir .zip dosyasından içe aktarın.',
  'themeImport.tabGitHub': 'GitHub Deposu',
  'themeImport.tabZip': 'Yerel .zip Dosyası',
  'themeImport.privateGitHubHint':
      'Genel depolar için giriş gerekmez — içe aktarmak için aşağıya owner/repo yazın. Yalnızca kendi depolarınızı (özel depolar dahil) görmek için giriş yapın.',
  'themeImport.signInUnavailableHint':
      'Bu derlemede GitHub girişi kullanılamıyor. Genel depolar, aşağıya owner/repo yazılarak giriş yapmadan içe aktarılabilir. Özel depolar için yapılandırılmış bir derlemeden giriş yapın, Ayarlar’da bir GitHub belirteci ekleyin veya ZIP sekmesini kullanın.',
  'themeImport.privateRepoAccessError':
      'Bu depoya erişilemedi. Depo özel olabilir veya owner/repo adı yanlış olabilir. Giriş yapın, Ayarlar’a bir GitHub belirteci ekleyin ya da adı kontrol edip yeniden deneyin.',
  'themeImport.refreshRepos': 'Yenile',
  'themeImport.filterRepos': 'Depoları filtrele...',
  'themeImport.privateBadge': 'Özel',
  'themeImport.repoLabel': 'GitHub Deposu (owner/repo veya URL)',
  'themeImport.branchLabel': 'Dal (isteğe bağlı)',
  'themeImport.subdirLabel': 'Alt dizin (isteğe bağlı)',
  'themeImport.subdirHint': 'örn. themes/my-theme',
  'themeImport.zipContractHint':
      'theme.json (studioContractVersion: "1"), Hugo yapılandırması ve layouts/ içeren bir .zip arşivi seçin.',
  'themeImport.pickZipBtn': '.zip Arşivini Seç ve İçe Aktar',
  'themeImport.applyImmediately': 'İçe aktarılan temayı hemen etkinleştir',
  'themeImport.importing':
      'Tema sözleşmesi doğrulanıyor ve Hugo ile derleniyor...',
  'themeImport.importGitHubBtn': 'GitHub’dan İçe Aktar',
  'themeImport.importedLog': 'Özel tema "{name}" içe aktarıldı',
  'themeImport.importedMessage':
      'Özel tema "{name}" içe aktarıldı ve doğrulandı!',
  'themeImport.starterDemoTitle': 'AsanStarter demo içeriği de yüklensin mi?',
  'themeImport.starterDemoDesc':
      'Bu, resmi AsanStarter temasıdır. Yalnızca temayı içe aktarabilir veya herkese açık demo sitesindekiyle aynen demo içeriğini (ana sayfa kahramanı, sayfalar, örnek projeler ve görseller) de yükleyebilirsiniz. Demo içeriğini yüklemek mevcut site içeriğinizin yerini alır.',
  'themeImport.repositoryContentOptIn':
      'Depo site içeriğini de içe aktar (mevcut siteyi değiştir)',
  'themeImport.repositoryContentTitle': 'Deponun tüm sitesi içe aktarılsın mı?',
  'themeImport.repositoryContentDesc': 'Seçilen sürümün doğrulanmış içerik ve görselleri sayfaların, koleksiyonların ve ayarların yerini alır. Yerel medya korunur; çakışmalar reddedilir.',
  'themeImport.themeOnlyBtn': 'Yalnızca Temayı İçe Aktar',
  'themeImport.withDemoBtn': 'Tema + Demo İçeriğini İçe Aktar',

  // Preview & Hugo Diagnostics
  'preview.title': 'Site Önizlemesi',
  'preview.hugoError': 'Hugo önizleme hatası: {error}',
  'preview.subtitle':
      'Statik web sitenizi gömülü Hugo WASM motoruyla çevrimdışı derleyin ve inceleyin.',
  'preview.rebuildButton': 'Önizlemeyi Yeniden Derle',
  'preview.downloadZipButton': 'Statik ZIP Dışa Aktar',
  'preview.openFullscreen': 'Tam Ekran Aç',
  'preview.noBuildYet':
      'Henüz önizleme derlemesi yok. Sitenizi derlemek için Önizlemeyi Yeniden Derle düğmesine tıklayın.',
  'preview.buildSummary': '{files} dosya, {routes} HTML rotası',
  'preview.offlineReady': 'Çevrimdışı Hugo derlemesi hazır ({count} dosya).',
  'preview.zipReady': 'Statik site ZIP arşivi hazır.',
  'preview.engineUnavailable':
      'Gömülü Hugo motoru kullanılamıyor: önizleme, ZIP dışa aktarımı ve yayınlama, bu derlemede eksik olan veya yüklenemeyen yerleşik Hugo motorunu gerektirir. Uygulamayı yeniden kurun; yerel geliştirme derlemeleri için motoru tool/build_hugo_engine.sh ile derleyin.',
  'preview.engineFailed': 'Gömülü Hugo derlemesi başarısız oldu: {error}',
  'preview.usingHugo': 'Gömülü Hugo motoru etkin',

  // Publish Screen & Fallback Hosting
  'publish.title': 'Derle ve Yayınla',
  'publish.subtitle':
      'Sitenizi çevrimiçi yayınlayın veya ZIP dosyası olarak indirin.',
  'publish.staticExportTitle': 'Çevrimdışı Statik Derleme ve ZIP',
  'publish.buildNow': 'Statik Çıktıyı Derle',
  'publish.downloadZip': 'Statik ZIP’i İndir',
  'publish.providersTitle': 'Barındırma Hedefleri',
  'publish.providerCloudflare': 'Cloudflare Pages',
  'publish.providerGitHub': 'GitHub Pages',
  'publish.providerArvan': 'ArvanCloud Object Storage',
  'publish.providerFtp': 'FTP / FTPS Sunucusu',
  'publish.connected': 'Bağlı',
  'publish.notConnected': 'Yapılandırılmadı',
  'publish.connectToken': 'API belirteciyle bağlan',
  'publish.tokenLabel': 'API Anahtarı',
  'publish.disconnect': 'Bağlantıyı Kes',
  'publish.publishProduction': 'Üretimi Yayınla',
  'publish.publishPreview': 'Önizlemeyi Yayınla',
  'publish.githubRepoLabel': 'Depo Adı (isteğe bağlı)',
  'publish.githubBranchLabel': 'Dal',
  'publish.publishGitHub': 'GitHub Pages’te Yayınla',
  'publish.ghPagesRequirementsTitle': 'GitHub Pages gereksinimleri',
  'publish.ghPagesRootSite':
      'Kök site: <owner>.github.io adlı bir depo https://<owner>.github.io/ adresinde yayımlanır.',
  'publish.ghPagesProjectSite':
      'Proje sitesi: {repo} deposu {branch} dalından https://<owner>.github.io/<repo>/ adresinde yayımlanır.',
  'publish.ghPagesEnableHint':
      'Depo için GitHub Pages etkin olmalıdır. GitHub hesabınız yetkiliyse Asan Studio bunu otomatik olarak etkinleştirir.',
  'publish.arvanAccessKey': 'Erişim Anahtarı',
  'publish.arvanSecretKey': 'Gizli Anahtar',
  'publish.arvanBucket': 'Kova Adı',
  'publish.arvanRegion': 'Bölge',
  'publish.arvanEndpoint': 'Uç Nokta URL’si',
  'publish.connectArvan': 'ArvanCloud’u Doğrula ve Bağla',
  'publish.publishArvan': 'ArvanCloud’da Yayınla',
  'publish.ftpHost': 'FTP Sunucusu',
  'publish.ftpPort': 'Bağlantı Noktası',
  'publish.ftpUser': 'Kullanıcı Adı',
  'publish.ftpPass': 'Parola',
  'publish.ftpPath': 'Uzak Dizin',
  'publish.ftpTls': 'FTPS Kullan (TLS)',
  'publish.connectFtp': 'FTP’yi Kaydet ve Test Et',
  'publish.publishFtp': 'FTP ile Yükle',
  'publish.openLiveUrl': 'Canlı Siteyi Aç',
  'publish.fallbackCardTitle': 'Hızlı Yayınlama',
  'publish.fallbackCardSubtitle':
      'Doğrudan Google hesabınızla yayınlayın — kurulum gerekmez.',
  'publish.fallbackCloudflareBtn': 'Google Hesabıyla Cloudflare’da Yayınla',
  'publish.fallbackGitHubBtn': 'Google Hesabıyla GitHub’da Yayınla',
  'publish.fallbackSignedInAs': 'Şu kullanıcı olarak giriş yapıldı: {email}',
  'publish.fallbackSignInFirst': 'Yayınlamak için Google ile Giriş Yapın',
  'publish.fallbackNotConfigured':
      'Otomatik sunucu yayınlama burada henüz yapılandırılmadı. Statik ZIP dosyasını yine de istediğiniz zaman indirebilirsiniz.',

  // AI Features (1-6)
  'ai.badge': 'Gemini AI',
  'ai.fieldButtonTooltip': 'İçerik ve görsel için yapay zeka asistanı',
  'ai.chatTitle': 'Yapay Zeka İçerik ve Görsel Asistanı',
  'ai.chatSubtitle':
      'Gemini’den "{field}" alanı için yazmasını, iyileştirmesini, çevirmesini veya bir illüstrasyon üretmesini isteyin.',
  'ai.modeText': 'Metni Yaz ve İyileştir',
  'ai.modeImage': 'Görsel Üret',
  'ai.promptHint':
      'Yapay zekadan taslak oluşturmasını, yeniden yazmasını, kısaltmasını veya bir görseli tanımlamasını isteyin...',
  'ai.send': 'Gönder',
  'ai.thinking': 'Düşünülüyor...',
  'ai.generatingImage': 'Görsel üretiliyor...',
  'ai.applyText': 'Alana Uygula',
  'ai.insertImage': 'Görsel Yükle ve Ekle',
  'ai.emptyChatHint':
      'Şunu deneyin: "2 paragraflık sıcak bir biyografi yaz" veya bu alana doğrudan görsel oluşturmak için Görsel Üret’e geçin.',
  'ai.imageStyleLabel': 'Görsel Stili',
  'ai.imageStyleEditorial': 'Editoryal İllüstrasyon',
  'ai.imageStyleMinimalist': 'Minimalist Mimari',
  'ai.imageStyleBotanical': 'Güzel Sanatlar Botanik',
  'ai.imageStyleGeometric': 'Modern Geometrik Poster',
  'ai.imagePromptLabel': 'Üretilecek görseli tanımlayın',
  'ai.imagePromptHint':
      'örn. Keten masa üzerinde minimalist sıcak seramik vazo, editoryal güneş ışığı',
  'ai.generateImageBtn': 'Görsel Üret',
  'ai.imagePreviewReady':
      'Görsel önizlemesi hazır — kaydetmek ve eklemek için aşağıya tıklayın.',
  'ai.themeDialogTitle': 'Yapay Zeka ile Yeni Tema Oluştur',
  'ai.themeDialogSubtitle':
      'Görsel stili, renkleri, tipografiyi ve atmosferi tanımlayın. Gemini bir Asan Studio Tema Sözleşmesi v1 Hugo tema paketi üretecek.',
  'ai.themePromptHint':
      'örn. Sıcak kemik beyazı, kömür mürekkebi, pişmiş toprak vurgusu ve serif başlıklarla minimalist mimari portfolyo',
  'ai.themeGenerating': 'Hugo tema paketi tasarlanıyor ve doğrulanıyor...',
  'ai.themeSuccess':
      'Yeni yapay zeka teması "{name}" oluşturuldu ve uygulandı!',
  'ai.themeBackupTitle':
      'Tema Oluşturuldu — Kaynağı ve Verileri GitHub’a Kaydet',
  'ai.themeBackupDesc':
      'Özel temanız "{name}" hazır. Tasarımınızın ve içeriğinizin güvenle korunması için tema kaynak dosyalarını ve site verilerinizi GitHub’a yedekleyin.',
  'ai.themeBackupToGitHub': 'Tema ve Verileri GitHub’a Yedekle',
  'ai.themeBackupConnecting':
      'Tema kaynağı ve site verileri GitHub’a yedekleniyor...',
  'ai.themeBackupSuccess':
      'Tema kaynağı ve site verileri GitHub’a yedeklendi ({repo}).',
  'ai.themeConnectGitHubPrompt':
      'Özel tema kaynağınızı ve site verilerinizi otomatik yedeklemek için GitHub kullanıcı adınızı girin.',
  'ai.themeConnectAndBackup': 'GitHub’ı Bağla ve Yedekle',
  'ai.themeDownloadSourceZip': 'Tema Kaynağını İndir (.zip)',
  'ai.themeSourceZipReady': 'Tema kaynak ZIP’i indirildi.',
  'ai.themeBackupDone': 'Bitti',
  'ai.pageDialogTitle': 'Yapay Zeka ile Sayfa Oluştur',
  'ai.pageDialogSubtitle':
      'Sayfa konusunu ve bölümlerini tanımlayın. Gemini bloklarla eksiksiz bir ContentV2 sayfası oluşturacak.',
  'ai.pagePromptHint':
      'örn. Giriş, görsel öykü ve portfolyo koleksiyonumuza bağlantı içeren bir Hakkımızda ve Stüdyo Süreci sayfası',
  'ai.pageGenerateImages':
      'Görsel bölümleri için de yapay zeka illüstrasyonları üret',
  'ai.pageGenerating': 'Sayfa yapısı ve blokları oluşturuluyor...',
  'ai.pageSuccess': '"{title}" sayfası oluşturuldu!',
  'ai.collectionDialogTitle':
      'Yapay Zeka ile Koleksiyon Oluştur veya İçe Aktar',
  'ai.collectionModeCreate': 'Yeni Koleksiyon(lar)ı Tanımla',
  'ai.collectionModeImport': 'Ham Verileri İçe Aktar (JSON / CSV / Metin)',
  'ai.collectionPromptHint':
      'örn. 4 güncel sergi içeren bir Sergiler koleksiyonu ve 3 inceleme içeren bir Basın Makaleleri koleksiyonu oluştur',
  'ai.collectionImportHint':
      'JSON, CSV, Markdown listesi veya yapılandırılmamış notları buraya yapıştırın...',
  'ai.collectionGenerateImages': 'Öğeler için kapak görselleri üret',
  'ai.collectionGenerating': 'Koleksiyonlar ve öğeler yapılandırılıyor...',
  'ai.collectionSuccess': '{collections} koleksiyon ve {items} öğe eklendi.',
  'ai.helpGlobalTooltip': 'Kılavuz ve Yapay Zeka Yardımı',
  'ai.helpGlobalTitle': 'Asan Studio Kılavuzu ve Yapay Zeka Asistanı',
  'ai.helpGlobalDescription':
      'Aşağıdaki eksiksiz adım adım kılavuzu okuyun veya sayfa, koleksiyon, tema oluşturma, çevrimdışı önizleme ya da yayınlama hakkında yapay zekaya sorun.',
  'help.completeGuideTitle': 'Eksiksiz Asan Studio Kılavuzu',
  'ai.helpAskTitle': 'Yapay Zeka Asistanına Sor',
  'ai.helpAskHint': 'Asan Studio hakkında bir soru sorun...',

  // Validators & Messages
  'val.siteNameRequired': 'Lütfen bir site adı girin.',
  'val.emailInvalid': 'E-posta adresi geçerli değil.',
  'val.tooManyEntries': 'Toplam sayfa ve koleksiyon öğesi sınırı (500) aşıyor.',
  'val.duplicateId': 'Yinelenen ID bulundu.',
  'val.duplicatePath': 'Yol ({path}) zaten {owner} tarafından kullanılıyor.',
  'val.pageTitleRequired': 'Lütfen bir sayfa başlığı girin.',
  'val.pageSlugInvalid': 'Sayfa URL kısa adı geçersiz veya ayrılmış.',
  'val.collectionNameRequired': 'Lütfen bir koleksiyon adı girin.',
  'val.collectionSlugInvalid':
      'Koleksiyon URL kısa adı geçersiz veya ayrılmış.',
  'val.contentMasonryUnsupported':
      'Masonry düzeni içerik koleksiyonlarında desteklenmez.',
  'val.galleryListUnsupported':
      'Görsel galeriler için Izgara veya Masonry düzenini seçin.',
  'val.itemCollectionLangMismatch':
      'Öğenin dili ({itemLanguage}), koleksiyonunun diliyle ({collectionLanguage}) eşleşmiyor.',
  'val.collectionMissing': 'Bu öğenin koleksiyonu bulunamadı.',
  'val.itemSlugInvalid':
      'Öğe kısa adı yalnızca küçük İngilizce harfler, rakamlar ve tireler içerebilir.',
  'val.itemTitleRequired': 'Lütfen bu öğe için bir başlık girin.',
  'val.galleryImageRequired':
      'Bir galeri öğesini yayınlamadan önce en az bir görsel ekleyin.',
  'val.coverInvalid': 'Kapak görseli yolu geçerli değil.',
  'val.linkInvalid':
      'Bağlantı göreli bir yol veya http/https/mailto/tel URL’si olmalıdır.',
  'val.defaultLangInvalid': 'Geçersiz varsayılan içerik dili etiketi: {tag}.',
  'val.contentLangInvalid': 'Geçersiz içerik dili etiketi: {tag}.',
  'val.duplicateContentLang': 'Yinelenen içerik dili etiketleri.',
  'val.defaultLangNotEnabled':
      'Varsayılan içerik dili {language}, etkin diller arasında değil.',
  'val.recordLangInvalid': 'Geçersiz dil etiketi: {tag}.',
  'val.recordLangNotEnabled': '{language} dili etkin bir içerik dili değil.',
  'val.duplicateVariant':
      '{group} çeviri grubu için {language} dilinde yinelenen varyant.',
  'val.slugCollidesLangPrefix':
      '{slug} slugı bir içerik dili önekiyle çakışıyor.',
  'settings.contentLangsTitle': 'İçerik Dilleri',
  'settings.contentLangsSubtitle':
      'Varsayılan dili ve bu sitenin içerebileceği dilleri seçin. Mevcut içerik geçerli adreslerini korur.',
  'settings.defaultContentLang': 'Varsayılan İçerik Dili',
  'settings.enabledContentLangs': 'Etkin İçerik Dilleri',
  'settings.contentLangDisableBlockedDefault':
      'Varsayılan içerik dili etkin kalmalıdır.',
  'settings.contentLangDisableBlockedRecords':
      '{language} devre dışı bırakılamaz: {count} içerik kaydı hâlâ bu dili kullanıyor. Önce bu kayıtları silin.',
  'settings.contentLangsHint':
      'Burada yalnızca uygulama kayıt defterindeki diller seçilebilir (v1). Özel dil etiketleri henüz desteklenmiyor.',
  'contentLang.editingLabel': 'Düzenleme Dili',
  'contentLang.missingBadge': 'Çeviri eksik: {language}',
  'contentLang.createTranslation': 'Çeviri Oluştur',
  'migration.reviewButton': 'Eski çevirileri incele ({count})',
  'migration.reviewHint':
      'Dil etiketlemesinden önce içe aktarılan içerik, bağlantısız çevrilmiş kopyalar içerebilir (örneğin /about-fa/ altındaki Farsça sayfalar). Bunları doğru şekilde bağlamak için önerilen çiftleri inceleyin.',
  'migration.dialogTitle': 'Eski çevirileri bağla',
  'migration.dialogDesc':
      'Aşağıdaki her çift, diller kaydedilmeden önce içe aktarılmış, farklı dillerdeki aynı içeriğin iki kopyası gibi görünüyor. Bağlama, sonekli kopyayı diliyle etiketler ve diğer kopyaya bağlar. Bağlanan kayıtlar dil önekli adreslere geçer (örneğin /about-fa/ adresi /fa/about/ olur); eski sonekli adresler artık çalışmayacak ve onlar için yönlendirme oluşturulmayacaktır.',
  'migration.ambiguousBadge': 'İnceleme gerekli',
  'migration.ambiguousHint':
      'Bu eşleştirme kesin değil. Bu kayıtların birbirinin çevirisi olduğundan eminseniz işaretleyin.',
  'migration.applyButton': 'Seçilenleri bağla ({count})',
  'migration.applyFailed': 'Hiçbir şey değiştirilmedi. {error}',
  'migration.appliedSuccess': '{count} eski çeviri çifti bağlandı.',
  'migration.collectionLangMismatch':
      'Bağlanan bir öğenin kendi dilinde bir koleksiyonu yok. Eşleşen koleksiyon çiftini de bağlayın ve tekrar deneyin.',
  'migration.logApplied': 'Eski çeviriler bağlandı ({count})',
  'msg.savedLocal': 'Değişiklikler bu cihaza kaydedildi.',
  'msg.noExampleDataInRepo': 'Seçili depoda örnek veri bulunamadı.',
  'msg.saveFailed': 'Cihaza kaydedilemedi ({error}).',
  'msg.discarded': 'Kaydedilmemiş değişiklikler iptal edildi.',
  'msg.contentNotLoaded': 'İçerik yüklenmedi.',
  'msg.changesSavedLog': 'Değişiklikler kaydedildi',
  'msg.saveBeforeZip': 'ZIP dışa aktarmadan önce kaydedildi',
  'msg.saveBeforePublish': 'Yayınlamadan önce kaydedildi',
  'msg.offlineOutputLog': 'Statik çıktı cihazda derlendi',
  'msg.exportZipLog': 'Statik site ZIP’i indirildi',
  'msg.backupDownloadLog': 'Yedek dosyası indirildi',
  'msg.backupRestoreLog': 'Yedek dosyası geri yüklendi',
  'msg.cfConnectedToken': 'Cloudflare hesabı API anahtarıyla bağlandı.',
  'msg.cfDisconnected': 'Cloudflare hesabının bağlantısı kesildi.',
  'msg.cfProjectCreated':
      '"{name}" projesi Cloudflare Pages’te oluşturuldu ve seçildi.',
  'msg.cfPublishedVerified': 'Site başarıyla yayınlandı ve doğrulandı.',
  'msg.cfPublishedUploaded': 'Site dosyaları yüklendi.',
  'msg.ghConnected': 'GitHub hesabı başarıyla bağlandı.',
  'msg.ghDisconnected': 'GitHub hesabının bağlantısı kesildi.',
  'msg.ghPublished': 'Site GitHub Pages’te başarıyla yayınlandı.',
  'msg.arvanConnected': 'ArvanCloud Object Storage doğrulandı ve bağlandı.',
  'msg.arvanDisconnected': 'ArvanCloud bağlantısı kesildi.',
  'msg.arvanPublished': 'Site ArvanCloud’da başarıyla yayınlandı.',
  'msg.ftpConnected': 'FTP bağlantısı doğrulandı ve kaydedildi.',
  'msg.ftpDisconnected': 'FTP kimlik bilgileri temizlendi.',
  'msg.ftpPublished': 'Site FTP ile başarıyla yüklendi.',

  // Extended Screen UI Strings
  'app.menuTooltip': 'Menü',
  'app.lightModeTooltip': 'Açık mod',
  'app.darkModeTooltip': 'Koyu mod',
  'app.themeModeAuto': 'Sistem',
  'app.themeModeLight': 'Açık',
  'app.themeModeDark': 'Koyu',
  'app.show': 'Göster',
  'app.hide': 'Gizle',
  'app.all': 'Tümü',
  'setup.defaultSiteName': 'Stüdyom',
  'setup.searchTheme': 'Tema ara',
  'setup.loadingThemes': 'Hugo temaları yükleniyor…',
  'setup.themePreviewSemantic': '{name} önizlemesi',
  'nav.studioLoading': 'Stüdyo yükleniyor…',
  'nav.backToOverviewTooltip': 'Genel bakışa dön',
  'nav.saveTooltip': 'Değişiklikleri kaydet (Ctrl+S)',
  'nav.discardTooltip': 'Kaydedilmemiş değişiklikleri iptal et',
  'nav.backTooltip': 'Geri git',
  'nav.addPageTooltip': 'Yeni sayfa ekle',
  'nav.backToPagesTooltip': 'Sayfa listesine dön',
  'nav.deletePageTooltip': 'Sayfayı sil',
  'nav.addBlockTooltip': 'İçerik bloğu ekle',
  'nav.addCollectionTooltip': 'Yeni koleksiyon ekle',
  'nav.backToCollectionsTooltip': 'Koleksiyonlara dön',
  'nav.cancelCollectionTooltip': 'Koleksiyon oluşturmayı iptal et',
  'nav.saveCollectionTooltip': 'Koleksiyonu kaydet ve oluştur',
  'nav.editCollectionTooltip': 'Koleksiyon ayarlarını ve etiketlerini düzenle',
  'nav.addItemTooltip': 'Yeni öğe ekle',
  'nav.backToItemsTooltip': 'Koleksiyon öğelerine dön',
  'nav.deleteCollectionTooltip': 'Koleksiyonu sil',
  'nav.deleteItemTooltip': 'Öğeyi sil',
  'nav.rebuildTooltip': 'Yerel çıktıyı yeniden derle',
  'nav.rebuildLabel': 'Yeniden Derle',
  'overview.welcomeTitle': 'Asan Studio’ya hoş geldiniz ({name})',
  'overview.pagesCardSubtitle': 'Özelleştirilebilir blok tabanlı sayfalar',
  'overview.collectionsCardSubtitle': '{count} öğe kaydedildi',
  'overview.mediaCardSubtitle': '{mb} MB depolandı',
  'overview.kpiWords': 'Toplam Kelime',
  'overview.kpiPublished': 'Yayınlanan Öğeler',
  'overview.kpiDrafts': 'Taslaklar',
  'overview.kpiAvgWords': 'Ortalama Kelime / Öğe',
  'overview.eventsBadge': '{count} etkinlik',
  'pages.countSubtitle': 'Site yapısında {count} sayfa',
  'pages.emptyTitle': 'Henüz sayfa oluşturulmadı',
  'pages.slugHelpTitle': 'URL Kısa Adı Kılavuzu',
  'pages.slugHelpDesc':
      'Sayfa URL’sini oluşturmak için küçük İngilizce harfler, rakamlar ve tireler kullanın (örn. about-us).',
  'pageEditor.editFallbackTitle': 'Sayfayı Düzenle',
  'pageEditor.notFoundDesc': 'Bu sayfa silinmiş veya taşınmış olabilir.',
  'pageEditor.detailsSubtitle':
      'Başlık ve yayın durumu; URL kısa adı ve SEO ayarları için aşağıya genişletin',
  'pageEditor.draftHint': 'Devre dışıyken bu sayfa taslak olarak kalır.',
  'pageEditor.urlSeoHeader': 'URL ve SEO Ayarları',
  'pageEditor.metaDescHelpTitle': 'Meta Açıklama',
  'pageEditor.metaDescHelpDesc':
      'Arama motorları ve bağlantı önizlemeleri için kısa özet; boş bırakılırsa otomatik oluşturulur.',
  'pageEditor.addBlockBtn': 'Blok Ekle',
  'pageEditor.emptyBlocksTitle': 'Bu sayfada henüz blok yok',
  'pageEditor.emptyBlocksDesc':
      'İlk bölümünüzü eklemek için yukarıdaki Blok Ekle’yi veya alt çubuğu kullanın.',
  'pageEditor.galleryLayout': 'Galeri Düzeni',
  'pageEditor.altText': 'Alternatif Metin',
  'pageEditor.imageCaption': 'Görsel Açıklaması',
  'pageEditor.changeImage': 'Görseli Değiştir',
  'pageEditor.displayTargetLabel':
      'Koleksiyonun tamamını veya tek öğeyi göster',
  'pageEditor.displayAllItems': 'Koleksiyon öğelerinin listesini göster',
  'collections.countSubtitle': 'Sitede tanımlı {count} koleksiyon',
  'collections.emptyTitle': 'Henüz koleksiyon oluşturulmadı',
  'collections.createSubtitle':
      'Koleksiyon türünü ve öğelerin sitenizde nasıl düzenleneceğini seçin.',
  'collections.detailsTitle': 'Koleksiyon Ayrıntıları',
  'collections.slugAutoHelp':
      'Boş bırakılırsa URL kısa adı koleksiyon adından otomatik oluşturulur.',
  'collections.kindHelpTitle': 'Koleksiyon Türü Kılavuzu',
  'collections.kindHelpDesc':
      'İçerik koleksiyonları; zengin metin ve kapak görselleriyle makaleler, çalışmalar ve notlar için uygundur. Galeri koleksiyonları fotoğraf ızgaraları veya masonry düzenleri için optimize edilmiştir.',
  'collections.notFoundDesc': 'Bu koleksiyon silinmiş olabilir.',
  'collections.emptyItemsTitle': '"{name}" içinde henüz öğe yok',
  'collections.emptyItemsDesc':
      'Bu koleksiyonda ilk öğenizi oluşturun ve içeriğini ekleyin.',
  'collections.settingsPageTitle': '{name} Ayarları',
  'collections.settingsPageSubtitle': '/{route}/  ·  Yapı, düzen ve etiketler',
  'collections.basicSettingsTitle': 'Temel ve Görüntüleme Ayarları',
  'collections.pageSizeLabel': 'Sayfa Başına Öğe',
  'collections.excerptSourceLabel': 'Otomatik Özet İçin Kaynak Alan',
  'collections.excerptNoAuto': 'Otomatik kaynak yok',
  'collections.tagsSubtitle':
      'Bu koleksiyondaki öğeleri etiketlemek ve filtrelemek için kullanılır.',
  'collections.noTagsYet': 'Henüz etiket tanımlanmadı.',
  'collections.tagSuggestions': 'Diğer koleksiyonlardan öneriler:',
  'collections.fieldsSubtitle':
      'Bu koleksiyondaki her öğe için doldurulan alanlar.',
  'collections.fieldsHelpDesc':
      'Metin (düz veya zengin), bağlantı, etiket ve galeri alanları bu koleksiyonun öğe düzenleyici yapısını tanımlar.',
  'collections.noFieldsYet': 'Henüz özel alan tanımlanmadı.',
  'collections.deleteField': 'Alanı sil',
  'collections.textFormatLabel': 'Metin Biçimi',
  'collections.textFormatPlain': 'Düz',
  'collections.textFormatRich': 'Zengin',
  'itemEditor.notFoundDesc': 'Bu öğe veya koleksiyonu silinmiş olabilir.',
  'itemEditor.generalDetails': 'Genel Ayrıntılar ({name})',
  'itemEditor.imageTitleOptional': 'Görsel Başlığı (isteğe bağlı)',
  'itemEditor.coverAndExcerpt': 'Kapak Görseli ve Özet',
  'itemEditor.chooseFromGallery': 'Galeriden Seç',
  'itemEditor.chooseCoverDialogTitle': 'Galeriden Kapak Görseli Seç',
  'itemEditor.addGalleryImagesFirst':
      'Önce bu öğenin galerisine görsel ekleyin.',
  'itemEditor.autoExcerptFallback': 'Özet ana metinden otomatik oluşturulur.',
  'itemEditor.defineTagsBtn': 'Etiketleri Tanımla',
  'settings.readFileFailed': 'Seçilen dosya okunamadı.',
  'settings.appearanceTitle': 'Uygulama Görünümü (Açık / Koyu Mod)',
  'settings.appearanceSubtitle':
      'Dışa aktarılan web sitenizi etkilemeden yönetim paneli temasını değiştirir.',
  'settings.appearanceFooter':
      'Görünüm tercihi bu cihazda yerel olarak kaydedilir.',
  'settings.langCodeHelpTitle': 'Dil Kodu Kılavuzu',
  'settings.langCodeHelpDesc':
      'Dışa aktarılan web sitenize eklenen iki harfli standart HTML dil kodu (örn. İngilizce için en, Farsça için fa).',
  'preview.subtitleWithTheme':
      'Canlı Hugo çıktısı ({theme}); sayfaları ve rotaları çevrimdışı inceleyin.',
  'preview.viewportDesktop': 'Masaüstü görünümü',
  'preview.viewportTablet': 'Tablet görünümü (768px)',
  'preview.viewportMobile': 'Mobil görünüm (390px)',
  'preview.buildingHugo': 'Gerçek Hugo önizlemesi derleniyor…',
  'preview.buildButton': 'Hugo Önizlemesini Derle',
  'publish.cfSubtitle': 'Cloudflare Pages’e doğrudan artımlı statik dağıtım',
  'publish.activeAccount': 'Etkin hesap: {name} ({mode})',
  'publish.cfAccountLabel': 'Cloudflare Hesabı',
  'publish.cfProjectLabel': 'Cloudflare Pages Proje Adı',
  'publish.cfProjectHint': 'my-site (küçük harfler, rakamlar, tireler)',
  'publish.cfTokenGuideTitle':
      'Cloudflare API Anahtarı Kılavuzu (alan adından bağımsız)',
  'publish.cfTokenStep1':
      '1. API Anahtarları sayfasında "Create Token"a, ardından "Create Custom Token"a tıklayın.',
  'publish.cfTokenStep2':
      '2. İki izin ekleyin: Account -> Cloudflare Pages -> Edit ve Account -> Account Settings -> Read.',
  'publish.cfTokenStep3':
      '3. Üretilen anahtarı kopyalayın ve yukarıdaki alana yapıştırın.',
  'publish.cfCreateTokenLink': 'Cloudflare’da Anahtar Oluştur',
  'publish.cfLiveUrlLabel': 'Cloudflare Pages’te Canlı Site URL’si',
  'publish.cfPendingTitle': 'Oluşturulmaya hazır proje: {name}',
  'publish.cfPendingDesc':
      'İlk yayında Cloudflare projesi oluşturulur ve canlı URL’si tam burada görünür.',
  'publish.cfTokenRequired': 'Lütfen Cloudflare API anahtarınızı girin.',
  'publish.cfTokenHint': 'Cloudflare API Belirteci',
  'publish.advancedOptions': 'Gelişmiş Seçenekler',
  'publish.hideOptions': 'Seçenekleri Gizle',
  'publish.ghSubtitle':
      'Sitenizi GitHub Pages’te yayınlamak için GitHub kullanıcı adınızı girin',
  'publish.ghConnectedAccount': 'Bağlı hesap: {name}',
  'publish.ghUsernameLabel': 'GitHub Kullanıcı Adı',
  'publish.ghUsernameHint': 'örn. kullanıcı-adınız',
  'publish.ghUsernameRequired': 'Lütfen GitHub kullanıcı adınızı girin.',
  'publish.ghConnectBtn': 'GitHub’ı Bağla',
  'publish.ghLiveUrlLabel': 'GitHub Pages’te Canlı Site URL’si',
  'publish.ghPendingTitle':
      'Oluşturulmaya hazır depo: {target} (dal: {branch})',
  'publish.ghPendingDesc':
      'İlk yayında depo ve GitHub Pages otomatik oluşturulur ve canlı URL burada görünür.',
  'publish.arvanSubtitle':
      'Statik web barındırma ile ArvanCloud Object Storage’a artımlı statik yükleme',
  'publish.arvanConnectedKey': 'Bağlı anahtar: {key}',
  'publish.arvanKeysRequired':
      'ArvanCloud Erişim Anahtarı ve Gizli Anahtarı gereklidir.',
  'publish.arvanGuideTitle': 'ArvanCloud Anahtarları Kılavuzu',
  'publish.arvanStep1': '1. ArvanCloud Object Storage panelini açın.',
  'publish.arvanStep2':
      '2. Erişim Anahtarları altında bir Erişim Anahtarı ve Gizli Anahtar oluşturun ve yukarıya girin.',
  'publish.arvanPanelLink': 'ArvanCloud Panelini Aç',
  'publish.arvanCustomRegion': 'Özel Uç Nokta URL’si',
  'publish.arvanLiveUrlLabel': 'ArvanCloud’da Canlı Site URL’si',
  'publish.arvanPendingTitle':
      'Oluşturulmaya hazır kova: {bucket} ({endpoint})',
  'publish.arvanPendingDesc':
      'İlk yayında kova ve statik web barındırma otomatik yapılandırılır.',
  'publish.ftpSubtitle':
      'Paylaşılan barındırma veya özel sunucularla doğrudan artımlı eşitleme',
  'publish.ftpConfiguredServer': 'Etkin sunucu: {host}:{port} ({path})',
  'publish.ftpConfiguredBadge': 'Yapılandırıldı',
  'publish.ftpRequired': 'FTP sunucusu, kullanıcı adı ve parola gereklidir.',
  'publish.ftpPassUpdate': 'FTP Parolası (değiştirmek için girin)',
  'publish.ftpPublicUrlLabel': 'Herkese Açık Site URL’si (isteğe bağlı)',
  'publish.ftpLiveUrlLabel': 'FTP’de Canlı Site URL’si',
  'publish.resultDestination': 'Hedef: {name}',
  'publish.resultTitle': 'Yayınlama Sonucu',
  'publish.resultDefaultMsg': 'Site başarıyla yayınlandı.',
  'publish.backupAfterPublishTitle': 'Özel GitHub Yedeği',
  'publish.backupAfterPublishSuccess':
      'Proje anlık görüntüsü yayınlamadan sonra {repo} konumuna yedeklendi.',
  'publish.backupAfterPublishUnchanged':
      'Proje anlık görüntüsü son başarılı yedekten beri değişmedi; ek dosya yazılmadı.',
  'publish.backupAfterPublishFailed':
      'Site yayınlandı ancak özel GitHub yedeği tamamlanmadı. Aşağıdaki sorunu düzeltin ve yalnızca yedeği tekrar deneyin — site yeniden yayınlanmayacak.',
  'publish.backupRetryBtn': 'Yalnızca Yedeği Tekrar Dene',
  'publish.statTotal': 'Toplam dosya: {count}',
  'publish.statUploaded': 'Yüklenen: {count}',
  'publish.statUnchanged': 'Değişmeyen: {count}',
  'publish.statDeleted': 'Silinen: {count}',
  'publish.ghSignInBtn': 'GitHub ile Giriş Yap',
  'publish.ghModeOAuth': 'Hızlı Giriş (OAuth)',
  'publish.ghModeToken': 'Erişim Anahtarı',
  'publish.ghModeUsername': 'Herkese Açık Kullanıcı Adı',
  'publish.ghTokenLabel': 'GitHub Kişisel Erişim Anahtarı',
  'publish.ghTokenHint': 'github_pat_... veya ghp_...',
  'publish.ghTokenRequired': 'Lütfen GitHub kişisel erişim anahtarınızı girin.',
  'publish.ghSelectRepoTitle': 'Depo Seç',
  'publish.ghSearchReposHint': 'Depolarınızda arayın...',
  'publish.ghNoReposMatch': 'Eşleşen depo bulunamadı.',
  'publish.ghPublicBadge': 'Herkese Açık',
  'publish.ghNewRepoBtn': 'Yeni Depo',
  'publish.ghCreateRepoTitle': 'GitHub Deposu Oluştur',
  'publish.ghCreateRepoNameLabel': 'Depo Adı',
  'publish.ghCreateRepoPrivateLabel': 'Özel depo',
  'publish.ghCreateRepoSubmit': 'Oluştur ve Seç',
  'publish.ghOAuthNotConfiguredHint':
      'Bu sunucuda 1 tıkla GitHub Girişi’ni etkinleştirmek için GITHUB_OAUTH_CLIENT_ID ve GITHUB_OAUTH_CLIENT_SECRET’i şu yetkilendirme geri çağrı URL’siyle ayarlayın:',
  'publish.ghPublicUsernameReadOnlyNote':
      'Yalnızca herkese açık kullanıcı adıyla bağlandı — herkese açık depolara göz atabilirsiniz. Özel depolara erişmek ve doğrudan yayınlamak için GitHub ile giriş yapın veya bir Erişim Anahtarı kullanın.',

  // AI Workflow Chat Intros & Actions
  'ai.themeWorkflowIntro':
      'Site temanız için görsel stili, renkleri, tipografiyi ve düzen atmosferini tanımlayın. Oluşturmadan önce belirtimi sizinle birlikte iyileştireceğim.',
  'ai.buildThemeAction': 'Temayı Derle ve Uygula',
  'ai.pageWorkflowIntro':
      'Bu sayfanın amacını ve gereken bölümlerini söyleyin. Düzeni ve blokları sizinle planlayacağım.',
  'ai.buildPageAction': 'Sayfayı Şimdi Oluştur',
  'ai.collectionWorkflowIntro':
      'İstediğiniz koleksiyonları tanımlayın (örn. Projeler, Makaleler, Galeri) veya İçe Aktar modundayken ham JSON/CSV/notlar yapıştırın.',
  'ai.buildCollectionAction': 'Koleksiyonları Oluştur',

  // AI-Studio-Style GitHub Connection & Push/Update/Pull Sync
  'github.syncSectionTitle': 'GitHub Kaynak ve Veri Eşitlemesi',
  'github.syncSectionSubtitle':
      'Tema kaynağınızı ve site verilerinizi GitHub’a gönderin, güncellemeleri işleyin veya uzak değişiklikleri istediğiniz zaman çekin.',
  'github.syncBranchLabel': 'Kaynak Eşitleme Dalı',
  'github.commitMsgLabel': 'İşleme İletisi (isteğe bağlı)',
  'github.commitMsgHint':
      'Tema kaynağını ve site verilerini Asan Studio ile güncelle',
  'github.pushUpdateBtn': 'GitHub’a Gönder / Güncelle',
  'github.pullBtn': 'GitHub’dan Çek',
  'github.checkSyncBtn': 'Eşitleme Durumunu Kontrol Et',
  'github.statusUpToDate': 'GitHub ile eşitlendi ({count} dosya değişmedi)',
  'github.statusChangesReady': 'Göndermeye hazır {count} yerel değişiklik',
  'github.statusNewRepo': '"{repo}" deposu ilk gönderimde oluşturulacak',
  'github.statusNewBranch': '"{branch}" dalı ilk gönderimde başlatılacak',
  'github.lastCommitInfo': '{branch} üzerindeki en son işleme: {msg}',
  'github.createPrivateRepoOnPush': 'Yeni ise özel depo olarak oluştur',
  'github.pullConfirmTitle': 'GitHub’dan Değişiklikler Çekilsin mi?',
  'github.pullConfirmDesc':
      'Bu, {repo} ({branch}) içindeki en son tema kaynağını ve site içeriğini getirir ve yerel stüdyonuzu günceller.',
  'github.pullConfirmAction': 'Çek ve Uygula',
  'github.pullSuccess':
      '{repo} ({branch}) içinden en son tema kaynağı ve site verileri çekildi.',
  'github.pullEmptyError':
      'Seçili GitHub dalında Asan Studio teması veya yedek verisi bulunamadı.',
  'github.createTokenLink':
      'GitHub Anahtarı Oluştur (önceden doldurulmuş kapsamlar)',
  'github.copyCallbackUrl': 'Geri Çağrı URL’sini Kopyala',
  'github.callbackCopied': 'Geri çağrı URL’si kopyalandı.',
  'github.openRepoLink': 'GitHub’da Aç',
  'github.syncPushPullHint':
      'Güncellemeleri göndermek, değişiklikleri çekmek ve özel veya herkese açık depoları yayınlamak için GitHub ile giriş yapın veya bir Erişim Anahtarı bağlayın.',
  'github.includesBothHint':
      'Etkin temayı ({theme}) + sayfaları, koleksiyonları ve medyayı içerir.',
  'github.tabPush': 'Gönder / Güncelle',
  'github.tabPull': 'Değişiklikleri Çek',
  'github.panelTitle': 'GitHub eşitlemesi',
  'github.signInHeading': 'GitHub’a Giriş Yap',
  'github.signInBody':
      'GitHub’a giriş; temalarınız ve site verileriniz için düzenli depolama, kusursuz eşitleme ve GitHub Pages’e tek tıkla yayınlama sağlar.',
  'github.signInContinueBtn': 'Devam etmek için GitHub ile giriş yapın',
  'github.grantAccessBtn': 'Depolara erişim izni ver',
  'github.manageAccessBtn': 'Depo erişimini yönet',
  'github.accountLabel': 'GitHub hesabı',
  'github.switchAccount': 'Hesabı değiştir',
  'github.repositoriesLabel': 'Depo',
  'github.backupDestinationHint':
      'Yedekleme için bir depo seçin. Yedekleme, hesabınızın yazma erişimi olduğu özel bir depo gerektirir.',
  'github.backupViaSettingsBtn': 'Ayarlarda özel yedeklemeyi yapılandır',
  'github.newRepoNameLabel': 'Yeni depo adı',
  'github.createRepoBtn': 'Depo Oluştur',
  'github.syncHeading': 'GitHub ile Eşitle',
  'github.bidirectionalNote':
      'Asan Studio’daki değişiklikler GitHub ile eşitlenecek ve tersi de geçerlidir.',
  'github.manualOAuthTitle': 'GitHub Girişini Tamamla',
  'github.manualOAuthDesc':
      'GitHub erişimini tarayıcınızda onayladınız ancak otomatik dönülmediyse aşağıdaki geri çağrı bağlantısını yapıştırın:',
  'github.manualOAuthLabel': 'GitHub Geri Çağrı Bağlantısı',
  'github.manualOAuthBtn': 'Girişi Tamamla',
  'github.signInNetworkError': 'GitHub’a ulaşılamadı. İnternet veya VPN bağlantısını kontrol edip tekrar giriş yapın.',
  'github.deviceTitle': 'GitHub’ı Bağla',
  'github.deviceInstructions':
      'GitHub’ı açın ve Asan Studio’yu yetkilendirmek için bu tek seferlik kodu girin:',
  'github.copyDeviceCode': 'Kodu kopyala',
  'github.deviceCodeCopied': 'GitHub doğrulama kodu kopyalandı.',
  'github.openVerificationPage': 'GitHub’ı Aç',
  'github.deviceLaunchFailed':
      'GitHub açılamadı. Kodu kopyalayın ve doğrulama sayfasını manuel olarak açın.',
  'github.repoCreatedMsg': '"{repo}" deposu oluşturuldu ve seçildi.',
  'githubSource.createTitle': 'Yeni kaynak oluştur',
  'githubSource.selectedSummary': 'Seçili: {repo} · varsayılan dal {branch}',
  'githubSource.empty': 'Bu hesap için henüz depo bulunamadı.',
  'githubSource.noPrivateRepos':
      'Yazma erişimi olan özel depo bulunamadı. Aşağıdan bir tane oluşturun.',
  'githubSource.createFailed': 'Depo oluşturulamadı.',
  'githubSource.themeSourceBadge': 'Tema kaynağı',
  'githubSource.backupEmpty':
      'Bu hesap için depo bulunamadı. Sitenizi yedeklemek için aşağıdan özel bir depo oluşturun.',
  'githubSource.backupRepoUnusable':
      '"{repo}" yedekleme için kullanılamaz. Yazma erişiminiz olan özel bir depo seçin veya aşağıdan yeni bir tane oluşturun.',
  'githubSource.repoScopeWarning':
      'GitHub OAuth uygulaması repo kapsamını almadı. Özel depolar görünmeyebilir. Hesabı yeniden bağlayıp depo erişimini onaylayın.',
  'githubSource.ssoWarning':
      'GitHub, kuruluşun SSO kısıtlamaları olduğunu bildiriyor. Kuruluşun depolarını görmek için SSO erişimini yetkilendirin.',
  'githubSource.appPendingOrgApprovalWarning':
      'Kuruluşunuz onay gerektiriyorsa kuruluş sahibinden GitHub’da Asan Studio kurulumunu onaylamasını isteyin. Ardından buraya dönüp listeyi yenileyin.',
  'githubSource.appNotInstalledWarning':
      'Asan Studio GitHub uygulaması bu hesap için yüklü değil. Uygulamayı yükleyin, depo erişimi verin ve listeyi yenileyin. GitHub App belirteçleri OAuth repo kapsamını kullanmaz.',
  'githubSource.appInstallationUnverifiedWarning':
      'GitHub uygulama kurulumunu doğrulayamadı. Uygulamanın bu hesap için yüklendiğini, Metadata okuma ve Contents yazma izinlerine sahip olduğunu kontrol edin.',
  'githubSource.appRepositoryAccessWarning':
      'GitHub uygulaması yazma erişimi olan hiçbir özel depo göremiyor. Kurulumda seçilen depoları kontrol edin ve Metadata okuma ile Contents yazma izinlerini onaylayın.',
};
