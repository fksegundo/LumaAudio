// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'LumaAudio';

  @override
  String get navHome => 'Início';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navLibrary => 'Biblioteca';

  @override
  String get navStats => 'Estatísticas';

  @override
  String get greetingMorning => 'Bom dia';

  @override
  String get greetingAfternoon => 'Boa tarde';

  @override
  String get greetingEvening => 'Boa noite';

  @override
  String get actionImportSpotify => 'Trazer do\nSpotify';

  @override
  String get actionCreateAi => 'Criar com\nIA';

  @override
  String get tooltipCreateAiPlaylist => 'Criar playlist com IA';

  @override
  String get tooltipImportSpotify => 'Importar do Spotify';

  @override
  String get tooltipRefreshRecommendations => 'Atualizar recomendações';

  @override
  String get tooltipSaveAsPlaylist => 'Salvar como playlist';

  @override
  String get tooltipAbout => 'Sobre o LumaAudio';

  @override
  String get tooltipNewPlaylist => 'Nova Playlist';

  @override
  String get tooltipSyncedLyrics => 'Letras sincronizadas';

  @override
  String get tooltipFollowRemove => 'Remover dos favoritos';

  @override
  String get tooltipFavoriteAlbum => 'Favoritar álbum';

  @override
  String get tooltipAddToPlaylist => 'Adicionar à playlist';

  @override
  String get tooltipUpdateFromSpotify => 'Atualizar do Spotify';

  @override
  String get tooltipDeletePlaylist => 'Excluir playlist';

  @override
  String get tooltipDownloadPlaylist => 'Baixar playlist inteira';

  @override
  String get tooltipShuffle => 'Reprodução aleatória';

  @override
  String get homeYourPlaylists => 'Suas Playlists';

  @override
  String get homeArtists => 'Artistas';

  @override
  String get homeMadeForYou => 'Feito para você';

  @override
  String get homeAnalyzingProfile => 'Analisando seu perfil musical...';

  @override
  String get homeRecommendationsUnavailable =>
      'Recomendações indisponíveis agora.';

  @override
  String get homeDiscoverForYou => 'Descobertas para você';

  @override
  String get homeAvailableOffline => 'Disponíveis Offline';

  @override
  String get homeRecent => 'Recentes';

  @override
  String homeAiRefreshError(String error) {
    return 'Erro ao atualizar recomendações: $error';
  }

  @override
  String homePlaylistSaved(String name) {
    return 'Playlist \"$name\" salva na Biblioteca!';
  }

  @override
  String homeTrackCount(int count) {
    return '$count músicas';
  }

  @override
  String get retry => 'Tentar';

  @override
  String get searchTitle => 'Buscar';

  @override
  String get searchHint => 'Músicas, álbuns, artistas...';

  @override
  String get searchTabSongs => 'Músicas';

  @override
  String get searchTabAlbums => 'Álbuns';

  @override
  String get searchTabArtists => 'Artistas';

  @override
  String get searchEmpty => 'Busque músicas, álbuns ou artistas';

  @override
  String searchError(String error) {
    return 'Erro ao buscar: $error';
  }

  @override
  String get searchAddToQueue => 'Adicionar à fila';

  @override
  String searchAddedToQueue(String title) {
    return '\"$title\" adicionada à fila';
  }

  @override
  String get searchToggleLike => 'Curtir / Descurtir';

  @override
  String get searchAddToPlaylist => 'Adicionar a uma playlist';

  @override
  String get searchGoToArtist => 'Ir para o artista';

  @override
  String get searchAddToPlaylistTitle => 'Adicionar à Playlist';

  @override
  String get searchCreatePlaylistFirst =>
      'Crie uma playlist na Biblioteca primeiro.';

  @override
  String searchAddedToPlaylist(String name) {
    return 'Adicionada em \"$name\"';
  }

  @override
  String get libraryTitle => 'Sua Biblioteca';

  @override
  String get libraryFilterAll => 'Todos';

  @override
  String get libraryFilterPlaylists => 'Playlists';

  @override
  String get libraryFilterAlbums => 'Álbuns';

  @override
  String get libraryFilterArtists => 'Artistas';

  @override
  String get libraryFilterLiked => 'Curtidas';

  @override
  String get libraryFilterOffline => 'Offline';

  @override
  String get libraryWifiOnly => 'Baixar apenas no Wi-Fi';

  @override
  String get libraryNewPlaylist => 'Nova Playlist';

  @override
  String get libraryPlaylistNameHint => 'Nome da playlist';

  @override
  String get cancel => 'Cancelar';

  @override
  String get create => 'Criar';

  @override
  String get libraryImportSpotifyTitle => 'Importar playlist do Spotify';

  @override
  String get libraryImportSpotifySubtitle => 'Link público ou CSV';

  @override
  String libraryTracksCount(int count) {
    return '$count músicas';
  }

  @override
  String get libraryNoFavAlbums =>
      'Nenhum álbum favoritado ainda.\nBusque um álbum na aba Buscar.';

  @override
  String get libraryFavAlbumsHeader => 'Álbuns Favoritos';

  @override
  String get libraryAlbumLabel => 'Álbum';

  @override
  String get libraryNoFavArtists =>
      'Nenhum artista favoritado ainda.\nBusque um artista na aba Buscar.';

  @override
  String get libraryFavArtistsHeader => 'Artistas Favoritos';

  @override
  String get libraryArtistLabel => 'Artista';

  @override
  String get libraryNoLikedTracks => 'Nenhuma música curtida ainda.';

  @override
  String get libraryNoOfflineTracks =>
      'Nenhuma música baixada para modo offline.';

  @override
  String libraryWaitingWifi(int count) {
    return 'Aguardando Wi-Fi ($count na fila)';
  }

  @override
  String libraryDownloadingTrack(String title, int percent) {
    return 'Baixando \"$title\" • $percent%';
  }

  @override
  String libraryQueuedDownloads(int count) {
    return '$count download(s) na fila';
  }

  @override
  String libraryFailedDownloads(int count) {
    return '$count download(s) falharam';
  }

  @override
  String get aboutDisclaimerTitle => 'Aviso de não afiliação';

  @override
  String get aboutDisclaimerBody =>
      'O LumaAudio é um projeto independente e open-source. Não é afiliado, endossado ou patrocinado pelo YouTube, Google ou Spotify. Todas as marcas registradas pertencem aos seus respectivos proprietários.';

  @override
  String get aboutLicenseTitle => 'Licença';

  @override
  String get aboutLicenseBody =>
      'Distribuído sob a licença GNU General Public License v3.0 (GPL-3.0).';

  @override
  String get playerNowPlaying => 'Tocando agora';

  @override
  String get playerOffline => 'Offline';

  @override
  String get playerStreamingHd => 'Streaming • HD';

  @override
  String get playerQueueTitle => 'Fila de Reprodução';

  @override
  String get lyricsLoading => 'Buscando letra sincronizada...';

  @override
  String get lyricsError => 'Não foi possível carregar a letra agora.';

  @override
  String get lyricsUnavailable => 'Letra não disponível para esta faixa.';

  @override
  String get lyricsVideoCaptions => 'Legendas do vídeo';

  @override
  String get lyricsApproximate => 'Sincronização aproximada';

  @override
  String get lyricsPlaybackVersionWarning =>
      'O áudio foi substituído por outra gravação. A letra pode não acompanhar.';

  @override
  String get lyricsTimingWarning =>
      'A letra pode não acompanhar esta gravação.';

  @override
  String get lyricsCaptionWarning =>
      'As legendas podem conter erros ou diferenças de sincronização.';

  @override
  String get lyricsVersionUnavailable =>
      'Letra sincronizada indisponível para esta versão.';

  @override
  String get lyricsUnsynced => 'Letra sem sincronização';

  @override
  String get lyricsSyncedBadge => 'Karaokê sincronizado';

  @override
  String get lyricsTapToSeek => 'Toque para avançar';

  @override
  String artistLoadError(String error) {
    return 'Erro ao carregar artista: $error';
  }

  @override
  String get artistNotFound => 'Artista não encontrado.';

  @override
  String get artistFollow => 'Seguir';

  @override
  String get artistFollowing => 'Seguindo';

  @override
  String get artistPopular => 'Populares';

  @override
  String get artistAlbumsAndSingles => 'Álbuns e Singles';

  @override
  String albumLoadError(String error) {
    return 'Erro ao carregar álbum: $error';
  }

  @override
  String get albumNotFound => 'Álbum não encontrado.';

  @override
  String get albumAddToLibrary => 'Adicionar álbum à Biblioteca';

  @override
  String get albumSaveAsNewPlaylist => 'Salvar como nova playlist';

  @override
  String albumSavedAsPlaylist(String name) {
    return 'Álbum salvo como playlist \"$name\"!';
  }

  @override
  String albumAddedToPlaylist(String name) {
    return 'Álbum adicionado em \"$name\"!';
  }

  @override
  String albumTracksCount(int count) {
    return '$count faixas';
  }

  @override
  String get play => 'Tocar';

  @override
  String get saveToLibrary => 'Salvar na Biblioteca';

  @override
  String get playlistShuffle => 'Aleatório';

  @override
  String get playlistEmpty => 'Esta playlist está vazia.';

  @override
  String get playlistSearchAnotherVersion => 'Buscar outra versão da faixa';

  @override
  String get playlistReplaceVersion => 'Trocar versão da faixa';

  @override
  String get playlistRemoveTrack => 'Remover da playlist';

  @override
  String get playlistQueuedOffline =>
      'Playlist adicionada à fila de downloads offline.';

  @override
  String playlistSummary(int total, int offline) {
    return '$total músicas • $offline offline';
  }

  @override
  String get playlistOriginSpotify => 'Origem: Spotify';

  @override
  String playlistSynced(int added, int reused) {
    return 'Sincronizado: +$added novas, $reused mantidas.';
  }

  @override
  String playlistSyncError(String error) {
    return 'Erro ao sincronizar: $error';
  }

  @override
  String get playlistRecTitle => 'Recomendado para esta playlist';

  @override
  String get playlistRecSubtitle =>
      'Sugestões inteligentes com base nas suas músicas';

  @override
  String get playlistRecRefresh => 'Atualizar';

  @override
  String get playlistRecUnavailable =>
      'Sugestões indisponíveis no momento. Toque em Atualizar.';

  @override
  String get playlistRecEmpty =>
      'Toque em Atualizar para buscar novas sugestões.';

  @override
  String playlistRecAdded(String title) {
    return '\"$title\" adicionada à playlist!';
  }

  @override
  String playlistRecError(String error) {
    return 'Erro ao buscar sugestões: $error';
  }

  @override
  String get statsTitle => 'Estatísticas';

  @override
  String get statsAllTime => 'Todo o período';

  @override
  String get statsAllChip => 'Tudo';

  @override
  String statsLoadError(String error) {
    return 'Erro ao carregar estatísticas: $error';
  }

  @override
  String get statsEmptyAll => 'Nenhuma música ouvida ainda';

  @override
  String statsEmptyMonth(String period) {
    return 'Sem reproduções em $period';
  }

  @override
  String get statsEmptySubtitle =>
      'Ouça suas músicas favoritas para acompanhar seu tempo ouvido, top artistas e faixas mais tocadas.';

  @override
  String get statsTotalTime => 'Tempo total ouvido';

  @override
  String get statsMonthTime => 'Tempo ouvido no mês';

  @override
  String statsRecordedPlays(int count) {
    return '$count reproduções registradas';
  }

  @override
  String get statsKpiPlays => 'Reproduções';

  @override
  String get statsKpiArtists => 'Artistas';

  @override
  String get statsKpiTracks => 'Músicas';

  @override
  String get statsTopArtists => 'Artistas mais ouvidos';

  @override
  String get statsTopTracks => 'Músicas mais ouvidas';

  @override
  String get statsWhenYouListen => 'Quando você mais ouve';

  @override
  String get onboardingSkip => 'Pular';

  @override
  String get onboardingNext => 'Próximo';

  @override
  String get onboardingStart => 'Começar';

  @override
  String get onboardingSlide1Title => 'Seu som, sem limites';

  @override
  String get onboardingSlide1Subtitle =>
      'Descubra músicas, álbuns e artistas com reprodução em segundo plano, Bluetooth e letras sincronizadas no estilo karaokê.';

  @override
  String get onboardingSlide2Title => 'Traga suas playlists do Spotify';

  @override
  String get onboardingSlide2Subtitle =>
      'Cole um link público ou importe CSV do Exportify / Soundiiz. Re-importar atualiza sem duplicar.';

  @override
  String get onboardingSlide3Title => 'Offline e playlists sob medida';

  @override
  String get onboardingSlide3Subtitle =>
      'Baixe faixas e playlists com acompanhamento em porcentagem e receba mixes inteligentes baseados no seu gosto.';

  @override
  String get importTitle => 'Importar do Spotify';

  @override
  String get importSubtitle =>
      'Re-importar o mesmo link atualiza a playlist sem duplicar.';

  @override
  String get importTabUrl => 'Link Público';

  @override
  String get importTabCsv => 'Arquivo CSV';

  @override
  String get importButton => 'Importar Playlist';

  @override
  String get importCsvNameHint => 'Nome da playlist (opcional)';

  @override
  String get importChooseCsv => 'Escolher CSV (Exportify / Soundiiz)';

  @override
  String get importEmptyUrlError =>
      'Cole o link de uma playlist pública do Spotify.';

  @override
  String get importFileReadError =>
      'Não foi possível ler o arquivo selecionado.';

  @override
  String importCsvReadError(String error) {
    return 'Erro ao ler CSV: $error';
  }

  @override
  String importDone(int added, int reused) {
    return 'Concluído! +$added adicionadas, $reused reaproveitadas';
  }

  @override
  String importToReview(int count) {
    return '$count para revisar';
  }

  @override
  String importOpenPlaylist(String name) {
    return 'Abrir \"$name\"';
  }

  @override
  String get aiSheetTitle => 'Criar Playlist com IA';

  @override
  String get aiSheetSubtitle =>
      'Cria uma playlist sob medida a partir do seu gosto e histórico.';

  @override
  String get aiPresetWorkout => 'Treino pesado';

  @override
  String get aiPresetFocus => 'Foco & Estudo';

  @override
  String get aiPresetRoadTrip => 'Road Trip';

  @override
  String get aiPresetNightChill => 'Chill noturno';

  @override
  String get aiPresetIndie => 'Descobertas indie';

  @override
  String get aiPresetParty => 'Sextou';

  @override
  String get aiPromptHint =>
      'Ex.: Rock nacional anos 90 para dirigir à noite...';

  @override
  String get aiPromptEmptyError => 'Descreva o clima ou estilo da playlist.';

  @override
  String aiCreateError(String error) {
    return 'Não foi possível criar a playlist: $error';
  }

  @override
  String get aiCreating => 'Criando com IA...';

  @override
  String get aiGenerate => 'Gerar Playlist';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonSave => 'Salvar';

  @override
  String get commonClose => 'Fechar';

  @override
  String get sleepTimerTitle => 'Timer para dormir';

  @override
  String get sleepTimerShort => 'Timer';

  @override
  String get sleepTimerEndShort => 'Fim';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes minutos';
  }

  @override
  String get sleepTimerEndOfTrack => 'Ao fim da faixa atual';

  @override
  String get sleepTimerCancel => 'Desativar timer';

  @override
  String get queueSaveAsPlaylist => 'Salvar fila como playlist';

  @override
  String get queueRemove => 'Remover da fila';

  @override
  String get queueClear => 'Limpar próximas da fila';

  @override
  String queuePlayNextAdded(String title) {
    return '\"$title\" tocará a seguir';
  }

  @override
  String get importModeSync => 'Sincronizar';

  @override
  String get importModeCopy => 'Copiar';

  @override
  String get settingsTitle => 'Configurações';

  @override
  String get settingsSectionSearch => 'Pesquisa';

  @override
  String get settingsSearchIncludeVideos => 'Incluir vídeos na pesquisa';

  @override
  String get settingsSearchIncludeVideosDescription =>
      'Adiciona clipes e gravações ao vivo aos resultados de músicas.';

  @override
  String get settingsSectionDownloads => 'Downloads';

  @override
  String get settingsSectionLanguage => 'Idioma';

  @override
  String get settingsLanguageLabel => 'Idioma do aplicativo';

  @override
  String get settingsLanguageSystem => 'Padrão do sistema';

  @override
  String get settingsSectionPrivacyAi => 'Privacidade e IA Opcional';

  @override
  String get settingsAiOptInTitle => 'Ativar recomendações com IA (OpenRouter)';

  @override
  String get settingsAiOptInSubtitle =>
      'Desativado por padrão. Quando ativado, envia um resumo do seu perfil musical ao OpenRouter usando sua própria chave.';

  @override
  String get settingsAiKeyTitle => 'Chave de API do OpenRouter';

  @override
  String get settingsAiKeyHint =>
      'Salva apenas localmente no aparelho. Deixe vazio para remover.';

  @override
  String get settingsAiKeyConfigured => 'Chave configurada';

  @override
  String get settingsAiKeyNotSet => 'Não configurada';

  @override
  String get settingsSectionBackup => 'Backup e Restauração';

  @override
  String get settingsBackupExport => 'Exportar biblioteca (.json)';

  @override
  String get settingsBackupExportSubtitle =>
      'Salva playlists, curtidas, favoritos e histórico';

  @override
  String get settingsBackupImport => 'Importar backup (.json)';

  @override
  String get settingsBackupImportSubtitle =>
      'Restaura playlists e biblioteca de um arquivo de backup';

  @override
  String settingsBackupExportSuccess(String path) {
    return 'Backup salvo em: $path';
  }

  @override
  String settingsBackupImportSuccess(int tracks, int playlists) {
    return 'Restauradas $tracks músicas e $playlists playlists!';
  }

  @override
  String settingsBackupError(String error) {
    return 'Erro no backup: $error';
  }

  @override
  String get settingsSectionAbout => 'Sobre e Atualizações';

  @override
  String get settingsCheckUpdates => 'Verificar atualizações';

  @override
  String get settingsAutoUpdateCheckTitle =>
      'Verificar atualizações automaticamente';

  @override
  String get settingsAutoUpdateCheckSubtitle =>
      'Consulta o GitHub ao abrir o app para avisar sobre novas versões.';

  @override
  String get settingsUpdateCheckFailed =>
      'Não foi possível verificar atualizações agora.';

  @override
  String settingsUpdateAvailableTitle(String version) {
    return 'Nova versão disponível ($version)';
  }

  @override
  String get settingsUpdateCopyLink => 'Copiar link de download';

  @override
  String get settingsUpdateLinkCopied => 'Link da release copiado!';

  @override
  String settingsUpdateUpToDate(String version) {
    return 'Você já está na versão mais recente (v$version).';
  }

  @override
  String get radioShort => 'Rádio';

  @override
  String get statsWrappedChip => 'Wrapped';

  @override
  String statsWrappedTitle(int year) {
    return 'Wrapped $year';
  }

  @override
  String get eqTitle => 'Equalizador e Efeitos de Áudio';

  @override
  String get eqSubtitle => 'EQ de 5 bandas, normalização e crossfade';

  @override
  String get eqShort => 'EQ';

  @override
  String get eqReset => 'Resetar';

  @override
  String get eqLoudness => 'Reforço de volume (Loudness)';

  @override
  String get eqCrossfade => 'Crossfade entre faixas';

  @override
  String get eqOff => 'Desligado';

  @override
  String get localAudioImportTooltip => 'Importar arquivos de áudio locais';

  @override
  String localAudioImported(int count) {
    return '$count arquivo(s) de áudio local importado(s)!';
  }

  @override
  String localAudioImportError(String error) {
    return 'Erro ao importar áudio local: $error';
  }

  @override
  String get onboardingSlide4Title => '100% Local e Privado por Padrão';

  @override
  String get onboardingSlide4Subtitle =>
      'Mixes diários, Rádio Infinita, equalizador e estatísticas rodam localmente no seu aparelho. A IA opcional via OpenRouter vem desativada e você decide se quer usar.';

  @override
  String get onboardingAiToggleTitle => 'Ativar IA opcional (OpenRouter)';

  @override
  String get onboardingAiToggleSubtitle =>
      'Usa sua própria chave de API (ajustável a qualquer momento em Configurações).';

  @override
  String get watchVideo => 'Ver vídeo desta música';

  @override
  String get audioOnly => 'Somente áudio';

  @override
  String get videoUnavailable => 'Vídeo indisponível · Voltar ao áudio';

  @override
  String get lyricsSourceLanguage => 'Idioma da letra';

  @override
  String get detectLanguage => 'Detectar automaticamente';

  @override
  String get translateLyrics => 'Traduzir letra';

  @override
  String get windowMinimize => 'Minimizar';

  @override
  String get windowMaximize => 'Maximizar ou restaurar';

  @override
  String get lyricsPanel => 'Letra';

  @override
  String get queuePanel => 'Fila';

  @override
  String get translationFailed =>
      'Não foi possível traduzir agora. Tente novamente.';

  @override
  String get sameLanguage => 'A letra já está no idioma do app';

  @override
  String get hideTranslation => 'Ocultar tradução';

  @override
  String get localFiles => 'Arquivos locais';

  @override
  String get downloadRemove => 'Remover download';

  @override
  String get downloadSave => 'Baixar offline';

  @override
  String get playbackFailed => 'Erro ao reproduzir';

  @override
  String get homeSeeAll => 'Ver todas';

  @override
  String get coverEditorTitle => 'Editar capa';

  @override
  String get coverSidebarPreview => 'Na barra lateral';

  @override
  String get coverModeImage => 'Imagem';

  @override
  String get coverModeIcon => 'Ícone';

  @override
  String get coverModeMosaic => 'Mosaico';

  @override
  String get coverPickIcon => 'Escolha um ícone';

  @override
  String get coverBackgroundColor => 'Cor de fundo';

  @override
  String get coverTexture => 'Textura';

  @override
  String get coverTextureGrain => 'Granulado';

  @override
  String get coverTextureRadial => 'Brilho radial';

  @override
  String get coverTextureWaves => 'Ondas';

  @override
  String get coverTextureSmooth => 'Gradiente suave';

  @override
  String get coverChooseImage => 'Escolher imagem do dispositivo';

  @override
  String get coverImageHint =>
      'Copiada para o armazenamento do app para funcionar offline.';

  @override
  String coverMosaicReady(int count) {
    return 'Mosaico 2×2 montado com até 4 capas de álbum ($count disponíveis).';
  }

  @override
  String get coverMosaicEmpty =>
      'Adicione músicas à playlist para montar automaticamente o mosaico de até 4 capas.';

  @override
  String get coverRestoreDefault => 'Restaurar padrão';

  @override
  String get coverSaveButton => 'Salvar capa';

  @override
  String get playlistMenuTitle => 'Playlist';

  @override
  String get playlistMenuImportTab => 'Importar';

  @override
  String get playlistSeedCoverHint =>
      'Uma capa única é gerada automaticamente pelo nome — editável a qualquer momento.';

  @override
  String get importAnyUrlSubtitle =>
      'Cole um link público de playlist do Spotify, YouTube ou YouTube Music.';

  @override
  String get importAnyUrlHint => 'Link de playlist do Spotify ou YouTube...';

  @override
  String get importAnyUrlError =>
      'Cole um link de playlist do Spotify ou YouTube.';

  @override
  String addedToPlaylistNamed(String playlist) {
    return 'Adicionada a \"$playlist\"';
  }

  @override
  String get playlistRecLocalSubtitle =>
      'Sugestões locais com base nas suas músicas';
}
