// Portuguese (pt) translations for Asan Studio dashboard.
// Based on en.dart (717 keys) plus 3 account.google* keys used by
// account_signin_dialog.dart. Terminology follows the earlier partial
// map in world_locales.dart.
const Map<String, String> ptStrings = {
  // App & Branding
  'app.title': 'Asan Studio',
  'app.adminTitle': 'Asan Studio · Painel de Administração',
  'app.offlineEngine': 'CMS offline e mecanismo Hugo',
  'app.loading': 'Carregando...',
  'app.saveChanges': 'Salvar alterações',
  'app.saving': 'Salvando...',
  'app.discard': 'Descartar',
  'app.cancel': 'Cancelar',
  'app.confirm': 'Confirmar',
  'app.delete': 'Excluir',
  'app.edit': 'Editar',
  'app.create': 'Criar',
  'app.add': 'Adicionar',
  'app.close': 'Fechar',
  'app.apply': 'Aplicar',
  'app.retry': 'Tentar novamente',
  'app.back': 'Voltar',
  'app.yes': 'Sim',
  'app.no': 'Não',
  'app.published': 'Publicado',
  'app.draft': 'Rascunho',
  'app.defaultTag': 'Etiquetas',
  'app.defaultCategory': 'Geral',
  'list.showMore': 'Mostrar mais 10',

  // Language Selector
  'lang.selectLabel': 'Idioma',
  'lang.tooltip': 'Alterar idioma da interface',
  'lang.settingsTitle': 'Idioma da interface',
  'lang.settingsSubtitle':
      'Alterne o idioma da interface de administração em todas as telas. O padrão é inglês.',
  'lang.changedTo': 'Idioma alterado para {name}.',

  // Account / Google Username Session & Connections
  'account.signIn': 'Entrar',
  'account.signedInAs': 'Conectado como {email}',
  'account.dialogTitle': 'Sessão da conta Google',
  'account.dialogSubtitle':
      'Digite seu e-mail do Google para conectar sua conta para publicação em um clique. Os recursos de IA usam sua chave de API Gemini salva.',
  'account.aiKeyContinueBtn': 'Continuar com a chave salva',
  'account.aiKeyOnlyTitle': 'Usar a IA com sua chave de API',
  'account.aiKeyOnlyPrompt':
      'Salve sua própria chave de API do Gemini para usar os recursos de IA. Ela é armazenada apenas neste dispositivo — nenhum login do Google é necessário.',
  'account.emailLabel': 'E-mail do Google / Nome de usuário',
  'account.emailHint': 'name@gmail.com',
  'account.emailInvalid': 'Digite um endereço de e-mail válido do Google.',
  'account.signOut': 'Sair',
  'account.saveAccount': 'Continuar com o Google',
  'account.requiredForPublish':
      'Entre primeiro com seu e-mail do Google para publicar.',
  'account.backupNowBtn': 'Fazer backup do tema e dos dados no GitHub',
  'account.connectedAs': 'Conectado ({name})',
  'account.notConnectedYet': 'Ainda não conectado',
  // Keys missing from en.dart (derived from account_signin_dialog.dart)
  'account.googleSignInFailed': 'Falha no login com o Google. Tente novamente.',
  'account.googleSigningIn': 'Entrando com o Google...',
  'account.switchGoogleAccount': 'Trocar de conta do Google',

  // Setup Screen
  'setup.title': 'Configurar o Asan Studio',
  'setup.heroTitle': 'Crie seu site offline',
  'setup.heroSubtitle':
      'Escolha um tema abaixo, digite o nome do seu site e comece a criar totalmente offline.',
  'setup.signInGoogleBtn': 'Entrar com Google',
  'setup.siteNameLabel': 'Nome do site',
  'setup.siteNameHint': 'ex.: Studio Asan',
  'setup.themeSectionTitle': 'Escolher tema do site',
  'setup.themeSectionSubtitle':
      'Escolha um tema, importe do GitHub ou de um .zip, ou crie um com IA.',
  'setup.createEmpty': 'Site vazio',
  'setup.createSample': 'Dados de exemplo',
  'setup.startWithTheme': 'Começar com o tema',
  'setup.siteInitActivity': 'Configuração inicial do site',
  'setup.siteCreatedMessage': 'Site inicializado localmente neste dispositivo.',
  'setup.bundledStarterSampleMessage':
      'O GitHub está inacessível. Seu site foi criado com a amostra AsanStarter incluída.',
  'setup.starterSampleUnavailable':
      'A amostra AsanStarter está indisponível. Reconecte-se ao GitHub e tente novamente.',
  'setup.noThemesHint': 'O tema padrão AsanStarter será usado.',
  'setup.githubSourceTitle': 'Importar tema do GitHub',
  'setup.githubSourceSubtitle':
      'Escolha um dos seus repositórios (privado ou público) para importar o tema.',
  'setup.githubImportSelectedBtn': 'Importar tema selecionado',

  // Navigation & Breadcrumbs
  'nav.overview': 'Visão geral',
  'nav.pages': 'Páginas',
  'nav.collections': 'Coleções',
  'nav.preview': 'Pré-visualizar',
  'nav.publish': 'Publicar',
  'nav.settings': 'Configurações',
  'nav.breadcrumbHome': 'Início',
  'nav.breadcrumbEditPage': 'Editar página',
  'nav.breadcrumbNewCollection': 'Nova coleção',
  'nav.breadcrumbCollection': 'Coleção',
  'nav.breadcrumbCollectionSettings': 'Configurações e etiquetas',
  'nav.breadcrumbEditItem': 'Editar item',
  'nav.darkModeTooltip': 'Alternar tema claro / escuro',
  'nav.previewTooltip': 'Abrir pré-visualização ao vivo do site',
  'nav.dirtyBadge': 'Edições não salvas',
  'nav.savedBadge': 'Salvo localmente',

  // Overview Screen
  'overview.title': 'Visão geral',
  'overview.subtitle':
      'Edite páginas, gerencie coleções, visualize offline e publique seu site.',
  'overview.kpiPages': 'Páginas',
  'overview.kpiCollections': 'Coleções',
  'overview.kpiItems': 'Itens',
  'overview.kpiMedia': 'Arquivos de mídia',
  'overview.quickActions': 'Ações rápidas',
  'overview.actionNewPage': 'Criar página',
  'overview.actionAiPage': 'Criar página com IA',
  'overview.actionNewCollection': 'Criar coleção',
  'overview.actionAiTheme': 'Gerar tema com IA',
  'overview.actionPreview': 'Prévia ao vivo',
  'overview.actionPublish': 'Compilar e publicar',
  'overview.activityChartTitle': 'Atividade de edição em 7 dias',
  'overview.recentActivityTitle': 'Atividade recente',
  'overview.noActivity': 'Nenhuma atividade recente registrada ainda.',
  'overview.backupSectionTitle': 'Backup e restauração offline',
  'overview.downloadBackup': 'Baixar backup completo (.zip)',
  'overview.restoreBackup': 'Restaurar backup (.zip / .json)',
  'overview.backupReady': 'Arquivo de backup completo (.zip) preparado.',
  'overview.backupRestored': 'Backup restaurado com sucesso.',
  'overview.backupInvalid': 'O formato do arquivo de backup não é válido.',

  // Search
  'search.placeholder': 'Pesquisar páginas, coleções ou itens...',
  'search.noResults': 'Nenhum resultado correspondente encontrado.',
  'search.typePage': 'Página',
  'search.typeCollection': 'Coleção',
  'search.typeItem': 'Item',

  // Pages & Page Editor
  'pages.title': 'Páginas',
  'pages.subtitle':
      'Crie e organize páginas estáticas e seções da página inicial.',
  'pages.newPage': 'Nova página',
  'pages.aiCreatePage': 'Criar página com IA',
  'pages.empty':
      'Ainda não há páginas. Crie uma manualmente ou gere uma com IA.',
  'pages.blocksCount': '{count} blocos',
  'pages.deleteTitle': 'Excluir página',
  'pages.deleteConfirm':
      'Excluir a página "{title}"? Esta ação pode ser desfeita antes de salvar.',
  'pages.createDialogTitle': 'Criar nova página',
  'pages.titleLabel': 'Título da página',
  'pages.slugLabel': 'Slug da URL',
  'pages.activityCreate': 'Página "{title}" criada',
  'pages.activityDelete': 'Página "{title}" excluída',
  'pages.notFound': 'Página não encontrada.',
  'pageEditor.pageDetails': 'Detalhes da página',
  'pageEditor.seoDescription': 'Descrição SEO',
  'pageEditor.seoAutoHint':
      'Gerada automaticamente a partir do conteúdo, a menos que um texto manual seja inserido.',
  'pageEditor.seoManual': 'Descrição SEO manual',
  'pageEditor.seoAuto': 'Descrição SEO automática',
  'pageEditor.publishSwitch': 'Publicar página no site ao vivo',
  'pageEditor.blocksTitle': 'Blocos de conteúdo da página',
  'pageEditor.addRichText': 'Adicionar texto rico',
  'pageEditor.addImage': 'Adicionar imagem',
  'pageEditor.addGallery': 'Adicionar galeria',
  'pageEditor.addCollectionView': 'Adicionar visualização de coleção',
  'pageEditor.blockRichText': 'Bloco de texto rico',
  'pageEditor.blockImage': 'Bloco de imagem',
  'pageEditor.blockGallery': 'Bloco de galeria',
  'pageEditor.blockCollectionView': 'Bloco de visualização de coleção',
  'pageEditor.chooseImage': 'Escolher imagem',
  'pageEditor.align': 'Alinhamento',
  'pageEditor.size': 'Tamanho',
  'pageEditor.alignStart': 'Início',
  'pageEditor.alignCenter': 'Centro',
  'pageEditor.alignEnd': 'Fim',
  'pageEditor.sizeSmall': 'Pequeno',
  'pageEditor.sizeMedium': 'Médio',
  'pageEditor.sizeLarge': 'Grande',
  'pageEditor.viewStyle': 'Layout',
  'pageEditor.sortOrder': 'Ordem de classificação',
  'pageEditor.limitCount': 'Itens máx.',
  'pageEditor.sortManual': 'Manual',
  'pageEditor.sortNewest': 'Mais recentes',
  'pageEditor.sortTitle': 'Título',
  'pageEditor.selectCollection': 'Selecionar coleção',
  'pageEditor.moveUp': 'Mover para cima',
  'pageEditor.moveDown': 'Mover para baixo',
  'pageEditor.removeBlock': 'Remover bloco',

  // Collections & Items
  'collections.title': 'Coleções',
  'collections.subtitle':
      'Organize artigos, portfólios, exposições e galerias de imagens.',
  'collections.newCollection': 'Nova coleção',
  'collections.aiCreateOrImport': 'Criar / Importar com IA',
  'collections.empty':
      'Ainda não há coleções. Crie ou importe coleções para começar.',
  'collections.itemsCount': '{count} itens',
  'collections.kindContent': 'Conteúdo / Artigos',
  'collections.kindGallery': 'Galeria de imagens',
  'collections.openItems': 'Gerenciar itens',
  'collections.openSettings': 'Configurações',
  'collections.createTitle': 'Criar coleção',
  'collections.nameLabel': 'Nome da coleção',
  'collections.slugLabel': 'Slug da coleção',
  'collections.kindLabel': 'Tipo de coleção',
  'collections.layoutLabel': 'Layout da lista',
  'collections.loadingLabel': 'Modo de paginação',
  'collections.layoutGrid': 'Grade',
  'collections.layoutList': 'Lista',
  'collections.layoutMasonry': 'Masonry',
  'collections.loadingShowMore': 'Botão mostrar mais',
  'collections.loadingPagination': 'Números de página',
  'collections.activityCreate': 'Coleção "{name}" criada',
  'collections.activityDelete': 'Coleção "{name}" excluída',
  'collections.notFound': 'Coleção não encontrada.',
  'collections.deleteTitle': 'Excluir coleção',
  'collections.deleteConfirm': 'Excluir a coleção "{name}"?',
  'collections.itemsTitle': 'Itens',
  'collections.addItem': 'Adicionar item',
  'collections.noItems': 'Ainda não há itens nesta coleção.',
  'collections.settingsTitle': 'Configurações e etiquetas da coleção',
  'collections.tagsTitle': 'Etiquetas',
  'collections.addTagHint': 'Nome da nova etiqueta',
  'collections.addTagButton': 'Adicionar etiqueta',
  'collections.fieldsTitle': 'Campos personalizados',
  'collections.addFieldButton': 'Adicionar campo',
  'collections.fieldLabel': 'Rótulo do campo',
  'collections.fieldType': 'Tipo de campo',
  'collections.fieldTextPlain': 'Texto simples',
  'collections.fieldTextRich': 'Texto rico',
  'collections.fieldGallery': 'Galeria',
  'collections.fieldLink': 'Link',
  'collections.deleteCollectionBtn': 'Excluir coleção',
  'collections.activityAddItem': 'Item adicionado a "{name}"',
  'collections.activityDeleteItem': 'Item "{name}" excluído',
  'itemEditor.title': 'Editar item',
  'itemEditor.notFound': 'Item não encontrado.',
  'itemEditor.itemTitleLabel': 'Título',
  'itemEditor.itemSlugLabel': 'Slug da URL',
  'itemEditor.publishItem': 'Publicar este item',
  'itemEditor.coverImage': 'Imagem de capa',
  'itemEditor.setCoverImage': 'Enviar imagem de capa',
  'itemEditor.removeCoverImage': 'Remover capa',
  'itemEditor.excerptLabel': 'Resumo / Trecho',
  'itemEditor.excerptAuto': 'Resumo automático a partir do texto principal',
  'itemEditor.excerptManual': 'Resumo manual',
  'itemEditor.deleteItem': 'Excluir item',
  'itemEditor.deleteConfirm': 'Excluir o item "{name}"?',
  'itemEditor.noTagsAvailable': 'Nenhuma etiqueta configurada nesta coleção.',
  'itemEditor.linkLabel': 'Rótulo do link',
  'itemEditor.linkHref': 'URL do link',

  // Rich Document & Media Editors
  'richEditor.paragraph': 'Parágrafo',
  'richEditor.heading2': 'Título 2',
  'richEditor.heading3': 'Título 3',
  'richEditor.heading4': 'Título 4',
  'richEditor.addParagraph': 'Parágrafo',
  'richEditor.addHeading': 'Título',
  'richEditor.addGallery': 'Galeria',
  'richEditor.insertImage': 'Inserir imagem',
  'richEditor.aiAssist': 'Escrita e imagem com IA',
  'richEditor.bold': 'Negrito',
  'richEditor.italic': 'Itálico',
  'richEditor.small': 'Pequeno',
  'richEditor.normal': 'Normal',
  'richEditor.large': 'Grande',
  'richEditor.placeholder': 'Escreva aqui...',
  'mediaGallery.addImage': 'Adicionar imagem',
  'mediaGallery.aiImage': 'Gerar imagem com IA',
  'mediaGallery.empty': 'Nenhuma imagem adicionada ainda.',
  'mediaGallery.altLabel': 'Texto alternativo / Legenda',
  'mediaGallery.placementInline': 'Em linha',
  'mediaGallery.placementWrapStart': 'Quebra inicial',
  'mediaGallery.placementWrapEnd': 'Quebra final',
  'mediaGallery.placementBlockStart': 'Bloco inicial',
  'mediaGallery.placementBlockCenter': 'Bloco central',
  'mediaGallery.placementBlockEnd': 'Bloco final',
  'mediaGallery.remove': 'Remover imagem',

  // Settings & Theme Panel
  'settings.title': 'Configurações',
  'settings.subtitle':
      'Gerencie o nome do seu site, o tema, o idioma e os backups.',
  'settings.siteInfoTitle': 'Informações do site',
  'settings.siteName': 'Nome do site',
  'settings.siteTagline': 'Slogan / Subtítulo',
  'settings.siteEmail': 'E-mail de contato',
  'settings.sitePhone': 'Número de telefone',
  'settings.siteContentLang': 'Idioma do site gerado',
  'settings.siteContentDir': 'Direção do site gerado',
  'settings.dirLtr': 'Da esquerda para a direita (LTR)',
  'settings.dirRtl': 'Da direita para a esquerda (RTL)',
  'settings.themeSectionTitle': 'Tema e design do site',
  'settings.backupSectionTitle': 'Backup e portabilidade de dados',
  'settings.geminiKeyTitle': 'Chave de API do Gemini',
  'settings.geminiKeySubtitle':
      'Use sua própria chave de API do Gemini para gerar temas e conteúdo com IA. Ela é armazenada apenas neste dispositivo.',
  'settings.geminiKeyLabel': 'Chave de API do Gemini',
  'settings.geminiKeyHint': 'AIza...',
  'settings.geminiKeySaved': 'Uma chave pessoal está salva neste dispositivo.',
  'settings.geminiKeySaveBtn': 'Salvar chave',
  'settings.geminiKeyClearBtn': 'Remover chave',
  'settings.geminiKeySavedMsg':
      'Chave de API do Gemini salva neste dispositivo.',
  'settings.geminiKeyClearedMsg':
      'Chave de API do Gemini removida deste dispositivo.',
  'settings.geminiKeyGuide':
      'Os recursos de IA precisam da sua própria chave de API Gemini. Ainda sem chave? Crie uma no Google AI Studio, copie-a, cole aqui e salve.',
  'settings.geminiKeyCreateBtn': 'Criar uma chave no Google AI Studio',
  'settings.openSetupTitle': 'Tela de configuração inicial',
  'settings.openSetupSubtitle':
      'Volte à tela de configuração inicial para escolher ou gerar um tema e iniciar um novo site',
  'settings.openSetupBtn': 'Abrir tela de configuração',
  'settings.deleteDataTitle': 'Excluir e redefinir os dados do site',
  'settings.deleteDataSubtitle':
      'Apague todo o conteúdo atual, artigos e configurações para redefinir o site',
  'settings.deleteDataBtn': 'Excluir dados do site',
  'settings.deleteDataConfirmTitle': 'Confirmar exclusão de dados',
  'settings.deleteDataConfirmDesc':
      'Esta ação é irreversível. Todo o conteúdo do site será apagado. Digite "delete data" abaixo para confirmar:',
  'settings.deleteDataConfirmAction': 'Excluir dados permanentemente',
  'settings.deleteDataSuccess':
      'Os dados do site foram excluídos e redefinidos com sucesso.',
  'settings.deleteDataCacheFailed':
      'Os dados do site foram excluídos, mas a limpeza do cache do navegador falhou. Recarregue e tente novamente.',
  'settings.importThemeSampleTitle': 'Importar dados de exemplo do tema',
  'settings.importThemeSampleSubtitle':
      'Carregue páginas de exemplo, artigos e conteúdo de amostra incluídos no tema ativo atual',
  'settings.importThemeSampleBtn': 'Importar dados de exemplo do tema',
  'settings.importThemeSampleConfirmTitle':
      'Importar conteúdo de exemplo do tema?',
  'settings.importThemeSampleConfirmDesc':
      'Isso carregará os dados de exemplo do tema ativo ({theme}). Quaisquer edições não salvas serão substituídas pelo conjunto de demonstração do tema. Deseja continuar?',
  'settings.importThemeSampleSuccess':
      'Os dados de exemplo do tema foram carregados com sucesso.',
  'settings.importThemeSampleFailed':
      'Nenhum dado de exemplo foi encontrado para este tema.',
  'settings.importFromRepoLabel': 'Repositório no GitHub',
  'settings.importFromRepoHint': 'ex.: arashashrafii/asan-starter-theme',
  'settings.importSourceActiveTheme': 'Repositório do tema ativo',
  'settings.importSourceCustomRepo':
      'Repositório personalizado / importado do GitHub',
  'settings.importLangLabel': 'Idioma do conteúdo de exemplo',
  'settings.importLangEn': 'Inglês (padrão)',
  'settings.importLangFa': 'Persa (فارسی)',
  'themePanel.title': 'Temas',
  'themePanel.subtitle': 'Troque de tema ou crie um novo com IA.',
  'themePanel.activeBadge': 'Ativo',
  'themePanel.installedBadge': 'Instalado',
  'themePanel.availableBadge': 'Disponível',
  'themePanel.applyButton': 'Aplicar tema',
  'themePanel.installButton': 'Instalar e aplicar',
  'themePanel.refreshCatalog': 'Atualizar catálogo',
  'themePanel.createWithAi': 'Criar novo tema com IA',
  'themePanel.importCustom': 'Importar tema (ZIP / GitHub)',
  'themePanel.switchedLog': 'Tema do site alterado para {name}',
  'themePanel.appliedSuccess': 'O tema "{name}" está agora ativo.',
  'themePanel.installFirstError': 'Instale o tema antes de ativá-lo.',
  'themePanel.installedReady':
      'Tema "{name}" verificado e instalado. Clique em Aplicar tema para ativá-lo.',
  'themePanel.catalogDetected': '{count} tema(s) detectado(s) ({names}).',
  'themePanel.invalidConfigWarning':
      'A configuração do tema precisa ser atualizada. Clique em Aplicar tema para corrigi-la; seu conteúdo permanece seguro.',
  'themeImport.dialogTitle': 'Importar tema',
  'themeImport.dialogSubtitle':
      'Importe um tema do Asan Studio do GitHub ou de um arquivo .zip local.',
  'themeImport.tabGitHub': 'Repositório no GitHub',
  'themeImport.tabZip': 'Arquivo .zip local',
  'themeImport.privateGitHubHint':
      'Repositórios públicos não precisam de login — digite owner/repo abaixo para importar. Faça login apenas para navegar pelos seus próprios repositórios, incluindo os privados.',
  'themeImport.signInUnavailableHint':
      'O login no GitHub não está disponível nesta versão. Repositórios públicos podem ser importados digitando owner/repo abaixo — sem login. Para repositórios privados, faça login em uma versão configurada, adicione um token do GitHub nas Configurações ou use a guia ZIP.',
  'themeImport.privateRepoAccessError':
      'Não foi possível acessar esse repositório. Ele pode ser privado, ou o nome owner/repo pode estar errado. Faça login, adicione um token do GitHub nas Configurações ou verifique o nome e tente novamente.',
  'themeImport.refreshRepos': 'Atualizar',
  'themeImport.filterRepos': 'Filtrar repositórios...',
  'themeImport.privateBadge': 'Privado',
  'themeImport.repoLabel': 'Repositório no GitHub (owner/repo ou URL)',
  'themeImport.branchLabel': 'Branch (opcional)',
  'themeImport.subdirLabel': 'Subdiretório (opcional)',
  'themeImport.subdirHint': 'ex.: themes/my-theme',
  'themeImport.zipContractHint':
      'Escolha um arquivo .zip contendo theme.json (studioContractVersion: "1"), a configuração do Hugo e layouts/.',
  'themeImport.pickZipBtn': 'Escolher arquivo .zip e importar',
  'themeImport.applyImmediately': 'Ativar o tema importado imediatamente',
  'themeImport.importing':
      'Validando o contrato do tema e compilando com o Hugo...',
  'themeImport.importGitHubBtn': 'Importar do GitHub',
  'themeImport.importedLog': 'Tema personalizado "{name}" importado',
  'themeImport.importedMessage':
      'Tema personalizado "{name}" importado e verificado!',
  'themeImport.starterDemoTitle':
      'Carregar também o conteúdo de demonstração do AsanStarter?',
  'themeImport.starterDemoDesc':
      'Este é o tema oficial do AsanStarter. Você pode importar apenas o tema ou também carregar o conteúdo de demonstração (destaque inicial, páginas, projetos de exemplo e imagens), exatamente como no site de demonstração público. Carregar o conteúdo de demonstração substitui o conteúdo atual do seu site.',
  'themeImport.repositoryContentOptIn':
      'Importar também o conteúdo do repositório (substituir o site atual)',
  'themeImport.repositoryContentTitle':
      'Importar o site completo do repositório?',
  'themeImport.repositoryContentDesc': 'O conteúdo e as imagens validados da versão selecionada substituirão páginas, coleções e definições. Os ficheiros locais serão preservados e os conflitos recusados.',
  'themeImport.themeOnlyBtn': 'Importar apenas o tema',
  'themeImport.withDemoBtn': 'Importar tema + conteúdo de demonstração',

  // Preview & Hugo Diagnostics
  'preview.title': 'Pré-visualização do site',
  'preview.hugoError': 'Erro da pré-visualização do Hugo: {error}',
  'preview.subtitle':
      'Compile e inspecione seu site estático offline com o mecanismo Hugo WASM incorporado.',
  'preview.rebuildButton': 'Reconstruir pré-visualização',
  'preview.downloadZipButton': 'Exportar ZIP estático',
  'preview.openFullscreen': 'Abrir em tela cheia',
  'preview.noBuildYet':
      'Ainda não há compilação de pré-visualização. Clique em Reconstruir pré-visualização para compilar seu site.',
  'preview.buildSummary': '{files} arquivos, {routes} rotas HTML',
  'preview.offlineReady':
      'Compilação offline do Hugo pronta ({count} arquivos).',
  'preview.zipReady': 'O arquivo ZIP do site estático está pronto.',
  'preview.engineUnavailable':
      'Motor Hugo incorporado indisponível: pré-visualização, exportação ZIP e publicação precisam do motor Hugo incorporado, que está em falta ou falhou a carregar nesta compilação. Reinstale a aplicação; para compilações locais de desenvolvimento, compile o motor com tool/build_hugo_engine.sh.',
  'preview.engineFailed':
      'Falha na compilação com o motor Hugo incorporado: {error}',
  'preview.usingHugo': 'Mecanismo Hugo incorporado ativo',

  // Publish Screen & Fallback Hosting
  'publish.title': 'Compilar e publicar',
  'publish.subtitle': 'Publique seu site online ou baixe-o como arquivo ZIP.',
  'publish.staticExportTitle': 'Compilação estática offline e ZIP',
  'publish.buildNow': 'Compilar saída estática',
  'publish.downloadZip': 'Baixar ZIP estático',
  'publish.providersTitle': 'Destinos de hospedagem',
  'publish.providerCloudflare': 'Cloudflare Pages',
  'publish.providerGitHub': 'GitHub Pages',
  'publish.providerArvan': 'ArvanCloud Object Storage',
  'publish.providerFtp': 'Servidor FTP / FTPS',
  'publish.connected': 'Conectado',
  'publish.notConnected': 'Não configurado',
  'publish.connectToken': 'Conectar com token de API',
  'publish.tokenLabel': 'Token de API',
  'publish.disconnect': 'Desconectar',
  'publish.publishProduction': 'Publicar produção',
  'publish.publishPreview': 'Publicar pré-visualização',
  'publish.githubRepoLabel': 'Nome do repositório (opcional)',
  'publish.githubBranchLabel': 'Branch',
  'publish.publishGitHub': 'Publicar no GitHub Pages',
  'publish.ghPagesRequirementsTitle': 'Requisitos do GitHub Pages',
  'publish.ghPagesRootSite':
      'Site raiz: um repositório chamado <owner>.github.io é publicado em https://<owner>.github.io/.',
  'publish.ghPagesProjectSite':
      'Site de projeto: o repositório {repo} é publicado a partir do branch {branch} em https://<owner>.github.io/<repo>/.',
  'publish.ghPagesEnableHint':
      'O GitHub Pages precisa estar ativado no repositório. O Asan Studio ativa automaticamente quando sua conta do GitHub tem permissão.',
  'publish.arvanAccessKey': 'Chave de acesso',
  'publish.arvanSecretKey': 'Chave secreta',
  'publish.arvanBucket': 'Nome do bucket',
  'publish.arvanRegion': 'Região',
  'publish.arvanEndpoint': 'URL do endpoint',
  'publish.connectArvan': 'Verificar e conectar ArvanCloud',
  'publish.publishArvan': 'Publicar no ArvanCloud',
  'publish.ftpHost': 'Host FTP',
  'publish.ftpPort': 'Porta',
  'publish.ftpUser': 'Nome de usuário',
  'publish.ftpPass': 'Senha',
  'publish.ftpPath': 'Diretório remoto',
  'publish.ftpTls': 'Usar FTPS (TLS)',
  'publish.connectFtp': 'Salvar e testar FTP',
  'publish.publishFtp': 'Enviar via FTP',
  'publish.openLiveUrl': 'Abrir site ao vivo',
  'publish.fallbackCardTitle': 'Publicação rápida',
  'publish.fallbackCardSubtitle':
      'Publique diretamente com sua conta do Google — sem configuração necessária.',
  'publish.fallbackCloudflareBtn':
      'Publicar no Cloudflare com a conta do Google',
  'publish.fallbackGitHubBtn': 'Publicar no GitHub com a conta do Google',
  'publish.fallbackSignedInAs': 'Conectado como: {email}',
  'publish.fallbackSignInFirst': 'Entre com o Google para publicar',
  'publish.fallbackNotConfigured':
      'A publicação automática no servidor ainda não está configurada aqui. Você ainda pode baixar o arquivo ZIP estático a qualquer momento.',

  // AI Features (1-6)
  'ai.badge': 'Gemini AI',
  'ai.fieldButtonTooltip': 'Assistente de IA para conteúdo e imagem',
  'ai.chatTitle': 'Assistente de conteúdo e imagem com IA',
  'ai.chatSubtitle':
      'Peça ao Gemini para escrever, melhorar, traduzir ou gerar uma ilustração para "{field}".',
  'ai.modeText': 'Escrever e refinar texto',
  'ai.modeImage': 'Gerar arte',
  'ai.promptHint':
      'Peça à IA para rascunhar, reescrever, encurtar ou descrever uma imagem...',
  'ai.send': 'Enviar',
  'ai.thinking': 'Pensando...',
  'ai.generatingImage': 'Gerando arte...',
  'ai.applyText': 'Aplicar ao campo',
  'ai.insertImage': 'Enviar e inserir imagem',
  'ai.emptyChatHint':
      'Experimente: "Escreva uma biografia calorosa em 2 parágrafos" ou mude para Gerar arte para criar uma imagem diretamente neste campo.',
  'ai.imageStyleLabel': 'Estilo visual',
  'ai.imageStyleEditorial': 'Ilustração editorial',
  'ai.imageStyleMinimalist': 'Arquitetura minimalista',
  'ai.imageStyleBotanical': 'Ilustração botânica artística',
  'ai.imageStyleGeometric': 'Cartaz geométrico moderno',
  'ai.imagePromptLabel': 'Descreva a imagem a gerar',
  'ai.imagePromptHint':
      'ex.: Vaso de cerâmica quente minimalista sobre mesa de linho, luz editorial do sol',
  'ai.generateImageBtn': 'Gerar arte',
  'ai.imagePreviewReady':
      'Prévia da arte pronta — clique abaixo para salvar e inserir.',
  'ai.themeDialogTitle': 'Criar novo tema com IA',
  'ai.themeDialogSubtitle':
      'Descreva o estilo visual, as cores, a tipografia e o clima. O Gemini gerará um pacote de tema Hugo do Contrato de Tema v1 do Asan Studio.',
  'ai.themePromptHint':
      'ex.: Portfólio arquitetônico minimalista em branco osso quente, tinta carvão, destaque terracota, títulos serifados',
  'ai.themeGenerating': 'Projetando e validando o pacote de tema Hugo...',
  'ai.themeSuccess': 'Novo tema de IA "{name}" criado e aplicado!',
  'ai.themeBackupTitle': 'Tema criado — Salve a fonte e os dados no GitHub',
  'ai.themeBackupDesc':
      'Seu tema personalizado "{name}" está pronto. Faça backup dos arquivos-fonte do tema e dos dados do seu site no GitHub para preservar seu design e conteúdo com segurança.',
  'ai.themeBackupToGitHub': 'Fazer backup do tema e dos dados no GitHub',
  'ai.themeBackupConnecting':
      'Fazendo backup da fonte do tema e dos dados do site no GitHub...',
  'ai.themeBackupSuccess':
      'Fonte do tema e dados do site salvos no GitHub ({repo}).',
  'ai.themeConnectGitHubPrompt':
      'Digite seu nome de usuário do GitHub para fazer backup automaticamente da fonte do seu tema personalizado e dos dados do site.',
  'ai.themeConnectAndBackup': 'Conectar GitHub e fazer backup',
  'ai.themeDownloadSourceZip': 'Baixar fonte do tema (.zip)',
  'ai.themeSourceZipReady': 'ZIP da fonte do tema baixado.',
  'ai.themeBackupDone': 'Concluído',
  'ai.pageDialogTitle': 'Criar página com IA',
  'ai.pageDialogSubtitle':
      'Descreva o tópico e as seções da página. O Gemini criará uma página ContentV2 completa com blocos.',
  'ai.pagePromptHint':
      'ex.: Uma página Sobre e Processo do Studio com introdução, história visual e link para nossa coleção de portfólio',
  'ai.pageGenerateImages':
      'Também gerar ilustrações de IA para seções de imagem',
  'ai.pageGenerating': 'Criando a estrutura e os blocos da página...',
  'ai.pageSuccess': 'Página "{title}" criada!',
  'ai.collectionDialogTitle': 'Criar ou importar coleções com IA',
  'ai.collectionModeCreate': 'Descrever nova(s) coleção(ões)',
  'ai.collectionModeImport': 'Importar dados brutos (JSON / CSV / Texto)',
  'ai.collectionPromptHint':
      'ex.: Criar uma coleção Exposições com 4 mostras recentes e uma coleção Artigos de imprensa com 3 resenhas',
  'ai.collectionImportHint':
      'Cole JSON, CSV, lista Markdown ou notas não estruturadas aqui...',
  'ai.collectionGenerateImages': 'Gerar arte de capa para os itens',
  'ai.collectionGenerating': 'Estruturando coleções e itens...',
  'ai.collectionSuccess':
      'Adicionada(s) {collections} coleção(ões) e {items} item(ns).',
  'ai.helpGlobalTooltip': 'Guia e ajuda de IA',
  'ai.helpGlobalTitle': 'Guia do Asan Studio e Assistente de IA',
  'ai.helpGlobalDescription':
      'Leia o guia completo passo a passo abaixo ou pergunte à IA qualquer coisa sobre criar páginas, coleções, temas, visualizar offline ou publicar.',
  'help.completeGuideTitle': 'Guia completo do Asan Studio',
  'ai.helpAskTitle': 'Perguntar ao Assistente de IA',
  'ai.helpAskHint': 'Faça uma pergunta sobre o Asan Studio...',

  // Validators & Messages
  'val.siteNameRequired': 'Digite o nome do site.',
  'val.emailInvalid': 'O endereço de e-mail não é válido.',
  'val.tooManyEntries':
      'O total de páginas e itens de coleção excede o limite (500).',
  'val.duplicateId': 'ID duplicado encontrado.',
  'val.duplicatePath': 'O caminho ({path}) já é usado por {owner}.',
  'val.pageTitleRequired': 'Digite o título da página.',
  'val.pageSlugInvalid': 'O slug da URL da página é inválido ou reservado.',
  'val.collectionNameRequired': 'Digite o nome da coleção.',
  'val.collectionSlugInvalid':
      'O slug da URL da coleção é inválido ou reservado.',
  'val.contentMasonryUnsupported':
      'O layout Masonry não é suportado para coleções de conteúdo.',
  'val.galleryListUnsupported':
      'Para galerias de imagens, escolha o layout em grade ou Masonry.',
  'val.itemCollectionLangMismatch':
      'O idioma do item ({itemLanguage}) é diferente do idioma da sua coleção ({collectionLanguage}).',
  'val.collectionMissing': 'A coleção deste item não foi encontrada.',
  'val.itemSlugInvalid':
      'O slug do item só pode conter letras minúsculas em inglês, dígitos e hífens.',
  'val.itemTitleRequired': 'Digite um título para este item.',
  'val.galleryImageRequired':
      'Adicione pelo menos uma imagem antes de publicar um item de galeria.',
  'val.coverInvalid': 'O caminho da imagem de capa não é válido.',
  'val.linkInvalid':
      'O link deve ser um caminho relativo ou uma URL http/https/mailto/tel.',
  'val.defaultLangInvalid': 'Tag de idioma de conteúdo padrão inválida: {tag}.',
  'val.contentLangInvalid': 'Tag de idioma de conteúdo inválida: {tag}.',
  'val.duplicateContentLang': 'Tags de idioma de conteúdo duplicadas.',
  'val.defaultLangNotEnabled':
      'O idioma de conteúdo padrão {language} não está nos idiomas ativados.',
  'val.recordLangInvalid': 'Tag de idioma inválida: {tag}.',
  'val.recordLangNotEnabled':
      'O idioma {language} não é um idioma de conteúdo ativado.',
  'val.duplicateVariant':
      'Variante duplicada para o grupo de tradução {group} no idioma {language}.',
  'val.slugCollidesLangPrefix':
      'O slug {slug} entra em conflito com um prefixo de idioma de conteúdo.',
  'settings.contentLangsTitle': 'Idiomas de Conteúdo',
  'settings.contentLangsSubtitle':
      'Escolha o idioma padrão e os idiomas que este site pode conter. O conteúdo existente mantém os seus endereços atuais.',
  'settings.defaultContentLang': 'Idioma de Conteúdo Padrão',
  'settings.enabledContentLangs': 'Idiomas de Conteúdo Ativados',
  'settings.contentLangDisableBlockedDefault':
      'O idioma de conteúdo padrão deve permanecer ativado.',
  'settings.contentLangDisableBlockedRecords':
      'Não é possível desativar {language}: {count} registo(s) de conteúdo ainda usa(m) este idioma. Exclua esses registos primeiro.',
  'settings.contentLangsHint':
      'Aqui só é possível selecionar idiomas do registo da aplicação (v1). Tags de idioma personalizados ainda não são suportados.',
  'contentLang.editingLabel': 'Idioma de Edição',
  'contentLang.missingBadge': 'Tradução em falta: {language}',
  'contentLang.createTranslation': 'Criar Tradução',
  'migration.reviewButton': 'Rever traduções antigas ({count})',
  'migration.reviewHint':
      'O conteúdo importado antes da marcação de idioma pode conter cópias traduzidas não vinculadas (como páginas em persa em /about-fa/). Reveja os pares propostos para vinculá-los corretamente.',
  'migration.dialogTitle': 'Vincular traduções antigas',
  'migration.dialogDesc':
      'Cada par abaixo parece duas cópias do mesmo conteúdo em idiomas diferentes, importadas antes do registo de idiomas. Ao vincular, a cópia com sufixo recebe o seu idioma e junta-se à outra cópia. Os registos vinculados passam para endereços com prefixo de idioma (por exemplo, /about-fa/ torna-se /fa/about/); os endereços antigos com sufixo deixarão de funcionar e não serão criados redirecionamentos para eles.',
  'migration.ambiguousBadge': 'Precisa de revisão',
  'migration.ambiguousHint':
      'Esta ligação não é segura. Marque-a apenas se tiver a certeza de que estes registos são traduções uns dos outros.',
  'migration.applyButton': 'Vincular selecionados ({count})',
  'migration.applyFailed': 'Nada foi alterado. {error}',
  'migration.appliedSuccess':
      '{count} par(es) de tradução antiga vinculado(s).',
  'migration.collectionLangMismatch':
      'Um item vinculado não tem uma coleção no seu idioma. Vincule também o par de coleção correspondente e tente novamente.',
  'migration.logApplied': 'Traduções antigas vinculadas ({count})',
  'msg.savedLocal': 'Alterações salvas neste dispositivo.',
  'msg.noExampleDataInRepo':
      'Nenhum dado de exemplo encontrado no repositório selecionado.',
  'msg.saveFailed': 'Falha ao salvar no dispositivo ({error}).',
  'msg.discarded': 'Edições não salvas descartadas.',
  'msg.contentNotLoaded': 'O conteúdo não está carregado.',
  'msg.changesSavedLog': 'Alterações salvas',
  'msg.saveBeforeZip': 'Salvo antes da exportação ZIP',
  'msg.saveBeforePublish': 'Salvo antes da publicação',
  'msg.offlineOutputLog': 'Saída estática compilada no dispositivo',
  'msg.exportZipLog': 'ZIP do site estático baixado',
  'msg.backupDownloadLog': 'Arquivo de backup baixado',
  'msg.backupRestoreLog': 'Arquivo de backup restaurado',
  'msg.cfConnectedToken': 'Conta Cloudflare conectada com token de API.',
  'msg.cfDisconnected': 'Conta do Cloudflare desconectada.',
  'msg.cfProjectCreated':
      'Projeto "{name}" criado e selecionado no Cloudflare Pages.',
  'msg.cfPublishedVerified': 'Site publicado e verificado com sucesso.',
  'msg.cfPublishedUploaded': 'Arquivos do site enviados.',
  'msg.ghConnected': 'Conta GitHub conectada com sucesso.',
  'msg.ghDisconnected': 'Conta GitHub desconectada.',
  'msg.ghPublished': 'Site publicado no GitHub Pages com sucesso.',
  'msg.arvanConnected': 'ArvanCloud Object Storage verificado e conectado.',
  'msg.arvanDisconnected': 'ArvanCloud desconectado.',
  'msg.arvanPublished': 'Site publicado no ArvanCloud com sucesso.',
  'msg.ftpConnected': 'Conexão FTP verificada e salva.',
  'msg.ftpDisconnected': 'Credenciais FTP apagadas.',
  'msg.ftpPublished': 'Site enviado via FTP com sucesso.',

  // Extended Screen UI Strings
  'app.menuTooltip': 'Menu',
  'app.lightModeTooltip': 'Modo claro',
  'app.darkModeTooltip': 'Modo escuro',
  'app.themeModeAuto': 'Sistema',
  'app.themeModeLight': 'Claro',
  'app.themeModeDark': 'Escuro',
  'app.show': 'Mostrar',
  'app.hide': 'Ocultar',
  'app.all': 'Tudo',
  'setup.defaultSiteName': 'Meu Studio',
  'setup.searchTheme': 'Pesquisar temas',
  'setup.loadingThemes': 'Carregando temas Hugo…',
  'setup.themePreviewSemantic': 'Prévia de {name}',
  'nav.studioLoading': 'Carregando o studio…',
  'nav.backToOverviewTooltip': 'Voltar à visão geral',
  'nav.saveTooltip': 'Salvar alterações (Ctrl+S)',
  'nav.discardTooltip': 'Descartar alterações não salvas',
  'nav.backTooltip': 'Voltar',
  'nav.addPageTooltip': 'Adicionar nova página',
  'nav.backToPagesTooltip': 'Voltar à lista de páginas',
  'nav.deletePageTooltip': 'Excluir página',
  'nav.addBlockTooltip': 'Adicionar bloco de conteúdo',
  'nav.addCollectionTooltip': 'Adicionar nova coleção',
  'nav.backToCollectionsTooltip': 'Voltar às coleções',
  'nav.cancelCollectionTooltip': 'Cancelar criação da coleção',
  'nav.saveCollectionTooltip': 'Salvar e criar coleção',
  'nav.editCollectionTooltip': 'Editar configurações e etiquetas da coleção',
  'nav.addItemTooltip': 'Adicionar novo item',
  'nav.backToItemsTooltip': 'Voltar aos itens da coleção',
  'nav.deleteCollectionTooltip': 'Excluir coleção',
  'nav.deleteItemTooltip': 'Excluir item',
  'nav.rebuildTooltip': 'Reconstruir saída local',
  'nav.rebuildLabel': 'Reconstruir',
  'overview.welcomeTitle': 'Bem-vindo ao Asan Studio ({name})',
  'overview.pagesCardSubtitle': 'Páginas personalizáveis baseadas em blocos',
  'overview.collectionsCardSubtitle': '{count} itens registrados',
  'overview.mediaCardSubtitle': '{mb} MB armazenados',
  'overview.kpiWords': 'Total de palavras',
  'overview.kpiPublished': 'Itens publicados',
  'overview.kpiDrafts': 'Rascunhos',
  'overview.kpiAvgWords': 'Média de palavras / item',
  'overview.eventsBadge': '{count} eventos',
  'pages.countSubtitle': '{count} páginas na estrutura do site',
  'pages.emptyTitle': 'Nenhuma página criada ainda',
  'pages.slugHelpTitle': 'Guia de slug de URL',
  'pages.slugHelpDesc':
      'Use letras minúsculas em inglês, números e hífens para formar a URL da página (ex.: about-us).',
  'pageEditor.editFallbackTitle': 'Editar página',
  'pageEditor.notFoundDesc': 'Esta página pode ter sido excluída ou movida.',
  'pageEditor.detailsSubtitle':
      'Título e status de publicação; expanda abaixo para slug da URL e configurações de SEO',
  'pageEditor.draftHint':
      'Quando desativado, esta página permanece como rascunho.',
  'pageEditor.urlSeoHeader': 'Configurações de URL e SEO',
  'pageEditor.metaDescHelpTitle': 'Meta Description',
  'pageEditor.metaDescHelpDesc':
      'Resumo curto para mecanismos de busca e prévias de links; gerado automaticamente se ficar em branco.',
  'pageEditor.addBlockBtn': 'Adicionar bloco',
  'pageEditor.emptyBlocksTitle': 'Esta página ainda não tem blocos',
  'pageEditor.emptyBlocksDesc':
      'Use Adicionar bloco acima ou a barra inferior para adicionar sua primeira seção.',
  'pageEditor.galleryLayout': 'Layout da galeria',
  'pageEditor.altText': 'Texto alternativo',
  'pageEditor.imageCaption': 'Legenda da imagem',
  'pageEditor.changeImage': 'Alterar imagem',
  'pageEditor.displayTargetLabel': 'Exibir coleção inteira ou item único',
  'pageEditor.displayAllItems': 'Exibir lista de itens da coleção',
  'collections.countSubtitle': '{count} coleções definidas no site',
  'collections.emptyTitle': 'Nenhuma coleção criada ainda',
  'collections.createSubtitle':
      'Escolha o tipo de coleção e como os itens são apresentados no seu site.',
  'collections.detailsTitle': 'Detalhes da coleção',
  'collections.slugAutoHelp':
      'Se ficar em branco, o slug da URL é gerado automaticamente a partir do nome da coleção.',
  'collections.kindHelpTitle': 'Guia de tipo de coleção',
  'collections.kindHelpDesc':
      'Coleções de conteúdo são adequadas para artigos, trabalhos e notas com texto rico e imagens de capa. Coleções de galeria são otimizadas para grades de fotos ou layouts masonry.',
  'collections.notFoundDesc': 'Esta coleção pode ter sido excluída.',
  'collections.emptyItemsTitle': 'Ainda não há itens em "{name}"',
  'collections.emptyItemsDesc':
      'Crie seu primeiro item nesta coleção e adicione seu conteúdo.',
  'collections.settingsPageTitle': 'Configurações de {name}',
  'collections.settingsPageSubtitle':
      '/{route}/  ·  Estrutura, layout e etiquetas',
  'collections.basicSettingsTitle': 'Configurações básicas e de exibição',
  'collections.pageSizeLabel': 'Itens por página',
  'collections.excerptSourceLabel': 'Campo de origem do resumo automático',
  'collections.excerptNoAuto': 'Sem origem automática',
  'collections.tagsSubtitle':
      'Usado para etiquetar e filtrar itens desta coleção.',
  'collections.noTagsYet': 'Nenhuma etiqueta definida ainda.',
  'collections.tagSuggestions': 'Sugestões de outras coleções:',
  'collections.fieldsSubtitle':
      'Campos preenchidos para cada item desta coleção.',
  'collections.fieldsHelpDesc':
      'Campos de texto (simples ou rico), link, etiqueta e galeria definem a estrutura do editor de itens desta coleção.',
  'collections.noFieldsYet': 'Nenhum campo personalizado definido ainda.',
  'collections.deleteField': 'Excluir campo',
  'collections.textFormatLabel': 'Formato do texto',
  'collections.textFormatPlain': 'Simples',
  'collections.textFormatRich': 'Rico',
  'itemEditor.notFoundDesc':
      'Este item ou sua coleção pode ter sido excluído(a).',
  'itemEditor.generalDetails': 'Detalhes gerais ({name})',
  'itemEditor.imageTitleOptional': 'Título da imagem (opcional)',
  'itemEditor.coverAndExcerpt': 'Imagem de capa e resumo',
  'itemEditor.chooseFromGallery': 'Escolher da galeria',
  'itemEditor.chooseCoverDialogTitle': 'Escolher imagem de capa da galeria',
  'itemEditor.addGalleryImagesFirst':
      'Adicione imagens primeiro à galeria deste item.',
  'itemEditor.autoExcerptFallback':
      'O resumo é gerado automaticamente a partir do texto principal.',
  'itemEditor.defineTagsBtn': 'Definir etiquetas',
  'settings.readFileFailed': 'Não foi possível ler o arquivo selecionado.',
  'settings.appearanceTitle': 'Aparência do app (Modo claro / escuro)',
  'settings.appearanceSubtitle':
      'Altera o tema do painel de administração sem afetar seu site exportado.',
  'settings.appearanceFooter':
      'A preferência de aparência é salva localmente neste dispositivo.',
  'settings.langCodeHelpTitle': 'Guia de código de idioma',
  'settings.langCodeHelpDesc':
      'Código de idioma HTML padrão de duas letras (ex.: en para inglês, fa para persa) adicionado ao seu site exportado.',
  'preview.subtitleWithTheme':
      'Saída Hugo ao vivo ({theme}); inspecione páginas e rotas offline.',
  'preview.viewportDesktop': 'Visualização desktop',
  'preview.viewportTablet': 'Visualização tablet (768px)',
  'preview.viewportMobile': 'Visualização móvel (390px)',
  'preview.buildingHugo': 'Compilando pré-visualização Hugo real…',
  'preview.buildButton': 'Compilar pré-visualização Hugo',
  'publish.cfSubtitle':
      'Implantação estática incremental direta no Cloudflare Pages',
  'publish.activeAccount': 'Conta ativa: {name} ({mode})',
  'publish.cfAccountLabel': 'Conta Cloudflare',
  'publish.cfProjectLabel': 'Nome do projeto Cloudflare Pages',
  'publish.cfProjectHint': 'my-site (letras minúsculas, dígitos, hífens)',
  'publish.cfTokenGuideTitle':
      'Guia de token de API do Cloudflare (independente de domínio)',
  'publish.cfTokenStep1':
      '1. Na página de Tokens de API, clique em "Create Token" e depois em "Create Custom Token".',
  'publish.cfTokenStep2':
      '2. Adicione duas permissões: Account -> Cloudflare Pages -> Edit e Account -> Account Settings -> Read.',
  'publish.cfTokenStep3': '3. Copie o token gerado e cole no campo acima.',
  'publish.cfCreateTokenLink': 'Criar token no Cloudflare',
  'publish.cfLiveUrlLabel': 'URL ao vivo do site no Cloudflare Pages',
  'publish.cfPendingTitle': 'Projeto pronto para criar: {name}',
  'publish.cfPendingDesc':
      'Na primeira publicação, o projeto Cloudflare é criado e sua URL ao vivo aparece aqui.',
  'publish.cfTokenRequired': 'Digite seu token de API do Cloudflare.',
  'publish.cfTokenHint': 'Token de API do Cloudflare',
  'publish.advancedOptions': 'Opções avançadas',
  'publish.hideOptions': 'Ocultar opções',
  'publish.ghSubtitle':
      'Digite seu nome de usuário do GitHub para publicar seu site no GitHub Pages',
  'publish.ghConnectedAccount': 'Conta conectada: {name}',
  'publish.ghUsernameLabel': 'Nome de usuário do GitHub',
  'publish.ghUsernameHint': 'ex.: seu-usuario',
  'publish.ghUsernameRequired': 'Digite seu nome de usuário do GitHub.',
  'publish.ghConnectBtn': 'Conectar GitHub',
  'publish.ghLiveUrlLabel': 'URL ao vivo do site no GitHub Pages',
  'publish.ghPendingTitle':
      'Repositório pronto para criar: {target} (branch: {branch})',
  'publish.ghPendingDesc':
      'Na primeira publicação, o repositório e o GitHub Pages são criados automaticamente e a URL ao vivo aparece aqui.',
  'publish.arvanSubtitle':
      'Envio estático incremental para o ArvanCloud Object Storage com hospedagem de site estático',
  'publish.arvanConnectedKey': 'Chave conectada: {key}',
  'publish.arvanKeysRequired':
      'A chave de acesso e a chave secreta do ArvanCloud são obrigatórias.',
  'publish.arvanGuideTitle': 'Guia de chaves do ArvanCloud',
  'publish.arvanStep1': '1. Abra o painel do ArvanCloud Object Storage.',
  'publish.arvanStep2':
      '2. Crie uma chave de acesso e uma chave secreta em Chaves de acesso e insira-as acima.',
  'publish.arvanPanelLink': 'Abrir painel do ArvanCloud',
  'publish.arvanCustomRegion': 'URL de endpoint personalizado',
  'publish.arvanLiveUrlLabel': 'URL ao vivo do site no ArvanCloud',
  'publish.arvanPendingTitle':
      'Bucket pronto para criar: {bucket} ({endpoint})',
  'publish.arvanPendingDesc':
      'Na primeira publicação, o bucket e a hospedagem web estática são configurados automaticamente.',
  'publish.ftpSubtitle':
      'Sincronização incremental direta com hospedagem compartilhada ou servidores privados',
  'publish.ftpConfiguredServer': 'Servidor ativo: {host}:{port} ({path})',
  'publish.ftpConfiguredBadge': 'Configurado',
  'publish.ftpRequired': 'Host, nome de usuário e senha FTP são obrigatórios.',
  'publish.ftpPassUpdate': 'Senha FTP (digite para alterar)',
  'publish.ftpPublicUrlLabel': 'URL pública do site (opcional)',
  'publish.ftpLiveUrlLabel': 'URL ao vivo do site via FTP',
  'publish.resultDestination': 'Destino: {name}',
  'publish.resultTitle': 'Resultado da publicação',
  'publish.resultDefaultMsg': 'Site publicado com sucesso.',
  'publish.backupAfterPublishTitle': 'Backup privado no GitHub',
  'publish.backupAfterPublishSuccess':
      'Instantâneo do projeto salvo em {repo} após a publicação.',
  'publish.backupAfterPublishUnchanged':
      'O instantâneo do projeto não mudou desde o último backup bem-sucedido; nenhum arquivo adicional foi gravado.',
  'publish.backupAfterPublishFailed':
      'O site foi publicado, mas o backup privado no GitHub não foi concluído. Corrija o problema abaixo e tente novamente apenas o backup — o site não será publicado novamente.',
  'publish.backupRetryBtn': 'Tentar backup novamente',
  'publish.statTotal': 'Total de arquivos: {count}',
  'publish.statUploaded': 'Enviados: {count}',
  'publish.statUnchanged': 'Inalterados: {count}',
  'publish.statDeleted': 'Excluídos: {count}',
  'publish.ghSignInBtn': 'Entrar com o GitHub',
  'publish.ghModeOAuth': 'Login rápido (OAuth)',
  'publish.ghModeToken': 'Token de acesso',
  'publish.ghModeUsername': 'Nome de usuário público',
  'publish.ghTokenLabel': 'Token de acesso pessoal do GitHub',
  'publish.ghTokenHint': 'github_pat_... ou ghp_...',
  'publish.ghTokenRequired': 'Digite seu token de acesso pessoal do GitHub.',
  'publish.ghSelectRepoTitle': 'Selecionar repositório',
  'publish.ghSearchReposHint': 'Pesquisar seus repositórios...',
  'publish.ghNoReposMatch': 'Nenhum repositório correspondente encontrado.',
  'publish.ghPublicBadge': 'Público',
  'publish.ghNewRepoBtn': 'Novo repositório',
  'publish.ghCreateRepoTitle': 'Criar repositório no GitHub',
  'publish.ghCreateRepoNameLabel': 'Nome do repositório',
  'publish.ghCreateRepoPrivateLabel': 'Repositório privado',
  'publish.ghCreateRepoSubmit': 'Criar e selecionar',
  'publish.ghOAuthNotConfiguredHint':
      'Para ativar o login em 1 clique no GitHub neste servidor, defina GITHUB_OAUTH_CLIENT_ID e GITHUB_OAUTH_CLIENT_SECRET com esta URL de callback de autorização:',
  'publish.ghPublicUsernameReadOnlyNote':
      'Conectado apenas com nome de usuário público — você pode navegar por repositórios públicos. Entre com o GitHub ou use um token de acesso para acessar repositórios privados e publicar diretamente.',

  // AI Workflow Chat Intros & Actions
  'ai.themeWorkflowIntro':
      'Descreva o estilo visual, as cores, a tipografia e o clima de layout do tema do seu site. Vou refinar a especificação com você antes de criar.',
  'ai.buildThemeAction': 'Criar e aplicar tema',
  'ai.pageWorkflowIntro':
      'Conte-me o propósito desta página e quais seções ela precisa. Vou planejar o layout e os blocos com você.',
  'ai.buildPageAction': 'Criar página agora',
  'ai.collectionWorkflowIntro':
      'Descreva as coleções desejadas (ex.: Projetos, Artigos, Galeria) ou cole JSON/CSV/notas brutos ao usar o modo Importar.',
  'ai.buildCollectionAction': 'Criar coleções',

  // AI-Studio-Style GitHub Connection & Push/Update/Pull Sync
  'github.syncSectionTitle': 'Sincronização de fonte e dados do GitHub',
  'github.syncSectionSubtitle':
      'Envie a fonte do seu tema e os dados do site para o GitHub, confirme atualizações ou baixe alterações remotas a qualquer momento.',
  'github.syncBranchLabel': 'Branch de sincronização da fonte',
  'github.commitMsgLabel': 'Mensagem de commit (opcional)',
  'github.commitMsgHint':
      'Atualizar fonte do tema e dados do site via Asan Studio',
  'github.pushUpdateBtn': 'Enviar / Atualizar para o GitHub',
  'github.pullBtn': 'Baixar do GitHub',
  'github.checkSyncBtn': 'Verificar status de sincronização',
  'github.statusUpToDate':
      'Sincronizado com o GitHub ({count} arquivos inalterados)',
  'github.statusChangesReady':
      '{count} alteração(ões) local(is) pronta(s) para enviar',
  'github.statusNewRepo':
      'O repositório "{repo}" será criado no primeiro envio',
  'github.statusNewBranch':
      'A branch "{branch}" será inicializada no primeiro envio',
  'github.lastCommitInfo': 'Commit mais recente em {branch}: {msg}',
  'github.createPrivateRepoOnPush': 'Criar como repositório privado se novo',
  'github.pullConfirmTitle': 'Baixar alterações do GitHub?',
  'github.pullConfirmDesc':
      'Isso busca a fonte mais recente do tema e o conteúdo do site de {repo} ({branch}) e atualiza seu studio local.',
  'github.pullConfirmAction': 'Baixar e aplicar',
  'github.pullSuccess':
      'Fonte mais recente do tema e dados do site baixados de {repo} ({branch}).',
  'github.pullEmptyError':
      'Nenhum tema do Asan Studio ou dado de backup foi encontrado na branch selecionada do GitHub.',
  'github.createTokenLink': 'Criar token do GitHub (escopos pré-preenchidos)',
  'github.copyCallbackUrl': 'Copiar URL de callback',
  'github.callbackCopied': 'URL de callback copiada.',
  'github.openRepoLink': 'Abrir no GitHub',
  'github.syncPushPullHint':
      'Entre com o GitHub ou conecte um token de acesso para enviar atualizações, baixar alterações e publicar repositórios privados ou públicos.',
  'github.includesBothHint':
      'Inclui o tema ativo ({theme}) + páginas, coleções e mídia.',
  'github.tabPush': 'Enviar / Atualizar',
  'github.tabPull': 'Baixar alterações',
  'github.panelTitle': 'Sincronização do GitHub',
  'github.signInHeading': 'Entrar no GitHub',
  'github.signInBody':
      'Entrar no GitHub oferece armazenamento organizado para seus temas e dados do site, sincronização perfeita e publicação em um clique no GitHub Pages.',
  'github.signInContinueBtn': 'Entrar no GitHub para continuar',
  'github.grantAccessBtn': 'Conceder acesso aos repositórios',
  'github.manageAccessBtn': 'Gerenciar acesso aos repositórios',
  'github.accountLabel': 'Conta do GitHub',
  'github.switchAccount': 'Trocar de conta',
  'github.repositoriesLabel': 'Repositório',
  'github.backupDestinationHint':
      'Escolha um repositório para os backups. O backup exige um repositório privado onde sua conta tenha permissão de escrita.',
  'github.backupViaSettingsBtn': 'Configurar backup privado nas Configurações',
  'github.newRepoNameLabel': 'Nome do novo repositório',
  'github.createRepoBtn': 'Criar repositório',
  'github.syncHeading': 'Sincronizar com o GitHub',
  'github.bidirectionalNote':
      'Alterações do Asan Studio serão sincronizadas com o GitHub, e vice-versa.',
  'github.manualOAuthTitle': 'Concluir login no GitHub',
  'github.manualOAuthDesc':
      'Se você aprovou o acesso ao GitHub no navegador, mas não retornou automaticamente, cole o link de callback abaixo:',
  'github.manualOAuthLabel': 'Link de callback do GitHub',
  'github.manualOAuthBtn': 'Concluir login',
  'github.repositoryDnsError': 'Não foi possível resolver o endereço do GitHub. Verifique o DNS ou VPN e tente novamente.',
  'github.repositoryNetworkError': 'Não foi possível conectar ao GitHub. Verifique a conexão ou VPN e tente novamente.',
  'github.repositoryTimeoutError': 'A solicitação ao GitHub excedeu o tempo limite. Verifique a conexão e tente novamente.',
  'github.repositoryRateLimitError': 'O limite de solicitações do GitHub foi atingido. Aguarde antes de tentar novamente.',
  'github.repositoryHttpError': 'O GitHub retornou HTTP {status}. Tente novamente mais tarde.',
  'github.repositoryInvalidResponse': 'O GitHub retornou uma resposta inesperada. Verifique o repositório e tente novamente.',
  'github.signInNetworkError': 'Não foi possível acessar o GitHub. Verifique a conexão à Internet ou VPN e entre novamente.',
  'github.deviceTitle': 'Conectar GitHub',
  'github.deviceInstructions':
      'Abra o GitHub e digite este código único para autorizar o Asan Studio:',
  'github.copyDeviceCode': 'Copiar código',
  'github.deviceCodeCopied': 'Código de verificação do GitHub copiado.',
  'github.openVerificationPage': 'Abrir GitHub',
  'github.deviceLaunchFailed':
      'Não foi possível abrir o GitHub. Copie o código e abra a página de verificação manualmente.',
  'github.repoCreatedMsg': 'Repositório "{repo}" criado e selecionado.',
  'githubSource.createTitle': 'Criar nova origem',
  'githubSource.selectedSummary':
      'Selecionado: {repo} · branch padrão {branch}',
  'githubSource.empty': 'Nenhum repositório encontrado para esta conta ainda.',
  'githubSource.noPrivateRepos':
      'Nenhum repositório privado com permissão de escrita encontrado. Crie um abaixo.',
  'githubSource.createFailed': 'Não foi possível criar o repositório.',
  'githubSource.themeSourceBadge': 'Origem do tema',
  'githubSource.backupEmpty':
      'Nenhum repositório encontrado para esta conta. Crie um repositório privado abaixo para fazer backup do seu site.',
  'githubSource.backupRepoUnusable':
      '"{repo}" não pode ser usado para backup. Escolha um repositório privado com permissão de escrita ou crie um abaixo.',
  'githubSource.repoScopeWarning':
      'O aplicativo OAuth do GitHub não recebeu o escopo repo. Alguns repositórios privados podem não aparecer. Reconecte a conta e autorize o acesso aos repositórios.',
  'githubSource.ssoWarning':
      'O GitHub informa restrições de SSO da organização. Autorize o acesso via SSO para ver os repositórios da organização.',
  'githubSource.appPendingOrgApprovalWarning':
      'Se a organização exigir aprovação, peça a um proprietário que aprove a instalação do Asan Studio no GitHub. Depois, volte e atualize a lista.',
  'githubSource.appNotInstalledWarning':
      'O aplicativo GitHub do Asan Studio não está instalado nesta conta. Instale-o, conceda acesso aos repositórios e atualize a lista. Tokens de GitHub App não usam o escopo OAuth repo.',
  'githubSource.appInstallationUnverifiedWarning':
      'O GitHub não conseguiu verificar a instalação. Confira se o aplicativo está instalado nesta conta e tem permissão de leitura de Metadata e de gravação de Contents.',
  'githubSource.appRepositoryAccessWarning':
      'O aplicativo GitHub não vê nenhum repositório privado com acesso de gravação. Confira os repositórios selecionados na instalação e autorize a leitura de Metadata e a gravação de Contents.',
};
