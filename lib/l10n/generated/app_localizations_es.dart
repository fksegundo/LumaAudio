// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'LumaAudio';

  @override
  String get navHome => 'Inicio';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navLibrary => 'Biblioteca';

  @override
  String get navStats => 'Estadísticas';

  @override
  String get greetingMorning => 'Buenos días';

  @override
  String get greetingAfternoon => 'Buenas tardes';

  @override
  String get greetingEvening => 'Buenas noches';

  @override
  String get actionImportSpotify => 'Traer de\nSpotify';

  @override
  String get actionCreateAi => 'Crear con\nIA';

  @override
  String get tooltipCreateAiPlaylist => 'Crear playlist con IA';

  @override
  String get tooltipImportSpotify => 'Importar de Spotify';

  @override
  String get tooltipRefreshRecommendations => 'Actualizar recomendaciones';

  @override
  String get tooltipSaveAsPlaylist => 'Guardar como playlist';

  @override
  String get tooltipAbout => 'Acerca de LumaAudio';

  @override
  String get tooltipNewPlaylist => 'Nueva Playlist';

  @override
  String get tooltipSyncedLyrics => 'Letras sincronizadas';

  @override
  String get tooltipFollowRemove => 'Quitar de favoritos';

  @override
  String get tooltipFavoriteAlbum => 'Álbum favorito';

  @override
  String get tooltipAddToPlaylist => 'Añadir a playlist';

  @override
  String get tooltipUpdateFromSpotify => 'Sincronizar desde Spotify';

  @override
  String get tooltipDeletePlaylist => 'Eliminar playlist';

  @override
  String get tooltipDownloadPlaylist => 'Descargar playlist completa';

  @override
  String get tooltipShuffle => 'Aleatorio';

  @override
  String get homeYourPlaylists => 'Tus Playlists';

  @override
  String get homeArtists => 'Artistas';

  @override
  String get homeMadeForYou => 'Hecho para ti';

  @override
  String get homeAnalyzingProfile => 'Analizando tu perfil musical...';

  @override
  String get homeRecommendationsUnavailable =>
      'Recomendaciones no disponibles ahora.';

  @override
  String get homeDiscoverForYou => 'Descubrimientos para ti';

  @override
  String get homeAvailableOffline => 'Disponibles Offline';

  @override
  String get homeRecent => 'Recientes';

  @override
  String homeAiRefreshError(String error) {
    return 'Error al actualizar recomendaciones: $error';
  }

  @override
  String homePlaylistSaved(String name) {
    return '¡Playlist \"$name\" guardada en la Biblioteca!';
  }

  @override
  String homeTrackCount(int count) {
    return '$count canciones';
  }

  @override
  String get retry => 'Reintentar';

  @override
  String get searchTitle => 'Buscar';

  @override
  String get searchHint => 'Canciones, álbumes, artistas...';

  @override
  String get searchTabSongs => 'Canciones';

  @override
  String get searchTabAlbums => 'Álbumes';

  @override
  String get searchTabArtists => 'Artistas';

  @override
  String get searchEmpty => 'Busca canciones, álbumes o artistas';

  @override
  String searchError(String error) {
    return 'Error al buscar: $error';
  }

  @override
  String get searchAddToQueue => 'Añadir a la cola';

  @override
  String searchAddedToQueue(String title) {
    return '\"$title\" añadida a la cola';
  }

  @override
  String get searchToggleLike => 'Me gusta / Quitar';

  @override
  String get searchAddToPlaylist => 'Añadir a una playlist';

  @override
  String get searchGoToArtist => 'Ir al artista';

  @override
  String get searchAddToPlaylistTitle => 'Añadir a Playlist';

  @override
  String get searchCreatePlaylistFirst =>
      'Crea una playlist en la Biblioteca primero.';

  @override
  String searchAddedToPlaylist(String name) {
    return 'Añadida en \"$name\"';
  }

  @override
  String get libraryTitle => 'Tu Biblioteca';

  @override
  String get libraryFilterAll => 'Todo';

  @override
  String get libraryFilterPlaylists => 'Playlists';

  @override
  String get libraryFilterAlbums => 'Álbumes';

  @override
  String get libraryFilterArtists => 'Artistas';

  @override
  String get libraryFilterLiked => 'Favoritas';

  @override
  String get libraryFilterOffline => 'Offline';

  @override
  String get libraryWifiOnly => 'Descargar solo con Wi-Fi';

  @override
  String get libraryNewPlaylist => 'Nueva Playlist';

  @override
  String get libraryPlaylistNameHint => 'Nombre de la playlist';

  @override
  String get cancel => 'Cancelar';

  @override
  String get create => 'Crear';

  @override
  String get libraryImportSpotifyTitle => 'Importar playlist de Spotify';

  @override
  String get libraryImportSpotifySubtitle => 'Enlace público o CSV';

  @override
  String libraryTracksCount(int count) {
    return '$count canciones';
  }

  @override
  String get libraryNoFavAlbums =>
      'Aún no tienes álbumes favoritos.\nBusca un álbum en la pestaña Buscar.';

  @override
  String get libraryFavAlbumsHeader => 'Álbumes Favoritos';

  @override
  String get libraryAlbumLabel => 'Álbum';

  @override
  String get libraryNoFavArtists =>
      'Aún no tienes artistas favoritos.\nBusca un artista en la pestaña Buscar.';

  @override
  String get libraryFavArtistsHeader => 'Artistas Favoritos';

  @override
  String get libraryArtistLabel => 'Artista';

  @override
  String get libraryNoLikedTracks => 'Aún no tienes canciones favoritas.';

  @override
  String get libraryNoOfflineTracks =>
      'No hay canciones descargadas para modo offline.';

  @override
  String libraryWaitingWifi(int count) {
    return 'Esperando Wi-Fi ($count en cola)';
  }

  @override
  String libraryDownloadingTrack(String title, int percent) {
    return 'Descargando \"$title\" • $percent%';
  }

  @override
  String libraryQueuedDownloads(int count) {
    return '$count descarga(s) en cola';
  }

  @override
  String libraryFailedDownloads(int count) {
    return '$count descarga(s) fallaron';
  }

  @override
  String get aboutDisclaimerTitle => 'Aviso de no afiliación';

  @override
  String get aboutDisclaimerBody =>
      'LumaAudio es un proyecto independiente y de código abierto. No está afiliado, respaldado ni patrocinado por YouTube, Google o Spotify. Todas las marcas registradas pertenecen a sus respectivos propietarios.';

  @override
  String get aboutLicenseTitle => 'Licencia';

  @override
  String get aboutLicenseBody =>
      'Distribuido bajo la licencia GNU General Public License v3.0 (GPL-3.0).';

  @override
  String get playerNowPlaying => 'Reproduciendo ahora';

  @override
  String get playerOffline => 'Offline';

  @override
  String get playerStreamingHd => 'Streaming • HD';

  @override
  String get playerQueueTitle => 'Cola de Reproducción';

  @override
  String get lyricsLoading => 'Buscando letra sincronizada...';

  @override
  String get lyricsError => 'No se pudo cargar la letra ahora.';

  @override
  String get lyricsUnavailable => 'Letra no disponible para esta canción.';

  @override
  String get lyricsVideoCaptions => 'Subtítulos del vídeo';

  @override
  String get lyricsApproximate => 'Sincronización aproximada';

  @override
  String get lyricsPlaybackVersionWarning =>
      'El audio se cambió por otra grabación. La letra puede no estar sincronizada.';

  @override
  String get lyricsTimingWarning =>
      'La letra puede no estar sincronizada con esta grabación.';

  @override
  String get lyricsCaptionWarning =>
      'Los subtítulos pueden contener errores o diferencias de tiempo.';

  @override
  String get lyricsVersionUnavailable =>
      'Letra sincronizada no disponible para esta versión.';

  @override
  String get lyricsUnsynced => 'Letra sin sincronización';

  @override
  String get lyricsSyncedBadge => 'Karaoke sincronizado';

  @override
  String get lyricsTapToSeek => 'Toca para avanzar';

  @override
  String artistLoadError(String error) {
    return 'Error al cargar artista: $error';
  }

  @override
  String get artistNotFound => 'Artista no encontrado.';

  @override
  String get artistFollow => 'Seguir';

  @override
  String get artistFollowing => 'Siguiendo';

  @override
  String get artistPopular => 'Populares';

  @override
  String get artistAlbumsAndSingles => 'Álbumes y Sencillos';

  @override
  String albumLoadError(String error) {
    return 'Error al cargar álbum: $error';
  }

  @override
  String get albumNotFound => 'Álbum no encontrado.';

  @override
  String get albumAddToLibrary => 'Añadir álbum a la Biblioteca';

  @override
  String get albumSaveAsNewPlaylist => 'Guardar como nueva playlist';

  @override
  String albumSavedAsPlaylist(String name) {
    return '¡Álbum guardado como playlist \"$name\"!';
  }

  @override
  String albumAddedToPlaylist(String name) {
    return '¡Álbum añadido en \"$name\"!';
  }

  @override
  String albumTracksCount(int count) {
    return '$count pistas';
  }

  @override
  String get play => 'Reproducir';

  @override
  String get saveToLibrary => 'Guardar en Biblioteca';

  @override
  String get playlistShuffle => 'Aleatorio';

  @override
  String get playlistEmpty => 'Esta playlist está vacía.';

  @override
  String get playlistSearchAnotherVersion => 'Buscar otra versión';

  @override
  String get playlistReplaceVersion => 'Cambiar versión';

  @override
  String get playlistRemoveTrack => 'Eliminar de la playlist';

  @override
  String get playlistQueuedOffline =>
      'Playlist añadida a la cola de descargas offline.';

  @override
  String playlistSummary(int total, int offline) {
    return '$total canciones • $offline offline';
  }

  @override
  String get playlistOriginSpotify => 'Origen: Spotify';

  @override
  String playlistSynced(int added, int reused) {
    return 'Sincronizado: +$added nuevas, $reused mantenidas.';
  }

  @override
  String playlistSyncError(String error) {
    return 'Error al sincronizar: $error';
  }

  @override
  String get playlistRecTitle => 'Recomendado para esta playlist';

  @override
  String get playlistRecSubtitle =>
      'Sugerencias inteligentes basadas en tu música';

  @override
  String get playlistRecRefresh => 'Actualizar';

  @override
  String get playlistRecUnavailable =>
      'Sugerencias no disponibles ahora. Toca Actualizar.';

  @override
  String get playlistRecEmpty =>
      'Toca Actualizar para buscar nuevas sugerencias.';

  @override
  String playlistRecAdded(String title) {
    return '¡\"$title\" añadida a la playlist!';
  }

  @override
  String playlistRecError(String error) {
    return 'Error al buscar sugerencias: $error';
  }

  @override
  String get statsTitle => 'Estadísticas';

  @override
  String get statsAllTime => 'Todo el período';

  @override
  String get statsAllChip => 'Todo';

  @override
  String statsLoadError(String error) {
    return 'Error al cargar estadísticas: $error';
  }

  @override
  String get statsEmptyAll => 'Aún no hay reproducciones';

  @override
  String statsEmptyMonth(String period) {
    return 'Sin reproducciones en $period';
  }

  @override
  String get statsEmptySubtitle =>
      'Escucha tu música favorita para ver tu tiempo de escucha, artistas principales y canciones más reproducidas.';

  @override
  String get statsTotalTime => 'Tiempo total escuchado';

  @override
  String get statsMonthTime => 'Tiempo del mes';

  @override
  String statsRecordedPlays(int count) {
    return '$count reproducciones registradas';
  }

  @override
  String get statsKpiPlays => 'Reproducciones';

  @override
  String get statsKpiArtists => 'Artistas';

  @override
  String get statsKpiTracks => 'Canciones';

  @override
  String get statsTopArtists => 'Artistas más escuchados';

  @override
  String get statsTopTracks => 'Canciones más escuchadas';

  @override
  String get statsWhenYouListen => 'Cuándo escuchas más';

  @override
  String get onboardingSkip => 'Saltar';

  @override
  String get onboardingNext => 'Siguiente';

  @override
  String get onboardingStart => 'Comenzar';

  @override
  String get onboardingSlide1Title => 'Tu sonido, sin límites';

  @override
  String get onboardingSlide1Subtitle =>
      'Descubre canciones, álbumes y artistas con reproducción en segundo plano, Bluetooth y letras estilo karaoke.';

  @override
  String get onboardingSlide2Title => 'Trae tus playlists de Spotify';

  @override
  String get onboardingSlide2Subtitle =>
      'Pega un enlace público o importa un CSV de Exportify / Soundiiz. Reimportar actualiza sin duplicar.';

  @override
  String get onboardingSlide3Title => 'Offline y hecho para ti';

  @override
  String get onboardingSlide3Subtitle =>
      'Descarga canciones y playlists con progreso en porcentaje y disfruta mezclas inteligentes según tus gustos.';

  @override
  String get importTitle => 'Importar de Spotify';

  @override
  String get importSubtitle =>
      'Reimportar el mismo enlace actualiza la playlist sin duplicar.';

  @override
  String get importTabUrl => 'Enlace Público';

  @override
  String get importTabCsv => 'Archivo CSV';

  @override
  String get importButton => 'Importar Playlist';

  @override
  String get importCsvNameHint => 'Nombre de la playlist (opcional)';

  @override
  String get importChooseCsv => 'Elegir CSV (Exportify / Soundiiz)';

  @override
  String get importEmptyUrlError =>
      'Pega el enlace de una playlist pública de Spotify.';

  @override
  String get importFileReadError => 'No se pudo leer el archivo seleccionado.';

  @override
  String importCsvReadError(String error) {
    return 'Error al leer CSV: $error';
  }

  @override
  String importDone(int added, int reused) {
    return '¡Listo! +$added añadidas, $reused reutilizadas';
  }

  @override
  String importToReview(int count) {
    return '$count por revisar';
  }

  @override
  String importOpenPlaylist(String name) {
    return 'Abrir \"$name\"';
  }

  @override
  String get aiSheetTitle => 'Crear Playlist con IA';

  @override
  String get aiSheetSubtitle =>
      'Crea una playlist a medida según tus gustos e historial.';

  @override
  String get aiPresetWorkout => 'Entrenamiento fuerte';

  @override
  String get aiPresetFocus => 'Enfoque y Estudio';

  @override
  String get aiPresetRoadTrip => 'Viaje en carretera';

  @override
  String get aiPresetNightChill => 'Chill nocturno';

  @override
  String get aiPresetIndie => 'Descubrimientos indie';

  @override
  String get aiPresetParty => 'Viernes';

  @override
  String get aiPromptHint =>
      'Ej.: Rock alternativo de los 90 para conducir de noche...';

  @override
  String get aiPromptEmptyError =>
      'Describe el ambiente o estilo de la playlist.';

  @override
  String aiCreateError(String error) {
    return 'No se pudo crear la playlist: $error';
  }

  @override
  String get aiCreating => 'Creando playlist...';

  @override
  String get aiGenerate => 'Generar Playlist';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonSave => 'Guardar';

  @override
  String get commonClose => 'Cerrar';

  @override
  String get sleepTimerTitle => 'Temporizador de apagado';

  @override
  String get sleepTimerShort => 'Timer';

  @override
  String get sleepTimerEndShort => 'Fin';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes minutos';
  }

  @override
  String get sleepTimerEndOfTrack => 'Al final de la pista actual';

  @override
  String get sleepTimerCancel => 'Desactivar temporizador';

  @override
  String get queueSaveAsPlaylist => 'Guardar cola como playlist';

  @override
  String get queueRemove => 'Quitar de la cola';

  @override
  String get queueClear => 'Limpiar próximas pistas';

  @override
  String queuePlayNextAdded(String title) {
    return '\"$title\" sonará a continuación';
  }

  @override
  String get importModeSync => 'Sincronizar';

  @override
  String get importModeCopy => 'Copiar';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsSectionSearch => 'Búsqueda';

  @override
  String get settingsSearchIncludeVideos => 'Incluir vídeos en la búsqueda';

  @override
  String get settingsSearchIncludeVideosDescription =>
      'Añade videoclips y grabaciones en directo a los resultados de canciones.';

  @override
  String get settingsSectionDownloads => 'Descargas';

  @override
  String get settingsSectionLanguage => 'Idioma';

  @override
  String get settingsLanguageLabel => 'Idioma de la aplicación';

  @override
  String get settingsLanguageSystem => 'Predeterminado del sistema';

  @override
  String get settingsSectionPrivacyAi => 'Privacidad e IA Opcional';

  @override
  String get settingsAiOptInTitle =>
      'Activar recomendaciones con IA (OpenRouter)';

  @override
  String get settingsAiOptInSubtitle =>
      'Desactivado por defecto. Si se activa, envía un resumen de tus gustos a OpenRouter usando tu propia clave.';

  @override
  String get settingsAiKeyTitle => 'Clave API de OpenRouter';

  @override
  String get settingsAiKeyHint =>
      'Guardada solo localmente. Déjala vacía para eliminar.';

  @override
  String get settingsAiKeyConfigured => 'Clave configurada';

  @override
  String get settingsAiKeyNotSet => 'No configurada';

  @override
  String get settingsSectionBackup => 'Copia de seguridad y Restauración';

  @override
  String get settingsBackupExport => 'Exportar biblioteca (.json)';

  @override
  String get settingsBackupExportSubtitle =>
      'Guarda playlists, me gusta, favoritos e historial';

  @override
  String get settingsBackupImport => 'Importar copia (.json)';

  @override
  String get settingsBackupImportSubtitle =>
      'Restaura playlists y biblioteca desde un archivo';

  @override
  String settingsBackupExportSuccess(String path) {
    return 'Copia guardada en: $path';
  }

  @override
  String settingsBackupImportSuccess(int tracks, int playlists) {
    return '¡Restauradas $tracks pistas y $playlists playlists!';
  }

  @override
  String settingsBackupError(String error) {
    return 'Error en la copia: $error';
  }

  @override
  String get settingsSectionAbout => 'Acerca de y Actualizaciones';

  @override
  String get settingsCheckUpdates => 'Buscar actualizaciones';

  @override
  String get settingsAutoUpdateCheckTitle =>
      'Buscar actualizaciones automáticamente';

  @override
  String get settingsAutoUpdateCheckSubtitle =>
      'Consulta GitHub al iniciar para avisar sobre nuevas versiones.';

  @override
  String get settingsUpdateCheckFailed =>
      'No se pudieron buscar actualizaciones ahora.';

  @override
  String settingsUpdateAvailableTitle(String version) {
    return 'Actualización disponible ($version)';
  }

  @override
  String get settingsUpdateCopyLink => 'Copiar enlace de descarga';

  @override
  String get settingsUpdateLinkCopied => '¡Enlace de descarga copiado!';

  @override
  String settingsUpdateUpToDate(String version) {
    return 'Ya tienes la última versión (v$version).';
  }

  @override
  String get radioShort => 'Radio';

  @override
  String get statsWrappedChip => 'Wrapped';

  @override
  String statsWrappedTitle(int year) {
    return 'Wrapped $year';
  }

  @override
  String get eqTitle => 'Ecualizador y Efectos de Audio';

  @override
  String get eqSubtitle => 'EQ de 5 bandas, volumen y crossfade';

  @override
  String get eqShort => 'EQ';

  @override
  String get eqReset => 'Restablecer';

  @override
  String get eqLoudness => 'Refuerzo de volumen';

  @override
  String get eqCrossfade => 'Crossfade entre pistas';

  @override
  String get eqOff => 'Desactivado';

  @override
  String get localAudioImportTooltip => 'Importar archivos de audio locales';

  @override
  String localAudioImported(int count) {
    return '¡Se importaron $count archivo(s) de audio local!';
  }

  @override
  String localAudioImportError(String error) {
    return 'Error al importar audio local: $error';
  }

  @override
  String get onboardingSlide4Title => '100% Local y Privado por Defecto';

  @override
  String get onboardingSlide4Subtitle =>
      'Las mezclas diarias, Radio Infinita, ecualizador y estadísticas funcionan en tu dispositivo. La IA opcional con OpenRouter viene desactivada y tú decides si usarla.';

  @override
  String get onboardingAiToggleTitle => 'Activar IA opcional (OpenRouter)';

  @override
  String get onboardingAiToggleSubtitle =>
      'Usa tu propia clave API (configurable en Ajustes cuando quieras).';

  @override
  String get watchVideo => 'Ver vídeo de esta canción';

  @override
  String get audioOnly => 'Solo audio';

  @override
  String get videoUnavailable => 'Vídeo no disponible · Volver al audio';

  @override
  String get lyricsSourceLanguage => 'Idioma de la letra';

  @override
  String get detectLanguage => 'Detectar automáticamente';

  @override
  String get translateLyrics => 'Traducir letra';

  @override
  String get windowMinimize => 'Minimizar';

  @override
  String get windowMaximize => 'Maximizar o restaurar';

  @override
  String get lyricsPanel => 'Letra';

  @override
  String get queuePanel => 'Cola';

  @override
  String get translationFailed => 'No se pudo traducir. Inténtalo de nuevo.';

  @override
  String get sameLanguage => 'La letra ya está en el idioma de la app';

  @override
  String get hideTranslation => 'Ocultar traducción';

  @override
  String get localFiles => 'Archivos locales';

  @override
  String get downloadRemove => 'Eliminar descarga';

  @override
  String get downloadSave => 'Descargar para escuchar sin conexión';

  @override
  String get playbackFailed => 'Error de reproducción';

  @override
  String get homeSeeAll => 'Ver todas';

  @override
  String get coverEditorTitle => 'Editar portada';

  @override
  String get coverSidebarPreview => 'En la barra lateral';

  @override
  String get coverModeImage => 'Imagen';

  @override
  String get coverModeIcon => 'Icono';

  @override
  String get coverModeMosaic => 'Mosaico';

  @override
  String get coverPickIcon => 'Elige un icono';

  @override
  String get coverBackgroundColor => 'Color de fondo';

  @override
  String get coverTexture => 'Textura';

  @override
  String get coverTextureGrain => 'Granulado';

  @override
  String get coverTextureRadial => 'Brillo radial';

  @override
  String get coverTextureWaves => 'Ondas';

  @override
  String get coverTextureSmooth => 'Degradado suave';

  @override
  String get coverChooseImage => 'Elegir imagen del dispositivo';

  @override
  String get coverImageHint =>
      'Copiada al almacenamiento de la app para funcionar sin conexión.';

  @override
  String coverMosaicReady(int count) {
    return 'Mosaico 2×2 armado con hasta 4 portadas ($count disponibles).';
  }

  @override
  String get coverMosaicEmpty =>
      'Añade canciones a esta playlist para generar el mosaico de hasta 4 portadas.';

  @override
  String get coverRestoreDefault => 'Restaurar predeterminado';

  @override
  String get coverSaveButton => 'Guardar portada';

  @override
  String get playlistMenuTitle => 'Playlist';

  @override
  String get playlistMenuImportTab => 'Importar';

  @override
  String get playlistSeedCoverHint =>
      'Se genera una portada única según el nombre — editable en cualquier momento.';

  @override
  String get importAnyUrlSubtitle =>
      'Pega un enlace público de playlist de Spotify, YouTube o YouTube Music.';

  @override
  String get importAnyUrlHint => 'Enlace de playlist de Spotify o YouTube...';

  @override
  String get importAnyUrlError =>
      'Pega un enlace de playlist de Spotify o YouTube.';

  @override
  String addedToPlaylistNamed(String playlist) {
    return 'Añadida a \"$playlist\"';
  }

  @override
  String get playlistRecLocalSubtitle =>
      'Sugerencias locales según tus canciones';
}
