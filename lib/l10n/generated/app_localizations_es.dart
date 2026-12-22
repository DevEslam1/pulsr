// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get goToAlbum => 'Ir al álbum';

  @override
  String get goToArtist => 'Ir al artista';

  @override
  String get goToQueue => 'Ir a la cola';

  @override
  String get removeFromPlaylist => 'Eliminar de esta lista';

  @override
  String get songRadio => 'Ir a la radio de la canción';

  @override
  String get songDetails => 'Ver créditos y detalles de audio';

  @override
  String get addToFavorites => 'Añadir a favoritos';

  @override
  String songAddedToQueue(String title) {
    return 'Añadida \"$title\" a la cola';
  }

  @override
  String songPlayingNext(String title) {
    return 'Siguiente pista: \"$title\"';
  }

  @override
  String get sleepTimerDurationMinutes => 'Duración (minutos)';

  @override
  String get sleepTimerMinutesHint => 'p. ej. 25';

  @override
  String get minuteAbbreviation => 'min';

  @override
  String get sleepTimerInvalidRange => 'Introduce un valor de 1 a 720 minutos';

  @override
  String get moreOptions => 'Opciones';

  @override
  String get googleCast => 'Google Cast';

  @override
  String get autoplay => 'Reproducción automática';

  @override
  String trackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pistas',
      one: '1 pista',
    );
    return '$_temp0';
  }

  @override
  String get decades => 'Décadas';

  @override
  String get libraryManageTabs => 'Pestañas';

  @override
  String get libraryAtLeastOneTab => 'Se requiere al menos una pestaña';

  @override
  String libraryTabsReorder(int active, int total) {
    return '$active de $total pestañas • Arrastra para reordenar';
  }

  @override
  String libraryTabsLongPress(int active, int total) {
    return '$active de $total pestañas • Mantén pulsado para organizar';
  }

  @override
  String libraryInactiveTabs(int count) {
    return 'Inactivas ($count)';
  }

  @override
  String get whatsNew => 'Novedades';

  @override
  String get developer => 'Desarrollador';

  @override
  String get showMore => 'Mostrar más';

  @override
  String get showLess => 'Mostrar menos';

  @override
  String get resetWaveformZoom => 'Restablecer zoom de la forma de onda';

  @override
  String get dspLabel => 'DSP';

  @override
  String get queueTab => 'Cola';

  @override
  String get addTab => 'Añadir pestaña';

  @override
  String get twoPaneSelectItem =>
      'Selecciona un elemento para ver los detalles';

  @override
  String get leAudioRequiresBle =>
      'Los códecs LE Audio (LC3 / Opus) requieren una conexión Bluetooth LE Audio.';

  @override
  String get castEntireQueue => 'Enviar toda la cola';

  @override
  String get roomAveragingTitle => 'Promediado de sala de 3 puntos';

  @override
  String get roomAveragingSubtitle =>
      'Mide centro, 1 m izquierda y 1 m derecha para una corrección robusta';

  @override
  String get roomPositionCenter => 'Centro';

  @override
  String get roomPositionLeft => 'Izquierda';

  @override
  String get roomPositionRight => 'Derecha';

  @override
  String get correctionCurveRange => 'Curva de corrección (20 Hz – 20 kHz)';

  @override
  String get offsetMinus50Ms => '-50 ms';

  @override
  String get offsetPlus50Ms => '+50 ms';

  @override
  String get freq20Hz => '20 Hz';

  @override
  String get freq100Hz => '100 Hz';

  @override
  String get freq1kHz => '1 kHz';

  @override
  String get freq10kHz => '10 kHz';

  @override
  String get freq20kHz => '20 kHz';

  @override
  String songRemovedFromPlaylist(String title, String playlist) {
    return '$title eliminada de $playlist';
  }

  @override
  String playlistDeleted(String name) {
    return 'Se eliminó $name';
  }

  @override
  String get voiceSearch => 'Búsqueda por voz';

  @override
  String get voiceSearchUnavailable => 'La búsqueda por voz no está disponible';

  @override
  String get searchLocalOnlineHint => 'Busca música local y en línea...';

  @override
  String noLocalSongsMatch(String query) {
    return 'Ninguna canción local coincide con \"$query\"';
  }

  @override
  String noOnlineSongsMatch(String query) {
    return 'Ninguna canción en línea coincide con \"$query\"';
  }

  @override
  String get professionalMode => 'Modo profesional';

  @override
  String get professionalModeUnlocked =>
      'DSP avanzado, streaming bit-perfect y controles de audio pro desbloqueados.';

  @override
  String get quickDspControls => 'Controles DSP rápidos';

  @override
  String get eqEngineTitle => 'Motor de ecualización';

  @override
  String get eqEngineSubtitle => 'Filtrado paramétrico biquad directo';

  @override
  String get eqAutoPreamp => 'Preamplificador automático';

  @override
  String get truePeakLimiterTitle => 'Limitador de pico real';

  @override
  String get truePeakLimiterSubtitle => 'Sin recorte entre muestras';

  @override
  String get viperDdcTitle => 'Corrección de auriculares ViPER-DDC';

  @override
  String get settingsSectionSoundPlayback => 'Sonido y reproducción';

  @override
  String get settingsSectionAppearanceGestures => 'Apariencia y gestos';

  @override
  String get settingsSectionSystemPrivacy => 'Sistema y privacidad';

  @override
  String get whatChanges => '¿Qué cambia?';

  @override
  String get expEqTitle => 'Ecualizador y DSP';

  @override
  String get expEqPro =>
      'EQ paramétrico de 10 bandas, factor Q y corrección de sala';

  @override
  String get expEqNormal => 'Ajustes de audio inteligentes seleccionados';

  @override
  String get expUsbTitle => 'DAC USB y salida';

  @override
  String get expUsbPro => 'Bloqueo de hardware bit-perfect, streaming DSD DoP';

  @override
  String get expUsbNormal => 'AudioTrack del sistema (float de 32 bits)';

  @override
  String get expCrossfadeTitle => 'Reproducción y crossfade';

  @override
  String get expCrossfadePro =>
      'Curva de 0-12 s detallada y calibración de latencia';

  @override
  String get expCrossfadeNormal => 'Crossfade suave estándar de 3 s';

  @override
  String get expGainTitle => 'Ganancia y sonoridad';

  @override
  String get expGainPro =>
      'Calibración ReplayGain en dB y preamplificador manual';

  @override
  String get expGainNormal => 'Nivelación automática de sonoridad percibida';

  @override
  String get expVisualizersTitle => 'Visualizadores';

  @override
  String get expVisualizersPro =>
      'Intérprete de presets Milkdrop y JSON personalizado';

  @override
  String get expVisualizersNormal => 'Estilos Classic Wave y Radial Frequency';

  @override
  String queueReorderSemantics(String title, int index, int count) {
    return 'Reordenar $title. Posición $index de $count';
  }

  @override
  String songByArtist(String title, String artist) {
    return '$title de $artist';
  }

  @override
  String get customDurationMinutes => 'Duración personalizada (minutos).';

  @override
  String get partialBatchDetected => 'Lote parcial detectado';

  @override
  String get somethingWentWrong => 'Algo salió mal';

  @override
  String get errorBoundarySubtitle =>
      'Ocurrió un error inesperado al mostrar este contenido.';

  @override
  String get saveSearch => 'Guardar búsqueda';

  @override
  String get savedSearches => 'Búsquedas guardadas';

  @override
  String get appTitle => 'Pulsr Música';

  @override
  String get appTagline => 'Sonido puro sin conexión';

  @override
  String get navHome => 'Inicio';

  @override
  String get navLibrary => 'Biblioteca';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navPlaylists => 'Listas';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get navYtmSearch => 'Búsqueda Online';

  @override
  String get goodMorning => 'Buenos días';

  @override
  String get goodAfternoon => 'Buenas tardes';

  @override
  String get goodEvening => 'Buenas noches';

  @override
  String get recentlyPlayed => 'Reproducido recientemente';

  @override
  String get recentlyAdded => 'Añadido recientemente';

  @override
  String get favorites => 'Favoritos';

  @override
  String get dailyDrive => 'Música diaria';

  @override
  String get focusFlow => 'Flujo de concentración';

  @override
  String get mostPlayed => 'Más reproducidas';

  @override
  String get quickMix => 'Mezcla rápida';

  @override
  String get history => 'Historial';

  @override
  String get stats => 'Estadísticas';

  @override
  String get songs => 'Canciones';

  @override
  String get albums => 'Álbumes';

  @override
  String get artists => 'Artistas';

  @override
  String get playlists => 'Listas de reproducción';

  @override
  String get genres => 'Géneros';

  @override
  String get folders => 'Carpetas';

  @override
  String get years => 'Años';

  @override
  String get search => 'Buscar';

  @override
  String get searchPlaceholder => 'Buscar canciones, artistas, álbumes...';

  @override
  String get searchOnline => 'Buscar en YouTube Music...';

  @override
  String get recentSearches => 'Búsquedas recientes';

  @override
  String get clearSearchHistory => 'Borrar historial';

  @override
  String get clearSearchQuery => 'Borrar búsqueda';

  @override
  String get noResultsFound => 'No se encontró música';

  @override
  String get noResultsSubtitle =>
      'Intenta con otro término o revisa la ortografía';

  @override
  String get nowPlaying => 'Sonando ahora';

  @override
  String get queue => 'A continuación';

  @override
  String get clearQueue => 'Vaciar cola';

  @override
  String get saveQueueAsPlaylist => 'Guardar cola como lista';

  @override
  String get playingFrom => 'Reproduciendo desde';

  @override
  String get lyrics => 'Letras';

  @override
  String get syncedLyrics => 'Letras sincronizadas';

  @override
  String get plainLyrics => 'Texto de letra';

  @override
  String get fetchingLyrics => 'Buscando letras...';

  @override
  String get noLyricsFound => 'No se encontraron letras para esta pista';

  @override
  String get equalizer => 'Ecualizador';

  @override
  String get equalizerSubtitle =>
      'EQ de 10 bandas, refuerzo de graves, ajustes';

  @override
  String get sleepTimer => 'Temporizador de apagado';

  @override
  String get sleepTimerSubtitle => 'Pausa automática con desvanecimiento suave';

  @override
  String get audioQuality => 'Calidad de audio';

  @override
  String get speedAndPitch => 'Velocidad y tono';

  @override
  String get play => 'Reproducir';

  @override
  String get pause => 'Pausar';

  @override
  String get next => 'Siguiente';

  @override
  String get previous => 'Anterior';

  @override
  String get shuffle => 'Aleatorio';

  @override
  String get repeat => 'Repetir';

  @override
  String get repeatOff => 'Desactivado';

  @override
  String get repeatAll => 'Repetir todo';

  @override
  String get repeatOne => 'Repetir una';

  @override
  String get share => 'Compartir';

  @override
  String get tagEditor => 'Editar etiquetas de audio';

  @override
  String get setRingtone => 'Establecer como tono';

  @override
  String get ringtoneSetSuccess => 'Tono establecido correctamente';

  @override
  String get delete => 'Eliminar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get close => 'Cerrar';

  @override
  String get done => 'Hecho';

  @override
  String get retry => 'Reintentar';

  @override
  String get edit => 'Editar';

  @override
  String get confirm => 'Confirmar';

  @override
  String get reset => 'Restablecer';

  @override
  String get apply => 'Aplicar';

  @override
  String get increase => 'Aumentar';

  @override
  String get decrease => 'Disminuir';

  @override
  String get quranSurahIndex => 'Índice de suras';

  @override
  String get quranReadingOnly => 'Solo lectura';

  @override
  String get quranBookmarkFailed =>
      'No se pudo actualizar el marcador del Corán. Inténtalo de nuevo.';

  @override
  String get quranTextUnavailable =>
      'El texto de esta sura aún no está incluido. La reproducción de audio sigue disponible.';

  @override
  String get quranShowText => 'Mostrar texto';

  @override
  String get quranBlindRecall => 'Modo de memorización Hifz';

  @override
  String get quranTapToReveal => 'Toca para mostrar la aleya';

  @override
  String get quranRepeatMode => 'REPETICIÓN DE ALEYAS';

  @override
  String get karaokePitchGuideHighway => 'Guía de tono';

  @override
  String get playlistImportSpotify => 'Importar lista de Spotify';

  @override
  String get marqueePause => 'Pausar título en desplazamiento';

  @override
  String get marqueeResume => 'Reanudar título en desplazamiento';

  @override
  String settingsMinDurationFilter(int seconds) {
    return 'Mín. $seconds s de filtro';
  }

  @override
  String get settingsProxyOnStatus => 'Proxy activado';

  @override
  String get settingsProxyOffStatus => 'Proxy desactivado';

  @override
  String get downloadAction => 'Descargar';

  @override
  String get sheetDragHandle => 'Control de arrastre de la hoja';

  @override
  String get sheetDragDownToDismiss => 'Arrastra hacia abajo para cerrar';

  @override
  String get vinylDisc => 'Disco de vinilo';

  @override
  String get swipeAgainOrTapToConfirm =>
      'Desliza de nuevo o toca para confirmar';

  @override
  String get settingsUiSoundEffects => 'Efectos de sonido de la interfaz';

  @override
  String get settingsUiSoundEffectsSubtitle =>
      'Reproducir una respuesta sonora sutil al interactuar';

  @override
  String get lyricsTranslate => 'Traducir letra';

  @override
  String get lyricsRomanize => 'Romanizar letra';

  @override
  String get lyricsOriginal => 'Letra original';

  @override
  String get lyricsShareCard => 'Compartir tarjeta de letra';

  @override
  String get noSongsFound => 'No se encontraron canciones';

  @override
  String get noSongsSubtitle =>
      'Escanea el almacenamiento local para encontrar toda tu música.';

  @override
  String get rescanLibrary => 'Reescanear biblioteca';

  @override
  String get rescanSubtitle =>
      'Escanear almacenamiento local en busca de archivos de música';

  @override
  String get scanning => 'Escaneando archivos de audio...';

  @override
  String get scanCompleted => 'Escaneo completado';

  @override
  String get permissionRequired => 'Permiso requerido';

  @override
  String get audioAccessRequired =>
      'Se requiere acceso al audio para mostrar tu biblioteca musical.';

  @override
  String get grantAccess => 'Conceder permiso';

  @override
  String get openSettings => 'Abrir ajustes';

  @override
  String get privacyGuarantee =>
      '100% Sin conexión • Cero telemetría • Almacenamiento local';

  @override
  String get onboardingTitle => 'Privado y sin conexión';

  @override
  String get onboardingSubtitle =>
      'Tu música nunca sale de tu dispositivo. Sin anuncios, sin rastreo, sin cuentas.';

  @override
  String get createPlaylist => 'Nueva lista de reproducción';

  @override
  String get createSmartPlaylist => 'Nueva lista inteligente';

  @override
  String get smartPlaylists => 'Listas inteligentes';

  @override
  String get editPlaylist => 'Editar lista';

  @override
  String get deletePlaylist => 'Eliminar lista';

  @override
  String get deletePlaylistPrompt =>
      '¿Estás seguro de que deseas eliminar esta lista de reproducción?';

  @override
  String get emptyPlaylists => 'No se han creado listas aún';

  @override
  String get emptyPlaylistsSubtitle =>
      'Crea listas personalizadas o inteligentes para organizar tus pistas';

  @override
  String get playlistName => 'Nombre de la lista';

  @override
  String get enterPlaylistName => 'Introduce el nombre de la lista';

  @override
  String get addToPlaylist => 'Añadir a lista';

  @override
  String get addedToPlaylist => 'Añadido a la lista';

  @override
  String get removedFromPlaylist => 'Eliminado de la lista';

  @override
  String get smartRules => 'Reglas';

  @override
  String get matchAllRules => 'Cumplir todas las reglas';

  @override
  String get matchAnyRule => 'Cumplir cualquier regla';

  @override
  String get addRule => 'Añadir regla';

  @override
  String get ruleGenre => 'Género';

  @override
  String get ruleYear => 'Año';

  @override
  String get rulePlayCount => 'Reproducciones';

  @override
  String get ruleDuration => 'Duración';

  @override
  String get ruleRating => 'Calificación';

  @override
  String get trackNumber => 'Pista';

  @override
  String get discNumber => 'Disco';

  @override
  String get year => 'Año';

  @override
  String get genre => 'Género';

  @override
  String get artist => 'Artista';

  @override
  String get albumArtist => 'Artista del álbum';

  @override
  String get album => 'Álbum';

  @override
  String get songTitle => 'Título';

  @override
  String get chooseArtwork => 'Elegir portada';

  @override
  String get removeArtwork => 'Quitar portada';

  @override
  String get tagsSavedSuccess => 'Etiquetas actualizadas con éxito';

  @override
  String get tagsSaveError => 'Error al actualizar las etiquetas';

  @override
  String get fileInfo => 'Información del archivo';

  @override
  String get filePath => 'Ruta del archivo';

  @override
  String get format => 'Formato';

  @override
  String get bitrate => 'Tasa de bits';

  @override
  String get sampleRate => 'Frecuencia de muestreo';

  @override
  String get fileSize => 'Tamaño';

  @override
  String get settings => 'Ajustes';

  @override
  String get appearance => 'Tema y apariencia';

  @override
  String get language => 'Idioma';

  @override
  String get appLanguage => 'Idioma de la aplicación';

  @override
  String get systemDefault => 'Predeterminado del sistema';

  @override
  String get english => 'English';

  @override
  String get arabic => 'العربية';

  @override
  String get spanish => 'Español';

  @override
  String get theme => 'Tema';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeAmoled => 'Negro puro (AMOLED)';

  @override
  String get themeSystem => 'Predeterminado del sistema';

  @override
  String get colorPalette => 'Origen del color de acento';

  @override
  String get paletteMonet => 'Fondo del sistema (Material You)';

  @override
  String get paletteArtwork => 'Color de la portada';

  @override
  String get paletteCustom => 'Color personalizado';

  @override
  String get customAccentColor => 'Color de acento personalizado';

  @override
  String get playerTheme => 'Estilo del reproductor';

  @override
  String get visualizerStyle => 'Visualizador de audio';

  @override
  String get visualizerBar => 'Barras de frecuencia';

  @override
  String get visualizerWave => 'Onda suave';

  @override
  String get visualizerCircle => 'Pulso radial';

  @override
  String get visualizerParticles => 'Partículas ambientales';

  @override
  String get audioSettings => 'Audio y reproducción';

  @override
  String get gaplessPlayback => 'Reproducción sin pausas';

  @override
  String get gaplessSubtitle => 'Audio continuo sin silencios';

  @override
  String get crossfade => 'Duración del fundido cruzado';

  @override
  String get resumeAfterInterruption => 'Reanudar tras interrupción';

  @override
  String get resumeAfterInterruptionSubtitle =>
      'Reanudar tras llamadas y notificaciones';

  @override
  String get waveformSeekBar => 'Barra de forma de onda';

  @override
  String get waveformSeekBarSubtitle =>
      'Visualización de onda en el reproductor';

  @override
  String get replayGain => 'Normalización ReplayGain';

  @override
  String get replayGainTrack => 'Ganancia de pista';

  @override
  String get replayGainAlbum => 'Ganancia de álbum';

  @override
  String get replayGainOff => 'Desactivado';

  @override
  String get preampWithRg => 'Preamplificador con ReplayGain';

  @override
  String get preampWithoutRg => 'Preamplificador sin ReplayGain';

  @override
  String get librarySettings => 'Biblioteca y almacenamiento';

  @override
  String get minDuration => 'Duración mínima de pista';

  @override
  String get minDurationSubtitle => 'Ocultar pistas más cortas que';

  @override
  String get autoHideSystemMedia =>
      'Ocultar audios del sistema automáticamente';

  @override
  String get autoHideSystemMediaSubtitle => 'Filtrar tonos y notificaciones';

  @override
  String get hiddenFolders => 'Carpetas excluidas';

  @override
  String get hiddenFoldersSubtitle => 'Gestionar carpetas de música excluidas';

  @override
  String get networkAndProxy => 'Red y proxy';

  @override
  String get proxySettings => 'Ajustes de proxy';

  @override
  String get enableProxy => 'Activar proxy';

  @override
  String get proxyType => 'Tipo de proxy';

  @override
  String get proxyHost => 'Servidor proxy';

  @override
  String get proxyPort => 'Puerto';

  @override
  String get proxyUsername => 'Usuario (Opcional)';

  @override
  String get proxyPassword => 'Contraseña (Opcional)';

  @override
  String get proxyBypass => 'Omitir para hosts';

  @override
  String get testProxy => 'Probar conexión proxy';

  @override
  String get proxySuccess => 'Conexión proxy exitosa';

  @override
  String get proxyFailed => 'Falló la conexión proxy';

  @override
  String get extractorBackend => 'Motor de extracción y servidor';

  @override
  String get backendUrl => 'URL del servidor backend';

  @override
  String get backendToken => 'Token API del backend';

  @override
  String get testBackend => 'Probar conexión con backend';

  @override
  String get backendSuccess => 'Backend conectado con éxito';

  @override
  String get backendFailed => 'Falló la conexión con el backend';

  @override
  String get engineAuto => 'Selección automática';

  @override
  String get engineRemote => 'Servidor Yt-dlp remoto';

  @override
  String get engineOnDevice => 'Extractor en el dispositivo';

  @override
  String get cloudSync => 'Sincronización en la nube y respaldo';

  @override
  String get cloudSyncSubtitle =>
      'Sincroniza favoritos, listas y ajustes entre dispositivos';

  @override
  String get signInWithGoogle => 'Iniciar sesión con Google';

  @override
  String get signOut => 'Cerrar sesión';

  @override
  String get signedInAs => 'Sesión iniciada como';

  @override
  String get syncNow => 'Sincronizar ahora';

  @override
  String get lastSynced => 'Última sincronización';

  @override
  String get neverSynced => 'Nunca sincronizado';

  @override
  String get backupToCloud => 'Copia de seguridad en la nube';

  @override
  String get restoreFromCloud => 'Restaurar desde la nube';

  @override
  String get exportBackupJson => 'Exportar copia de seguridad (JSON)';

  @override
  String get importBackupJson => 'Importar copia de seguridad (JSON)';

  @override
  String get backupCreated => 'Copia de seguridad creada correctamente';

  @override
  String get backupRestored => 'Copia de seguridad restaurada correctamente';

  @override
  String get batteryOptimization => 'Optimización de batería';

  @override
  String get batteryOptimizationSubtitle =>
      'Permitir reproducción en segundo plano sin restricciones';

  @override
  String get batteryOptimizationPrompt =>
      'Desactiva las restricciones de batería para una reproducción ininterrumpida';

  @override
  String get requestWhitelist => 'Desactivar restricciones';

  @override
  String get about => 'Acerca de Pulsr';

  @override
  String get aboutSubtitle => 'Reproductor de música offline de alta calidad';

  @override
  String get version => 'Versión';

  @override
  String get sourceCode => 'Licencias de código abierto';

  @override
  String get sortBy => 'Ordenar por';

  @override
  String get sortTitle => 'Título';

  @override
  String get sortArtist => 'Artista';

  @override
  String get sortAlbum => 'Álbum';

  @override
  String get sortDuration => 'Duracion';

  @override
  String get sortDateAdded => 'Fecha añadida';

  @override
  String get sortYear => 'Año';

  @override
  String get sortTrackCount => 'Número de pistas';

  @override
  String get sortAscending => 'Ascendente';

  @override
  String get sortDescending => 'Descendente';

  @override
  String get playAll => 'Reproducir todo';

  @override
  String get shuffleAll => 'Mezclar todo';

  @override
  String tracksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pistas',
      one: '1 pista',
      zero: '0 pistas',
    );
    return '$_temp0';
  }

  @override
  String albumsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count álbumes',
      one: '1 álbum',
      zero: '0 álbumes',
    );
    return '$_temp0';
  }

  @override
  String durationFormat(int minutes, int seconds) {
    return '${minutes}m ${seconds}s';
  }

  @override
  String scanResult(int count) {
    return 'Se encontraron $count canciones';
  }

  @override
  String get deleteSongConfirmation =>
      '¿Estás seguro de que deseas eliminar permanentemente esta canción de tu dispositivo?';

  @override
  String deleteMultipleConfirmation(int count) {
    return '¿Estás seguro de que deseas eliminar permanentemente $count canciones de tu dispositivo?';
  }

  @override
  String get songDeleted => 'Canción eliminada';

  @override
  String get songsDeleted => 'Canciones eliminadas';

  @override
  String get unknownSong => 'Pista desconocida';

  @override
  String get unknownArtist => 'Artista desconocido';

  @override
  String get unknownAlbum => 'Álbum desconocido';

  @override
  String get unknownGenre => 'Género desconocido';

  @override
  String get localMusic => 'Música local';

  @override
  String get onlineStream => 'Transmisión en línea';

  @override
  String get likedTracks => 'Pistas favoritas';

  @override
  String get autoMix => 'Mezcla automática';

  @override
  String get topPlayedTracks => 'Más reproducidas';

  @override
  String get audioAndPlayback => 'Audio y reproducción';

  @override
  String get playback => 'Reproducción';

  @override
  String get audioAndSound => 'Audio y sonido';

  @override
  String get equalizerAndSoundEffects => 'Ecualizador y efectos de sonido';

  @override
  String get themeAndAppearance => 'Tema y apariencia';

  @override
  String get accentColor => 'Color de acento';

  @override
  String get nowPlayingTheme => 'Estilo de reproducción';

  @override
  String get buttonStyleTitle => 'Estilo de botones y chips';

  @override
  String get buttonStyleSubtitle =>
      'Selecciona el estilo visual de los botones y chips en la app';

  @override
  String get buttonStyleRectangular => 'Rectangular (Vidrio esmerilado)';

  @override
  String get buttonStyleRectangularSubtitle =>
      'Vidrio translúcido con bordes rectangulares a juego con el reproductor';

  @override
  String get buttonStyleCapsule => 'Cápsula (Vidrio esmerilado)';

  @override
  String get buttonStyleCapsuleSubtitle =>
      'Cápsulas translúcidas estilo Apple Music';

  @override
  String get buttonStyleClassic => 'Clásico';

  @override
  String get buttonStyleClassicSubtitle =>
      'Botones tradicionales de Pulsr con acentos y bordes temáticos';

  @override
  String get colorSource => 'Fuente de color';

  @override
  String get gestures => 'Gestos';

  @override
  String get miniPlayerSwipeLeft => 'Deslizar mini reproductor a la izquierda';

  @override
  String get miniPlayerSwipeRight => 'Deslizar mini reproductor a la derecha';

  @override
  String get seekLabel => 'Buscar';

  @override
  String get homeOfflineNotice =>
      'Modo sin conexión: la transmisión en línea está desactivada en Ajustes.';

  @override
  String get homePermissionNeeded => 'Permiso necesario';

  @override
  String get homePermissionSubtitle =>
      'Concede permiso de audio o almacenamiento para que Pulsr pueda indexar y reproducir tu colección de música local con calidad bit-perfect.';

  @override
  String get homeGrantPermission => 'Conceder permiso';

  @override
  String get homeScanningLabel => 'Escaneando...';

  @override
  String homeScanProgress(int percent) {
    return '$percent% indexado • Creando tu catálogo de música local';
  }

  @override
  String get homeScanningStorageSubtitle =>
      'Buscando archivos de audio en los directorios del dispositivo...';

  @override
  String get jumpToCategory => 'Ir a categoría';

  @override
  String get sidebarBrowse => 'Explorar';

  @override
  String get sidebarCollection => 'Colección';

  @override
  String get sidebarPanel => 'Panel';

  @override
  String get sidebarSidePanel => 'Panel lateral';

  @override
  String get sidebarExpand => 'Expandir barra lateral';

  @override
  String get sidebarCollapse => 'Contraer barra lateral';

  @override
  String get exportFormatWinampLabel => 'Winamp / Poweramp';

  @override
  String get exportFormatWmpLabel => 'Windows Media Player';

  @override
  String get libraryGridView => 'Vista de cuadrícula';

  @override
  String get libraryListView => 'Vista de lista';

  @override
  String get pressBackAgainToExit => 'Presiona atrás de nuevo para salir';

  @override
  String get refresh => 'Actualizar';

  @override
  String get showPassword => 'Mostrar contraseña';

  @override
  String get hidePassword => 'Ocultar contraseña';

  @override
  String get learnMore => 'Más información';

  @override
  String get zoomIn => 'Acercar';

  @override
  String get zoomOut => 'Alejar';

  @override
  String get authUseCodeSignIn =>
      '¿Problemas? Usa el inicio de sesión con código';

  @override
  String get castAndroidOnly =>
      'La transmisión (Cast) solo está disponible en Android en esta compilación.';

  @override
  String get castDirectDeviceMode =>
      'Modo de dispositivo directo: transmite la pista actual. La cola y el volumen remoto requieren el SDK de Cast.';

  @override
  String get playbackPresetsTitle => 'Ajustes de reproducción';

  @override
  String get playbackPresetsSubtitle =>
      'Ajuste con un toque para calidad, equilibrio o ahorro de datos';

  @override
  String get playbackPresetMaxQuality => 'Calidad máxima';

  @override
  String get playbackPresetSmooth => 'Fluido';

  @override
  String get playbackPresetDataSaver => 'Ahorro de datos';

  @override
  String get nowPlayingDoubleTap => 'Doble toque en reproducción';

  @override
  String get artworkSwipe => 'Deslizar carátula';

  @override
  String get libraryAndScanning => 'Biblioteca y escaneo';

  @override
  String get hiddenAndExcludedFolders => 'Carpetas ocultas y excluidas';

  @override
  String get shortAudioFilter => 'Filtro de audio corto';

  @override
  String get filterShortAudio => 'Filtrar audio corto';

  @override
  String excludeTracksUnder(int seconds) {
    return 'Excluir pistas de menos de $seconds segundos (filtra notas de voz):';
  }

  @override
  String ignoreFilesUnder(int seconds) {
    return 'Ignorar archivos de menos de ${seconds}s';
  }

  @override
  String get youtubeMusicAndOnline => 'YouTube Music y en línea';

  @override
  String get connectYtmAccount => 'Conectar cuenta de YouTube Music';

  @override
  String get connectYtmSubtitle =>
      'Inicia sesión para sincronizar automáticamente tu música favorita';

  @override
  String get ytmConnected => 'YouTube Music conectado';

  @override
  String get openYtmWeb => 'Abrir YouTube Music Web';

  @override
  String get openYtmWebSubtitle =>
      'Explora el reproductor web, listas y tendencias';

  @override
  String get offlineOnlyMode => 'Modo solo sin conexión';

  @override
  String get offlineOnlySubtitle =>
      'Desactivar funciones en línea, streaming y búsquedas web';

  @override
  String get wifiOnlyMode => 'Modo solo Wi-Fi';

  @override
  String get wifiOnlySubtitle => 'Solo transmitir y descargar con Wi-Fi';

  @override
  String get searchYtm => 'Buscar en YouTube Music';

  @override
  String get searchYtmSubtitle => 'Buscar, transmitir y descargar canciones';

  @override
  String get streamingQuality => 'Calidad de streaming';

  @override
  String get downloadQuality => 'Calidad de descarga';

  @override
  String get extractionEngine => 'Motor de extracción';

  @override
  String get ytdlpConfig => 'Configuración de servidor yt-dlp';

  @override
  String get storageAndCache => 'Almacenamiento y caché';

  @override
  String get privacyAndData => 'Privacidad y datos';

  @override
  String get privacyGuaranteeSubtitle =>
      '100% sin conexión. Cero telemetría, cero rastreo.';

  @override
  String get aboutAppSubtitle => 'Versión 1.0.0 • Sonido puro sin conexión';

  @override
  String get signIn => 'Iniciar sesión';

  @override
  String get lastSyncedJustNow => 'Última sincronización: Ahora mismo';

  @override
  String lastSyncedMinutesAgo(int minutes) {
    return 'Última sincronización: hace ${minutes}m';
  }

  @override
  String lastSyncedHoursAgo(int hours) {
    return 'Última sincronización: hace ${hours}h';
  }

  @override
  String get connectedReadyToSync => 'Conectado • Listo para sincronizar';

  @override
  String get downloaded => 'Descargado';

  @override
  String get exploreOnlineMusic => 'Explorar música en línea';

  @override
  String get noDownloadsYet => 'Aún no hay descargas';

  @override
  String get noDownloadsYetSubtitle =>
      'Descarga tus canciones favoritas de YouTube Music para escuchar sin conexión.';

  @override
  String get offlineDownloads => 'Descargas sin conexión';

  @override
  String get local => 'Local';

  @override
  String get online => 'En línea';

  @override
  String get syncYouTubeMusic => 'Sincronizar YouTube Music';

  @override
  String get importByPlaylistLink => 'Importar por enlace de lista';

  @override
  String get noLocalFavorites => 'Sin favoritos locales';

  @override
  String get noLocalFavoritesSubtitle =>
      'Toca el icono de corazón en cualquier pista local para agregarla aquí.';

  @override
  String get noOnlineFavorites => 'Sin favoritos en línea';

  @override
  String get scanStorage => 'Escanear almacenamiento';

  @override
  String get noFoldersFound => 'No se encontraron carpetas';

  @override
  String get noFoldersSubtitle =>
      'Escanea el almacenamiento para descubrir carpetas de música.';

  @override
  String get playNext => 'Reproducir siguiente';

  @override
  String get favorite => 'Favorito';

  @override
  String get all => 'Todo';

  @override
  String get importM3u => 'Importar M3U';

  @override
  String get syncOnlineLibrary => 'Sincronizar biblioteca online';

  @override
  String get addPlaylistUrl => 'Añadir URL de lista';

  @override
  String get addYouTubePlaylist => 'Añadir lista de YouTube';

  @override
  String get playlistImported => 'Lista importada';

  @override
  String tracksMatched(int matched, int total) {
    return '$matched de $total pistas coincidieron.';
  }

  @override
  String get fetch => 'Obtener';

  @override
  String get ok => 'Aceptar';

  @override
  String tracksCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pistas',
      one: '1 pista',
      zero: '0 pistas',
    );
    return '$_temp0';
  }

  @override
  String get noTrackSelected => 'Ninguna pista seleccionada';

  @override
  String get playbackSpeed => 'Velocidad de reproducción';

  @override
  String get vinylCircle => 'Círculo de vinilo';

  @override
  String get sortAndFilter => 'Ordenar y filtrar';

  @override
  String get title => 'Título';

  @override
  String get duration => 'Duración';

  @override
  String get qualityAndCodec => 'CALIDAD Y CÓDEC';

  @override
  String get audioFormat => 'Formato de audio';

  @override
  String get channels => 'Canales';

  @override
  String get playCount => 'Reproducciones';

  @override
  String get ringtone => 'Tono de llamada';

  @override
  String get editTags => 'Editar etiquetas';

  @override
  String get setAudioAs => 'Establecer audio como';

  @override
  String get phoneRingtone => 'Tono de llamada';

  @override
  String get notificationSound => 'Sonido de notificación';

  @override
  String get alarmSound => 'Sonido de alarma';

  @override
  String get turnOff => 'Desactivar';

  @override
  String get presets => 'Preajustes';

  @override
  String get customTime => 'Tiempo personalizado';

  @override
  String get stopAtSpecificTime => 'Detener a una hora específica';

  @override
  String currentSpeed(String speed) {
    return 'Velocidad actual: $speed';
  }

  @override
  String addedTo(String name) {
    return 'Añadido a $name';
  }

  @override
  String playCountTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count veces',
      one: '1 vez',
    );
    return '$_temp0';
  }

  @override
  String get pastePlaylistUrl => 'Pega la URL o ID de la lista de YouTube';

  @override
  String get hideCustomFolder => 'Ocultar carpeta personalizada';

  @override
  String get hideFolderDesc =>
      'Introduce la ruta completa del directorio que deseas ocultar de tu biblioteca:';

  @override
  String get hideFolder => 'Ocultar carpeta';

  @override
  String get confirmRestore => 'Confirmar restauración';

  @override
  String get confirmRestoreDesc =>
      '¿Estás seguro de que deseas restaurar los datos de copia de seguridad desde este archivo?';

  @override
  String get existingLibraryUpdateNotice =>
      'Se actualizarán las pistas coincidentes en la biblioteca existente.';

  @override
  String get audioVisualizerPermission => 'Permiso del visualizador de audio';

  @override
  String get audioVisualizerPermissionDesc =>
      'El visualizador lee la salida de audio, no tu micrófono. Android requiere el permiso de Grabar audio para procesar datos de frecuencia.';

  @override
  String get useSimulation => 'Usar simulación';

  @override
  String get visualizerSimulationNotice =>
      'Permiso del visualizador denegado: se muestra una animación simulada.';

  @override
  String get visualizerCpuFallbackBadge =>
      'Modo CPU: visualizador GPU no disponible';

  @override
  String get ytmAccount => 'Cuenta de YouTube Music';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get openWebPlayer => 'Abrir reproductor web';

  @override
  String get ytdlpServerConfig => 'Configuración del servidor yt-dlp';

  @override
  String get ytdlpServerDesc =>
      'Conecta Pulsr a un servidor yt-dlp remoto con proxies rotativos para evitar bloqueos de YouTube.';

  @override
  String get downloadsTitle => 'Descargas';

  @override
  String get noDownloadsTitle => 'No hay descargas aún';

  @override
  String get noDownloadsSubtitle =>
      'Las canciones descargadas para reproducir sin conexión aparecerán aquí.';

  @override
  String get statusQueued => 'En cola';

  @override
  String get statusDownloading => 'Descargando';

  @override
  String get statusPaused => 'En pausa';

  @override
  String get statusCompleted => 'Completado';

  @override
  String get statusFailed => 'Fallido';

  @override
  String get storageUsed => 'Espacio usado';

  @override
  String get storageFree => 'Espacio libre';

  @override
  String get resume => 'Reanudar';

  @override
  String get downloadErrorNoSpace =>
      'Sin espacio — libera almacenamiento y reintenta';

  @override
  String get downloadErrorStorage =>
      'Sin espacio — libera almacenamiento y reintenta';

  @override
  String get downloadErrorPermission =>
      'Permiso de almacenamiento denegado. Concede el permiso en Configuración.';

  @override
  String get downloadErrorInterrupted =>
      'Descarga interrumpida. Toca para reanudar.';

  @override
  String get downloadErrorDisabled =>
      'Las descargas están deshabilitadas o no disponibles en esta versión.';

  @override
  String get downloadErrorTransition =>
      'Transición de estado de descarga no válida.';

  @override
  String get downloadErrorRateLimited => 'YouTube está ocupado. Enfriando…';

  @override
  String get downloadErrorNetwork => 'Sin conexión. Revisa tu red.';

  @override
  String get downloadErrorBotChallenge =>
      'Verificación de YouTube activada. Reintentando…';

  @override
  String get downloadErrorUnavailable => 'Esta pista no está disponible.';

  @override
  String get downloadWifiOnly =>
      'Modo solo Wi-Fi activo. Conéctate al Wi-Fi para descargar.';

  @override
  String get downloadOfflineOnly =>
      'El modo solo sin conexión está activo. Desactívalo en Ajustes para descargar.';

  @override
  String get settingsDownloadConcurrent => 'Descargas simultáneas';

  @override
  String get settingsDownloadConcurrentSubtitle =>
      'Máximo de pistas descargando a la vez (1-5).';

  @override
  String get settingsDownloadLocation => 'Ubicación de descarga';

  @override
  String get settingsDownloadLocationUnsupported =>
      'Las ubicaciones personalizadas aún no son compatibles. Los archivos se guardan en la carpeta Música.';

  @override
  String get downloadErrorAlreadyQueued =>
      'Esta canción ya está en la cola de descarga.';

  @override
  String get downloadErrorCorrupt =>
      'El archivo descargado estaba dañado o incompleto. Vuelve a intentarlo.';

  @override
  String get downloadErrorInvalidTransition =>
      'Transición de estado de descarga no válida.';

  @override
  String get downloadErrorTimeout =>
      'Se agotó el tiempo de descarga. Vuelve a intentarlo.';

  @override
  String get dspEnginePreference => 'Preferencia de motor DSP';

  @override
  String get dspEnginePreferenceSubtitle =>
      'Elija el motor DSP nativo o los efectos del sistema OEM';

  @override
  String get dspEngineNative => 'DSP nativo de estudio (Cero latencia)';

  @override
  String get dspEngineOem => 'AudioFX del sistema / OEM';

  @override
  String get dspEngineAuto => 'Automático (Preferir nativo)';

  @override
  String audioStageDegraded(String stage) {
    return 'La etapa de audio \"$stage\" se omitió para evitar interrupciones por alta carga.';
  }

  @override
  String get stageEq => 'Ecualizador paramétrico';

  @override
  String get stageReverb => 'Reverberación de convolución';

  @override
  String get stageCrossfeed => 'Crossfeed';

  @override
  String get stageLimiter => 'Limitador predictivo';

  @override
  String get stageResampler => 'Remuestreador';

  @override
  String get stagePanner => 'Panoramizador espacial';

  @override
  String get dspSaturationTitle => 'Saturación Armónica';

  @override
  String get dspSaturationSubtitle => 'Exciter armónico estilo válvula/cinta';

  @override
  String get dspSaturationDrive => 'Nivel de excitación';

  @override
  String get dspSaturationMix => 'Mezcla';

  @override
  String get dspSaturationTilt => 'Énfasis de agudos';

  @override
  String get dspStereoWidthTitle => 'Ancho Estéreo';

  @override
  String get dspStereoWidthSubtitle =>
      'Control independiente de campo Mid/Side';

  @override
  String get dspStereoWidthAmount => 'Ancho';

  @override
  String get dspLoudnessTitle => 'Contorno de Sonoridad';

  @override
  String get dspLoudnessSubtitle =>
      'Compensación de tono según el volumen (Fletcher–Munson)';

  @override
  String get dspLoudnessIntensity => 'Intensidad';

  @override
  String get dspLoudnessReplayGainNote =>
      'Complementa ReplayGain: ReplayGain iguala la sonoridad entre pistas, mientras este contorno adapta el tono a tu volumen de escucha.';

  @override
  String get dspSubCrossoverTitle => 'Cruce de Subwoofer';

  @override
  String get dspSubCrossoverSubtitle =>
      'Redirección de graves a una suma mono tipo sub';

  @override
  String get dspSubCrossoverCorner => 'Frecuencia de cruce';

  @override
  String get dspSubCrossoverSubLevel => 'Nivel del sub';

  @override
  String get dspSubCrossoverNote =>
      'Redirección de graves: se suma una señal mono filtrada en paso bajo a ambos canales; no es un enrutado multicanal LFE real.';

  @override
  String get dspDynamicEqTitle => 'Ecualizador Dinámico';

  @override
  String get dspDynamicEqSubtitle =>
      'Corta resonancias solo cuando la energía de la banda supera el umbral';

  @override
  String get dspDynamicEqFrequency => 'Frecuencia de banda';

  @override
  String get dspDynamicEqThreshold => 'Umbral';

  @override
  String get dspDynamicEqRatio => 'Relación';

  @override
  String get dspDynamicEqAttack => 'Ataque';

  @override
  String get dspDynamicEqRelease => 'Liberación';

  @override
  String get dspDynamicEqMaxCut => 'Corte máximo';

  @override
  String get blockedByBitPerfectShort => 'Bloqueado por Bit-Perfect';

  @override
  String get rcTitle => 'Corrección de sala';

  @override
  String get rcSubtitle =>
      'Mide tu sala con un barrido de tonos y ajusta una EQ que aplane la respuesta';

  @override
  String get rcStart => 'Iniciar medición';

  @override
  String get rcMeasuring => 'Midiendo - guarda silencio...';

  @override
  String get rcResult =>
      'Respuesta medida (arriba) y corrección ajustada (abajo)';

  @override
  String get rcApply => 'Aplicar';

  @override
  String get rcDiscard => 'Descartar';

  @override
  String get rcMicNeeded => 'Se necesita permiso de micrófono para la medición';

  @override
  String get rcQuietHint =>
      'Mantén la sala en silencio y deja que el barrido suene a tu nivel de escucha habitual';

  @override
  String get rcKeepPlayerPaused =>
      'La música permanece en pausa mientras la corrección de sala está activa';

  @override
  String get rcApplied => 'Preset de corrección de sala aplicado';

  @override
  String get deviceProfilesTitle => 'Perfiles de dispositivo';

  @override
  String get themeScheduleTitle => 'Horas oscuras';

  @override
  String get themeScheduleStartLabel => 'Oscuro desde';

  @override
  String get themeScheduleEndLabel => 'Claro desde';

  @override
  String themeScheduleHour(int hour) {
    return '$hour:00';
  }

  @override
  String get deviceProfilesSubtitle =>
      'Ajustes de sonido recordados por dispositivo de salida';

  @override
  String get autoDeviceSwitch => 'Cambio automático al cambiar de dispositivo';

  @override
  String get noDevicesSeen => 'Aún no se han detectado dispositivos de salida';

  @override
  String get applyProfileNow => 'Aplicar';

  @override
  String get forgetDevice => 'Olvidar';

  @override
  String get currentDeviceBadge => 'Actual';

  @override
  String get profileDropdownLabel => 'Perfil';

  @override
  String get customProfilesTitle => 'Perfiles';

  @override
  String get profileCreateFromCurrent => 'Guardar el sonido actual como perfil';

  @override
  String get profileNameHint => 'Nombre del perfil';

  @override
  String profileCreated(String name) {
    return 'Perfil \"$name\" guardado';
  }

  @override
  String profileDeleteConfirm(String name) {
    return '¿Eliminar el perfil \"$name\"?';
  }

  @override
  String get profileBuiltIn => 'Integrado';

  @override
  String get smartAudioTitle => 'Audio inteligente';

  @override
  String get smartAudioSubtitle =>
      'Ajusta el sonido automáticamente a tus auriculares y a cada pista';

  @override
  String get smartAudioModeLabel => 'Modo';

  @override
  String get smartAudioAuto => 'Automático';

  @override
  String get smartAudioManual => 'Manual';

  @override
  String get smartAudioAutoDesc =>
      'Detecta los auriculares conectados, aplica la corrección AutoEQ correspondiente y usa la máxima calidad que admita el dispositivo';

  @override
  String get smartAudioManualDesc =>
      'Mantiene tu ecualizador, efectos y calidad de salida tal como los configuraste';

  @override
  String smartAudioDetectedDevice(String device) {
    return 'Salida actual: $device';
  }

  @override
  String smartAudioMatchedProfile(String profile) {
    return 'Corrección aplicada: $profile';
  }

  @override
  String get smartAudioNoMatch =>
      'No hay corrección de auriculares para este dispositivo';

  @override
  String get smartAudioAutoCatchAllHint =>
      'El modo automático solo ajusta el sonido cuando reconoce tus auriculares o un perfil de dispositivo guardado; tus ajustes nunca se sobrescriben en modo manual';

  @override
  String get smartAudioAutoDacTitle =>
      'Selección automática de DAC USB y Bit-Perfect';

  @override
  String get smartAudioAutoDacSubtitle =>
      'Enruta el audio automáticamente a los DAC USB conectados y activa el modo Bit-Perfect para obtener la máxima calidad bit a bit.';

  @override
  String get experienceModeTitle => 'Modo de uso';

  @override
  String get experienceModeSubtitle => 'Elige cuánto control quieres';

  @override
  String get experienceModeNormal => 'Normal';

  @override
  String get experienceModeProfessional => 'Profesional';

  @override
  String get experienceModeNormalDesc =>
      'Inteligente y sencillo: Pulsr ajusta el sonido a tus auriculares y elige la mejor calidad automáticamente';

  @override
  String get experienceModeProfessionalDesc =>
      'Control total sobre cada etapa de DSP, formato de salida y opción de diagnóstico';

  @override
  String get undo => 'Deshacer';

  @override
  String downloadDeletedSnackbar(String title) {
    return 'Se eliminó \"$title\"';
  }

  @override
  String get statusEmbedding => 'Insertando etiquetas…';

  @override
  String etaLabel(int seconds) {
    return 'Tiempo restante: ${seconds}s';
  }

  @override
  String downloadTileSemantics(
      String title, String artist, String status, String progress) {
    return '$title $artist $status $progress';
  }

  @override
  String downloadActionsSemantics(String title) {
    return 'Acciones de descarga para $title';
  }

  @override
  String get systemEffectsTitle =>
      'Efectos de audio del sistema (Dolby Atmos / DAP)';

  @override
  String get systemEffectsSubtitleBypassed =>
      '✓ Desactivado: Efectos del sistema omitidos';

  @override
  String get systemEffectsSubtitleActive =>
      'Activo: Los efectos OEM están procesando el audio';

  @override
  String get systemEffectsSubtitleUnsupported =>
      'No se detectó Dolby/DAP en este dispositivo';

  @override
  String get systemEffectsAuto => 'Automático';

  @override
  String get systemEffectsTryDisable => 'Intentar desactivar';

  @override
  String get systemEffectsLeaveOn => 'Dejar activo';

  @override
  String get bluetoothLatencyTitle =>
      'Sincronización de latencia Bluetooth (AVRCP / Letras)';

  @override
  String bluetoothLatencySubtitle(int offset) {
    return 'Compensa la latencia del búfer del códec Bluetooth ($offset ms).';
  }

  @override
  String get pageNotFoundTitle => 'Página no encontrada';

  @override
  String pageNotFoundMessage(String path) {
    return 'No se encontró ninguna página en $path';
  }

  @override
  String get goHome => 'Ir al inicio';

  @override
  String get resetToDefault30s => 'Restablecer a predeterminado (30 s)';

  @override
  String get autoFilteringVoiceMemos =>
      'Filtrado automático de notas de voz • Rutas personalizadas';

  @override
  String get manageExcludedDirectories => 'Gestionar directorios excluidos';

  @override
  String get scanningStorage => 'Escaneando almacenamiento…';

  @override
  String lastScanTracks(int count) {
    return 'Último escaneo: $count pistas';
  }

  @override
  String get scanDeviceStorageForAudio =>
      'Escanear el almacenamiento del dispositivo para buscar audio';

  @override
  String get removeMissingFiles => 'Eliminar archivos faltantes';

  @override
  String get removeMissingFilesSubtitle =>
      'Eliminar pistas indexadas cuyos archivos ya no existen';

  @override
  String get removeMissingFilesConfirmTitle => '¿Eliminar archivos faltantes?';

  @override
  String get removeMissingFilesConfirmBody =>
      'Esto elimina permanentemente las pistas indexadas cuyos archivos ya no existen en el disco.';

  @override
  String get remove => 'Eliminar';

  @override
  String removedMissingTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se eliminaron $count pistas faltantes',
      one: 'Se eliminó 1 pista faltante',
      zero: 'No se encontraron archivos faltantes',
    );
    return '$_temp0';
  }

  @override
  String get artworkCache => 'Caché de portadas';

  @override
  String get calculating => 'Calculando…';

  @override
  String cacheUsedOfMax(String used, int max) {
    return '$used usados de $max MB máx.';
  }

  @override
  String get clear => 'Limpiar';

  @override
  String get artworkCacheCleared => 'Caché de portadas borrada correctamente';

  @override
  String get youtubeStreamDiskCache =>
      'Caché en disco de transmisión de YouTube';

  @override
  String streamCacheCachedForReplay(String size) {
    return '$size en caché para reproducción sin latencia';
  }

  @override
  String get streamCacheCleared => 'Caché de transmisión borrada correctamente';

  @override
  String get maximumArtworkCacheLimit => 'Límite máximo de caché de portadas';

  @override
  String maxMbAutoEvicts(int max) {
    return '$max MB • Elimina automáticamente las portadas más antiguas al llenarse';
  }

  @override
  String get maximumCacheSize => 'Tamaño máximo de caché';

  @override
  String mbValue(int mb) {
    return '$mb MB';
  }

  @override
  String get scrobblerSettings => 'Ajustes de Scrobbler';

  @override
  String get listenBrainzRestScrobbler => 'Scrobbler REST de ListenBrainz';

  @override
  String get enableListenBrainz => 'Activar ListenBrainz';

  @override
  String get userToken => 'Token de usuario';

  @override
  String get enterListenBrainzUserToken =>
      'Introduce el token de usuario de ListenBrainz';

  @override
  String get lastFmRestScrobbler => 'Scrobbler REST de Last.fm';

  @override
  String get enableLastFmDirectScrobbling =>
      'Activar scrobbling directo de Last.fm';

  @override
  String get lastFmApiKey => 'Clave API de Last.fm';

  @override
  String get lastFmSharedSecret => 'Secreto compartido de Last.fm';

  @override
  String get lastFmSessionKey => 'Clave de sesión de Last.fm (sk)';

  @override
  String get scrobblerConfigSaved => '¡Configuración de Scrobbler guardada!';

  @override
  String get saveSettings => 'Guardar ajustes';

  @override
  String get youtubeMusicWeb => 'YouTube Music Web';

  @override
  String get selectPageToOpen =>
      'Selecciona una página para abrir en el navegador integrado';

  @override
  String get homePage => 'Página de inicio';

  @override
  String get homePageSubtitle =>
      'Recomendaciones personalizadas, mezclas y selecciones rápidas';

  @override
  String get youtubeWeb => 'YouTube Web';

  @override
  String get youtubeWebSubtitle =>
      'Explora todos los videos musicales y listas (sin restricciones geográficas)';

  @override
  String get exploreAndCharts => 'Explorar y listas';

  @override
  String get exploreAndChartsSubtitle =>
      'Canciones en tendencia, mejores listas globales y videos musicales';

  @override
  String get yourLibrary => 'Tu biblioteca';

  @override
  String get yourLibrarySubtitle =>
      'Listas guardadas, álbumes, canciones y artistas suscritos';

  @override
  String get likedMusic => 'Música que te gusta';

  @override
  String get likedMusicSubtitle =>
      'Canciones que te gustan sincronizadas con tu cuenta de Google';

  @override
  String get newReleases => 'Novedades';

  @override
  String get newReleasesSubtitle =>
      'Últimos lanzamientos de álbumes, EPs y sencillos en tendencia';

  @override
  String get listeningHistory => 'Historial de escucha';

  @override
  String get listeningHistorySubtitle =>
      'Pistas y estaciones reproducidas recientemente en tu cuenta';

  @override
  String get bySongs => 'Por canciones';

  @override
  String get endOfTrack => 'Fin de la pista';

  @override
  String get endOfQueue => 'Fin de la cola';

  @override
  String songsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count canciones',
      one: '1 canción',
    );
    return '$_temp0';
  }

  @override
  String get musicWillStopEndOfTrack =>
      'La música se detendrá al final de esta pista';

  @override
  String musicWillStopAfterSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'La música se detendrá después de $count canciones',
      one: 'La música se detendrá después de 1 canción',
    );
    return '$_temp0';
  }

  @override
  String get musicWillStopEndOfQueue =>
      'La música se detendrá al final de la cola';

  @override
  String musicWillStopIn(int minutes, int seconds) {
    return 'La música se detendrá en $minutes min $seconds s';
  }

  @override
  String get rcStackWithHeadphoneEq => 'Combinar con AutoEQ de auriculares';

  @override
  String get rcStackWithHeadphoneEqSubtitle =>
      'Combina esta corrección de sala con el perfil de auriculares seleccionado.';

  @override
  String get rcMeasuredResponse => 'Respuesta medida';

  @override
  String get rcFittedEqGain => 'Ganancia de EQ ajustada';

  @override
  String get rcVerify => 'Verificar corrección';

  @override
  String get rcVerifyHint =>
      'Vuelve a medir con la corrección activa para confirmar que la sala se ha aplanado.';

  @override
  String get rcVerifying => 'Verificando corrección - mantén silencio...';

  @override
  String get rcVerification => 'Verificación';

  @override
  String get rcConverged => 'Sala aplanada';

  @override
  String get rcNotConverged => 'Mejora limitada';

  @override
  String get rcApplyAndVerify => 'Aplicar y verificar';

  @override
  String get rcResidual => 'Varianza residual';

  @override
  String get rcImprovement => 'Mejora';

  @override
  String get rcTargetGatePassed => 'Dentro del objetivo ±0.5 dB';

  @override
  String get rcTargetGateFailed => 'Fuera del objetivo ±0.5 dB';

  @override
  String get fetchMissingArtworkTitle => '¿Obtener portadas faltantes?';

  @override
  String get fetchMissingArtworkBody =>
      'Pulsr buscará en línea álbumes sin portada y guardará los resultados en tu biblioteca. Esto requiere conexión a internet.';

  @override
  String get fetchArtwork => 'Obtener portadas';

  @override
  String get artworkServiceUnavailable =>
      'El servicio de portadas no está disponible';

  @override
  String get noMissingArtworkFound =>
      'No se encontraron portadas faltantes en línea';

  @override
  String updatedArtworkForAlbums(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Portadas actualizadas para $count álbumes',
      one: 'Portada actualizada para 1 álbum',
    );
    return '$_temp0';
  }

  @override
  String get keepThisOne => 'Conservar esta';

  @override
  String markAsCopyToKeep(String title) {
    return 'Marcar \"$title\" como la copia a conservar';
  }

  @override
  String get deleteFile => 'Eliminar archivo';

  @override
  String removeFromDevice(String title) {
    return 'Eliminar \"$title\" de tu dispositivo';
  }

  @override
  String keepingTitle(String title) {
    return 'Conservando \"$title\"';
  }

  @override
  String get deleteThisFile => '¿Eliminar este archivo?';

  @override
  String deleteFileConfirmBody(String title) {
    return '\"$title\" se eliminará permanentemente de tu dispositivo. Esta acción no se puede deshacer.';
  }

  @override
  String get deleteIsUnavailable =>
      'La eliminación no está disponible en este momento';

  @override
  String failedToDelete(String message) {
    return 'Error al eliminar: $message';
  }

  @override
  String deletedTitle(String title) {
    return 'Se eliminó \"$title\"';
  }

  @override
  String get duplicateCleaner => 'Limpiador de duplicados';

  @override
  String get fetchMissingArtworkTooltip => 'Obtener portadas faltantes';

  @override
  String get noDuplicatesFound => '¡No se encontraron duplicados!';

  @override
  String get libraryCleanlyOrganized => 'Tu biblioteca está bien organizada.';

  @override
  String get kept => 'Conservada';

  @override
  String get resolveDuplicate => 'Resolver duplicado';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get radioTitle => 'Radio';

  @override
  String get radioSubtitle => 'Radio por internet y transmisiones en vivo';

  @override
  String get radioAddStation => 'Añadir emisora';

  @override
  String get radioImportPlaylist => 'Importar .m3u';

  @override
  String get radioEmptyTitle => 'Aún no hay emisoras';

  @override
  String get radioEmptySubtitle =>
      'Añade una URL de transmisión o importa una lista .m3u para empezar a escuchar.';

  @override
  String get radioStationName => 'Nombre de la emisora';

  @override
  String get radioStationUrl => 'URL de transmisión';

  @override
  String get radioAdd => 'Añadir';

  @override
  String get radioCancel => 'Cancelar';

  @override
  String get radioDelete => 'Eliminar';

  @override
  String get radioDeleteTitle => '¿Eliminar emisora?';

  @override
  String radioDeleteMessage(String name) {
    return '¿Quitar \"$name\" de tus emisoras?';
  }

  @override
  String get radioInvalidUrl =>
      'Introduce una URL de transmisión http(s) válida';

  @override
  String get radioImportTitle => 'Importar .m3u';

  @override
  String get radioImportHint => 'Pega el contenido de la lista .m3u';

  @override
  String get radioImport => 'Importar';

  @override
  String radioImportedCount(int count) {
    return '$count emisoras importadas';
  }

  @override
  String get radioNoStreamsFound =>
      'No se encontraron URL de transmisión http(s)';

  @override
  String get radioPlay => 'Reproducir';

  @override
  String get radioCuratedBrowse => 'Explorar emisoras seleccionadas';

  @override
  String get radioDirectoryBrowse => 'Explorar directorio de radio';

  @override
  String get radioDirectoryHint => 'Buscar emisoras por nombre';

  @override
  String get radioDirectoryEmpty => 'No se encontraron emisoras';

  @override
  String get radioDirectoryError => 'No se pudo cargar el directorio de radio';

  @override
  String get radioDirectoryAdded => 'Añadida';

  @override
  String get radioDirectoryUnreachable =>
      'No se pudo acceder a esta emisión. Prueba otra emisora.';

  @override
  String radioCuratedAdded(int count) {
    return '$count emisoras seleccionadas añadidas';
  }

  @override
  String get radioCuratedUpToDate =>
      'Todas las emisoras seleccionadas ya están en tu lista';

  @override
  String get radioCuratedTitle => 'Emisoras seleccionadas';

  @override
  String get radioEditStation => 'Editar emisora';

  @override
  String get radioEdit => 'Editar';

  @override
  String get radioSave => 'Guardar';

  @override
  String get radioUrlRequired => 'Introduce una URL de emisión';

  @override
  String get radioUrlMalformed => 'No se pudo interpretar la URL';

  @override
  String get radioUrlScheme => 'Solo se admiten emisiones http:// y https://';

  @override
  String get radioUrlNoHost => 'A la URL le falta el nombre del host';

  @override
  String get settingsRebuildSearchIndexTitle =>
      'Reconstruir índice de búsqueda';

  @override
  String get settingsRebuildSearchIndexSubtitle =>
      'Corrige resultados de búsqueda faltantes reconstruyendo el índice de texto completo';

  @override
  String get settingsSearchIndexRebuilt => 'Índice de búsqueda reconstruido';

  @override
  String get settingsSearchIndexRebuildFailed =>
      'No se pudo reconstruir el índice de búsqueda';

  @override
  String get followTrackSampleRateTitle =>
      'Seguir la frecuencia de muestreo de la pista';

  @override
  String get followTrackSampleRateSubtitle =>
      'Reconfigura la salida a la frecuencia nativa de cada pista; se omite en Bluetooth y no repite cambios';

  @override
  String get followTrackSampleRateBluetooth =>
      'Se omite en Bluetooth: el enlace del códec/AVRCP controla la frecuencia';

  @override
  String get followTrackRequiresBitPerfect =>
      'Requiere salida Bit-Perfect: la frecuencia de la pista solo se aplica en la ruta USB exclusiva';

  @override
  String get strictBitPerfectTitle => 'Bit-perfect estricto (sin remuestreo)';

  @override
  String get strictBitPerfectSubtitle =>
      'Fuerza Bit-Perfect + omisión del DSP y sigue la frecuencia de cada pista para que el DAC reciba las muestras exactas';

  @override
  String get strictBitPerfectBluetooth =>
      'No disponible: Bluetooth transcodifica — el bit-perfect estricto necesita un DAC USB';

  @override
  String get strictBitPerfectActive =>
      'Bit-perfect estricto ACTIVADO: EQ, ReplayGain, efectos y crossfade están silenciados para que las muestras exactas lleguen al DAC';

  @override
  String get dsdOutputModeTitle => 'Salida DSD';

  @override
  String get dsdOutputModeSubtitle =>
      'Cómo llegan los archivos DSF/DFF al DAC: decodificación a PCM, o DSD nativo transmitido como DSD sobre PCM';

  @override
  String get dsdDopRequiresUsbDac =>
      'Requiere un DAC USB conectado compatible con DSD sobre PCM (DoP)';

  @override
  String get dsdOutputPcm => 'PCM';

  @override
  String get dsdOutputDop => 'DoP';

  @override
  String get dsdOutputNative => 'Nativo';

  @override
  String get dsdNativeUnavailable =>
      'Requiere un DAC con un alt setting DSD nativo';

  @override
  String get conversionQuality => 'Calidad de conversión';

  @override
  String get conversionQualityDesc =>
      'Solo actúa si la frecuencia del sink difiere; no afecta al bit-perfect.';

  @override
  String get conversionOff => 'Desactivado';

  @override
  String get settingsUac2VolumeTitle => 'Volumen UAC2';

  @override
  String get settingsUac2VolumeDesc =>
      'Mueve el atenuador propio del DAC; 100 % es unidad.';

  @override
  String get settingsUac2VolumeUnsupported =>
      'Este DAC no expone control de volumen por hardware.';

  @override
  String get conversionTaps64 => '64 taps (rápido)';

  @override
  String get conversionTaps128 => '128 taps';

  @override
  String get conversionTaps256 => '256 taps (equilibrado)';

  @override
  String get conversionTaps512 => '512 taps (mejor)';

  @override
  String get settingsBatterySaverTitle => 'Ahorro de batería';

  @override
  String get settingsBatterySaverDesc =>
      'Desactiva las etapas DSP pesadas y mantiene el ecualizador.';

  @override
  String get settingsChannelTrimsTitle => 'Ajuste y retardo por canal';

  @override
  String get settingsChannelTrimsDesc =>
      'Nivel y distancia por canal para salidas de 2 a 8 canales.';

  @override
  String channelTrim(int channel) {
    return 'Ajuste $channel';
  }

  @override
  String channelDelay(int channel) {
    return 'Retardo $channel';
  }

  @override
  String get autoeqParametricImport => 'Importar perfil paramétrico';

  @override
  String get autoeqParametricImportHint => 'AutoEq ParametricEQ.txt';

  @override
  String autoeqParametricImported(String name) {
    return 'Se importó «$name»';
  }

  @override
  String get autoeqParametricImportFailed => 'No se pudo importar este perfil';

  @override
  String get autoeqParametricNoFilters =>
      'No hay filtros utilizables en este archivo';

  @override
  String get autoeqTargetCurve => 'Curva objetivo';

  @override
  String get autoeqTargetCurveNone => 'Ninguna';

  @override
  String get abxScreenTitle => 'Prueba ABX a ciegas';

  @override
  String get abxScreenSubtitle =>
      'Alterna entre dos condiciones sin saber cuál es cuál.';

  @override
  String get abxStart => 'Empezar';

  @override
  String get abxRestart => 'Reiniciar';

  @override
  String get abxBypassCondition => 'Sin procesado';

  @override
  String get abxDspCondition => 'DSP';

  @override
  String abxTrialLabel(int current, int total) {
    return 'Ensayo $current de $total';
  }

  @override
  String get abxQuestion => '¿Qué condición es X?';

  @override
  String get abxAnswerA => 'X es A';

  @override
  String get abxAnswerB => 'X es B';

  @override
  String get abxCorrectShort => 'Correcto';

  @override
  String get abxIncorrectShort => 'Incorrecto';

  @override
  String get abxResultTitle => 'Resultado';

  @override
  String abxPValue(String value) {
    return 'p = $value';
  }

  @override
  String get abxVerdictInsufficient => 'Ensayos insuficientes';

  @override
  String get abxVerdictChance => 'No mejor que el azar';

  @override
  String get abxVerdictSuggestive => 'Sugerente';

  @override
  String get abxVerdictSignificant => 'Significativo';

  @override
  String get abxVerdictStrong => 'Evidencia fuerte';

  @override
  String get abxNeedsPlayback =>
      'Reproduce una pista y activa el DSP para hacer esta prueba.';

  @override
  String get remoteKindSubsonic => 'Subsonic / Navidrome';

  @override
  String get remoteSubsonicUrl => 'URL del servidor';

  @override
  String get remoteSubsonicUser => 'Usuario';

  @override
  String get remoteSubsonicPassword => 'Contraseña';

  @override
  String get remoteUpnpServers => 'Servidores multimedia UPnP';

  @override
  String get remoteUpnpSearching => 'Buscando servidores multimedia…';

  @override
  String get remoteUpnpNone => 'No se encontró ningún servidor multimedia';

  @override
  String get remoteUpnpUse => 'Usar este servidor';

  @override
  String get enableShuffle => 'Activar aleatorio';

  @override
  String get disableShuffle => 'Desactivar aleatorio';

  @override
  String get like => 'Me gusta';

  @override
  String get unlike => 'Quitar me gusta';

  @override
  String get mute => 'Silenciar';

  @override
  String get unmute => 'Activar sonido';

  @override
  String get volume => 'Volumen';

  @override
  String get audioOutputAndDac => 'Salida de audio y DAC';

  @override
  String get toggleSideQueue => 'Mostrar u ocultar la cola lateral';

  @override
  String get fullscreenPlayer => 'Reproductor a pantalla completa';

  @override
  String nowPlayingSemantics(String title, String artist) {
    return 'Reproduciendo: $title de $artist';
  }

  @override
  String resumeFromPrompt(String time) {
    return '¿Reanudar desde $time?';
  }

  @override
  String setLoopPointA(String time) {
    return 'Establecer punto de bucle A ($time)';
  }

  @override
  String setLoopPointB(String time) {
    return 'Establecer punto de bucle B ($time)';
  }

  @override
  String get enableAbLoop => 'Activar bucle A-B';

  @override
  String get disableAbLoop => 'Desactivar bucle A-B';

  @override
  String get clearAbLoop => 'Borrar bucle A-B';

  @override
  String audioDelayTooltip(int ms) {
    return 'Retardo de audio ($ms ms)';
  }

  @override
  String audioDelayMsLabel(int ms) {
    return 'Retardo de audio: $ms ms';
  }

  @override
  String get audioDelayHelp =>
      'Los valores positivos retrasan el audio (p. ej., Bluetooth o vídeo lento).';

  @override
  String get themeExported => 'Tema exportado a la hoja de compartir';

  @override
  String get themeExportFailed => 'No se pudo exportar el tema';

  @override
  String get themeImportFailed => 'Error al analizar el JSON del tema';

  @override
  String get themeApplied => '¡Tema personalizado aplicado!';

  @override
  String get invalidThemeJson => 'Formato JSON del tema no válido';

  @override
  String get notificationPermissionTitle => 'Mostrar controles de reproducción';

  @override
  String get notificationPermissionRationale =>
      'Permite las notificaciones para que Pulsr muestre los controles de reproducción en la pantalla de bloqueo y en el panel de notificaciones.';

  @override
  String get notificationPermissionAllow => 'Permitir';

  @override
  String get notificationPermissionNotNow => 'Ahora no';

  @override
  String get onboardingNotificationDenied =>
      'Las notificaciones están desactivadas. Puedes activarlas más tarde en Ajustes.';

  @override
  String get onboardingScanFailed =>
      'No se pudo escanear tu biblioteca. Puedes reintentarlo desde Ajustes.';

  @override
  String get onboardingPermissionRationale =>
      'Sin acceso al audio tu biblioteca estara vacia. Puedes continuar con acceso limitado y conceder el permiso mas tarde desde Ajustes.';

  @override
  String get continueLimitedAccess => 'Continuar con acceso limitado';

  @override
  String get notFoundGeneric => 'No encontrado';

  @override
  String get albumNotFoundHint =>
      'Album no encontrado — abrelo desde la biblioteca.';

  @override
  String get artistNotFoundHint =>
      'Artista no encontrado — abrelo desde la biblioteca.';

  @override
  String get genreNotFoundHint =>
      'Genero no encontrado — abrelo desde la biblioteca.';

  @override
  String get yearNotFoundHint =>
      'Ano no encontrado — abrelo desde la biblioteca.';

  @override
  String get playlistNotFoundHint =>
      'Lista no encontrada — abrela desde la biblioteca.';

  @override
  String get folderNotFound => 'Carpeta no encontrada';

  @override
  String get songNotFound => 'Cancion no encontrada';

  @override
  String get couldNotLoadAlbumSongs =>
      'No se pudieron cargar las canciones del album';

  @override
  String get couldNotLoadFolderSongs =>
      'No se pudieron cargar las canciones de la carpeta';

  @override
  String get libraryReadError => 'Algo salio mal al leer tu biblioteca.';

  @override
  String get folderExcluded => 'Carpeta excluida del analisis';

  @override
  String get folderIncluded => 'Carpeta incluida en el analisis';

  @override
  String get clearQueueConfirm =>
      'Vaciar la cola? (Se conservara la cancion en reproduccion)';

  @override
  String get queueCleared => 'Cola borrada';

  @override
  String get queueSaved => 'Lista guardada';

  @override
  String get saveAsPlaylist => 'Guardar como lista';

  @override
  String get saveFailed => 'Error al guardar';

  @override
  String get addToQueue => 'Anadir a la cola';

  @override
  String get rename => 'Renombrar';

  @override
  String get export => 'Exportar';

  @override
  String get sortAZ => 'Nombre (A-Z)';

  @override
  String get emptyPlaylist => 'No hay pistas en esta lista.';

  @override
  String get playlistLoadFailed => 'No se pudo cargar la lista.';

  @override
  String get importFailed => 'Error al importar.';

  @override
  String get exportFailed => 'Error al exportar.';

  @override
  String get editSmartRules => 'Editar reglas inteligentes';

  @override
  String get sortTrackNumber => 'Numero de pista';

  @override
  String get setAsRingtone => 'Establecer como tono';

  @override
  String get ringtoneSet => 'Tono establecido correctamente';

  @override
  String get ringtoneFailed => 'No se pudo establecer el tono.';

  @override
  String get changeCover => 'Cambiar portada';

  @override
  String get removeCover => 'Quitar portada';

  @override
  String get trackBpm => 'BPM de la pista';

  @override
  String get bpmCleared => 'Ajuste de BPM eliminado.';

  @override
  String get bookmarkCleared => 'Marcador eliminado.';

  @override
  String get backupExportFailed => 'Error al exportar la copia.';

  @override
  String get backupImportFailed => 'Error al importar la copia.';

  @override
  String get proxySaved => 'Ajustes de proxy guardados.';

  @override
  String get castDevice => 'Dispositivo de Cast';

  @override
  String get castCurrentTrack => 'Transmitir pista actual';

  @override
  String get stopCast => 'Detener';

  @override
  String get scanningCastDevices => 'Buscando dispositivos...';

  @override
  String get gotIt => 'Entendido';

  @override
  String get eqResetNotice =>
      'Todos los ajustes de ecualizador y DSP restaurados';

  @override
  String get saveCustomEqPreset => 'Guardar preajuste personalizado';

  @override
  String get importEqPreset => 'Importar preajuste de EQ';

  @override
  String get importAction => 'Importar';

  @override
  String get customFreqsApplied => 'Frecuencias personalizadas aplicadas.';

  @override
  String get roomCorrection => 'Correccion de sala';

  @override
  String get measureRoom => 'Medir respuesta de la sala';

  @override
  String get roomWizardDesc => 'Ejecutar el asistente de tonos';

  @override
  String get exportEqFir => 'Exportar EQ actual como FIR';

  @override
  String get firDesc => 'Carga la curva en la etapa de convolucion';

  @override
  String get exportPresetJson => 'Exportar preajuste (JSON)';

  @override
  String get importPresetJson => 'Importar preajuste (JSON)';

  @override
  String get dspInspector => 'Inspector de senal DSP';

  @override
  String get custodyVerifyTitle => 'Verificar cadena de senal';

  @override
  String get custodyVerifying => 'Midiendo ventana de captura...';

  @override
  String get custodyBitExact => 'Bit-exacta (medido)';

  @override
  String get custodyChainModified => 'La cadena modifico las muestras';

  @override
  String get custodyUnverified => 'Sin verificar - captura incompleta';

  @override
  String get custodyNotSupported => 'No disponible en esta plataforma';

  @override
  String get custodyRequiresPlayback =>
      'Reproduce la pista para medir su cadena';

  @override
  String get custodyCertificateSaved => 'Certificado guardado';

  @override
  String get autoEqSearch => 'Busqueda AutoEQ 2.0';

  @override
  String get dynamicsCompressor => 'Compresor de dinamica';

  @override
  String get dspChain => 'Cadena DSP';

  @override
  String get frequencies => 'Frecuencias';

  @override
  String get nativeDspUnavailable =>
      'DSP nativo no disponible en este dispositivo';

  @override
  String get width => 'Amplitud';

  @override
  String get bassMono => 'Bajos mono';

  @override
  String get antiPop => 'Anti-pop';

  @override
  String get addBand => 'Anadir banda';

  @override
  String get modeLabel => 'Modo';

  @override
  String get cutAction => 'Cortar';

  @override
  String get boostAction => 'Realzar';

  @override
  String get filterLabel => 'Filtro';

  @override
  String get peakingFilter => 'Pico';

  @override
  String get lowShelfFilter => 'Estante bajo';

  @override
  String get highShelfFilter => 'Estante alto';

  @override
  String get loudnessContour => 'Contorno de sonoridad';

  @override
  String get loudnessContourDesc => 'Realce de graves/agudos a bajo volumen';

  @override
  String get tpdfDither => 'Dither TPDF';

  @override
  String get targetBitDepth => 'Profundidad de bits objetivo';

  @override
  String get sincResampler => 'Remuestreador Sinc';

  @override
  String get sincDesc =>
      'Android gestiona la conversión durante la reproducción';

  @override
  String get wetDryMix => 'Mezcla Wet/Dry';

  @override
  String get releaseTime => 'Tiempo de liberacion';

  @override
  String get monoLabel => 'Mono';

  @override
  String get neutralCustom => 'Neutro / Personalizado';

  @override
  String eqPresetSaved(Object name) {
    return 'Preajuste \"$name\" guardado!';
  }

  @override
  String customBandFreqs(Object count) {
    return 'Frecuencias de $count bandas';
  }

  @override
  String eqBandLabel(Object number) {
    return 'Banda $number';
  }

  @override
  String get equalizerTitle => 'Ecualizador (EQ)';

  @override
  String get dspSpatialTitle => 'Efectos DSP y espaciales';

  @override
  String get abFlat => 'A/B plano';

  @override
  String get arbitraryEq => 'EQ arbitrario';

  @override
  String get liveProgDsp => 'LiveProg DSP';

  @override
  String get dynamicBass => 'Bajos dinamicos';

  @override
  String get bandsLabel => 'Bandas';

  @override
  String get preampLabel => 'Preamplificador';

  @override
  String get bassEnhancer => 'Realce de bajos';

  @override
  String get volumeBoost => 'Amplificacion';

  @override
  String get highBoostWarn => 'Un realce alto puede distorsionar o fatigar.';

  @override
  String get appliedTuningProfile => 'Perfil de ajuste aplicado';

  @override
  String get resetToFlat => 'Restablecer a plano';

  @override
  String get noHpProfiles => 'No se encontraron perfiles.';

  @override
  String get activeLabel => 'Activo';

  @override
  String get allDspBypassed =>
      'DSP omitido por Bit-Perfect. Desactivalo en Ajustes.';

  @override
  String get spatialAudio => 'Audio espacial';

  @override
  String get spatialApi => 'API espacial';

  @override
  String get spatialApiDesc => 'API con seguimiento de cabeza';

  @override
  String get soundstageWidening => 'Ampliacion de escena';

  @override
  String get virtualizerDesc => 'Expansion estereo del virtualizador';

  @override
  String get studioDynamics => 'Dinamica y limitador';

  @override
  String get multibandDesc => 'Motor de compresion multibanda';

  @override
  String get crossfeedHp => 'Crossfeed (auriculares)';

  @override
  String get crossfeedNatural => 'Simulacion de sala natural';

  @override
  String get crossfeedAlgorithm => 'Algoritmo de crossfeed';

  @override
  String get bs2bActive => 'Red BS2B activa.';

  @override
  String get customDelayLine => 'Linea de retardo personalizada';

  @override
  String get delayTime => 'Tiempo de retardo';

  @override
  String get oppositeEarBleed => 'Fuga al oido opuesto';

  @override
  String get lookaheadLimiter => 'Limitador brickwall';

  @override
  String get lookaheadDesc => 'Proteccion anti-saturacion';

  @override
  String get ceilingThreshold => 'Umbral de techo';

  @override
  String get stereoBalanceMono => 'Balance y mezcla mono';

  @override
  String get panDesc => 'Balance izquierdo/derecho';

  @override
  String get roomConv => 'Convolucion de sala';

  @override
  String get irDesc => 'Simulacion por respuesta al impulso';

  @override
  String get multibandWarmth => 'Calidez multibanda';

  @override
  String get bassMonoDesc => 'Bajos a mono, elimina cancelacion';

  @override
  String get antiPopDesc => 'Limita picos para proteger altavoces';

  @override
  String get ditherDesc => 'Dither (omitido en Bluetooth)';

  @override
  String get editGraphicEq => 'Editar texto y preajustes...';

  @override
  String get openEelEditor => 'Abrir editor EEL...';

  @override
  String get acousticCalibModel => 'Modelo de calibracion';

  @override
  String get notAppliedWarn => 'No aplicado por el motor en este dispositivo.';

  @override
  String get hwFxUnavailable => 'Efectos de hardware no disponibles';

  @override
  String get hwFxDesc => 'AudioFX y ecualizador soportados en Android.';

  @override
  String get systemFxActive =>
      'Mejora del sistema activa. Ejecutar DSP encima puede duplicar el procesado. Desactiva Dolby/OEM o usa Bit-Perfect.';

  @override
  String get pasteJsonPreset => 'Pega un preajuste JSON:';

  @override
  String get centerFreqHelp =>
      'Frecuencia central por banda, ascendente entre 10 Hz y 30 kHz.';

  @override
  String get roomMeasureHelp => 'Mide tu sala y exporta la correccion.';

  @override
  String get dspDisabledBp =>
      'DSP omitido por Bit-Perfect. Desactivalo en Ajustes.';

  @override
  String get saturationBandDesc => 'Limita la saturacion a medios.';

  @override
  String get matchLogic => 'LOGICA DE COINCIDENCIA';

  @override
  String get rulesLabel => 'REGLAS';

  @override
  String get sortingLimit => 'ORDEN Y LIMITE';

  @override
  String get sortField => 'Campo de orden';

  @override
  String get titleLabel => 'Titulo';

  @override
  String get playCountLabel => 'Reproducciones';

  @override
  String get lastPlayedLabel => 'Ultima reproduccion';

  @override
  String get yearLabel => 'Ano';

  @override
  String get trackLimit => 'Limite de pistas';

  @override
  String get matchingPreview => 'VISTA PREVIA';

  @override
  String get yesBool => 'Si (verdadero)';

  @override
  String get noBool => 'No (falso)';

  @override
  String get noRuleMatch => 'Sin coincidencias.';

  @override
  String get cannotDownloadEmpty => 'Lista vacia, nada que descargar.';

  @override
  String get cannotExportEmpty => 'Lista vacia, nada que exportar.';

  @override
  String get cannotShareEmpty => 'Lista vacia, nada que compartir.';

  @override
  String get downloadAllTracks => 'Descargar todo';

  @override
  String get exportM3u => 'Exportar como M3U';

  @override
  String get manageSongs => 'Gestionar canciones';

  @override
  String get sharePlaylist => 'Compartir lista';

  @override
  String get downloadAll => 'Descargar todo';

  @override
  String get saveToPulsr => 'Guardar en Pulsr';

  @override
  String get fetchingYtmTracks => 'Obteniendo pistas...';

  @override
  String get ytmHeader => 'YOUTUBE MUSIC';

  @override
  String get importTracks => 'Importar pistas';

  @override
  String get importYtmFav => 'Importar favoritos';

  @override
  String get pastePlaylistLink => 'Pega un enlace de lista';

  @override
  String get noFavToDownload => 'Sin favoritos para descargar.';

  @override
  String get syncingYtm => 'Sincronizando...';

  @override
  String get sessionExpired => 'Sesion expirada. Inicia sesion.';

  @override
  String get libLoadFailed => 'No se pudo cargar la biblioteca.';

  @override
  String get scanPrompt => 'Escanea tu dispositivo.';

  @override
  String get noMusicYet => 'Sin musica aun';

  @override
  String get ytmPromo => 'Millones de canciones en linea';

  @override
  String get loadMoreHistory => 'Cargar mas historial';

  @override
  String get noRecentSongs => 'Sin reproducciones recientes';

  @override
  String get recentEmptyHint => 'Reproduce musica y aparecera aqui.';

  @override
  String get songInfo => 'Info de cancion';

  @override
  String get reciterStyle => 'ESTILO DE RECITADOR';

  @override
  String get learningSpeed => 'Velocidad de aprendizaje';

  @override
  String get reciterSpeedDesc => 'Ralentiza para memorizar';

  @override
  String get outputHardware => 'HARDWARE DE SALIDA';

  @override
  String get resetProfile => 'Restablecer perfil';

  @override
  String get reciterDesc => 'Perfiles optimizados para voz';

  @override
  String get sibilanceDesc => 'Sibilancia atenuada. Reduccion no disponible.';

  @override
  String get compressorTitle => 'Compresor multibanda';

  @override
  String get compressorDesc =>
      'Compresor nativo de 4 bandas. Domina cada banda.';

  @override
  String get compressorLimitDesc =>
      'Ratio y Attack requieren el motor del sistema.';

  @override
  String get resetStudioDefaults => 'Restablecer valores de estudio';

  @override
  String get studioCompressor => 'Compresor dinamico de estudio';

  @override
  String get studioCompressorDesc => 'Procesamiento dinamico de estudio.';

  @override
  String get bytecodeJit => 'Bytecode JIT';

  @override
  String get compileRun => 'Compilar y ejecutar';

  @override
  String get eelCompiled => 'Script compilado y cargado.';

  @override
  String get exampleScripts => 'Scripts de ejemplo';

  @override
  String get eelEditor => 'Editor EEL';

  @override
  String get liveSliders => 'Controles en vivo';

  @override
  String get liveProgDspTitle => 'DSP programable en vivo';

  @override
  String get lyricsEditorTitle => 'Editor de letras';

  @override
  String get nowAtLabel => 'Ahora en';

  @override
  String get pitchShift => 'Tono';

  @override
  String get activeProfile => 'Perfil activo';

  @override
  String get openVdc => 'Abrir .vdc';

  @override
  String get refHpProfiles => 'Perfiles de referencia';

  @override
  String get dspViperDdcDemoTitle => 'Perfiles de demostración / provisionales';

  @override
  String get dspViperDdcDemoNote =>
      'Los perfiles incluidos son ilustrativos. Carga un archivo .vdc real para una corrección medida.';

  @override
  String get bookmarkLabel => 'Marcador';

  @override
  String get bookmarkHint => 'Marcadores para la pista actual.';

  @override
  String get defaultGlobalEq => 'Por defecto (EQ global)';

  @override
  String get dspSavedAlbum => 'Ajustes guardados.';

  @override
  String get saveDspAlbum => 'Guardar ajustes del album';

  @override
  String get playbackTools => 'Herramientas';

  @override
  String get trackEqOverride => 'EQ de pista';

  @override
  String get trackRating => 'Calificacion';

  @override
  String get trackVolumeOffset => 'Desplazamiento de volumen';

  @override
  String get bpmXfadeDesc => 'Para crossfade sincronizado. Rango 40-240.';

  @override
  String get rgOff => 'Apagado';

  @override
  String get rgTrack => 'Pista';

  @override
  String get rgAlbum => 'Álbum';

  @override
  String get rgAuto => 'Auto';

  @override
  String get autoCalibrate => 'Autocalibrar';

  @override
  String get noSessionLogs => 'Sin registros aun';

  @override
  String get dspInspectorDebug => 'Inspector y depuracion';

  @override
  String get bpResolved => 'Resuelto: bypass desactivado.';

  @override
  String get replayGainTitle => 'Normalizacion ReplayGain';

  @override
  String get appColorSource => 'Fuente de color';

  @override
  String get importMilk => 'Importar .milk';

  @override
  String get importJsonViz => 'Importar visualizador JSON';

  @override
  String get loadJsonVizDesc => 'Carga un preajuste .json';

  @override
  String get loadMilkDesc => 'Carga un archivo Milkdrop';

  @override
  String get npArtworkSwipe => 'Deslizar caratula';

  @override
  String get npDoubleTap => 'Doble toque';

  @override
  String get selectPlayerTheme => 'Elegir tema';

  @override
  String get aboutBlurb => 'Reproductor local de alta fidelidad.';

  @override
  String get accentPalette => 'Paleta de acento';

  @override
  String get ambientGlow => 'Resplandor ambiental';

  @override
  String get applyTheme => 'Aplicar tema';

  @override
  String get themeStudio => 'Estudio de temas';

  @override
  String get glowDesc => 'Brilla con la caratula';

  @override
  String get importThemeJson => 'Importar tema JSON';

  @override
  String get livePreview => 'Vista previa';

  @override
  String get pasteThemeJson => 'Pega un JSON valido:';

  @override
  String playAllCount(Object count) {
    return 'Todo ($count)';
  }

  @override
  String noResultsFor(Object query) {
    return 'Sin resultados para \"$query\"';
  }

  @override
  String selectedCount(Object count) {
    return '$count seleccionados';
  }

  @override
  String addedToQueue(Object count) {
    return '$count anadidas a la cola';
  }

  @override
  String autoDjAdded(int count) {
    return 'Auto-DJ añadió $count temas similares';
  }

  @override
  String get autoDjEmpty =>
      'No se encontraron temas similares en tu biblioteca';

  @override
  String savedToLocal(Object title, Object count) {
    return '\"$title\" guardada ($count)';
  }

  @override
  String playlistExported(Object count) {
    return 'Lista exportada ($count).';
  }

  @override
  String queuedForDownload(Object count) {
    return '$count en cola de descarga...';
  }

  @override
  String previewTrackCount(Object count) {
    return '$count pistas';
  }

  @override
  String get unlimited => 'Ilimitado';

  @override
  String get invalidNumber => 'Introduce un número entero mayor que 0';

  @override
  String previewTruncated(Object count) {
    return 'Mostrando las primeras $count coincidencias';
  }

  @override
  String get expandPlayer => 'Expandir reproductor';

  @override
  String get dismissPlayer => 'Cerrar reproductor';

  @override
  String get loadMore => 'Cargar más';

  @override
  String get loadingMoreSongs => 'Cargando más canciones…';

  @override
  String btCalibrated(Object ms) {
    return 'Latencia: $ms ms';
  }

  @override
  String importedOnline(Object count) {
    return 'Importados $count!';
  }

  @override
  String syncedOnline(Object count) {
    return 'Sincronizados $count.';
  }

  @override
  String syncFailed(Object error) {
    return 'Error: $error';
  }

  @override
  String scanComplete(Object count) {
    return 'Escaneo completo: $count.';
  }

  @override
  String loadSongsFailed(Object title) {
    return 'Sin canciones para $title';
  }

  @override
  String removedFavorite(Object title) {
    return '\"$title\" eliminada de favoritas';
  }

  @override
  String get removeFromFavorites => 'Quitar de favoritos';

  @override
  String cornerRadiusLabel(Object px) {
    return 'Radio de esquinas (${px}px)';
  }

  @override
  String vdcLoaded(Object name) {
    return 'Perfil cargado: $name';
  }

  @override
  String vdcFailed(Object error) {
    return 'Error al cargar .vdc: $error';
  }

  @override
  String conflictsWith(Object name) {
    return 'Conflicto con: $name';
  }

  @override
  String get visualizerStyleLabel => 'Estilo de visualizador';

  @override
  String get doneAction => 'Listo';

  @override
  String get scrobblerSaved => 'Credenciales guardadas.';

  @override
  String get usbPermDenied => 'Permiso USB denegado';

  @override
  String get hwVolume => 'Volumen de hardware';

  @override
  String get ytmDisconnected => 'Desconectado de YouTube Music';

  @override
  String get allowBackground => 'Permitir en segundo plano';

  @override
  String get totalScrobbles => 'Total:';

  @override
  String get lastScrobbled => 'Ultimo:';

  @override
  String get quickPresets => 'PREAJUSTES';

  @override
  String get savedProxyPool => 'LISTA GUARDADA';

  @override
  String get noProxiesPool => 'Sin proxies';

  @override
  String get importProxies => 'Importar proxies';

  @override
  String get importProxiesDesc => 'Importa tu lista (.txt) o pega lineas.';

  @override
  String get pasteOrPick => 'Pega lineas o elige archivo.';

  @override
  String get bypassHostsDesc => 'Estos hosts conectan directo.';

  @override
  String get pasteClipboard => 'Pegar portapapeles';

  @override
  String get pickFile => 'Elegir archivo';

  @override
  String get importParse => 'Importar y analizar';

  @override
  String get importPaste => 'Importar / Pegar';

  @override
  String get sortBySpeed => 'Ordenar por velocidad';

  @override
  String get testingLabel => 'Probando';

  @override
  String get failedLabel => 'Fallo';

  @override
  String get unverifiedLabel => 'Sin verificar';

  @override
  String get clearAll => 'Borrar todo';

  @override
  String get suggestCreateFailed => 'No se pudo crear.';

  @override
  String get mostCompatible => 'Mas compatible';

  @override
  String get loadTracksFailed => 'Sin pistas para esta lista.';

  @override
  String get noLikedToDownload => 'Sin Me gusta. Sincroniza.';

  @override
  String get fetchingAccount => 'Obteniendo listas...';

  @override
  String get noAccountPlaylists => 'Sin listas en tu biblioteca.';

  @override
  String get selectPlaylistHint => 'Elige una lista';

  @override
  String get signInToSync => 'Inicia sesion para sincronizar.';

  @override
  String get suggestedForYou => 'SUGERENCIAS';

  @override
  String get accountPlaylists => 'LISTAS DE CUENTA';

  @override
  String get addedPlaylists => 'LISTAS ANADIDAS';

  @override
  String get addYtmUrl => 'Anadir URL de lista';

  @override
  String get connectYtm => 'Conectar YouTube Music';

  @override
  String get exportBackup => 'Exportar copia';

  @override
  String get importBackup => 'Importar copia';

  @override
  String get backupExportDesc => 'Guarda todo en JSON';

  @override
  String get backupImportDesc => 'Restaura desde JSON';

  @override
  String get backupTooLarge => 'Archivo muy grande (max 10 MB)';

  @override
  String get backupMissing => 'El archivo no existe';

  @override
  String get backupInvalid => 'JSON invalido';

  @override
  String get clearCacheReset => 'Borrar cache';

  @override
  String get cookiesCleared => 'Cache borrada. Recargando...';

  @override
  String get forceEgypt => 'Forzar modo Egipto';

  @override
  String get googleBlockHelp => 'Si Google bloquea el login, pega tus cookies:';

  @override
  String get importCookiesToken => 'Importar cookies manual';

  @override
  String get importCookiesManual => 'Importar cookies';

  @override
  String get loginDetected => 'Login detectado! Pulsa \"Listo\".';

  @override
  String get confirmAccount => 'Usa la cuenta correcta. Pulsa \"Listo\".';

  @override
  String get openYtmWebDirect => 'Abrir web directamente';

  @override
  String get openYtWeb => 'Abrir YouTube Web';

  @override
  String get completeSignInFirst => 'Completa el login primero.';

  @override
  String get googleTvSignIn => 'Login con Google TV';

  @override
  String get googleBlockTip => 'Consejo: pega tus cookies del navegador.';

  @override
  String get ipOutsideYtm =>
      'Tu IP esta fuera del soporte de YouTube Music Web. Fuerza el modo Egipto o cambia a YouTube Web (sin bloqueo).';

  @override
  String get ytmRestricted => 'YouTube Music restringido en tu region';

  @override
  String importedPresetTpl(Object preset, Object name) {
    return 'Importado $preset: $name';
  }

  @override
  String appliedProfileTpl(Object profile, Object name) {
    return 'Aplicado $profile: $name';
  }

  @override
  String proxyImported(Object count) {
    return 'Importados $count';
  }

  @override
  String proxyActivated(Object addr) {
    return 'Proxy activado: $addr';
  }

  @override
  String proxyPresetApplied(Object name, Object host, Object port) {
    return 'Preajuste aplicado: $name ($host:$port)';
  }

  @override
  String pickFileFailed(Object error) {
    return 'Error al elegir: $error';
  }

  @override
  String importPlaylistFailed(Object error) {
    return 'Error al importar: $error';
  }

  @override
  String fetchingForDownload(Object title) {
    return 'Obteniendo \"$title\"...';
  }

  @override
  String suggestedCreated(Object title, Object count) {
    return '\"$title\" creada ($count).';
  }

  @override
  String entryAdded(Object count) {
    return '$count - Anadidas';
  }

  @override
  String tapToCreate(Object count) {
    return '$count - Toca para crear';
  }

  @override
  String importMatched(Object matched, Object total) {
    return '$matched de $total.';
  }

  @override
  String accountPlaylistCount(Object count) {
    return '$count listas';
  }

  @override
  String historyLine(Object count) {
    return 'Historial: $count';
  }

  @override
  String backupExportedTo(Object uri) {
    return 'Copia exportada a $uri';
  }

  @override
  String tryIdentity(Object name) {
    return 'Probar $name';
  }

  @override
  String clearPoolConfirm(Object count) {
    return 'Borrar los $count?';
  }

  @override
  String get playingOnCast => 'Reproduciendo en Cast';

  @override
  String get castConnected => 'Conectado';

  @override
  String get resumeAction => 'Continuar';

  @override
  String get notSetLabel => 'Sin definir';

  @override
  String get bookmarkSaved => 'Marcador guardado.';

  @override
  String get bookmarkEarly => 'Reproduce mas de 0:05.';

  @override
  String resumeAtTpl(Object time) {
    return 'Continuar en $time';
  }

  @override
  String get selectAllAction => 'Seleccionar todo';

  @override
  String get clearPoolTitle => 'Borrar lista?';

  @override
  String get milkRendererDesc => 'Renderizador Milkdrop';

  @override
  String get includedLabel => 'Incluido';

  @override
  String get noneLabel => 'Ninguno';

  @override
  String queuedFromTitle(Object count, Object title) {
    return '$count de \"$title\" en cola...';
  }

  @override
  String allDownloaded(Object title) {
    return 'Todo de \"$title\" ya descargado.';
  }

  @override
  String get hwOutputRouting => 'SALIDA DE HARDWARE';

  @override
  String get usbDacAttached => 'DAC USB CONECTADO';

  @override
  String get outputPathDiag => 'DIAGNOSTICO DE SALIDA';

  @override
  String get dsdPcmNote => 'DSD se decodifica a PCM.';

  @override
  String get targetSampleRate => 'FRECUENCIA OBJETIVO';

  @override
  String get targetBitPerfect => 'PROFUNDIDAD Y BIT-PERFECT';

  @override
  String get trackSourceSpecs => 'ESPECIFICACIONES DE FUENTE';

  @override
  String get liveSignalChain => 'CADENA DE SENAL';

  @override
  String get applyDone => 'Aplicar y listo';

  @override
  String get switchOutputPanel => 'Cambia la salida en el panel';

  @override
  String get directBpMode => 'Modo Bit-Perfect directo';

  @override
  String get armedLabel => 'ARMADO';

  @override
  String get bpGuardrails =>
      'Protecciones activas: DSP y ReplayGain omitidos. Usa el volumen del DAC cuando esté activo.';

  @override
  String get bpChainVerified => 'Cadena bit-perfect verificada';

  @override
  String get bpChainResampled => 'Se detectó remuestreo del sistema';

  @override
  String get bpChainDepthReduced => 'Profundidad de bits truncada';

  @override
  String get bpChainInactive => 'Bit-Perfect armado pero inactivo';

  @override
  String get bpChainNotRequested => 'Bit-Perfect desactivado • no medido';

  @override
  String get bpReasonSamplesModified => 'Muestras modificadas por DSP';

  @override
  String get bpReasonHalEffect => 'Efecto HAL activo';

  @override
  String get bpReasonSystemEffect => 'Efecto del sistema activo';

  @override
  String get bpReasonFloatConversion => 'Conversión a coma flotante';

  @override
  String get bpReasonRateUnknown => 'Frecuencia de salida desconocida';

  @override
  String get bpReasonRateNotVerified => 'Frecuencia de salida no verificada';

  @override
  String get bpReasonDepthUnknown => 'Profundidad de salida desconocida';

  @override
  String get bpReasonSourceDepthUnknown => 'Profundidad del origen desconocida';

  @override
  String get bpReasonSourceLossy =>
      'Origen con pérdida • no se puede afirmar bit-perfect';

  @override
  String get bpReasonPrecisionNotPreserved =>
      'Precisión del origen no preservada';

  @override
  String get bpReasonChannelsRemapped => 'El receptor reasignó los canales';

  @override
  String get bpReasonDopCarrier => 'Portadora DoP • bits de marca no medidos';

  @override
  String get bpReasonGainUnknown => 'Ganancia de software ilegible';

  @override
  String get bpReasonNotExclusive => 'Ruta no exclusiva';

  @override
  String get bpReasonUnknown => 'Sin verificar • motivo no disponible';

  @override
  String bpMoreEffects(int count) {
    return '+$count efectos más';
  }

  @override
  String get bpDspBypassed => 'Omitido (Protección Bit-Perfect)';

  @override
  String get bpDspCleanPath => 'Ninguno (Ruta limpia)';

  @override
  String get btAudioCodec => 'CODEC BLUETOOTH';

  @override
  String get earbudsConnected => 'Auriculares conectados.';

  @override
  String get supportedCodecs => 'CODECS (TOCA PARA CAMBIAR)';

  @override
  String get sampleRateLabel => 'FRECUENCIA';

  @override
  String get btSelectSampleRate => 'Elegir frecuencia';

  @override
  String get btSelectBitDepth => 'Elegir profundidad';

  @override
  String get bitDepthLabel => 'PROFUNDIDAD';

  @override
  String get ldacQuality => 'CALIDAD LDAC';

  @override
  String get changeBtCodec => 'Cambiar codec';

  @override
  String get nearbyPermDesc => 'Se necesita permiso de dispositivos.';

  @override
  String get grantBtPerm => 'Conceder permiso';

  @override
  String get leAudio => 'LE AUDIO';

  @override
  String get lc3Negotiation =>
      'Android negocia el LC3. Codec y tasa no ajustables.';

  @override
  String get connectingBt => 'Conectando...';

  @override
  String get bitPerfectMode => 'Modo Bit-Perfect';

  @override
  String get ytmSessionExpired =>
      'Sesion de YouTube Music expirada. Inicia sesion de nuevo.';

  @override
  String get noOnlineMetadata => 'No se encontro metadatos en linea.';

  @override
  String get onlineMetadataApplied => 'Metadatos aplicados!';

  @override
  String get ytmExplore => 'Explorar YouTube Music';

  @override
  String get couldNotLoadYear =>
      'No se pudieron cargar las canciones de este ano';

  @override
  String get studioAudio => 'AUDIO DE ESTUDIO';

  @override
  String get lyricsLabel => 'Letras';

  @override
  String get cloudBackupSync => 'Copia y sincronizacion';

  @override
  String get cloudStorageStatus => 'Estado del almacenamiento';

  @override
  String get cloudBackupDesc =>
      'Copia cifrada bidireccional entre dispositivos.';

  @override
  String get whatGetsSynced => 'Que se sincroniza';

  @override
  String get cloudSyncFavoritesLabel => 'Sincronizar favoritos';

  @override
  String get cloudSyncFavoritesDesc =>
      'Sube y restaura las canciones favoritas entre dispositivos';

  @override
  String get cloudSyncPlaylistsLabel => 'Sincronizar listas';

  @override
  String get cloudSyncPlaylistsDesc =>
      'Sube y restaura tus listas entre dispositivos';

  @override
  String get syncItemsPrefix => 'Favoritos, listas, historial y metadatos ';

  @override
  String get autoFilterVoiceNotes => 'Filtro automatico de notas de voz';

  @override
  String get autoFilterVoiceNotesDesc =>
      'Ignora audios de WhatsApp, Telegram y grabaciones.';

  @override
  String get shortAudioFilterDesc => 'Ignora clips cortos y efectos';

  @override
  String get minFileSize => 'Tamano minimo';

  @override
  String get minFileSizeDesc => 'Excluye fragmentos y archivos danados';

  @override
  String get deviceAudioDirectories => 'DIRECTORIOS DE AUDIO';

  @override
  String get httpHttps => 'HTTP / HTTPS';

  @override
  String get socks5 => 'SOCKS5';

  @override
  String get scrobblingAnalytics => 'Analiticas de scrobbling';

  @override
  String get universalScrobblingEngine => 'Motor universal de scrobbling';

  @override
  String get scrobblingServicesDesc =>
      'Conectado a Last.fm, ListenBrainz, Libre.fm y Webhooks.';

  @override
  String get last7DaysActivity => 'Actividad de 7 dias';

  @override
  String get topScrobbledArtists => 'Artistas más reproducidos';

  @override
  String get themeModeLabel => 'MODO DE TEMA';

  @override
  String get amoledLabel => 'AMOLED';

  @override
  String get settingsSearchHint =>
      'Prueba buscar \"equalizer\", \"dark mode\", \"crossfade\", \"proxy\", \"cache\" o \"scrobble\".';

  @override
  String get bitPerfectLabel => 'BIT-PERFECT';

  @override
  String get automationRules => 'Reglas de automatizacion';

  @override
  String get automationRulesDesc =>
      'Aplica un perfil automaticamente cuando ocurre un evento.';

  @override
  String get noAutomationRules => 'Sin reglas configuradas.';

  @override
  String get playbackStopsScreenOff => 'Se detiene al apagar la pantalla?';

  @override
  String get batteryExemptionDesc =>
      'Algunos fabricantes detienen la reproduccion en segundo plano. Concede la exencion de bateria.';

  @override
  String get deviceGuide => 'Guia de dispositivos';

  @override
  String get sponsorBlockCategoriesLabel => 'Categorias de SponsorBlock';

  @override
  String get syncedLabel => 'SINCRONIZADO';

  @override
  String get quickDiscovery => 'DESCUBRIMIENTO RAPIDO';

  @override
  String get ytmSearchDesc => 'Millones de canciones sin anuncios.';

  @override
  String get popularSearches => 'BUSQUEDAS POPULARES';

  @override
  String get quranMode => 'Modo Coran';

  @override
  String get managePlaylist => 'Gestionar lista';

  @override
  String get exportFailedRetry => 'Error al exportar. Intenta de nuevo.';

  @override
  String get appliedGraphicEq => 'Curva GraphicEq aplicada';

  @override
  String get arbitraryResponseEq => 'EQ de respuesta arbitraria';

  @override
  String get graphicEqSpec => 'Especificacion GraphicEq';

  @override
  String get fir512 => 'Filtro FIR de 512';

  @override
  String get linearPhaseFir => 'FIR de fase lineal';

  @override
  String get linearPhaseOnDesc =>
      'Retardo constante, fase exacta (posible pre-eco)';

  @override
  String get linearPhaseOffDesc =>
      'Fase mínima, sin retardo extra (predeterminado)';

  @override
  String get dopContainer => 'Contenedor DoP';

  @override
  String get mbcPerBandTitle => 'Dinámica por banda';

  @override
  String get mbcPerBandSubtitle =>
      'Umbral, relación y ganancia de compensación para cada una de las 4 bandas LR4.';

  @override
  String get mbcBandLow => 'Banda 1 · Graves';

  @override
  String get mbcBandLowMid => 'Banda 2 · Medios-graves';

  @override
  String get mbcBandHighMid => 'Banda 3 · Medios-agudos';

  @override
  String get mbcBandHigh => 'Banda 4 · Agudos';

  @override
  String get applyCurve => 'Aplicar curva';

  @override
  String get presetAcousticTargets => 'Objetivos acusticos';

  @override
  String get devOptionsBtCodec =>
      'Abre Opciones de desarrollador -> Codec Bluetooth';

  @override
  String get autoEqDatabase => 'Base de datos AutoEQ 2.0';

  @override
  String autoEqProfilesSubtitle(int count) {
    return '$count perfiles · paramétrico (frec/Q/ganancia)';
  }

  @override
  String get noHpMatch => 'Sin perfiles coincidentes';

  @override
  String get dspReportCopied => 'Informe DSP copiado!';

  @override
  String get dspInspectorDesc => 'Depuracion del motor de audio y DSP';

  @override
  String get activeAudioStages => 'ETAPAS ACTIVAS';

  @override
  String get noDspStages => 'Sin etapas reportadas por el motor.';

  @override
  String get dolbyHijackDesc =>
      'Dolby Atmos controla la sesion HAL. Cambia a OEM o desactiva Dolby.';

  @override
  String get switchedToOem => 'Cambiado a OEM. Reinicia la pista.';

  @override
  String get switchPrefFailed => 'Error al cambiar. Hazlo en Ajustes -> Audio';

  @override
  String get fixSwitchOem => 'Solucion: cambiar a OEM';

  @override
  String get retryingHal => 'Reintentando HAL... reproduce una pista';

  @override
  String get retryAttach => 'Reintentar';

  @override
  String get placeLrcHint =>
      'Coloca un archivo .lrc junto a la pista o incrusta la letra.';

  @override
  String get searchLyrics => 'Buscar letras';

  @override
  String get queueEmpty => 'La cola esta vacia';

  @override
  String get skipAction => 'Omitir';

  @override
  String get onboardingHeading => 'Tu musica, tu privacidad';

  @override
  String get onboardingPrivacyDesc =>
      'Reproduccion 100% local. Sin cuentas ni nube.';

  @override
  String get onboardingPowerful => 'Reproduccion potente';

  @override
  String get onboardingPowerfulDesc =>
      'Ecualizador de 10 bandas, crossfade, gapless y temporizador.';

  @override
  String get onboardingThemes => '4 TEMAS DE REPRODUCTOR';

  @override
  String get onboardingBeautiful => 'Hermoso y personal';

  @override
  String get onboardingBeautifulDesc =>
      'Color dinamico del arte y 4 temas unicos.';

  @override
  String get artworkWall => 'Muro de portadas';

  @override
  String get noAlbumsFound => 'Sin albumes en la biblioteca';

  @override
  String get listeningStats => 'Estadisticas de escucha';

  @override
  String get audioQualityTiers => 'Niveles de calidad';

  @override
  String get noPlayHistory => 'Sin historial aun. Escucha musica!';

  @override
  String get downloadsLabel => 'DESCARGAS';

  @override
  String get noMusicIndexed => 'Sin archivos indexados';

  @override
  String get parentDirectory => 'Directorio superior';

  @override
  String get folderEmpty => 'Carpeta vacia';

  @override
  String get otherGenres => 'Otros generos';

  @override
  String get couldNotLoadGenre =>
      'No se pudieron cargar las canciones del genero';

  @override
  String get syncAcrossDevices => 'Sincroniza favoritos y listas';

  @override
  String get continueWithGoogle => 'Continuar con Google';

  @override
  String get orWithEmail => 'O CON CORREO';

  @override
  String get enterEmailFirst => 'Ingresa tu correo primero';

  @override
  String get forgotPassword => 'Olvidaste la contrasena?';

  @override
  String get signInGoogleTv => 'Iniciar sesion con Google TV';

  @override
  String get noCaptchaDesc => 'Sin captcha - aprueba en otro dispositivo';

  @override
  String get tryAgain => 'Intentar de nuevo';

  @override
  String get oauthStep1 => '1. Abre esta direccion:';

  @override
  String get oauthStep2 => '2. Ingresa este codigo:';

  @override
  String get copyCode => 'Copiar codigo';

  @override
  String get waitingApproval => 'Esperando aprobacion...';

  @override
  String get aboutArtist => 'Acerca del artista';

  @override
  String get openingYtmTrack => 'Abriendo pista de YouTube Music...';

  @override
  String get formatNotSupported => 'Formato no compatible';

  @override
  String get waveformLabel => 'FORMA DE ONDA';

  @override
  String get usbBpFailed =>
      'El streaming USB bit-perfect no pudo iniciarse (DAC no compatible).';

  @override
  String get cloudSyncItemsDesc =>
      'Favoritos, listas e historial se sincronizan en ambos sentidos. Los ajustes permanecen en este dispositivo.';

  @override
  String get dspCopyJsonReport => 'Copiar informe JSON';

  @override
  String get dspRefreshStatus => 'Actualizar estado';

  @override
  String dspActiveEffectsCount(int count) {
    return '$count ACTIVOS';
  }

  @override
  String get dspBitPerfectDirectPassThrough => 'Paso directo bit-perfect';

  @override
  String dspAudioEffectSessionActive(int sessionId) {
    return 'Sesión AudioEffect activa (#$sessionId)';
  }

  @override
  String get dspSessionPendingPlayTrack =>
      'Sesión pendiente — reproduce una pista para conectar';

  @override
  String get dspHalDetachedDolbyNativeDsp =>
      'HAL desconectado (Dolby) — DSP nativo activo';

  @override
  String get dspAudioEffectSessionDetached => 'Sesión AudioEffect desconectada';

  @override
  String get dspStatusBypassed => 'OMITIDO';

  @override
  String get dspStatusAttached => 'CONECTADO';

  @override
  String get dspStatusPending => 'PENDIENTE';

  @override
  String get dspStatusHalOff => 'HAL INACTIVO';

  @override
  String get dspStatusDetached => 'DESCONECTADO';

  @override
  String get dspStatusDegraded => 'DEGRADADO';

  @override
  String get dspStageStatusActive => 'ACTIVO';

  @override
  String get dspStageStatusOff => 'INACTIVO';

  @override
  String get dspStatDspEngine => 'Motor DSP';

  @override
  String get dspStatDspEngineNative => 'C++ y HAL';

  @override
  String get dspStatDspEngineAndroid => 'HAL de Android';

  @override
  String get dspStatDspPreference => 'Preferencia DSP';

  @override
  String get dspStatNative => 'NATIVO';

  @override
  String get dspStatMasterEq => 'EQ maestro';

  @override
  String get dspStatMasterDsp => 'DSP maestro';

  @override
  String get dspStatOn => 'ACTIVADO';

  @override
  String get dspStatOff => 'DESACTIVADO';

  @override
  String get dspStatOemAudioAlert => 'Alerta de audio OEM';

  @override
  String get dspStatDetected => 'Detectado';

  @override
  String get dspStatOutputTarget => 'Salida objetivo';

  @override
  String dspStatOutputFormat(int rate, int bits) {
    return '$rate Hz / $bits bits';
  }

  @override
  String dspStatChipLabel(String label) {
    return '$label: ';
  }

  @override
  String get exportBackupDialogTitle => 'Exportar copia de seguridad JSON';

  @override
  String exportFailedWithError(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String importFailedWithError(String error) {
    return 'Error al importar: $error';
  }

  @override
  String confirmFavoritesCount(int count) {
    return '• Favoritos: $count';
  }

  @override
  String confirmPlaylistsCount(int count) {
    return '• Listas: $count';
  }

  @override
  String confirmHistoryCount(int count) {
    return '• Historial: $count';
  }

  @override
  String confirmSettingsValue(String value) {
    return '• Ajustes: $value';
  }

  @override
  String restoredFavoritesCount(int count) {
    return '• Favoritos restaurados: $count';
  }

  @override
  String restoredPlaylistsCount(int count) {
    return '• Listas restauradas: $count';
  }

  @override
  String restoredHistoryCount(int count) {
    return '• Entradas de historial restauradas: $count';
  }

  @override
  String restoredSettingsKeys(int count) {
    return '• Ajustes restaurados: $count claves';
  }

  @override
  String restoredExcludedFoldersCount(int count) {
    return '• Carpetas excluidas restauradas: $count';
  }

  @override
  String unmatchedPathsWarning(int count) {
    return '⚠️ No se pudieron emparejar $count rutas de canciones en tu biblioteca actual.';
  }

  @override
  String settingsHeaderTagline(String version) {
    return 'Pulsr v$version • Experiencia musical audiófila';
  }

  @override
  String settingsHeaderTaglineShort(String version) {
    return 'Pulsr v$version • Motor audiófilo';
  }

  @override
  String get settingsSearchPlaceholder =>
      'Busca ajustes, sonido, apariencia...';

  @override
  String get settingsCategoryAudioSubtitle =>
      'Ecualizador, DSP, alta resolución, ReplayGain';

  @override
  String get settingsCategoryPlaybackSubtitle =>
      'Fundido, sin pausas, temporizador, salto';

  @override
  String get settingsCategoryAppearanceSubtitle =>
      'Modo de tema, colores de acento, visualizador';

  @override
  String get settingsCategoryGesturesSubtitle =>
      'Gestos del mini reproductor, doble toque en la portada';

  @override
  String get settingsCategoryProfiles => 'Perfiles y reglas';

  @override
  String get settingsCategoryProfilesSubtitle =>
      'Asignaciones de DAC y reglas de activación';

  @override
  String get settingsCategoryLibrarySubtitle =>
      'Carpetas, medios ocultos, filtro de duración';

  @override
  String get settingsCategoryOnline => 'Red y YTM';

  @override
  String get settingsCategoryOnlineSubtitle =>
      'Calidad de audio, caché de streaming, proxy';

  @override
  String get settingsCategoryStorageSubtitle =>
      'Uso de disco, portadas en caché, limpieza';

  @override
  String get settingsCategoryPrivacy => 'Privacidad y copia de seguridad';

  @override
  String get settingsCategoryPrivacySubtitle =>
      'Garantía sin conexión, scrobbling, copias';

  @override
  String get settingsCategoryAbout => 'Acerca de';

  @override
  String settingsCategoryAboutSubtitle(String version) {
    return 'Versión $version, licencias, especificaciones';
  }

  @override
  String get settingsCategoryAppearance => 'Apariencia';

  @override
  String get settingsAutomationTitle => 'Automatización';

  @override
  String get settingsSmartAudioSectionSubtitle =>
      'Corrección automática de auriculares y salida de máxima calidad';

  @override
  String get settingsQuranModeSubtitle =>
      'Ecualización vocal, ambiente de mezquita, velocidad de memorización';

  @override
  String get settingsDeviceProfilesSectionSubtitle =>
      'Asignaciones de perfil por salida DAC y Bluetooth';

  @override
  String get settingsAutomationSectionSubtitle =>
      'Activa perfiles automáticamente con eventos de hardware';

  @override
  String get settingsAutomationTileSubtitle =>
      'Aplica perfiles al conectar auriculares, Bluetooth o cargar';

  @override
  String get settingsStorageSectionSubtitle =>
      'Gestiona el uso del disco y la caché de audio';

  @override
  String get settingsAboutSectionSubtitle =>
      'Información de versión, licencias y arquitectura';

  @override
  String settingsAboutVersionSubtitle(String version) {
    return 'Versión $version • Motor audiófilo de código abierto';
  }

  @override
  String get settingsAppearanceSectionSubtitle =>
      'Tema, colores de acento, visualizador y estilo del reproductor';

  @override
  String get settingsAutoDarkModeTitle => 'Modo oscuro automático por hora';

  @override
  String get settingsAutoDarkModeSubtitle =>
      'Sigue un horario de 7 p. m. a 6 a. m.';

  @override
  String get settingsHighContrastTitle => 'Alto contraste';

  @override
  String get settingsHighContrastSubtitle =>
      'Aumenta el contraste con una paleta compatible con AMOLED';

  @override
  String get settingsDimWhitePointTitle => 'Atenuar punto blanco';

  @override
  String get settingsDimWhitePointSubtitle =>
      'Suaviza el texto brillante para escuchar de noche';

  @override
  String get settingsReduceMotionTitle => 'Reducir movimiento';

  @override
  String get settingsReduceMotionSubtitle =>
      'Aplica animaciones instantáneas en lugar de transiciones';

  @override
  String get settingsHapticsTitle => 'Respuesta háptica';

  @override
  String get settingsHapticsSubtitle =>
      'Vibrar al tocar y realizar gestos en toda la app';

  @override
  String get settingsLiquidGlassTitle => 'Tinte de vidrio líquido';

  @override
  String get settingsLiquidGlassSubtitle =>
      'Ajusta la refracción entre ultra claro (0 %) y tintado (100 %)';

  @override
  String get settingsBadgeStyle => 'ESTILO';

  @override
  String get settingsBadgeDsp => 'DSP';

  @override
  String get settingsBadgePalette => 'PALETA';

  @override
  String get settingsGesturesSectionSubtitle =>
      'Configura gestos de deslizamiento y doble toque en el mini reproductor y la portada';

  @override
  String get settingsLibrarySectionSubtitle =>
      'Indexación de medios, reglas de exclusión y limpieza';

  @override
  String get settingsOnlineSectionSubtitle =>
      'Streams en línea, descargas, enrutado proxy y calidad';

  @override
  String get settingsTapToManage => 'Toca para gestionar';

  @override
  String get settingsBadgeConnected => 'CONECTADO';

  @override
  String get settingsDownloadsSubtitle =>
      'Ver y gestionar pistas y descargas sin conexión';

  @override
  String get settingsProxyEnabled => 'Activado';

  @override
  String get settingsProxyDisabledHint =>
      'Desactivado • Toca para configurar HTTP / SOCKS5';

  @override
  String get settingsPrivacySectionSubtitle =>
      'Soberanía de datos, copias de seguridad e integraciones de scrobbling';

  @override
  String get settingsScrobblingTitle => 'Scrobbling (Last.fm y ListenBrainz)';

  @override
  String get settingsScrobblingSubtitle =>
      'Scrobbling directo por API y difusión de metadatos';

  @override
  String get settingsScrobbleStatsTitle => 'Estadísticas de scrobbling';

  @override
  String get settingsScrobbleStatsSubtitle =>
      'Historial de escucha y resumen de análisis de scrobbling';

  @override
  String get settingsCloudBackupDashboard => 'Panel de copia en la nube';

  @override
  String get settingsCloudBackupDashboardSubtitle =>
      'Gestiona dispositivos sincronizados y copias en la nube';

  @override
  String settingsNoSettingsFound(String query) {
    return 'No se encontraron ajustes para \"$query\"';
  }

  @override
  String get settingsCloudSyncCompleted =>
      '¡Copia y sincronización en la nube completadas!';

  @override
  String get settingsCloudSyncFailed =>
      'Error de sincronización. Comprueba tu conexión a internet.';

  @override
  String get settingsNeverLabel => 'Nunca';

  @override
  String get settingsSyncing => 'Sincronizando...';

  @override
  String get settingsAddCustomFolder => 'Añadir carpeta personalizada';

  @override
  String get settingsRescanningLibrary => 'Reescaneando biblioteca…';

  @override
  String get settingsApplyRescanLibrary => 'Aplicar y reescanear';

  @override
  String settingsLibraryUpdated(int count) {
    return '¡Biblioteca actualizada! $count pistas cargadas.';
  }

  @override
  String settingsHiddenCount(int count) {
    return '$count ocultas';
  }

  @override
  String get settingsSearchDirectoriesHint =>
      'Busca directorios por nombre o ruta...';

  @override
  String settingsNoDirectoriesMatch(String query) {
    return 'Ningún directorio coincide con $query';
  }

  @override
  String get settingsNoAudioFolders =>
      'Aún no se han encontrado carpetas de audio. Escanea el almacenamiento.';

  @override
  String get settingsUnhide => 'Mostrar';

  @override
  String get settingsHide => 'Ocultar';

  @override
  String settingsPlaysCount(int count) {
    return '$count reproducciones';
  }

  @override
  String settingsManufacturerBackgroundGuide(String manufacturer) {
    return 'Guía de segundo plano de $manufacturer';
  }

  @override
  String settingsAggressiveBatteryGuide(String url) {
    return 'El fabricante de tu dispositivo es conocido por cerrar procesos en segundo plano de forma agresiva.\n\nVisita $url para configurar la pantalla de bloqueo y la batería.';
  }

  @override
  String settingsApplyProfileName(String name) {
    return 'Aplicar: $name';
  }

  @override
  String get settingsArabicNative => 'Árabe (RTL)';

  @override
  String get settingsArtworkSwipeDisabled => 'Desactivado';

  @override
  String get settingsArtworkSwipeIgnoreDesc =>
      'Ignorar el deslizamiento horizontal en la portada';

  @override
  String get settingsArtworkSwipeNextPrev => 'Pista siguiente / anterior';

  @override
  String get settingsArtworkSwipeNextPrevDesc =>
      'Desliza a la izquierda para la siguiente, a la derecha para la anterior';

  @override
  String get settingsAudioNormalization => 'Normalización de audio';

  @override
  String get settingsAudioNormalizationSubtitle =>
      'Iguala el volumen de pistas sin etiquetas ReplayGain';

  @override
  String get settingsAudioOutputDevice => 'Dispositivo de salida de audio';

  @override
  String get settingsAuthenticationOptional => 'AUTENTICACIÓN (OPCIONAL)';

  @override
  String get settingsBitPerfectBtUnavailable =>
      'No disponible: Bluetooth recodifica — usa USB / DAC con cable';

  @override
  String get settingsBitPerfectUsb => 'Passthrough USB bit-perfect';

  @override
  String get settingsBitPerfectUsbDesc =>
      'Streaming directo a USB / DAC con cable (omite el remuestreador de Android)';

  @override
  String get settingsBluetoothCodecTitle => 'Códec Bluetooth';

  @override
  String get settingsBluetoothCodecFallback => 'Audio Bluetooth estándar';

  @override
  String get settingsBluetoothCodecUnknown =>
      'Detalles del códec no disponibles';

  @override
  String settingsBluetoothCodecHigh(String codec) {
    return 'Códec de alta calidad: $codec';
  }

  @override
  String settingsBluetoothCodecLow(String codec) {
    return '$codec — para la mejor calidad usa LDAC, aptX HD/Adaptive o LE Audio';
  }

  @override
  String get settingsBluetoothLeAudio => 'LE Audio';

  @override
  String get settingsBluetoothHiRes => 'Bluetooth Hi-Res (mejor esfuerzo)';

  @override
  String get settingsBluetoothHiResDesc =>
      'Mantiene la ruta float activa, aplica dither a la profundidad del códec y ajusta la tasa del códec. Mejora la calidad, pero Bluetooth es con pérdida y nunca puede ser bit-perfect';

  @override
  String get settingsBpmSyncCrossfade => 'Fundido sincronizado por BPM';

  @override
  String get settingsBpmSyncCrossfadeDesc =>
      'Alinea la duración del fundido a los 2/4/8/16/32 tiempos más cercanos de la pista entrante cuando se conoce su BPM (configúralo por pista en Información de la canción); de lo contrario se usa la duración configurada';

  @override
  String get settingsBypassDspBitPerfect => 'Omitir DSP en modo bit-perfect';

  @override
  String get settingsBypassDspBitPerfectDesc =>
      'Omite el ecualizador y el virtualizador para enviar un flujo de audio puro al DAC';

  @override
  String get settingsBypassList => 'Lista de omisión (separada por comas)';

  @override
  String get settingsCalibrateBtLatency => 'Calibrar latencia de Bluetooth';

  @override
  String settingsCalibrateBtLatencySubtitle(int ms) {
    return 'Desfase automático (actualmente $ms ms)';
  }

  @override
  String get settingsCastFailed => 'Error al transmitir';

  @override
  String settingsCastingTitle(String title) {
    return 'Transmitiendo $title';
  }

  @override
  String settingsCastingTo(String device) {
    return 'Transmitiendo a $device';
  }

  @override
  String get settingsCastNoSdkDesc =>
      'Las sesiones de Cast requieren el SDK de Cast de Play Services (solo en las compilaciones dev/ytm). Aquí se muestra el descubrimiento de dispositivos.';

  @override
  String get settingsCastSdkDesc =>
      'Usa el receptor multimedia predeterminado de Google. Los archivos locales se sirven por tu LAN; las carátulas/URL remotas se transmiten directamente.';

  @override
  String get settingsColorSourceArtwork => 'Portada del álbum';

  @override
  String get settingsColorSourceArtworkDesc =>
      'Adapta los colores de la portada de la pista actual (cambia por canción)';

  @override
  String get settingsColorSourceCustom => 'Acento personalizado';

  @override
  String get settingsColorSourceCustomDesc =>
      'Usa el color de acento fijo que elijas en ajustes';

  @override
  String get settingsColorSourceSystemDesc =>
      'Sigue la paleta del fondo del sistema en Android 12+ • usa la portada en dispositivos antiguos';

  @override
  String get settingsColorSourceWallpaper => 'Material You (fondo de pantalla)';

  @override
  String settingsConnectedAs(String name) {
    return 'Conectado como: $name\n\nGestiona tu cuenta de YouTube Music o desconcéctala de este dispositivo.';
  }

  @override
  String get settingsConnectedDeviceQuality =>
      'Dispositivo conectado y calidad de audio';

  @override
  String get settingsConnectionFailed => 'Conexión fallida';

  @override
  String get settingsConnectionSuccessful => 'Conexión correcta';

  @override
  String get settingsDacVoicing => 'Carácter del DAC';

  @override
  String get settingsDacVoicingDesc =>
      'Emula el filtro de reconstrucción seleccionable y los armónicos pares de un DAC de alta gama. Añade latencia si está activo; desactivado es transparente.';

  @override
  String get settingsDacVoicingSharp => 'Brusco';

  @override
  String get settingsDacVoicingSlow => 'Suave';

  @override
  String get settingsDacVoicingMinPhase => 'Fase mínima';

  @override
  String get settingsDacVoicingAmount => 'Calidez';

  @override
  String get settingsDacVoicingAmountDesc => 'Nivel de armónicos pares';

  @override
  String get settingsDacNoUacVolume =>
      'El DAC no expone control de volumen UAC';

  @override
  String get settingsDisableBitPerfectBypass =>
      'Desactivar la omisión bit-perfect';

  @override
  String get settingsDisabledBadge => 'DESACTIVADO';

  @override
  String get settingsDoubleTapDisabled => 'Desactivado';

  @override
  String get settingsDoubleTapFavoriteDesc =>
      'Añade o quita la canción activa de favoritos';

  @override
  String get settingsDoubleTapIgnoreDesc => 'Ignorar el gesto de doble toque';

  @override
  String get settingsDoubleTapLyricsDesc =>
      'Muestra u oculta la superposición de letras sincronizadas';

  @override
  String get settingsDoubleTapToggleFavorite => 'Alternar favorito';

  @override
  String get settingsDoubleTapToggleLyrics =>
      'Alternar superposición de letras';

  @override
  String get settingsDspAutoDesc =>
      'Omite automáticamente los efectos OEM cuando el DSP está activo';

  @override
  String get settingsDspInspectorDesc =>
      'Inspecciona etapas DSP activas, efectos HAL y estado del motor';

  @override
  String get settingsDspNativeDesc =>
      'DSP nativo en tiempo real de 64 bits y latencia cero';

  @override
  String get settingsDspOemDesc =>
      'Efectos de sonido del sistema/fabricante (Dolby, Dirac, etc.)';

  @override
  String get settingsDuckLevel => 'Nivel de reducción';

  @override
  String get settingsDuckOnNavigation => 'Bajar volumen al navegar';

  @override
  String get settingsDuckOnNavigationSubtitle =>
      'Baja la música en lugar de pausarla por avisos';

  @override
  String get settingsDvcDesc =>
      'Fija el flujo multimedia de Android al máximo y aplica el volumen en la ruta DSP de coma flotante, para mayor rango dinámico y menos distorsión a bajo volumen. No disponible durante la reproducción bit-perfect ni en la salida directa AAudio';

  @override
  String get settingsDvcTitle => 'Control de volumen directo (DVC)';

  @override
  String get settingsEnableBitPerfectFirst =>
      'Activa primero el passthrough USB bit-perfect';

  @override
  String get settingsEnglishNative => 'Inglés (EE. UU./RU)';

  @override
  String get settingsEnterProxyHost => 'Introduce un host de proxy';

  @override
  String get settingsExclusiveUsb => 'Interfaz USB exclusiva';

  @override
  String get settingsExclusiveUsbDesc =>
      'Reclama la interfaz AudioStreaming cuando el controlador del kernel la libera. No forzado: nunca desconecta el controlador de audio de Android';

  @override
  String get settingsExportSessionLogs =>
      'Exportar registros de sesión de audio';

  @override
  String get settingsExportSessionLogsDesc =>
      'Comparte el log JSONL en el dispositivo de tus sesiones recientes';

  @override
  String get settingsExtendedSpeedRange => 'Rango de velocidad ampliado';

  @override
  String get settingsExtendedSpeedRangeSubtitle =>
      'Permite velocidad de 0,1x a 8,0x (predeterminado 0,25x–4,0x)';

  @override
  String get settingsFloatDspDesc =>
      'Alta resolución primero: alimenta la cadena DSP nativa con muestras float32 para conservar la profundidad de fuentes de 24/32 bits (el contenido de 16 bits no se ve afectado). Los dispositivos no compatibles usan 16 bits de forma segura. Desactivada: las fuentes de 24/32 bits se reducen a 16 bits en esta ruta.';

  @override
  String get settingsFloatDspPath => 'Ruta DSP de coma flotante de 24/32 bits';

  @override
  String get settingsGoogleCast => 'Google Cast';

  @override
  String get settingsHardwareAudioOutput => 'Salida de audio de hardware';

  @override
  String get settingsHedgedStreaming => 'Streaming con reserva';

  @override
  String get settingsHedgedStreamingSubtitle =>
      'Compite entre dos resolutores y toma la URL más rápida';

  @override
  String get settingsHttpLabel => 'HTTP';

  @override
  String get settingsImportPasteProxies => 'Importar / pegar proxies';

  @override
  String get settingsInteractionLabel => 'Recordatorios de interacción';

  @override
  String get settingsInternalUsbDac => 'Interno / DAC USB';

  @override
  String get settingsIntroLabel => 'Introducciones / intermedios';

  @override
  String get settingsInvalidPort => 'Puerto no válido (1-65535)';

  @override
  String settingsLatencyMs(int ms) {
    return 'Latencia: $ms ms';
  }

  @override
  String get settingsLeaveBlankAuth =>
      'Déjalo vacío si no requiere autenticación';

  @override
  String get settingsLowerVolume => 'Bajar el volumen de reproducción';

  @override
  String get settingsManageYtm => 'Gestionar YouTube Music';

  @override
  String get settingsMasterAudioEngine => 'Motor de audio maestro';

  @override
  String get settingsNoneSelectedAutoSkip =>
      'Ninguna seleccionada — omisión automática desactivada';

  @override
  String get settingsNonMusicLabel => 'Secciones sin música';

  @override
  String get settingsNotAvailablePlatform => 'No disponible en esta plataforma';

  @override
  String get settingsNotDetectable => 'No detectable en esta plataforma';

  @override
  String get settingsNothingToCast =>
      'No hay nada reproduciéndose para transmitir';

  @override
  String get settingsOutputAudioQuality => 'Salida y calidad de audio';

  @override
  String settingsOutputDeviceConfigHint(int rate, int bits) {
    return 'Toca para configurar la salida • Frecuencia ($rate kHz) • Profundidad ($bits bits)';
  }

  @override
  String get settingsOutroLabel => 'Outros / pantallas finales';

  @override
  String get settingsPasswordLabel => 'Contraseña';

  @override
  String get settingsPerAlbumEqMemory => 'Memoria de EQ por álbum';

  @override
  String get settingsPerAlbumEqMemorySubtitle =>
      'Restaura la instantánea de EQ por álbum/artista';

  @override
  String get settingsPerTrackFormatDesc =>
      'Alta resolución primero: solicita la frecuencia/profundidad nativa de cada pista al dispositivo de salida (limitado por el dispositivo). Bit-perfect mantiene su formato exclusivo. Si el mezclador usa otra frecuencia, la conversión se hace en la app antes del DSP, no por Android después. Desactívalo para usar un formato manual';

  @override
  String get settingsPerTrackFormatNegotiation =>
      'Negociación de formato de salida por pista';

  @override
  String get settingsPortHint => 'p. ej., 8080';

  @override
  String get settingsPortLabel => 'Puerto';

  @override
  String get settingsPreampWithoutRg => 'Preamplificador (sin etiqueta RG)';

  @override
  String get settingsPreampWithRg => 'Preamplificador (con etiqueta RG)';

  @override
  String get settingsPrivacyControlBody =>
      'La sincronización en la nube y los metadatos remotos se pueden desactivar. Las reglas de automatización y los perfiles de dispositivo se guardan localmente.';

  @override
  String get settingsPrivacyControlTitle => 'Tú tienes el control';

  @override
  String get settingsPrivacyNoTrackersBody =>
      'Las compilaciones Pure (Play Store) no incluyen el permiso INTERNET, SDK de analítica ni identificadores publicitarios.';

  @override
  String get settingsPrivacyNoTrackersTitle => 'Sin rastreadores en Pure';

  @override
  String get settingsPrivacyOfflineBody =>
      'Tu biblioteca, reproducción y ajustes viven en este dispositivo. No se sube nada a menos que inicies sesión para la sincronización en la nube.';

  @override
  String get settingsPrivacyOfflineTitle => 'Sin conexión primero';

  @override
  String get settingsPrivacyPermissionsBody =>
      'El acceso a almacenamiento/medios se usa solo para escanear y reproducir tu audio local. El acceso a Bluetooth y notificaciones se solicita solo para funciones de audio conectado y controles de reproducción.';

  @override
  String get settingsPrivacyPermissionsTitle => 'Permisos con propósito';

  @override
  String get settingsProxyActiveDesc =>
      'El tráfico se enruta por el proxy configurado';

  @override
  String get settingsProxyHttpDesc =>
      'Enruta el tráfico web HTTP y HTTPS estándar y de extracción de streams.';

  @override
  String get settingsProxyInactiveDesc =>
      'Conexión directa (proxy desactivado)';

  @override
  String get settingsProxySocksDesc =>
      'Enruta paquetes de red por SOCKS5 (recomendado para Tor, Clash, Shadowsocks). Nota: SOCKS5 se aplica en la capa de stream nativa; las llamadas API de Dart en la app (búsqueda, portadas, letras) usan DIRECT cuando SOCKS5 está activo.';

  @override
  String get settingsQualityHigh => 'Alta (~160+ kbps • mejor)';

  @override
  String get settingsQualityHighDownloadDesc =>
      'Archivos de audio de máxima calidad (~160+ kbps M4A)';

  @override
  String get settingsQualityHighStreamDesc =>
      'El bitrate más alto disponible (~160+ kbps) para un sonido nítido';

  @override
  String get settingsQualityLow => 'Baja (~64 kbps • ahorro de datos)';

  @override
  String get settingsQualityLowDownloadDesc =>
      'Tamaño de archivo más pequeño (~64 kbps)';

  @override
  String get settingsQualityLowStreamDesc =>
      'Menor uso de datos (~64 kbps) para conexiones lentas';

  @override
  String get settingsQualityMedium => 'Media (~128 kbps)';

  @override
  String get settingsQualityMediumDownloadDesc =>
      'Tamaño y calidad estándar (~128 kbps M4A)';

  @override
  String get settingsQualityMediumStreamDesc =>
      'Bitrate estándar (~128 kbps) con uso de datos equilibrado';

  @override
  String get settingsRaiseVolume => 'Subir el volumen de reproducción';

  @override
  String get settingsRemoveProxy => 'Eliminar proxy';

  @override
  String get settingsReplayGainDesc =>
      'Ganancia de pista/álbum desde etiquetas, aplicada durante la reproducción';

  @override
  String get settingsRequiresUacDac =>
      'Requiere un DAC UAC con control de volumen';

  @override
  String get settingsResamplerFast => 'Rápida (lineal)';

  @override
  String get settingsResamplerHigh => 'Alta (32 derivaciones)';

  @override
  String get settingsResamplerQuality => 'Calidad del remuestreador';

  @override
  String get settingsResamplerQualityDesc =>
      'Android convierte la frecuencia de muestreo durante la reproducción. Los controles de calidad sinc nativos no están disponibles en esta salida.';

  @override
  String get settingsResamplerStandard => 'Estándar (16 derivaciones)';

  @override
  String get settingsResamplerUltra => 'Ultra (64 derivaciones)';

  @override
  String settingsResetToDefaultValue(String value) {
    return 'Restablecer valor predeterminado ($value)';
  }

  @override
  String settingsResolvedCrossfade(String seconds) {
    return 'Resuelto: sin pausas desactivado — fundido ajustado a ${seconds}s';
  }

  @override
  String get settingsResolvedGapless => 'Resuelto: sin pausas desactivado';

  @override
  String settingsSearchAboutSubtitle(String version) {
    return 'Versión $version, detalles de compilación y licencias';
  }

  @override
  String get settingsSearchAccentColorSubtitle =>
      'Paleta de acento personalizada para botones y resaltados activos';

  @override
  String get settingsSearchAccentColorTitle => 'Color de acento';

  @override
  String get settingsSearchBitPerfectSubtitle =>
      'Coincidencia de frecuencia con DAC USB directo';

  @override
  String get settingsSearchBitPerfectTitle =>
      'Salida bit-perfect y alta resolución';

  @override
  String get settingsSearchCacheSubtitle =>
      'Borra portadas y fragmentos de stream en caché';

  @override
  String get settingsSearchCacheTitle => 'Caché de portadas y audio';

  @override
  String get settingsSearchCategoryAbout => 'Acerca de';

  @override
  String get settingsSearchCategoryAudio => 'Audio';

  @override
  String get settingsSearchCategoryNetwork => 'Red';

  @override
  String get settingsSearchCategoryPrivacy => 'Privacidad';

  @override
  String get settingsSearchCategoryStorage => 'Almacenamiento';

  @override
  String get settingsSearchCrossfadeSubtitle =>
      'Transiciones fluidas y control de segundos de fundido';

  @override
  String get settingsSearchCrossfadeTitle => 'Fundido y sin pausas';

  @override
  String get settingsSearchEqualizerSubtitle =>
      'Ecualizador de 10 bandas, realce de graves, virtualizador, reverberación';

  @override
  String get settingsSearchHiddenFoldersSubtitle =>
      'Excluye notas de voz, tonos y directorios específicos';

  @override
  String get settingsSearchHighContrastTitle => 'Modo de alto contraste';

  @override
  String get settingsSearchNowPlayingThemeTitle => 'Estilo del reproductor';

  @override
  String get settingsSearchPrivacySubtitle =>
      'Principios sin conexión y explicación de permisos';

  @override
  String get settingsSearchPrivacyTitle => 'Garantía de privacidad';

  @override
  String get settingsSearchProxySubtitle =>
      'Enrutado proxy HTTP y SOCKS5 con comprobación de latencia';

  @override
  String get settingsSearchQualitySubtitle =>
      'Preferencias de bitrate para streaming y archivos guardados';

  @override
  String get settingsSearchQualityTitle =>
      'Calidad de audio en streaming y descargas';

  @override
  String get settingsSearchRescanSubtitle =>
      'Descubre canciones recién descargadas y actualiza metadatos';

  @override
  String get settingsSearchRescanTitle => 'Reescanear almacenamiento';

  @override
  String get settingsSearchScrobblingSubtitle =>
      'Registra el historial y difunde el estado de reproducción';

  @override
  String get settingsSearchSleepTimerSubtitle =>
      'Detiene la reproducción tras una duración o al final de la pista';

  @override
  String get settingsSearchSwipeSubtitle =>
      'Acciones de deslizamiento (siguiente, anterior, volumen)';

  @override
  String get settingsSearchSwipeTitle =>
      'Gestos de deslizamiento del mini reproductor';

  @override
  String get settingsSearchThemeModeSubtitle =>
      'Sistema, claro, oscuro o AMOLED de alto contraste';

  @override
  String get settingsSearchThemeModeTitle => 'Modo de tema';

  @override
  String get settingsSearchVisualizerStyleTitle => 'Estilo del visualizador';

  @override
  String get settingsSelfPromoLabel => 'Autopromoción';

  @override
  String get settingsServerHost => 'Host / dirección IP del servidor';

  @override
  String get settingsServerHostHint => 'p. ej., 127.0.0.1 o proxy.example.com';

  @override
  String get settingsSessionDiagnostics => 'Diagnóstico de audio de sesión';

  @override
  String get settingsSessionDiagnosticsDesc =>
      'Registra un log por pista: tipo de ruta, códec Bluetooth, frecuencia/profundidad negociadas, interrupciones y cortes';

  @override
  String get settingsSessionLogsShareText =>
      'Registros de sesión de audio de Pulsr';

  @override
  String get settingsSilenceSkipSensitivity =>
      'Sensibilidad de salto de silencios';

  @override
  String get settingsSkipCategories => 'Categorías a omitir';

  @override
  String get settingsSpanishNative => 'Español';

  @override
  String get settingsSpeakerBluetooth => 'Altavoz + Bluetooth';

  @override
  String get settingsSpeakerBluetoothSubtitle =>
      'Salida simultánea en la medida de lo posible (retrocede sin problemas)';

  @override
  String get settingsSponsorBlock => 'SponsorBlock';

  @override
  String get settingsSponsorBlockSubtitle =>
      'Omite automáticamente segmentos de patrocinio y sin música en pistas de YouTube';

  @override
  String get settingsSponsorLabel => 'Patrocinios';

  @override
  String get settingsStarting => 'Iniciando…';

  @override
  String settingsStatusLabel(String status) {
    return 'Estado: $status';
  }

  @override
  String get settingsStreamingClaimed =>
      'Interfaz de streaming reclamada en exclusiva';

  @override
  String get settingsSwipeAdjustVolume => 'Ajustar volumen';

  @override
  String get settingsSwipeDisabled => 'Desactivado';

  @override
  String get settingsSwipeIgnoreDesc => 'Ignorar el gesto de deslizar';

  @override
  String get settingsSwipeLeftAction => 'Acción al deslizar a la izquierda';

  @override
  String get settingsSwipeNextDesc => 'Salta a la siguiente canción de la cola';

  @override
  String get settingsSwipeNextTrack => 'Pista siguiente';

  @override
  String get settingsSwipePrevDesc =>
      'Salta a la canción anterior o reinicia la pista';

  @override
  String get settingsSwipePreviousTrack => 'Pista anterior';

  @override
  String get settingsSwipeRightAction => 'Acción al deslizar a la derecha';

  @override
  String get settingsSyncingLibrary => 'Sincronizando tu biblioteca...';

  @override
  String get settingsSyncOffset => 'Desfase de sincronización';

  @override
  String get settingsTestAllSpeeds => 'Probar todas las velocidades';

  @override
  String get settingsTestingAll => 'Probando todos...';

  @override
  String get settingsTestingProxyConnectivity =>
      'Probando conectividad del proxy...';

  @override
  String get settingsTestLatency => 'Probar latencia';

  @override
  String get settingsThemeCardGlass => 'Tarjeta de vidrio superpuesta';

  @override
  String get settingsThemeCardGlassDesc =>
      'Portada de fondo a pantalla completa con controles de vidrio esmerilado';

  @override
  String get settingsThemeFullBleed => 'Forma de onda a pantalla completa';

  @override
  String get settingsThemeFullBleedDesc =>
      'Fondo de visualizador de onda brillante reactivo al audio a pantalla completa';

  @override
  String get settingsThemeKaraoke => 'Inmersión de letras tipo karaoke';

  @override
  String get settingsThemeKaraokeDesc =>
      'Interfaz de karaoke con letras sincronizadas ampliadas';

  @override
  String get settingsThemeRetroCassette => 'Pletina retro';

  @override
  String get settingsThemeRetroCassetteDesc =>
      'Cinta de casete vintage con carretes giratorios y contador';

  @override
  String get settingsThemeCdTurntable => 'Tocadiscos CD';

  @override
  String get settingsThemeCdTurntableDesc =>
      'CD iridiscente giratorio con carátula central y aguja animada';

  @override
  String get settingsThemeClean => 'Flujo Moderno Limpio';

  @override
  String get settingsThemeCleanDesc =>
      'Portada limpia inspirada en Apple con deslizador de cápsula y opciones inferiores rápidas';

  @override
  String get settingsThemeMilkdrop => 'Visualizador Milkdrop';

  @override
  String get settingsThemeMilkdropDesc =>
      'Visualizador fluido blanco translúcido en toda la pantalla detrás de la portada';

  @override
  String get settingsThemeVinylTurntable => 'Estudio de tocadiscos';

  @override
  String get settingsThemeVinylTurntableDesc =>
      'Disco de vinilo real con surcos realistas, etiqueta central y brazo';

  @override
  String get settingsTurnOffGapless => 'Desactivar sin pausas';

  @override
  String get settingsTurnOffGaplessEnableCrossfade =>
      'Desactiva sin pausas y activa el fundido';

  @override
  String get settingsUnavailableAaudio =>
      'No disponible mientras la salida directa AAudio está activada';

  @override
  String get settingsUnknownConnectionFailure =>
      'Fallo de conexión desconocido';

  @override
  String get settingsUsbBitPerfectStreaming =>
      'Streaming bit-perfect por USB (experimental)';

  @override
  String get settingsUsbDacHardwareVolume => 'Volumen de hardware del DAC USB';

  @override
  String settingsUsbHwVolumeDesc(String uac, String device) {
    return 'Controla directamente la etapa de volumen del DAC $uac (menos distorsión a bajo volumen). $device';
  }

  @override
  String get settingsUsbHwVolumeGrant =>
      'Concede acceso USB para controlar el volumen del DAC directamente';

  @override
  String get settingsUsbStreamingActive =>
      'El streaming isócrono UAC2 en bruto está activo';

  @override
  String get settingsUsbStreamingDesc =>
      'Reclama el DAC en exclusiva y transmite PCM procesado directamente por URBs isócronos USB. Sin validar en hardware; retrocede de forma segura si falla la reclamación o el punto final';

  @override
  String get settingsUsernameLabel => 'Nombre de usuario';

  @override
  String get settingsVisualizerAlbumReactive => 'Brillo reactivo de la portada';

  @override
  String get settingsVisualizerBarClassic =>
      'Barras (espectro de frecuencia clásico)';

  @override
  String get settingsVisualizerCircular => 'Circular (espectro radial)';

  @override
  String get settingsVisualizerCustomJson => 'Visualizador JSON personalizado';

  @override
  String get settingsVisualizerMilkdrop =>
      'Visualizador de preajustes Milkdrop';

  @override
  String get settingsVisualizerOff => 'Desactivado';

  @override
  String get settingsVisualizerParticles => 'Partículas (campo de audio)';

  @override
  String get settingsVisualizerTerrain3d => 'Terreno 3D (montaña de alambre)';

  @override
  String get settingsVisualizerWaveSmooth => 'Onda (espectro de línea suave)';

  @override
  String get settingsVizBarDesc =>
      'Barras de frecuencia verticales clásicas con animación suave';

  @override
  String get settingsVizCircularDesc =>
      'Barras de frecuencia radiales futuristas alrededor de la portada';

  @override
  String get settingsVizCustomDesc =>
      'Preajuste JSON del usuario: barras / onda / radial / partículas / lissajous';

  @override
  String get settingsVizLabelBar => 'BARRAS';

  @override
  String get settingsVizLabelCircular => 'CIRCULAR';

  @override
  String get settingsVizLabelCustom => 'PERSONALIZADO (JSON)';

  @override
  String get settingsVizLabelMilkdrop => 'MILKDROP';

  @override
  String get settingsVizLabelOff => 'APAGADO';

  @override
  String get settingsVizLabelWave => 'ONDA';

  @override
  String get settingsVizLabelParticles => 'PARTÍCULAS';

  @override
  String get settingsVizParticlesDesc =>
      'Campo de partículas GPU que pulsa con la energía de los graves';

  @override
  String get settingsVizLabelTerrain => 'TERRENO 3D';

  @override
  String get settingsVizTerrainDesc =>
      'Paisaje de terreno 3D esculpido por el espectro';

  @override
  String get settingsVizLabelAlbumReactive => 'REACTIVO AL ÁLBUM';

  @override
  String get settingsVizAlbumReactiveDesc =>
      'La portada del álbum respira con la música';

  @override
  String get settingsVizOffDesc =>
      'Desactiva la animación del espectro del visualizador';

  @override
  String get settingsVizWaveDesc =>
      'Línea de onda Bézier continua y suave con relleno degradado';

  @override
  String settingsAboutTitle(String title) {
    return 'Acerca de $title';
  }

  @override
  String get settingsActiveBadge => 'ACTIVO';

  @override
  String get settingsActiveProxyProtocol => 'PROTOCOLO DE PROXY ACTIVO';

  @override
  String get settingsActiveServerConfig => 'CONFIGURACIÓN DEL SERVIDOR ACTIVO';

  @override
  String get settingsAdaptiveQuality => 'Calidad adaptativa';

  @override
  String get settingsAdaptiveQualitySubtitle =>
      'Ajusta el bitrate arriba/abajo durante cortes';

  @override
  String get settingsAaudioBufferSize => 'Tamaño de búfer AAudio';

  @override
  String get settingsAaudioBufferSizeDesc =>
      'Sugerencia de capacidad del búfer en milisegundos. Menor = menor latencia (con cable), mayor = más resistencia a cortes';

  @override
  String get settingsAaudioDirect => 'Salida directa AAudio (baja latencia)';

  @override
  String get settingsAaudioDirectDesc =>
      'Omite el mezclador del sistema con un flujo AAudio nativo abierto a la frecuencia de cada pista (intento EXCLUSIVE, reserva SHARED). La cadena DSP y los controles de velocidad/tono se desactivan en este modo; se aplica a reproductores recién creados. Esta ruta no se reporta como bit-perfect verificado: no puede demostrar que el DAC recibió los bytes del origen sin cambios';

  @override
  String get dspAboutBassBoost => 'Acerca del refuerzo de graves';

  @override
  String get dspMasterNoSnapshotNotice =>
      'Los efectos están desactivados. Activa individualmente las etapas que quieras; nada se restaura automáticamente.';

  @override
  String get dspAboutBitPerfect => 'Acerca de Bit-Perfect';

  @override
  String get dspAboutCrossfeed => 'Acerca del crossfeed';

  @override
  String get dspAboutDspEngine => 'Acerca del motor DSP';

  @override
  String get dspAboutDynamics => 'Acerca de la dinámica';

  @override
  String get dspAboutEqualizer => 'Acerca del ecualizador';

  @override
  String get dspAboutLimiter => 'Acerca del limitador';

  @override
  String get dspAboutReverb => 'Acerca de la reverberación';

  @override
  String get dspAboutSpatializer => 'Acerca del espacializador';

  @override
  String get dspAboutStereoBalance => 'Acerca del balance estéreo';

  @override
  String get dspAboutVirtualizer => 'Acerca del virtualizador';

  @override
  String get dspAboutVolumeBoost => 'Acerca del aumento de volumen';

  @override
  String get dspActiveEffects => 'efectos activos (Reverb, Limitador...)';

  @override
  String get dspAddLine => 'Añadir línea';

  @override
  String get dspAllEffectsBypassed => 'Todos los efectos DSP omitidos';

  @override
  String get dspAppliedProfile => 'Perfil aplicado:';

  @override
  String get dspAttackTime => 'Tiempo de ataque';

  @override
  String get dspAudioFormatCodec => 'Formato y códec de audio';

  @override
  String get dspAutoEqVerified => 'AutoEQ verificado';

  @override
  String get dspBassStrength => 'Intensidad de graves';

  @override
  String get dspBitPerfectLosslessStream => 'Flujo sin pérdidas bit-perfect';

  @override
  String get dspBlocked => 'BLOQUEADO';

  @override
  String get dspBlockedBitPerfect => 'Bloqueado: bypass Bit-Perfect activo';

  @override
  String get dspBluetoothCompensationDesc =>
      'El Bluetooth con pérdida recibe una pequeña compensación de presencia y una cola de reverberación más corta.';

  @override
  String get dspCodec => 'Códec';

  @override
  String get dspCompressedStream => 'Flujo de audio comprimido';

  @override
  String get dspCrossfeedChuMoy => 'Chu Moy (700Hz / 6dB)';

  @override
  String get dspCrossfeedDefault => 'Predeterminado (700Hz / 4.5dB)';

  @override
  String get dspCrossfeedJanMeier => 'Jan Meier (650Hz / 9.5dB)';

  @override
  String get dspCrossoverHigh => 'Cruce 3 (altos)';

  @override
  String get dspCrossoverLow => 'Cruce 1 (bajos)';

  @override
  String get dspCrossoverMid => 'Cruce 2 (medios)';

  @override
  String get dspDeleteCustomPreset => 'Eliminar preajuste personalizado';

  @override
  String get dspDeleteLine => 'Eliminar línea';

  @override
  String get dspDevice => 'Dispositivo';

  @override
  String get dspDr12Audiophile => 'DR 12+ audiófilo';

  @override
  String get dspDrHighDynamic => 'DR dinámico alto';

  @override
  String get dspDrStandard => 'DR estándar';

  @override
  String get dspDspProcessing => 'PROCESAMIENTO DSP';

  @override
  String get dspDynamicRangeLra => 'Rango dinámico (LRA)';

  @override
  String get dspEbuR128 => 'Análisis de rango de sonoridad EBU R128';

  @override
  String get dspEditLyrics => 'Editar letra';

  @override
  String get dspEmbedded => 'Integrada';

  @override
  String get dspEmbeddedUnsynced => 'Integrada (sin sincronizar)';

  @override
  String get dspEqCurvesBypassed => 'Curvas del ecualizador omitidas';

  @override
  String get dspEveryBandValidNumber => 'Cada banda necesita un número válido.';

  @override
  String get dspExportThemeJson => 'Exportar JSON del tema';

  @override
  String get dspFileSizeDuration => 'Tamaño y duración del archivo';

  @override
  String get dspFirLoaded =>
      'FIR de corrección de sala cargado en la etapa de convolución.';

  @override
  String get dspFirRejected => 'El motor de audio rechazó la exportación FIR.';

  @override
  String get dspFreqRange10To30k =>
      'Las frecuencias deben estar entre 10 y 30000 Hz.';

  @override
  String get dspFreqRange20To20k =>
      'Las frecuencias deben estar entre 20 y 20000 Hz.';

  @override
  String get dspFreqStrictlyAscending =>
      'Las frecuencias deben ser estrictamente ascendentes.';

  @override
  String get dspHardwareEndpoint => 'PUNTO FINAL DE HARDWARE';

  @override
  String get dspHeadset => 'Auriculares';

  @override
  String get dspKaraokeMode => 'Modo karaoke';

  @override
  String get dspLatency => 'Latencia';

  @override
  String get dspLoadingLyrics => 'Cargando letra…';

  @override
  String get dspLrcLibSynced => 'LRCLIB sincronizado';

  @override
  String get dspLyricsSaved => 'Letra guardada';

  @override
  String get dspLyricsSessionOnly => 'Letra actualizada solo para esta sesión';

  @override
  String get dspMakeupGain => 'Ganancia de compensación';

  @override
  String get dspKnee => 'Rodilla';

  @override
  String get dspMaxBoost => 'Refuerzo máximo';

  @override
  String get dspMosqueAmbience => 'Ambiente de mezquita';

  @override
  String get dspMosqueAmbienceDesc =>
      'Reverberación por convolución para un espacio tipo sala';

  @override
  String get dspMuteBand => 'Silenciar banda';

  @override
  String get dspMyCustomEq => 'Mi ecualizador personalizado';

  @override
  String get dspNoProfileLoaded => 'No hay perfil cargado';

  @override
  String get dspNormal => 'Normal';

  @override
  String get dspOff => 'Desactivado';

  @override
  String get dspOriginalPitch => 'Tono original (1.00x)';

  @override
  String get dspOutputDriver => 'CONTROLADOR DE SALIDA';

  @override
  String get dspPresetImportInvalid =>
      'No se pudo importar el preajuste: formato JSON no válido';

  @override
  String get dspPresetImported => '¡Preajuste de EQ importado correctamente!';

  @override
  String get dspPresetLabel => 'Preajuste:';

  @override
  String get dspPresetName => 'Nombre del preajuste';

  @override
  String get dspPresetNameHint => 'p. ej. Graves cálidos, Impacto vocal';

  @override
  String get dspPresetOptions => 'Opciones de preajuste';

  @override
  String get dspPulsrAudiophileEdition => 'Pulsr Edición Audiófila';

  @override
  String get dspQBandwidth => 'Q / Ancho de banda';

  @override
  String get dspQuranModeOff => 'Modo Corán: desactivado';

  @override
  String get dspQuranModeOn => 'Modo Corán: activado';

  @override
  String get dspRatio => 'Relación';

  @override
  String get dspResamplingEngine => 'MOTOR DE REMUESTREO';

  @override
  String get dspResetAllEqTooltip =>
      'Restablecer todos los ajustes de DSP y EQ';

  @override
  String get dspResetBalanceCenter => 'Restablecer balance al centro';

  @override
  String get dspResetBassEnhancer =>
      'Restablecer realzador de graves (desactivado)';

  @override
  String get dspResetPreamp => 'Restablecer preamplificador';

  @override
  String get dspResetToDefault => 'Restablecer valores predeterminados';

  @override
  String get dspResetToDefault0 => 'Restablecer (0%)';

  @override
  String get dspResetToDefault02dbfs => 'Restablecer (-0.2 dBFS)';

  @override
  String get dspResetToDefault20wet => 'Restablecer (20% húmedo)';

  @override
  String get dspResetToDefault350us => 'Restablecer (350 µs)';

  @override
  String get dspResetToDefault50ms => 'Restablecer (50 ms)';

  @override
  String get dspResetToDefault9db => 'Restablecer (-9.0 dB)';

  @override
  String get dspResetVolumeBoost =>
      'Restablecer aumento de volumen (desactivado)';

  @override
  String get dspSearchHeadphones =>
      'Buscar auriculares (Sony, Sennheiser, Apple...)';

  @override
  String get dspSearchHeadphonesHint =>
      'Buscar auriculares (p. ej. AirPods, Sony, Moondrop)...';

  @override
  String get dspSlider1Label => 'slider1 (Velocidad / Saturación)';

  @override
  String get dspSlider2Label => 'slider2 (Profundidad / Mezcla)';

  @override
  String get dspSoloBand => 'Aislar banda';

  @override
  String get dspSortByTime => 'Ordenar por tiempo';

  @override
  String get dspSourceBitrate => 'Tasa de bits de origen';

  @override
  String get dspSourceFile => 'ARCHIVO DE ORIGEN';

  @override
  String get dspSourceSampleRateDepth =>
      'Frecuencia de muestreo y profundidad de origen';

  @override
  String get dspSpatialTab => 'Espacial y DSP';

  @override
  String get dspSpeaker => 'Altavoz';

  @override
  String get dspStandardDynamicRange => 'Rango dinámico estándar';

  @override
  String get dspStandby => 'EN ESPERA';

  @override
  String get dspTapeLoaded => 'Cinta cargada';

  @override
  String get dspTarget => 'Objetivo:';

  @override
  String get dspThreshold => 'Umbral';

  @override
  String get dspTunedFor => 'Ajustado para';

  @override
  String get dspUnknown => 'Desconocido';

  @override
  String get dspUnmuteBand => 'Activar sonido de banda';

  @override
  String get dspUnsoloBand => 'Dejar de aislar banda';

  @override
  String get dspVariableBitrate => 'Tasa de bits variable';

  @override
  String get dspVocalWarmth => 'Calidez vocal';

  @override
  String get dspVocalWarmthDesc => 'Riqueza armónica en la voz del recitador';

  @override
  String get dspWiredCompensationDesc =>
      'La salida por cable / USB no recibe compensación de hardware.';

  @override
  String get browseAccountConnectedDone =>
      '¡Cuenta conectada! Toca \"Listo\" para terminar.';

  @override
  String get browseAcoustic => 'Acústico';

  @override
  String get browseActiveDownloadsSuffix => '(3 descargas activas)...';

  @override
  String get browseAdded => 'Añadido';

  @override
  String get browseAddress => 'Dirección';

  @override
  String get browseAlarmSound => 'Sonido de alarma';

  @override
  String get browseAllLikedSongsDownloadedOffline =>
      'Todas las canciones favoritas ya están descargadas sin conexión.';

  @override
  String get browseAllOnlineLikedDownloaded =>
      'Todas las canciones favoritas en línea ya están descargadas o en curso.';

  @override
  String get browseAllOnlineTracksDownloaded =>
      'Todas las pistas en línea ya están descargadas o en curso.';

  @override
  String get browseAllSongsOffline =>
      'Todas las canciones de esta lista ya son pistas locales sin conexión.';

  @override
  String get browseAllTracksAlreadyDownloaded =>
      'Todas las pistas ya están descargadas o son locales';

  @override
  String get browseAllTracksFrom => 'Todas las pistas de';

  @override
  String get browseAllTracksOfflineLocal =>
      'Todas las pistas de esta lista ya son archivos locales sin conexión.';

  @override
  String get browseAlreadyDownloadedOffline =>
      'ya están descargadas sin conexión.';

  @override
  String get browseAlreadyHaveAccount =>
      '¿Ya tienes una cuenta? Iniciar sesión';

  @override
  String get browseApplyChanges => 'Aplicar cambios';

  @override
  String get browseArabicPop => 'Pop árabe';

  @override
  String get browseAudioTracks => 'pistas de audio';

  @override
  String get browseAutoFetchTags =>
      'Obtener etiquetas y portada automáticamente';

  @override
  String get browseBack => 'Atrás';

  @override
  String get browseBatchEdit => 'Edición por lotes';

  @override
  String browseBatchEditingBody(int count) {
    return 'Editando $count pistas. Las etiquetas comunes y la portada se actualizarán en todos los archivos seleccionados.';
  }

  @override
  String get browseBatchEditTags => 'Editar etiquetas por lotes';

  @override
  String get browseBy => 'de';

  @override
  String get browseCannotBeUndone => 'Esto no se puede deshacer.';

  @override
  String get browseCategories => 'Categorías';

  @override
  String get browseChecking => 'Comprobando…';

  @override
  String get browseCheckOut => 'Mira';

  @override
  String get browseChillLofi => 'Chill y Lo-Fi';

  @override
  String get browseChillout => 'Chillout';

  @override
  String get browseClearHistory => 'Borrar historial';

  @override
  String get browseClearHistoryFailed => 'No se pudo borrar el historial';

  @override
  String get browseClearListeningHistoryMessage =>
      'Esto eliminará todas las pistas de tu historial de Reproducido recientemente. Tus archivos de audio y listas de reproducción no se verán afectados.';

  @override
  String get browseClearListeningHistoryTitle =>
      '¿Borrar el historial de reproducción?';

  @override
  String get browseClearPlayHistory => 'Borrar historial de reproducción';

  @override
  String get browseClearPlayHistoryMessage =>
      'Esto restablecerá tu lista de reproducido recientemente y tu historial de reproducción. Tus archivos de canciones y listas de reproducción no se verán afectados.';

  @override
  String get browseClearPlayHistoryTitle =>
      '¿Borrar el historial de reproducción?';

  @override
  String get browseClose => 'Cerrar';

  @override
  String get browseCode => 'Código';

  @override
  String get browseComment => 'Comentario';

  @override
  String get browseConnect => 'Conectar';

  @override
  String get browseConnectToSync =>
      'Conecta la cuenta para sincronizar automáticamente la música que te gusta';

  @override
  String get browseCookiesRejected =>
      'YouTube rechazó estas cookies: han caducado o pertenecen a una sesión cerrada';

  @override
  String get browseCookieVerifyOffline =>
      'No se pudo contactar con YouTube para verificar: las cookies se guardaron, inténtalo de nuevo cuando haya conexión';

  @override
  String get browseCopied => 'copiado';

  @override
  String get browseCopy => 'Copiar';

  @override
  String get browseCouldNotLoadAlbums => 'No se pudieron cargar los álbumes.';

  @override
  String get browseCouldNotLoadTopTracks =>
      'No se pudieron cargar las pistas principales.';

  @override
  String get browseCouldNotLoadTracks =>
      'No se pudieron cargar las pistas de esta lista. Comprueba tu conexión a internet o la URL.';

  @override
  String get browseCreateCloudAccount => 'Crear cuenta en la nube';

  @override
  String get browseCrossfade => 'Fundido cruzado';

  @override
  String get browseCurrentIdentity => 'Identidad actual';

  @override
  String get browseDeselect => 'Deseleccionar';

  @override
  String get browseDisc => 'Disco';

  @override
  String get browseDiscUnnumbered => 'Sin numerar';

  @override
  String get browseDiscNumber => 'Número de disco';

  @override
  String get browseDiskStorage => 'Almacenamiento en disco';

  @override
  String get browseDontHaveAccount => '¿No tienes una cuenta? Regístrate';

  @override
  String get browseDownloadActionsFor => 'Acciones de descarga para';

  @override
  String get browseDownloadAllLikedSongs =>
      'Descargar todas las canciones favoritas';

  @override
  String get browseDownloadAllOfflineActive =>
      'Descargar todo sin conexión (3 descargas activas)';

  @override
  String get browseDownloadAllOnlineFavorites =>
      'Descargar todos los favoritos en línea';

  @override
  String get browseDownloadOffline => 'Descargar sin conexión';

  @override
  String get browseEgyptMode => 'Modo Egipto';

  @override
  String get browseElectronic => 'Electrónica';

  @override
  String get browseEmailAddress => 'Correo electrónico';

  @override
  String get browseEnter => 'Introduce';

  @override
  String get browseEnterBpmRange => 'Introduce un BPM entre 40 y 240.';

  @override
  String get browseEnterLyrics => 'Introduce la letra de la canción...';

  @override
  String get browseEnterPlaylistUrl =>
      'Introduce una URL o ID de lista de reproducción';

  @override
  String get browseEta => 'Tiempo restante:';

  @override
  String get browseExcludeFromScan => 'Excluir del escaneo';

  @override
  String get browseExplore => 'Explorar';

  @override
  String get browseFailedLoadFeed =>
      'No se pudo cargar el contenido. Comprueba la conexión y reinténtalo.';

  @override
  String get browseFailedToFetch => 'No se pudo obtener';

  @override
  String get browseFailedToLoadAccountPlaylists =>
      'No se pudieron cargar las listas de la cuenta';

  @override
  String get browseFetching => 'Obteniendo';

  @override
  String get browseFlac => 'FLAC';

  @override
  String get browseFlat => 'Plano';

  @override
  String get browseForDownload => 'para descargar';

  @override
  String get browseForward => 'Adelante';

  @override
  String get browseForYou => 'Para ti';

  @override
  String get browseGenreArabicRegional => 'Árabe y regional';

  @override
  String get browseGenreClassicalInstrumental => 'Clásica e instrumental';

  @override
  String get browseGenreElectronicDance => 'Electrónica y dance';

  @override
  String get browseGenreHipHopRnb => 'Hip-Hop y R&B';

  @override
  String get browseGenreJazzBlues => 'Jazz y blues';

  @override
  String get browseGenrePopAcoustic => 'Pop y acústico';

  @override
  String get browseGenreRockMetal => 'Rock y metal';

  @override
  String get browseGlobalTopHits => 'Éxitos mundiales';

  @override
  String get browseGoogleBlocking =>
      'Google está bloqueando este inicio de sesión';

  @override
  String get browseGoogleBlockingBody =>
      'Google bloquea el inicio de sesión dentro de navegadores integrados para algunas cuentas, y los reintentos automáticos (borrar cookies y cambiar la identidad del navegador) no lo superaron.\n\nUsa la opción fiable de abajo para iniciar sesión con Google TV: aprueba en tu propio navegador y Google nunca verá un WebView integrado, así que no hay captcha. Pulsr sincronizará tu biblioteca y listas de reproducción; la reproducción sigue funcionando con normalidad.';

  @override
  String get browseHipHop => 'Hip-Hop';

  @override
  String get browseHistoryCleared => 'Historial de reproducción borrado';

  @override
  String get browseHome => 'Inicio';

  @override
  String get browseHoursShort => 'h';

  @override
  String get browseIncludeInScan => 'Incluir en el escaneo';

  @override
  String get browseInvalidEmail => 'Dirección de correo no válida';

  @override
  String get browseJazz => 'Jazz';

  @override
  String get browseLatestTracksSubtitle =>
      'Últimas pistas reproducidas en este dispositivo';

  @override
  String get browseLibraryStats => 'Estadísticas de la biblioteca';

  @override
  String get browseLikedSongsForDownload =>
      'canciones favoritas para descargar';

  @override
  String get browseList => 'Lista';

  @override
  String get browseListeningTime => 'Tiempo de escucha';

  @override
  String get browseLofiBeats => 'Beats Lo-Fi';

  @override
  String get browseLoggedInSuccessfully => 'Sesión iniciada correctamente';

  @override
  String get browseLossless => 'Sin pérdida';

  @override
  String get browseLosslessHiRes => 'Sin pérdida / alta resolución:';

  @override
  String get browseMahraganat => 'Mahraganat';

  @override
  String get browseMissingSessionCookies =>
      'Faltan cookies de sesión: lo pegado necesita un SAPISID y un __Secure-3PSID (o 1PSID)';

  @override
  String get browseMoreOptions => 'Más opciones';

  @override
  String get browseMoreTools => 'Más herramientas';

  @override
  String get browseMostPlayedTracks => 'Pistas más reproducidas';

  @override
  String get browseMostPlayedTracksSubtitle =>
      'Tu clasificación de favoritas de todos los tiempos';

  @override
  String get browseNoArtistsFound => 'No se encontraron artistas';

  @override
  String get browseNoChangesToSave => 'No hay cambios que guardar';

  @override
  String get browseNoGenresFound => 'No se encontraron géneros';

  @override
  String get browseNoRecommendations =>
      'No hay recomendaciones en este momento.';

  @override
  String get ytmCachedResults =>
      'Se muestran resultados guardados de una búsqueda anterior.';

  @override
  String get browseNoResultsFound => 'No se encontraron resultados';

  @override
  String get browseNoSongsInLibrary => 'No hay canciones en la biblioteca';

  @override
  String get browseNoSongsMatch => 'Ninguna canción coincide con';

  @override
  String get browseNotificationSound => 'Sonido de notificación';

  @override
  String get browseNoTracks => 'No hay pistas';

  @override
  String get browseNoTracksFound => 'No se encontraron pistas';

  @override
  String get browseNoTracksInFolder =>
      'No se encontraron pistas de audio reproducibles en este directorio.';

  @override
  String get browseNoTracksInGenre =>
      'No se encontraron pistas en este género.';

  @override
  String get browseNoTracksInYear => 'No se encontraron pistas de este año.';

  @override
  String get browseNoTracksMatchSmartRules =>
      'Ninguna pista coincide con las reglas de esta lista inteligente.';

  @override
  String get browseNoTracksPrivateLiked =>
      'No se encontraron pistas. Si es tu música que te gusta privada, asegúrate de haber iniciado sesión o toca \"Sincronizar\".';

  @override
  String get browseNotSet => 'Sin establecer';

  @override
  String get browseNoYearsFound => 'No se encontraron años';

  @override
  String get browseNoYtmMatchesFor =>
      'No hay coincidencias en YouTube Music para';

  @override
  String get browseOauthAccessDenied =>
      'Se denegó el acceso en la página de Google.';

  @override
  String get browseOauthExpired =>
      'El código caducó antes de ser aprobado. Inténtalo de nuevo.';

  @override
  String get browseOauthGoogleError => 'Google devolvió un error';

  @override
  String get browseOauthStartFailed =>
      'No se pudo iniciar el inicio de sesión de Google. Comprueba tu conexión.';

  @override
  String get browseOfflinePlaylist => 'Lista sin conexión';

  @override
  String get browseOnPulsr => 'en Pulsr Music.';

  @override
  String get browseOpenFolderDetails => 'Abrir detalles de la carpeta';

  @override
  String get browsePassword => 'Contraseña';

  @override
  String get browsePasswordMinChars =>
      'La contraseña debe tener al menos 6 caracteres';

  @override
  String get browsePasswordResetSent =>
      'Enlace de restablecimiento de contraseña enviado a';

  @override
  String get browsePasteFromClipboard => 'Pegar desde el portapapeles';

  @override
  String get browsePastePlaylistLinkHint =>
      'Pega un enlace de lista de reproducción de YouTube o YouTube Music.';

  @override
  String get browsePersonalized => 'Personalizado';

  @override
  String get browsePlaylistExportedSuccess => 'Lista exportada correctamente';

  @override
  String get browsePlaylistHasNoSongs => 'Esta lista no tiene canciones.';

  @override
  String get browsePlaylistSharePrefix => 'Lista:';

  @override
  String get browsePlaylistUpdated => 'Lista actualizada';

  @override
  String get browsePlays => 'reproducciones';

  @override
  String get browsePleaseEnterCookieText => 'Introduce el texto de las cookies';

  @override
  String get browsePleaseEnterEmail => 'Introduce tu correo electrónico';

  @override
  String get browsePop => 'Pop';

  @override
  String get browsePopMix => 'Mezcla pop';

  @override
  String get browsePopular => 'Popular';

  @override
  String get browseQueued => 'En cola';

  @override
  String get browseRadioNameHint => 'p. ej. Chillhop Radio';

  @override
  String get browseRecentSongs => 'canciones recientes';

  @override
  String get browseRecommendedForYou => 'Recomendado para ti';

  @override
  String get browseRecommendedYtmTitle =>
      '✨ Recomendado para ti (YouTube Music)';

  @override
  String get browseRefresh => 'Actualizar';

  @override
  String get browseRefreshPage => 'Actualizar página';

  @override
  String get browseRefreshPlaylist => 'Actualizar lista';

  @override
  String get browseRelaxing => 'Relajante';

  @override
  String get browseReleaseYear => 'Año de lanzamiento';

  @override
  String get browseRenamePlaylist => 'Renombrar lista';

  @override
  String get browseRequiresModifySettings =>
      'directamente, Android requiere el permiso \"Modificar ajustes del sistema\".';

  @override
  String get browseRock => 'Rock';

  @override
  String get browseRockClassics => 'Clásicos del rock';

  @override
  String get browseRockMetal => 'Rock y metal';

  @override
  String get browseScanForAlbums =>
      'Escanea tu biblioteca multimedia para ver tus álbumes.';

  @override
  String get browseScanForArtists =>
      'Escanea tu biblioteca multimedia para ver todos los artistas.';

  @override
  String get browseScanForGenres =>
      'Escanea tu biblioteca multimedia para ver todos los géneros.';

  @override
  String get browseScanForYears =>
      'Escanea tu biblioteca multimedia para ver los años de lanzamiento.';

  @override
  String get browseSearchFailed => 'Búsqueda fallida';

  @override
  String get browseSearchingOnlineMetadata => 'Buscando metadatos en línea...';

  @override
  String get browseSearchSongsHint =>
      'Buscar canciones por título o artista...';

  @override
  String get browseSearchWithinPlaylist => 'Buscar dentro de la lista…';

  @override
  String get browseSeeAll => 'Ver todo';

  @override
  String get browseSelectBestMatch => 'Seleccionar la mejor coincidencia';

  @override
  String get browseSignedInLoading =>
      'Sesión iniciada. Cargando tu biblioteca…';

  @override
  String get browseSignInToCloud => 'Iniciar sesión en la nube';

  @override
  String get browseSignInToYtm => 'Inicia sesión en YouTube Music';

  @override
  String get browseSignUp => 'Registrarse';

  @override
  String get browseSmart => 'Inteligente';

  @override
  String get browseSmoothCrossfade => 'Fundido cruzado suave';

  @override
  String get browseSongsOnYtm => 'Canciones en YouTube Music…';

  @override
  String get browseStandardLossy => 'Con pérdida estándar:';

  @override
  String get browseSubGenres => 'subgéneros';

  @override
  String get browseSynced => 'sincronizadas';

  @override
  String get browseSyncingLikedSongs => 'Sincronizando canciones favoritas…';

  @override
  String get browseSyncPullSubtitle =>
      'Toca sincronizar abajo para obtener tu última biblioteca de canciones favoritas de YouTube Music.';

  @override
  String get browseTapToPlayOrDownload => 'Toca para reproducir o descargar';

  @override
  String get browseTapToSyncYtm => 'Toca para sincronizar desde YouTube Music';

  @override
  String get browseTenBandGraphicEq => 'Ecualizador gráfico de 10 bandas';

  @override
  String get browseTopArtists => 'Artistas principales';

  @override
  String get browseTopArtistsSubtitle =>
      'Clasificados por reproducciones totales';

  @override
  String get browseTopChartsSongs => 'Éxitos y canciones principales';

  @override
  String get browseTopHits => 'Éxitos';

  @override
  String get browseTopRated => 'Mejor valoradas';

  @override
  String get browseTopTracks => 'Pistas principales';

  @override
  String get browseToSet => 'Para establecer';

  @override
  String get browseTotalPlays => 'Reproducciones totales';

  @override
  String get browseTotalTracks => 'Pistas totales';

  @override
  String get browseTracks => 'pistas';

  @override
  String get browseTracksForDownload => 'pistas para descargar';

  @override
  String get browseTracksFrom => 'pistas de';

  @override
  String get browseTracksInLibrary => 'pistas en la biblioteca';

  @override
  String get browseTracksSuccessfully => 'pistas correctamente.';

  @override
  String get browseTracksTo => 'pistas a';

  @override
  String get browseTree => 'Árbol';

  @override
  String get browseTrending => 'Tendencias';

  @override
  String get browseTrendingEgypt => 'Tendencias en Egipto';

  @override
  String get browseTrendingInEgypt => 'Tendencias en Egipto 🇪🇬';

  @override
  String get browseUpdatedPrefix => 'Actualizadas';

  @override
  String get browseUser => 'Usuario';

  @override
  String get browseWillAdd => 'Se añadirán';

  @override
  String get browseWillRemove => 'Se eliminarán';

  @override
  String get browseWorkoutEnergy => 'Energía para entrenar';

  @override
  String get browseYouTubeMusic => 'YouTube Music';

  @override
  String get browseYoutubeWeb => 'YouTube Web';

  @override
  String get browseYtmSearchScreenDesc =>
      'Reproduce y descarga canciones de YouTube Music sin anuncios.';

  @override
  String dspPreampClipWarning(String preamp, String boost) {
    return 'Preamp $preamp dB con pico de EQ +$boost dB puede saturar. Baja el preamp.';
  }

  @override
  String dspVolumeClipWarning(String preamp) {
    return 'Combinado con preamp de EQ (+$preamp dB), la ganancia total puede saturar. Considera reducir el refuerzo.';
  }

  @override
  String get errSaveQueue => 'No se pudo guardar la cola';

  @override
  String get errClearQueue => 'No se pudo vaciar la cola';

  @override
  String get errReorderQueue => 'No se pudo reordenar la cola';

  @override
  String get errRemoveTrack => 'No se pudo quitar la pista';

  @override
  String get errQueueSlotEmpty => 'La ranura de cola está vacía';

  @override
  String get errSwitchQueueSlot => 'No se pudo cambiar de ranura';

  @override
  String get errInvalidStreamUrl => 'URL de stream no válida';

  @override
  String get errPitchFailed => 'No se pudo cambiar el tono';

  @override
  String get errPlaybackActionFailed => 'Falló la acción de reproducción';

  @override
  String get errSpeedFailed => 'No se pudo cambiar la velocidad';

  @override
  String get errVolumeFailed => 'No se pudo cambiar el volumen';

  @override
  String get errShuffleFailed => 'Falló el modo aleatorio';

  @override
  String get errRepeatFailed => 'Falló la repetición';

  @override
  String get errSkipFailed => 'No se pudo saltar';

  @override
  String get errSeekFailed => 'Falló la búsqueda, posición restaurada';

  @override
  String get errIrRejected =>
      'Respuesta de impulso rechazada por el motor de audio';

  @override
  String get errLocalMatchStreaming =>
      'Sin coincidencia local, transmitiendo en línea';

  @override
  String errPlayFailed(String title) {
    return 'No se pudo reproducir \"$title\"';
  }

  @override
  String errAddFailed(String title) {
    return 'No se pudo añadir \"$title\"';
  }

  @override
  String errQueueFull(String max) {
    return 'La cola está llena ($max) — no se puede añadir más';
  }

  @override
  String errAudioSettingFailed(String detail) {
    return 'No se pudo aplicar el ajuste de audio: $detail';
  }

  @override
  String get errYtmNoConnection => 'Sin conexión. Revisa tu red.';

  @override
  String get errYtmPlaybackFailed =>
      'Falló la reproducción. Inténtalo de nuevo.';

  @override
  String get errYtmGeneric => 'Algo salió mal con YouTube Music.';

  @override
  String get errYtmRegionRestricted =>
      'Esta pista está restringida en tu región.';

  @override
  String get errYtmAgeRestricted =>
      'Esta pista tiene restricción de edad (+18) en YouTube. Inicia sesión con una cuenta verificada o prueba otra subida.';

  @override
  String get errYtmStreamFailed =>
      'No se pudo cargar la emisión. Actualizando el enlace…';

  @override
  String get errYtmStreamExpired =>
      'El enlace de emisión caducó. Actualizando…';

  @override
  String get errYtmUnavailable => 'Esta pista no está disponible.';

  @override
  String get errYtmSessionExpired =>
      'Sesión de YouTube caducada. Toca para reconectar.';

  @override
  String get errYtmNotInBuild =>
      'YouTube Music no está disponible en esta compilación.';

  @override
  String get errYtmProxyAuth => 'Falló la autenticación del proxy.';

  @override
  String get errYtmSigFail =>
      'Descifrado de firma no disponible para este formato.';

  @override
  String get errYtmBusy => 'YouTube está ocupado. Enfriando.';

  @override
  String get errYtmTrouble => 'YouTube tiene problemas. Reintentando.';

  @override
  String get errYtmExtractFail => 'Falló la extracción. Cambiando de ruta.';

  @override
  String get errYtmSabr =>
      'YouTube solo ofrece esta pista en un formato que Pulsr todavía no puede reproducir.';

  @override
  String get errYtmVerify =>
      'YouTube necesita verificación. Probando ruta alternativa.';

  @override
  String get errSignInFailed => 'Error al iniciar sesión. Inténtalo de nuevo.';

  @override
  String get errSignUpFailed => 'Error al registrarse. Inténtalo de nuevo.';

  @override
  String get errLoadDownloads => 'No se pudieron cargar las descargas';

  @override
  String get errRetryDownloads =>
      'No se pudieron reintentar las descargas fallidas';

  @override
  String get errYtmNotSignedIn => 'No has iniciado sesión en YouTube Music';

  @override
  String get errYtmSyncLikes => 'No se pudieron sincronizar los favoritos';

  @override
  String get errSearchFailed => 'La búsqueda falló. Inténtalo de nuevo.';

  @override
  String get errPlaylistNameRequired => 'Introduce un nombre para la lista.';

  @override
  String get dspMultibandLabel => 'Multibanda';

  @override
  String get dspBandLow => 'Bajo (<160 Hz)';

  @override
  String get dspBandMid => 'Medios';

  @override
  String get dspBandHigh => 'Altos';

  @override
  String get eqModeEssential => 'Esencial';

  @override
  String get eqModeStudioPro => 'Estudio (Pro)';

  @override
  String get eqSoundProfiles => 'PERFILES DE SONIDO';

  @override
  String get eqCalibrate => 'Calibrar';

  @override
  String get eqFreqResponseCurve => 'CURVA DE RESPUESTA DE FRECUENCIA';

  @override
  String get eqQuickToneDials => 'CONTROLES RÁPIDOS DE TONO';

  @override
  String get eqUnlockStudioConsole => 'Desbloquear consola DSP de estudio';

  @override
  String get eqUnlockStudioDesc =>
      'Accede a bandas paramétricas 10/32/64, corrección de sala, limitador y espacializador';

  @override
  String get queueConfirmDelete => 'Confirmar eliminación';

  @override
  String get headsetRestartNotice => 'Tiene efecto tras reiniciar la app.';

  @override
  String get nowPlayingSwipeHint =>
      'Desliza hacia abajo para cerrar - Desliza la carátula para saltar';

  @override
  String get vinylDirectDrive => 'ESTUDIO • TRACCIÓN DIRECTA';

  @override
  String get cassetteSideA => 'LADO A • TIPO II (CrO2)';

  @override
  String get vinylSpeedRpm => '33⅓ RPM';

  @override
  String get exclusiveUsbActive => 'USB exclusivo activo';

  @override
  String underrunsCount(int count) {
    return '$count insuficiencias';
  }

  @override
  String get dspEngineTelemetry => 'Telemetría del motor DSP';

  @override
  String rtfPercent(String pct) {
    return 'RTF: $pct%';
  }

  @override
  String get limiterReduction => 'Reducción del limitador';

  @override
  String get multibandCompReduction => 'Reducción comp multibanda';

  @override
  String get dynamicEqAdjustments => 'Ajustes de EQ dinámico';

  @override
  String get resetWeeklyDoseTitle => '¿Restablecer dosis semanal de sonido?';

  @override
  String get resetWeeklyDoseDesc =>
      'Esto restablecerá su contador de exposición acústica acumulada al 0% y eliminará la atenuación de seguridad. Solo restablezca si comienza una nueva semana de monitoreo o cambia de entorno de escucha.';

  @override
  String get resetDoseAction => 'Restablecer dosis';

  @override
  String get weeklyDoseResetSnackbar =>
      'La dosis semanal de sonido se ha restablecido al 0.0%';

  @override
  String get headphoneSafetyTitle => 'Seguridad y dosis de auriculares';

  @override
  String get headphoneSafetyStandard =>
      'Estándar acústico WHO-ITU H.870 / EN 62368-1';

  @override
  String get headphoneSafetyToggleTitle => 'Atenuación de seguridad automática';

  @override
  String get headphoneSafetyToggleDesc =>
      'Cuando la dosis semanal alcanza el 100%, active suavemente un limitador de seguridad anticipado para limitar el pico de salida a -6 dBFS.';

  @override
  String get weeklySoundAllowance => 'Asignación semanal de sonido';

  @override
  String get safetyLimiterActiveDesc =>
      'Limitador de seguridad activo (techo de -6 dBFS activado para prevenir daños auditivos)';

  @override
  String get highSoundDoseWarning =>
      'Dosis de sonido alta: Considere reducir el volumen para proteger la audición';

  @override
  String get doseBudgetLabel => 'Presupuesto de dosis semanal';

  @override
  String get doseBudgetDesc =>
      'El audio se limita cuando se consume esta parte de la dosis de referencia de 40 h a 80 dBA.';

  @override
  String doseQuietUntilClear(String time) {
    return 'El límite se retira tras unos $time sin reproducción';
  }

  @override
  String get optimalExposureDesc =>
      'Exposición óptima: Niveles de escucha seguros dentro del límite de 40 horas';

  @override
  String get latencySyncDiagnostics =>
      'Diagnóstico de latencia y sincronización';

  @override
  String get latencySyncDiagnosticsDesc =>
      'Métricas de retardo de procesamiento y salida en tiempo real reportadas directamente desde receptores de hardware nativos.';

  @override
  String get dspPipelineDelay => 'Retardo de canalización DSP';

  @override
  String get dspPipelineDelayDesc =>
      'Limitador anticipado + retardo grupal del remuestreador + retardo particionado de reverberación';

  @override
  String get usbBufferedDelay => 'Retardo de búfer de hardware USB';

  @override
  String get usbBufferedDelayDesc =>
      'Ocupación del búfer circular + holgura de cola del kernel URB';

  @override
  String get totalMonitoredLatency => 'Latencia total monitorizada';

  @override
  String get totalMonitoredLatencyDesc =>
      'Suma de procesamiento digital activo y búfer de hardware';

  @override
  String get directUsbExclusivePath => 'Ruta exclusiva directa USB';

  @override
  String get lowLatencyDirectOutput => 'Salida directa de baja latencia';

  @override
  String get dacRateSwitchTitle => 'Cambio de frecuencia de muestreo del DAC';

  @override
  String dacRateSwitchBody(String supported, String track) {
    return 'Su DAC admite $supported kHz, pero la pista actual es de $track kHz.';
  }

  @override
  String dacRateSwitchResample(String target) {
    return '¿Remuestrear a $target kHz para una salida bit-perfect?';
  }

  @override
  String get dacRateSwitchRemember =>
      'Cambiar automáticamente siempre en el futuro';

  @override
  String dacRateSwitchConfirm(String target) {
    return 'Cambiar ($target k)';
  }

  @override
  String get miniPlayerSwipeHint =>
      'Desliza para saltar · arriba/abajo para el estilo';

  @override
  String get phoneSpeaker => 'Altavoz del teléfono';

  @override
  String get usbDacNoneAttached => 'DAC USB: Ninguno conectado';

  @override
  String get directPlaybackNotReported => 'REPRODUCCIÓN DIRECTA: No reportada';

  @override
  String directPlaybackUpTo(String rate, String bits) {
    return 'REPRODUCCIÓN DIRECTA: Hasta $rate Hz / $bits';
  }

  @override
  String activeSystemOutputDesc(String rate, String bits) {
    return 'Dispositivo de salida del sistema activo • Hasta $rate kHz / $bits-bit';
  }

  @override
  String deviceOutputSpecsDesc(String typeName, String rate, String bits) {
    return '$typeName • Hasta $rate kHz / $bits-bit';
  }

  @override
  String get bpDirectActiveUsb => 'Paso directo por hardware activo en DAC USB';

  @override
  String get bpDirectActiveWired =>
      'Paso directo por hardware activo (cableado directo)';

  @override
  String get bpPassThroughArmed =>
      'Paso directo armado • Se activa automáticamente al conectar un DAC compatible';

  @override
  String get bpBypassesAndroidMixer =>
      'Omite el mezclador de Android y el DSP para salida bit-matched (USB requiere Android 14+, cableado requiere directo)';

  @override
  String settingsResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ajustes encontrados',
      one: '1 ajuste encontrado',
    );
    return '$_temp0';
  }

  @override
  String get cassettePulsrTape => 'PULSR C-90';

  @override
  String get dspPitchUpSemitone => 'Tono +1 semitono';

  @override
  String get dspPitchDownSemitone => 'Tono -1 semitono';

  @override
  String get dspPitchMeterUnavailable =>
      'La detección de tono vocal no está disponible en esta compilación.';

  @override
  String get castNoLocalItems =>
      'No hay nada que transmitir: solo se pueden transmitir archivos locales.';

  @override
  String settingsCastingQueueTo(String device) {
    return 'Transmitiendo la cola a $device';
  }

  @override
  String castCastingTo(String device) {
    return 'Transmitiendo a $device';
  }

  @override
  String get castToSpeakerDisplay => 'Transmitir a altavoz / pantalla';

  @override
  String get castManageHint =>
      'Toca para gestionar el volumen de Cast o desconectar';

  @override
  String get castStreamHint => 'Transmite audio con o sin pérdida por Wi-Fi';

  @override
  String get downloadsMatchStream =>
      'Las descargas coinciden con la transmisión';

  @override
  String get sleepTimerEndOfQueue => 'Temporizador: fin de la cola';

  @override
  String sleepTimerTracksRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Temporizador: $count pistas restantes',
      one: 'Temporizador: 1 pista restante',
    );
    return '$_temp0';
  }

  @override
  String sleepTimerMinutesRemaining(int minutes) {
    return 'Temporizador: $minutes min restantes';
  }

  @override
  String get statusCancelled => 'Cancelado';

  @override
  String get dockStyleTitle => 'Estilo del dock';

  @override
  String get dockStyleSubtitle =>
      'Elige cómo se apilan el mini reproductor y la barra de navegación';

  @override
  String get dockStyleDefault => 'Lado a lado';

  @override
  String get dockStyleDefaultDesc =>
      'Mini reproductor sobre la barra de navegación';

  @override
  String get dockStyleSystem => 'Píldora flotante';

  @override
  String get dockStyleSystemDesc =>
      'Una píldora multimedia flotante sobre la barra de navegación';

  @override
  String get dockStyleMiniTop => 'Mini reproductor delante';

  @override
  String get dockStyleMiniTopDesc =>
      'La barra de navegación asoma detrás del mini reproductor';

  @override
  String get dockStyleNavTop => 'Navegación delante';

  @override
  String get dockStyleNavTopDesc =>
      'El mini reproductor asoma detrás de la barra de navegación';

  @override
  String get dockStyleHint =>
      'Mantén pulsado el mini reproductor para cambiar el estilo del dock';

  @override
  String whatsNewSubtitle(String version) {
    return 'Mira las novedades de la v$version';
  }

  @override
  String get studioMoreInStudio => 'Más en modo Estudio';

  @override
  String studioControlsAvailable(int count) {
    return '$count controles de estudio disponibles';
  }

  @override
  String get studioSwitchCta => 'Cambiar a Estudio';

  @override
  String get studioExplainerTitle => 'Qué añade el modo Estudio';

  @override
  String get studioExplainerBody =>
      'Salida Bit-Perfect, la suite DSP completa, perfiles de dispositivo, automatización y el backend proxy. Puedes volver cuando quieras.';

  @override
  String get alphabetIndexLabel => 'Índice alfabético';

  @override
  String get badgeOn => 'SÍ';

  @override
  String get keepBestQualityForAll => 'Conservar la mejor calidad para todo';

  @override
  String selectedHighestQuality(int count) {
    return 'Se seleccionó la mejor calidad para $count grupos';
  }

  @override
  String get enterSearchValue => 'Introduce un valor de búsqueda…';

  @override
  String get radioSearchHint => 'Busca emisora, género o URL…';

  @override
  String get webSessionInterruptedTitle => 'Sesión web interrumpida';

  @override
  String get webSessionInterruptedDesc =>
      'El sistema desacopló o recuperó el control de la vista web. Toca abajo para recargar la sesión.';

  @override
  String get onboardingGesturesTitle => 'Gestos y atajos';

  @override
  String get onboardingGesturesDesc =>
      'Unos pocos gestos hacen que Pulsr sea muy fácil de usar.';

  @override
  String get onboardingGestureSwipeUpTitle => 'Desliza hacia arriba';

  @override
  String get onboardingGestureSwipeUpDesc =>
      'Abre el reproductor a pantalla completa';

  @override
  String get onboardingGestureSwipeDownTitle => 'Desliza hacia abajo';

  @override
  String get onboardingGestureSwipeDownDesc =>
      'Reorganiza el mini reproductor y la navegación';

  @override
  String get onboardingGestureDoubleTapTitle => 'Doble toque en la carátula';

  @override
  String get onboardingGestureDoubleTapDesc => 'Activa o desactiva el favorito';

  @override
  String get onboardingGestureLongPressTitle =>
      'Mantén pulsado el mini reproductor';

  @override
  String get onboardingGestureLongPressDesc =>
      'Abre las opciones de estilo del dock';

  @override
  String get headsetSectionTitle => 'Auriculares y segundo plano';

  @override
  String get headsetAutoResume => 'Reanudar al reconectar';

  @override
  String headsetResumeWithinNotice(int seconds) {
    return 'Reanudar en $seconds s cuando se reconecte el auricular.';
  }

  @override
  String get headsetStayPausedDesc =>
      'Mantener pausado al desconectar los auriculares.';

  @override
  String get headsetResumeWindow => 'Ventana de reanudación';

  @override
  String get headsetKeepNotification => 'Mantener notificación en pausa';

  @override
  String get headsetKeepNotificationOnDesc =>
      'Los controles permanecen en el panel tras la pausa (requiere reinicio).';

  @override
  String get headsetKeepNotificationOffDesc =>
      'La notificación se elimina al pausar para ahorrar batería.';

  @override
  String get headsetSinglePress => 'Pulsación simple';

  @override
  String get headsetDoublePress => 'Pulsación doble';

  @override
  String get headsetTriplePress => 'Pulsación triple';

  @override
  String get headsetMultiPressWindow => 'Ventana multipulsación';

  @override
  String get headsetMultiPressWindowDesc =>
      'Cuánto tiempo se agrupan las pulsaciones en doble/triple.';

  @override
  String get headsetSeekStep => 'Paso de avance';

  @override
  String get headsetSeekStepDesc =>
      'Se usa cuando una pulsación se asigna a avanzar/retroceder.';

  @override
  String get headsetActionPlayPause => 'Reproducir / pausar';

  @override
  String get headsetActionNextTrack => 'Pista siguiente';

  @override
  String get headsetActionPreviousTrack => 'Pista anterior';

  @override
  String get headsetActionStop => 'Detener';

  @override
  String get headsetActionSeekForward => 'Avanzar';

  @override
  String get headsetActionSeekBack => 'Retroceder';

  @override
  String get headsetActionNone => 'No hacer nada';

  @override
  String get karaokePracticeMode => 'Modo práctica (repetir línea actual)';

  @override
  String get karaokePitchMeter => 'Medidor de tono vocal (algoritmo YIN)';

  @override
  String get karaokeLyricsFontSize => 'Tamaño de letra de la letra';

  @override
  String karaokeScore(int score) {
    return 'Puntuación: $score';
  }

  @override
  String get karaokeTapRhythm => 'Marcar ritmo';

  @override
  String radioNoStationsMatch(String query) {
    return 'Ninguna emisora coincide con \"$query\"';
  }

  @override
  String get radioNoStationsMatchDesc =>
      'Prueba a buscar por otro género o URL de emisora';

  @override
  String get radioErrorEnterUrl => 'Introduce una URL';

  @override
  String get radioErrorUrlScheme =>
      'La URL debe empezar por http:// o https://';

  @override
  String get radioErrorInvalidUrl => 'Formato de URL no válido';

  @override
  String get radioGenreLabel => 'Género / categoría (opcional)';

  @override
  String get radioGenreHint => 'p. ej. Chill, Clásica, Jazz, Corán...';

  @override
  String get storageBreakdown => 'Desglose de almacenamiento';

  @override
  String storageLegendArtwork(String size) {
    return 'Carátulas: $size';
  }

  @override
  String storageLegendStreams(String size) {
    return 'Transmisiones: $size';
  }

  @override
  String storageLegendLyrics(String size) {
    return 'Letras: $size';
  }

  @override
  String storageLegendCacheDb(String size) {
    return 'Caché / BD: $size';
  }

  @override
  String developerLabel(String name) {
    return 'Desarrollador: $name';
  }

  @override
  String get whatsNewInPulsr => 'Novedades en Pulsr';

  @override
  String get whatsNewBitPerfectTitle => 'Salida Bit-Perfect y Hi-Res';

  @override
  String get whatsNewBitPerfectDesc =>
      'Transmisión directa a DAC USB, control de volumen por hardware y reproducción DSD/DoP nativa.';

  @override
  String get whatsNewProDspTitle => 'Suite DSP de estudio profesional';

  @override
  String get whatsNewProDspDesc =>
      'EQ paramétrico de respuesta arbitraria, compresor multibanda, limitador anticipado y crossfeed binaural.';

  @override
  String get whatsNewThemesTitle => 'Temas de reproductor adaptables';

  @override
  String get whatsNewThemesDesc =>
      '8 temas de reproductor diseñados a mano con modo horizontal, dos paneles en tablet y optimización AMOLED.';

  @override
  String get whatsNewAccessibilityTitle => 'Accesibilidad y gestos fluidos';

  @override
  String get whatsNewAccessibilityDesc =>
      'Cumplimiento de contraste WCAG 2.1 AA, compatibilidad con tipo dinámico 2.0x y semántica completa para lectores de pantalla.';

  @override
  String get proxyInvalidHostFormat => 'Formato de host de proxy no válido';

  @override
  String get eqMacroBassTitle => 'Graves y pegada';

  @override
  String get eqMacroBassDesc =>
      'Impacto y calidez de subgraves (31 Hz – 125 Hz)';

  @override
  String get eqMacroMidTitle => 'Voz y presencia';

  @override
  String get eqMacroMidDesc =>
      'Voz principal y presencia acústica (500 Hz – 2 kHz)';

  @override
  String get eqMacroTrebleTitle => 'Claridad y aire';

  @override
  String get eqMacroTrebleDesc =>
      'Brillo agudo y detalle espacial (4 kHz – 16 kHz)';

  @override
  String get eqIrCustomLoaded => 'Personalizado (cargado)';

  @override
  String get eqIrLoadWav => 'Cargar IR WAV (≤25MB)...';

  @override
  String get eqAuditionFiveSeconds => 'Probar (5 s)';

  @override
  String get eqAuditioningCrossfeed =>
      'Probando preajuste de crossfeed (5 s)...';

  @override
  String get onboardingPersonalizeTitle => 'Hazlo tuyo';

  @override
  String get onboardingPersonalizeDesc =>
      'Elige un color ahora; puedes cambiarlo cuando quieras en Ajustes.';

  @override
  String get featureInfoBitPerfectTitle => 'Pass-through USB bit-perfect';

  @override
  String get featureInfoBitPerfectSubtitle =>
      'Streaming directo por hardware a DAC USB / con cable';

  @override
  String get featureInfoBitPerfectDescription =>
      'Omite AudioFlinger de Android y envía las muestras exactas del archivo (p. ej., 96 kHz / 24 bits) directamente al DAC USB mediante AudioMixerAttributes (API 34), o a través del sumidero isócrono UAC2 propio de Pulsr cuando la plataforma no expone un mezclador exclusivo. Bit-Perfect solo se reporta como verificado cuando no hay volumen por software, etapa DSP ni efecto HAL en la ruta; cualquier atenuación por software lo degrada a exclusivo pero no verificado. Android no expone salida bit-perfect exclusiva para el conector de 3,5 mm / códec interno: esa ruta usa AAudio Direct y el flujo DSP de 24/32 bits en coma flotante, y no se verifica. Bluetooth NUNCA es bit-perfect (transcodificación SBC/AAC/LDAC).';

  @override
  String get featureInfoBypassDspTitle => 'Omitir DSP en modo bit-perfect';

  @override
  String get featureInfoBypassDspSubtitle =>
      'Flujo de bits puro y sin color al DAC';

  @override
  String get featureInfoBypassDspDescription =>
      'Cuando está activado, entrar en Bit-Perfect desactiva inmediatamente EQ, Virtualizer, Dynamics, Crossfeed, Limiter, Reverb, Balance estéreo y Remuestreador sinc (máscara nativa = 0). El volumen por software sigue en el reproductor salvo que el volumen por hardware del DAC controle la atenuación; cualquier atenuación digital deja la salida en exclusiva pero no verificada. Desactívalo si quieres EQ + bit-perfect (no es bit-perfect auténtico, pero algunos DAC lo toleran).';

  @override
  String get featureInfoFollowTrackSampleRateTitle =>
      'Seguir la frecuencia de muestreo de la pista';

  @override
  String get featureInfoFollowTrackSampleRateSubtitle =>
      'Reconfigura la salida a la tasa nativa de cada pista';

  @override
  String get featureInfoFollowTrackSampleRateDescription =>
      'En cada cambio de pista, solicita la frecuencia de muestreo propia de la pista al dispositivo de salida para que no se necesite remuestreo por software. Se deduplica para que las pistas que comparten tasa no disparen reconfiguraciones nativas redundantes. Se omite en Bluetooth, donde el enlace AVRCP/códec controla la tasa. El dispositivo aún puede limitar la tasa; el formato negociado se muestra en Diagnóstico de ruta de salida.';

  @override
  String get featureInfoStrictBitPerfectTitle =>
      'Bit-perfect estricto (sin remuestreo)';

  @override
  String get featureInfoStrictBitPerfectSubtitle =>
      'Bits de origen exactos, sin remuestreador — etapas DSP apagadas';

  @override
  String get featureInfoStrictBitPerfectDescription =>
      'Fuerza la salida bit-perfect y la omisión del DSP, y luego sigue la frecuencia de muestreo nativa de cada pista para que el DAC reciba las muestras exactas de origen sin remuestreo. Como es estricto, EQ, ReplayGain, Virtualizer/Dynamics y Crossfade no pueden ejecutarse: alterarían el flujo de bits. Requiere una ruta que informe soporte bit-perfect exclusivo (DAC USB en Android 14+); de lo contrario, el interruptor se desactiva con el motivo de la plataforma.';

  @override
  String get featureInfoEqualizerTitle => 'EQ paramétrico de 10 / 32 bandas';

  @override
  String get featureInfoEqualizerSubtitle =>
      '±15 dB por banda, Q=1,414, plano por defecto';

  @override
  String get featureInfoEqualizerDescription =>
      'Cascada biquad nativa en C++ (32 bandas máx., 8 canales). Usa un único salto JNI en bloque (≈1 ms) con omisión de coste cero cuando está desactivado. Interpola perfiles AutoEQ en frecuencia logarítmica. No puede estar activo con la omisión bit-perfect (volvería a muestrear y alteraría los bits).';

  @override
  String get featureInfoBassBoostTitle => 'Realzador de graves';

  @override
  String get featureInfoBassBoostSubtitle =>
      'Ganancia de graves tipo shelf (parte del motor EQ)';

  @override
  String get featureInfoBassBoostDescription =>
      'Añade un realce low-shelf por debajo de ~150 Hz a través de la cadena biquad nativa del EQ. Comparte la misma etapa de procesamiento que el EQ gráfico, por lo que se desactiva mientras la omisión bit-perfect está activa. Mantenlo moderado para no enmascarar el detalle.';

  @override
  String get featureInfoCrossfeedTitle => 'Crossfeed para auriculares';

  @override
  String get featureInfoCrossfeedSubtitle =>
      'Retardo de 200–700 µs, sangrado de –15 a –6 dB';

  @override
  String get featureInfoCrossfeedDescription =>
      'Mezcla Chu Moy / Linkwitz que hace que los auriculares suenen como altavoces (reduce la dura separación L/R). Añade ~0,05 ms de latencia. Desactivado durante bit-perfect.';

  @override
  String get featureInfoLimiterTitle => 'Limitador brickwall con lookahead';

  @override
  String get featureInfoLimiterSubtitle => 'True-peak, lookahead de 0,5–20 ms';

  @override
  String get featureInfoLimiterDescription =>
      'Limitador true-peak adaptativo con sobremuestreo 4×. Protege contra el clipping cuando el EQ realza. Añade ~5 ms de latencia. Etapa final antes del DAC. Desactivado durante bit-perfect.';

  @override
  String get featureInfoReverbTitle => 'Reverb por convolución';

  @override
  String get featureInfoReverbSubtitle =>
      '8 salas (RT60 0,35–5 s), diafonía entre canales o IR personalizada';

  @override
  String get featureInfoReverbDescription =>
      'Convolución particionada (bloques de 512 muestras) contra una respuesta de impulso de sala sintetizada o una respuesta de impulso personalizada que cargues. Incluye diafonía entre canales ajustable para una auténtica espacialización binaural IRS. Cero asignaciones de heap en el bucle de audio. Necesita la ruta DSP nativa; desactivado durante bit-perfect.';

  @override
  String get featureInfoPannerTitle => 'Balance estéreo y mezcla mono';

  @override
  String get featureInfoPannerSubtitle =>
      '–1.0 izquierda … +1.0 derecha, colapso a mono';

  @override
  String get featureInfoPannerDescription =>
      'Panorámica de potencia constante + downmix mono (L+R / 2). Útil para percibir asimetrías. Colapsa el escenario sonoro con mono activado. Desactivado durante bit-perfect.';

  @override
  String get featureInfoResamplerTitle => 'Remuestreador sinc polifásico';

  @override
  String get featureInfoResamplerSubtitle =>
      '32 fases × 32 taps (motor polifásico)';

  @override
  String get featureInfoResamplerDescription =>
      'Motor de interpolación sinc polifásica. La ruta de reproducción en flujo mantiene el recuento de fotogramas de origen, por lo que la conversión de tasa pista→dispositivo la realiza la salida de la plataforma (AudioTrack); el motor polifásico se aplica internamente en la ruta húmeda del reverb por convolución por encima de 48 kHz. Desactivado durante bit-perfect (flujo directo 1:1).';

  @override
  String get featureInfoVirtualizerTitle =>
      'Ampliación del escenario sonoro (Virtualizer)';

  @override
  String get featureInfoVirtualizerSubtitle =>
      'Expansión estéreo con el Virtualizer de Android';

  @override
  String get featureInfoVirtualizerDescription =>
      'Amplía el campo estéreo mediante AudioEffect Virtualizer (0–1000 mB). En dispositivos con Spatializer de hardware, Spatializer tiene prioridad y se omite Virtualizer. Desactivado durante bit-perfect.';

  @override
  String get featureInfoSpatializerTitle => 'Spatializer de hardware';

  @override
  String get featureInfoSpatializerSubtitle =>
      'API Spatializer de Android + seguimiento de cabeza';

  @override
  String get featureInfoSpatializerDescription =>
      'Usa AudioManager.spatializer cuando está disponible (Android 12L+). Ofrece audio espacial real si el dispositivo lo admite; de lo contrario, emula mediante Virtualizer. Se gestiona de forma mutua con Virtualizer.';

  @override
  String get featureInfoDynamicsTitle => 'Dynamics de estudio y MBC';

  @override
  String get featureInfoDynamicsSubtitle =>
      'MBC de 3 bandas + preajustes de limitador';

  @override
  String get featureInfoDynamicsDescription =>
      'Compresor multibanda DynamicsProcessing (Studio Punch / Warm Analog / Vocal Focus / Night Leveller / Bass Tightener). Controla transitorios y sonoridad. Desactivado durante bit-perfect.';

  @override
  String get featureInfoRoomCorrectionTitle =>
      'Asistente de corrección de sala';

  @override
  String get featureInfoRoomCorrectionSubtitle =>
      'Medición por barrido de seno escalonado + ajuste EQ';

  @override
  String get featureInfoRoomCorrectionDescription =>
      'Reproduce un breve barrido de tonos por tus altavoces, lo graba con el micrófono y ajusta un preajuste de EQ de corrección de sala que aplana la respuesta medida (limitado al rango EQ de +/-15 dB con suavizado de bandas adyacentes). Se aplica a través del pipeline normal del EQ, por lo que participa en la omisión bit-perfect como cualquier preajuste de EQ. No sustituye al tratamiento acústico.';

  @override
  String get featureInfoDsdNativeTitle =>
      'DSD (decodificación PCM / salida DoP)';

  @override
  String get featureInfoDsdNativeSubtitle =>
      'PCM por defecto — DoP solo con un DAC USB compatible';

  @override
  String get featureInfoDsdNativeDescription =>
      'Los archivos DSD (DSF/DFF) se decodifican a PCM mediante el decodificador DSD nativo por defecto y siguen el pipeline DSP normal. Cuando el usuario selecciona salida DoP y hay conectado un DAC USB que puede transportarlo, el flujo de bits DSD sin procesar se encapsula como DSD over PCM (marcadores alternos 0x05/0xFA) a tasa DSD / 16 (DSD64 → 176,4 kHz, DSD128 → 352,8 kHz, DSD256 → 705,6 kHz) para que el DAC reproduzca DSD nativo, en contenedores de 24 bits o de 32 bits con relleno de ceros (seleccionables para DAC que requieren tramas USB de 32 bits). DoP nunca se habilita automáticamente y permanece no disponible cuando no se detecta un DAC USB compatible. El streaming DSD nativo directo que omite DoP no está implementado en esta compilación, por lo que la capacidad DSD nativa nunca se declara más allá del DAC USB detectado.';

  @override
  String get featureInfoMqaTitle => 'MQA (Master Quality Authenticated)';

  @override
  String get featureInfoMqaSubtitle =>
      'Detectado — solo desempaquetado core, sin renderizado autenticado';

  @override
  String get featureInfoMqaDescription =>
      'Los archivos codificados en MQA se detectan por su firma y se etiquetan como \"MQA\" en la hoja de calidad. El desempaquetado core lo gestiona el decodificador integrado; el renderizado MQA autenticado/nativo completo no está disponible en esta compilación, por lo que el estado MQA nunca se informa silenciosamente como lossless simple y la salida MQA autenticada nunca se declara.';

  @override
  String get featureInfoGaplessTitle => 'Reproducción sin cortes';

  @override
  String get featureInfoGaplessSubtitle =>
      'ConcatenatingAudioSource, sin pausa';

  @override
  String get featureInfoGaplessDescription =>
      'Une pistas consecutivas con precisión de muestra y sin silencio. Ideal para álbumes en directo. Mutuamente excluyente con Crossfade: activar uno fuerza a desactivar el otro.';

  @override
  String get featureInfoCrossfadeTitle => 'Fundido cruzado';

  @override
  String get featureInfoCrossfadeSubtitle =>
      'Fundido solapado de dos reproductores de 0–12 s';

  @override
  String get featureInfoCrossfadeDescription =>
      'Atenúa la pista actual mientras aparece la siguiente con doble ExoPlayer. Requiere desactivar Gapless (no se puede ser gapless y estar haciendo crossfade a la vez).';

  @override
  String get featureInfoReplayGainTitle => 'Normalización ReplayGain';

  @override
  String get featureInfoReplayGainSubtitle =>
      'Etiquetas de ganancia por pista / álbum en pre-ganancia nativa';

  @override
  String get featureInfoReplayGainDescription =>
      'Pre-ganancia nativa bit-transparente impulsada por etiquetas Track/Album Gain (suavizado de 20 ms, margen entre muestras de 0,5 dB, seguro contra clipping). El mezclador de Dart solo transporta entonces el volumen del usuario, de modo que la ganancia nunca se aplica dos veces; DoP y los sistemas que no son Android recurren a las matemáticas de Dart. Entra en conflicto con la omisión bit-perfect (cualquier ganancia alteraría los bits). Ponlo en Off para un exclusivo auténtico.';

  @override
  String get featureInfoOemTitle => 'Aviso de audio OEM';

  @override
  String get featureInfoOemSubtitle =>
      'Doble procesamiento de Dolby / Dirac / SoundAlive';

  @override
  String get featureInfoOemDescription =>
      'Los efectos a nivel de sistema (Dolby Atmos, Xiaomi Sound, Dirac) se ejecutan fuera de la app. Ejecutar el DSP de Pulsr encima provoca doble EQ y clipping. Usa Preferencia de DSP = Nativo o desactiva los efectos del sistema para obtener el sonido más limpio.';

  @override
  String get featureInfoVolumeBoostTitle => 'Refuerzo de volumen';

  @override
  String get featureInfoVolumeBoostSubtitle => 'LoudnessEnhancer +10 dB';

  @override
  String get featureInfoVolumeBoostDescription =>
      'Ganancia del LoudnessEnhancer de hardware (0–1000 mB). Limitado a +6 dB combinado con el preamplificador de auriculares para evitar clipping. Desactivado durante la omisión bit-perfect (solo volumen del DAC de hardware).';

  @override
  String get featureInfoSaturationTitle => 'Saturación armónica / excitador';

  @override
  String get featureInfoSaturationSubtitle =>
      'Cinta, válvula de vacío (2.º armónico) o Clase A analógica con sobremuestreo sinc 4×';

  @override
  String get featureInfoSaturationDescription =>
      'Genera una cálida riqueza analógica y densidad armónica. Ofrece 3 perfiles de color seleccionables: Cinta (saturación suave de orden impar), Válvula de vacío (triodo 6J1 asimétrico con cálidos armónicos pares de 2.º orden) y Clase A analógica (respuesta completa de transformador vintage). Incluye antialiasing sinc polifásico 4× y bloqueo de DC. Desactivado durante bit-perfect.';

  @override
  String get featureInfoStereoWidthTitle =>
      'Imagen estéreo de 3 bandas y mono de graves';

  @override
  String get featureInfoStereoWidthSubtitle =>
      'Anchura multibanda + protección de fase mono de subgraves';

  @override
  String get featureInfoStereoWidthDescription =>
      'Imagen estéreo multibanda Mid/Side que utiliza crossovers Linkwitz-Riley de fase lineal. Incluye controles de anchura dedicados para graves (<160 Hz), medios (160 Hz–2,5 kHz) y agudos (>2,5 kHz). El aislamiento mono de subgraves elimina la cancelación de fase estéreo de los graves y el filtrado en peine. Desactivado durante bit-perfect.';

  @override
  String get featureInfoLoudnessContourTitle =>
      'Contorno de sonoridad (Fletcher–Munson)';

  @override
  String get featureInfoLoudnessContourSubtitle =>
      'Compensación de graves y agudos ligada al volumen';

  @override
  String get featureInfoLoudnessContourDescription =>
      'Aproximación de igual sonoridad: a medida que baja el volumen de reproducción, se aplica un realce suave low-shelf (~100 Hz) y otro menor high-shelf (~8 kHz), que desaparece a volumen máximo. Opera en el dominio de ganancia pero es complementario a ReplayGain: ReplayGain nivela las pistas a un objetivo común, mientras que este contorno adapta el tono al nivel de escucha; ambos pueden estar activados a la vez. Desactivado durante bit-perfect.';

  @override
  String get featureInfoSubCrossoverTitle =>
      'Crossover de subwoofer (redirección de graves)';

  @override
  String get featureInfoSubCrossoverSubtitle =>
      'Linkwitz-Riley de 60–150 Hz, mono de graves + limitación anti-pop';

  @override
  String get featureInfoSubCrossoverDescription =>
      'Redirección de graves para equipos estéreo: una suma mono pasabajos Linkwitz-Riley de cuarto orden se mezcla en ambos canales. Incluye resta de canal lateral para el mono de graves, que mantiene los subgraves contundentes y centrados en mono, además de limitación suave tanh anti-pop para eliminar clics. Desactivado durante bit-perfect.';

  @override
  String get featureInfoDynamicEqTitle => 'EQ dinámico (corte y realce)';

  @override
  String get featureInfoDynamicEqSubtitle =>
      'Filtros dinámicos multimodo (Peaking, Low-Shelf, High-Shelf)';

  @override
  String get featureInfoDynamicEqDescription =>
      'Ecualización dinámica por banda que admite modos de corte (domado de resonancias) y realce (expansión de transitorios). Seleccionable entre respuestas dinámicas Peaking biquad, Low-Shelf y High-Shelf con detección suave de rodilla. Desactivado durante bit-perfect.';

  @override
  String get featureInfoMultibandCompressorTitle =>
      'Compresor multibanda nativo de 4 bandas';

  @override
  String get featureInfoMultibandCompressorSubtitle =>
      'Crossovers Linkwitz-Riley de 4.º orden alineados en fase, C++ de latencia cero';

  @override
  String get featureInfoMultibandCompressorDescription =>
      'Compresor de masterización de estudio de 4 bandas integrado directamente en el motor DSP nativo en C++. Usa crossovers Linkwitz-Riley de 4.º orden (LR4) para una suma de magnitud exactamente plana con distorsión de fase cero. Incluye umbral, relación, ataque, liberación, rodilla suave y ganancia de compensación independientes por banda. Sustituye las frágiles rutas del compresor HAL. Desactivado durante bit-perfect.';

  @override
  String get featureInfoDynamicBassTitle => 'Bajos dinámicos (Dynamic System)';

  @override
  String get featureInfoDynamicBassSubtitle =>
      'Pegada de subgraves adaptativa a la envolvente y virtualización para auriculares';

  @override
  String get featureInfoDynamicBassDescription =>
      'Inspirado en el famoso Dynamic System de ViPER4Android. Restaura el peso físico y la pegada táctil en auriculares al expandir dinámicamente los pasajes de graves suaves y saturar suavemente los picos fuertes. Incluye extracción Mid-Side de subgraves, síntesis armónica psicoacústica y 9 preajustes clásicos de calibración de dispositivos de auriculares. Desactivado durante bit-perfect.';

  @override
  String get featureInfoViperDdcTitle =>
      'ViPER-DDC (corrección dinámica digital)';

  @override
  String get featureInfoViperDdcSubtitle =>
      'Timbre y linealización de frecuencia de auriculares por hardware';

  @override
  String get featureInfoViperDdcDescription =>
      'Carga perfiles de corrección auténticos ViPER-DDC (.vdc). Implementa filtrado estéreo Direct Form II de secciones de segundo orden (SOS) de alto orden con adaptación de frecuencia de muestreo en tiempo real (44,1 kHz / 48 kHz). Neutraliza con precisión las resonancias específicas de cada auricular. Desactivado durante bit-perfect.';

  @override
  String get featureInfoArbitraryEqTitle =>
      'EQ de respuesta arbitraria (GraphicEq)';

  @override
  String get featureInfoArbitraryEqSubtitle =>
      'Analizador de curvas GraphicEq de EqualizerAPO y filtro FIR de 512 taps';

  @override
  String get featureInfoArbitraryEqDescription =>
      'Analiza las especificaciones de curva estándar de EqualizerAPO \"GraphicEq: <freq> <gain>; ...\". Calcula la respuesta en frecuencia interpolada en frecuencia logarítmica y sintetiza una respuesta de impulso FIR enventanada de 512 taps para una coincidencia acústica exacta. De fase mínima por defecto (cero retardo adicional); activa FIR de fase lineal para un retardo de grupo constante y una fase exacta a costa de pre-ringing. Desactivado durante bit-perfect.';

  @override
  String get featureInfoLiveProgTitle =>
      'DSP programable en vivo (scripts EEL)';

  @override
  String get featureInfoLiveProgSubtitle =>
      'Máquina virtual de bytecode DSP de audio personalizada en tiempo real';

  @override
  String get featureInfoLiveProgDescription =>
      'Escribe algoritmos DSP de audio personalizados con sintaxis de script Jesusonic / EEL directamente en tu teléfono. El código se compila directamente a bytecode seguro y de latencia cero ejecutado muestra a muestra dentro del hilo de audio nativo de alta prioridad. Admite @init, @sample, sliders 1..8 y completas funciones matemáticas trascendentales. Desactivado durante bit-perfect.';

  @override
  String get conflictWithAllDspBypassDsp =>
      'Todo el DSP cuando “Omitir DSP” está activado';

  @override
  String get conflictWithBitPerfect => 'Omisión bit-perfect';

  @override
  String get conflictWithEqReplayGainEffectsCrossfade =>
      'EQ / ReplayGain / Efectos / Crossfade';

  @override
  String get conflictWithCrossfade => 'Fundido cruzado (>0 s)';

  @override
  String get conflictWithGapless => 'Sin cortes';

  @override
  String get conflictWithResampler => 'Omisión bit-perfect / Directo';

  @override
  String get conflictWithVirtualizer =>
      'Omisión bit-perfect, Spatializer de hardware';

  @override
  String get conflictAaudioDirect =>
      'Desactivado: AAudio Direct está activado — omite la cadena DSP de ExoPlayer (EQ, velocidad/tono, salto de silencio, crossfade). Desactívalo para reactivar el DSP.';

  @override
  String get conflictDsdDop =>
      'Desactivado: se está reproduciendo DSD over PCM (DoP) — cualquier DSP o ganancia corrompería el portador DoP. Cambia la salida DSD a PCM para reactivar el DSP.';

  @override
  String get conflictDspBitPerfectBypass =>
      'Desactivado: la omisión bit-perfect está activada — este DSP alteraría el flujo de bits exclusivo. Desactiva Bit-Perfect o \"Omitir DSP\" para habilitarlo.';

  @override
  String get conflictBtBitPerfectUnsupported =>
      'No se puede activar: Bluetooth transcodifica (SBC/AAC/LDAC/LC3) — bit-perfect solo en un DAC USB.';

  @override
  String get conflictRequiresAndroid14 =>
      'Requiere Android 14+ para salida bit-perfect por USB.';

  @override
  String get conflictExclusiveRequiresUsbDac =>
      'No se puede activar: Android solo expone salida exclusiva para DAC USB. La alta resolución por cable sigue reproduciéndose en directo cuando el dispositivo lo admite.';

  @override
  String get conflictNoMixerAttributes =>
      'Este DAC USB no anuncia una configuración de mezclador exclusiva.';

  @override
  String get conflictUsbNotSupported =>
      'Android no admite salida bit-perfect exclusiva para este USB DAC.';

  @override
  String get conflictTargetFormatUnavailable =>
      'Este USB DAC no ofrece la frecuencia de muestreo / profundidad de bits seleccionada en modo exclusivo.';

  @override
  String get conflictSetMixerAttributesFailed =>
      'Android rechazó el modo exclusivo para este USB DAC (otra aplicación puede estar usándolo).';

  @override
  String get conflictExclusiveApiUnavailable =>
      'La API de salida exclusiva no está disponible en este dispositivo.';

  @override
  String get strictBitPerfectUnsupportedDevice =>
      'El dispositivo de salida actual no admite Bit-Perfect estricto.';

  @override
  String get directUsbStreamStopFailed =>
      'No se pudo detener la transmisión USB anterior.';

  @override
  String get directUsbStreamStopFailedRetry =>
      'No se pudo detener la transmisión USB anterior. Vuelve a intentar desactivar Bit-Perfect.';

  @override
  String get dspBypassUpdateFailed =>
      'Error al actualizar la omisión nativa de DSP.';

  @override
  String get directUsbSinkSwitchOwnershipFailed =>
      'No se pudo detener la transmisión USB directa; la salida no se cambió y Bit-Perfect aún posee la salida del DAC anterior.';

  @override
  String get outputCannotApplySampleRate =>
      'Esta salida no puede aplicar la frecuencia de muestreo solicitada.';

  @override
  String get outputCannotApplyBitDepth =>
      'Esta salida no puede aplicar la profundidad de bits solicitada.';

  @override
  String get cannotOpenBluetoothCodecSettings =>
      'No se pudo abrir la configuración del códec Bluetooth.';

  @override
  String directUsbSuspendedArmed(String message) {
    return '$message Bit-Perfect permanece preparado y se reanudará en una pista compatible.';
  }

  @override
  String directUsbStopFailedStillOwns(String message) {
    return '$message No se pudo detener la transmisión USB directa; todavía posee la salida. Vuelve a intentarlo o desactiva Bit-Perfect.';
  }

  @override
  String get dspBypassOrCrossfadeDisableFailed =>
      'Error al habilitar la omisión nativa de DSP o desactivar el crossfade.';

  @override
  String conflictGaplessNeedsZeroCrossfade(String crossfadeSeconds) {
    return 'Desactivado: el Crossfade es de $crossfadeSeconds s — sin cortes requiere 0 s. Pon el Crossfade en 0 para activar la reproducción sin cortes.';
  }

  @override
  String get conflictCrossfadeNeedsGaplessOff =>
      'Desactivado: Sin cortes está activado — el crossfade necesita que esté desactivado. Desactiva Sin cortes para habilitar el crossfade.';

  @override
  String get conflictStrictBitPerfectActive =>
      'Bit-perfect estricto está activado: EQ, ReplayGain, Virtualizer/Dynamics y Crossfade están silenciados para que las muestras exactas de origen lleguen al DAC. Desactiva Bit-perfect estricto para reactivarlos.';

  @override
  String get conflictCrossfadeBitPerfectBypass =>
      'Desactivado: la omisión bit-perfect está activada — el crossfade solapa dos pistas y alteraría el flujo de bits. Desactiva Bit-Perfect (o su omisión de DSP) para usar el crossfade.';

  @override
  String get conflictSpeedBitPerfectBypass =>
      'Desactivado: la omisión bit-perfect está activada — cambiar la velocidad o el tono remuestrea el audio y alteraría el flujo de bits exclusivo. Vuelve a 1.0× o desactiva Bit-Perfect.';

  @override
  String get conflictSilenceSkipBitPerfectBypass =>
      'Desactivado: la omisión bit-perfect está activada — el salto de silencio edita el flujo de muestras. Desactiva Bit-Perfect (o su omisión de DSP) para usarlo.';

  @override
  String get conflictNoDeviceDetected =>
      'No se puede activar: aún no se ha detectado ningún dispositivo de salida. Conecta un DAC USB e inténtalo de nuevo.';

  @override
  String get conflictNoExclusiveMixer =>
      'No se puede activar: esta ruta de salida no expone atributos de mezclador bit-perfect exclusivos.';

  @override
  String get conflictAaudioDirectCrossfade =>
      'Desactivado: AAudio Direct está activado — el crossfade se aplica en la cadena DSP de ExoPlayer que omite. Desactiva AAudio Direct para usar el crossfade.';

  @override
  String get conflictOemDoubleProcessing =>
      'Advertencia: Dolby/Dirac del sistema está activo — ejecutar el DSP de Pulsr encima provoca doble procesamiento. Prefiere Preferencia de DSP = Nativo y desactiva los efectos del sistema.';

  @override
  String conflictVolumeBoostClipping(
      String preampDb, String boostDb, String totalDb) {
    return 'Riesgo de clipping: preamplificador del EQ ($preampDb dB) + refuerzo (+$boostDb dB) = +$totalDb dB, por encima de 0 dBFS (escala completa).';
  }

  @override
  String get conflictHighBoostDistortion =>
      'Un refuerzo alto puede causar distorsión o fatiga auditiva.';

  @override
  String get swipeToPlayNextFavoriteHint =>
      'Desliza para reproducir a continuación o marcar como favorito';

  @override
  String removeSelectedDownloadsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Quitar $count descargas seleccionadas?',
      one: '¿Quitar 1 descarga seleccionada?',
    );
    return '$_temp0';
  }

  @override
  String get equalizerResponseCurve => 'Curva de respuesta del ecualizador';

  @override
  String get maxVolume => 'Volumen máximo';

  @override
  String get pageLoadingProgress => 'Progreso de carga de la página';

  @override
  String get albumArtworkLabel => 'Carátula del álbum';

  @override
  String failedToApplyLabel(String label) {
    return 'No se pudo aplicar $label';
  }

  @override
  String get bitPerfectConflictTitle =>
      '¿Desactivar estas funciones para usar Bit-Perfect?';

  @override
  String get bitPerfectConflictBody =>
      'Bit-Perfect envía el audio original sin alteraciones a tu DAC USB. Estas funciones cambian el sonido y no son compatibles:';

  @override
  String get bitPerfectDisableAndEnable => 'Desactivar y activar';

  @override
  String get lyricsShiftEarlier => 'Adelantar';

  @override
  String get lyricsShiftLater => 'Atrasar';

  @override
  String get settingsSetUpSound => 'Configurar sonido';

  @override
  String get settingsSetUpSoundDesc =>
      'Asistente de configuración de sonido en 3 pasos';

  @override
  String get settingsAdvancedAudioTitle => 'Avanzado';

  @override
  String get settingsAdvancedAudioDesc =>
      'Búfer de bajo nivel, ruta float y negociación';

  @override
  String get settingsAccessibilityAndComfort => 'Accesibilidad y confort';

  @override
  String get settingsAccessibilityAndComfortSubtitle =>
      'Contraste, movimiento, confort visual y efectos de sonido';

  @override
  String get settingsWizardTitle => 'Asistente de sonido';

  @override
  String get settingsWizardStep1Title => 'Tipo de salida';

  @override
  String get settingsWizardStep1Subtitle =>
      'Selecciona tu dispositivo de escucha principal';

  @override
  String get settingsWizardStep2Title => 'Prioridad de audio';

  @override
  String get settingsWizardStep2Subtitle =>
      'Elige la prioridad de procesamiento de audio';

  @override
  String get settingsWizardStep3Title => 'Transiciones';

  @override
  String get settingsWizardStep3Subtitle =>
      'Elige reproducción continua o fundido';

  @override
  String get settingsWizardFidelity => 'Máxima fidelidad';

  @override
  String get settingsWizardFidelityDesc =>
      'Transmisión directa bit-perfect sin procesamiento DSP';

  @override
  String get settingsWizardBalanced => 'Equilibrado';

  @override
  String get settingsWizardBalancedDesc =>
      'Reproducción suave, normalización y ecualización';

  @override
  String get settingsWizardDataSaver => 'Ahorro de datos';

  @override
  String get settingsWizardDataSaverDesc =>
      'Menor tasa de bits y búfer eficiente';

  @override
  String get settingsWizardApply => 'Aplicar configuración';

  @override
  String get dockStyleDefaultBestFor =>
      'Ideal para navegación equilibrada con una mano y controles completos';

  @override
  String get dockStyleSystemBestFor =>
      'Ideal para pantallas compactas y máxima visibilidad de contenido';

  @override
  String get dockStyleMiniTopBestFor =>
      'Ideal para escucha activa y acceso rápido a la reproducción';

  @override
  String get dockStyleNavTopBestFor =>
      'Ideal para exploración profunda de la biblioteca y listas';

  @override
  String get dockStylePreviewBadge => 'Vista previa en vivo';

  @override
  String get dockStyleNowPlaying => 'Reproduciendo';

  @override
  String get shortcutHelpTitle => 'Atajos de teclado';

  @override
  String get shortcutHelpSubtitle =>
      'Teclas de navegación rápida para escritorio y tableta';

  @override
  String get shortcutPlayPause => 'Reproducir / Pausar';

  @override
  String get shortcutPlayPauseDesc => 'Alternar estado de reproducción';

  @override
  String get shortcutSeekForward => 'Avance rápido';

  @override
  String get shortcutSeekForwardDesc => 'Avanzar 10 segundos';

  @override
  String get shortcutSeekBackward => 'Rebobinar';

  @override
  String get shortcutSeekBackwardDesc => 'Retroceder 10 segundos';

  @override
  String get shortcutVolumeUp => 'Subir volumen';

  @override
  String get shortcutVolumeUpDesc => 'Aumentar volumen un 5%';

  @override
  String get shortcutVolumeDown => 'Bajar volumen';

  @override
  String get shortcutVolumeDownDesc => 'Reducir volumen un 5%';

  @override
  String get shortcutNext => 'Siguiente pista';

  @override
  String get shortcutNextDesc => 'Pasar a la siguiente canción en la cola';

  @override
  String get shortcutPrevious => 'Pista anterior';

  @override
  String get shortcutPreviousDesc => 'Reiniciar canción o volver a la anterior';

  @override
  String get shortcutMute => 'Silenciar';

  @override
  String get shortcutMuteDesc => 'Silenciar o restaurar el nivel de audio';

  @override
  String get shortcutLyrics => 'Alternar letras';

  @override
  String get shortcutLyricsDesc => 'Mostrar u ocultar letras sincronizadas';

  @override
  String get shortcutQueue => 'Alternar cola';

  @override
  String get shortcutQueueDesc => 'Abrir o cerrar el panel de la cola';

  @override
  String get shortcutFavorite => 'Alternar favorito';

  @override
  String get shortcutFavoriteDesc =>
      'Añadir o quitar la pista actual de favoritos';

  @override
  String get shortcutHelp => 'Guía de atajos';

  @override
  String get shortcutHelpDesc =>
      'Mostrar panel con todos los atajos de teclado';

  @override
  String get browseOverflowLabel => 'Explorar';

  @override
  String get batchActionsSheetTitle => 'Acciones en lote';

  @override
  String batchActionsSelected(int count) {
    return '$count seleccionados · Acciones';
  }

  @override
  String get browseAllGenresFallback => 'Todos los géneros';

  @override
  String get statsTimeRange7Days => '7 días';

  @override
  String get statsTimeRange30Days => '30 días';

  @override
  String get statsTimeRangeAllTime => 'Todo el tiempo';

  @override
  String get unifiedFavoritesHeader => 'Colección de favoritos';

  @override
  String get unifiedFavoritesHeaderSubtitle =>
      'Todas tus pistas favoritas y destacadas en un solo lugar';

  @override
  String get unifiedFavoritesViewAll => 'Abrir favoritos completos';

  @override
  String get folderPersistentExcludedBadge => 'Excluido del escaneo';

  @override
  String get audioQualityCapabilityProbe =>
      'Solo sondeo de capacidades; no se mide el formato de salida del hardware.';

  @override
  String get audioQualityOutputSwitchUnavailable =>
      'El cambio de salida no está disponible para este motor de reproducción.';

  @override
  String get audioQualityFormatFollowsEngine =>
      'El formato sigue al motor de reproducción. La conversión manual no está disponible.';

  @override
  String get upNext => 'A CONTINUACIÓN';

  @override
  String get proBadge => 'PRO';

  @override
  String get nowPlayingPreview => '▶ Reproduciendo ahora';

  @override
  String get compactView => 'Vista compacta';

  @override
  String get bootConfigurationError =>
      'Pulsr no puede iniciarse con esta configuración';

  @override
  String get bootStartupFailed => 'Pulsr no pudo terminar de iniciarse';

  @override
  String get bootStartupFailedMessage =>
      'Los componentes de reproducción no estuvieron listos a tiempo. Reintentar suele solucionar un inicio en frío lento.';

  @override
  String get dspResyncAction => 'Resincronizar DSP';

  @override
  String get dspResyncing => 'Resincronizando DSP...';

  @override
  String get dspResyncSuccess => 'DSP y efectos resincronizados con éxito';

  @override
  String dspResyncFailure(String error) {
    return 'Error al resincronizar DSP: $error';
  }

  @override
  String get dspReliabilityTitle => 'TELEMETRÍA DE FIABILIDAD';

  @override
  String get dspNativeSetterRejections => 'Rechazos de configuración nativa';

  @override
  String get dspBridgeTimeouts => 'Tiempos de espera del puente';

  @override
  String get dspRouteResyncFailures => 'Fallos de resincronización de ruta';

  @override
  String get dspSessionReattachFailures => 'Fallos de reconexión de sesión';

  @override
  String get dspAutoDegradeEvents => 'Auto-degradaciones (Act/Rec)';

  @override
  String get dspResetCounters => 'Restablecer contadores';

  @override
  String get dspLatestError => 'Último error redactado del puente';

  @override
  String get quranNoMetadataTitle => 'Sin metadatos del Corán';

  @override
  String get quranNoMetadataDesc =>
      'Esta pista no tiene metadatos verificados del Corán (Sura/Aya). El seguimiento de versos está aislado de la música ordinaria.';

  @override
  String quranBookmarkSaved(String surah, int ayah) {
    return 'Marcador del Corán guardado: $surah Aya $ayah';
  }

  @override
  String quranResumePrompt(String surah, int ayah, String time) {
    return 'Reanudar $surah • Aya $ayah ($time)';
  }

  @override
  String get quranSaveBookmark => 'Guardar marcador del Corán';

  @override
  String get quranClearBookmark => 'Borrar marcador del Corán';

  @override
  String get quranRepeatAyah => 'Repetir Aya';

  @override
  String get quranRepeatRange => 'Repetir rango';

  @override
  String get quranRepeatOff => 'Repetir: Apagado';

  @override
  String get ambientSounds => 'Sonidos Ambientales';

  @override
  String get ambientSoundsDesc => 'Sonido de fondo relajante mientras escuchas';

  @override
  String get ambientSoundVolume => 'Volumen';

  @override
  String get ambientSoundError =>
      'No se pudo cargar el sonido ambiente. Verifica tu conexión.';

  @override
  String batchCappedTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pistas omitidas (límite del lote)',
      one: '1 pista omitida (límite del lote)',
    );
    return '$_temp0';
  }

  @override
  String batchFailedTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pistas fallaron',
      one: '1 pista falló',
    );
    return '$_temp0';
  }

  @override
  String batchFailedTracksWithError(int count, String error) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pistas fallaron ($error)',
      one: '1 pista falló ($error)',
    );
    return '$_temp0';
  }

  @override
  String batchSkippedLocalTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pistas locales omitidas',
      one: '1 pista local omitida',
    );
    return '$_temp0';
  }

  @override
  String queueRecentlyPlayed(Object count) {
    return 'Reproducido recientemente ($count)';
  }

  @override
  String get queueAutoplayOn => 'Reproducción automática: ACTIVADA';

  @override
  String get queueAutoplayOff => 'Reproducción automática: DESACTIVADA';

  @override
  String get queueReordered => 'Cola reordenada';

  @override
  String downloadsProgressSummary(
      Object active, Object completed, Object total) {
    return 'Descargando $active • $completed/$total completadas';
  }

  @override
  String downloadsRequeued(Object count) {
    return '$count en cola de nuevo';
  }

  @override
  String get partyListenTogether => 'Escuchar juntos';

  @override
  String get partyServerSettings => 'Ajustes del servidor';

  @override
  String get partyServerConfiguration => 'Configuración del servidor';

  @override
  String get partyServerUrl => 'URL del servidor';

  @override
  String get partyResetDefault => 'Restablecer';

  @override
  String get partySyncDescription =>
      'Sincroniza música entre varios dispositivos en tiempo real.';

  @override
  String get partyDisplayNameHint => 'Tu nombre visible (opcional)';

  @override
  String get partyCreateNew => 'Crear nueva fiesta';

  @override
  String get partyOrJoinByCode => 'O ÚNETE CON UN CÓDIGO';

  @override
  String get partyJoin => 'Unirse';

  @override
  String get partyRoomCode => 'CÓDIGO DE SALA';

  @override
  String get partyCopyInvite => 'Copiar invitación';

  @override
  String get partyShareInvite => 'Compartir invitación';

  @override
  String partySyncedRtt(Object rtt) {
    return 'Sincronizado (RTT: $rtt ms)';
  }

  @override
  String get partySynchronizingClock => 'Sincronizando reloj...';

  @override
  String get partyHost => 'ANFITRIÓN';

  @override
  String partyMembers(Object count, Object max) {
    return 'Miembros ($count/$max)';
  }

  @override
  String get partyHostMember => 'Anfitrión';

  @override
  String get partyLeave => 'Salir de la fiesta';

  @override
  String get partyUnableReconnect =>
      'No se pudo reconectar a la fiesta. Revisa tu conexión.';

  @override
  String partyShareText(Object link) {
    return 'Únete a mi fiesta de escucha de Pulsr: $link';
  }

  @override
  String partyShareSubject(Object code) {
    return 'Fiesta Pulsr $code';
  }

  @override
  String get radioDuplicateUrl => 'Ya existe una emisora con esta URL.';

  @override
  String get lyricsTrackChanged =>
      'La pista cambió. Vuelve a abrir el editor de letras para esta pista.';

  @override
  String get lyricsTranslationUnavailable =>
      'La traducción no está disponible ahora.';

  @override
  String get discardChangesTitle => '¿Descartar los cambios?';

  @override
  String get discardChangesBody => 'Se perderán los cambios sin guardar.';

  @override
  String onboardingPageIndicator(Object count, Object index) {
    return 'Página $index de $count';
  }

  @override
  String get smartFieldLabel => 'Campo';

  @override
  String get smartOperatorLabel => 'Operador';

  @override
  String abLoopPointA(Object time) {
    return 'Punto de bucle A $time';
  }

  @override
  String get abLoopSetA => 'Establecer punto de bucle A';

  @override
  String abLoopPointB(Object time) {
    return 'Punto de bucle B $time';
  }

  @override
  String get abLoopSetB => 'Establecer punto de bucle B';

  @override
  String get playerNoPlayableTracks => 'No hay pistas reproducibles en la cola';

  @override
  String get discard => 'Descartar';

  @override
  String get reorderSongs => 'Reordenar canciones';

  @override
  String get reorderFailed => 'No se pudo guardar el nuevo orden';

  @override
  String get reorderInstructions =>
      'Arrastra para reordenar. Selecciona pistas para moverlas en bloque.';

  @override
  String get moveToTop => 'Mover al inicio';

  @override
  String get moveToBottom => 'Mover al final';

  @override
  String get moveToPosition => 'Mover a posición';

  @override
  String enterPosition(int total) {
    return 'Ingresar posición (1 - $total)';
  }

  @override
  String get position => 'Posición';

  @override
  String get reorderDone => 'Listo';

  @override
  String get customOrder => 'Orden personalizado';

  @override
  String get cachedCopy => 'En caché';

  @override
  String onlineCacheProgress(int done, int total) {
    return 'Guardando biblioteca… $done/$total';
  }

  @override
  String get canvasEffects => 'Efectos Canvas';

  @override
  String get canvasEffectsSubtitle => 'Carátula animada en el reproductor';

  @override
  String get saveImage => 'Guardar imagen';

  @override
  String get discordAccountDisconnected => 'Cuenta de Discord desconectada';

  @override
  String get lyricsShareTitle => 'Compartir tarjeta de letras';

  @override
  String get lyricsShareLimitHint =>
      'Puedes seleccionar hasta 6 líneas para la tarjeta de historia.';

  @override
  String lyricsShareSelectionCount(Object count) {
    return '$count/6 líneas';
  }

  @override
  String get lyricsSharePickHint =>
      'Selecciona de 1 a 6 líneas para crear una tarjeta 9:16.';

  @override
  String get cassetteTapeType => 'TIPO II • CrO₂';

  @override
  String get cassetteEqSpec => 'EQ 70µs • HI-FI';

  @override
  String cdTrackNumber(String number) {
    return 'PISTA $number';
  }

  @override
  String get deselectAllAction => 'Deseleccionar todo';

  @override
  String clearCompletedDownloadsConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Quitar $count descargas completadas?',
      one: '¿Quitar 1 descarga completada?',
    );
    return '$_temp0';
  }

  @override
  String get ambientEffectsHeader => 'Efectos';

  @override
  String get ambientVolumesHeader => 'Volúmenes';

  @override
  String get ambientPausedWithPlayer => 'En pausa con el reproductor';

  @override
  String get ambientStatusPlaying => 'Reproduciendo';

  @override
  String get ambientStatusPaused => 'En pausa';

  @override
  String ambientActiveCount(int count) {
    return '$count activos';
  }

  @override
  String get ambientMasterVolume => 'Volumen general';

  @override
  String get ambientSleepTimer => 'Temporizador de sueño';

  @override
  String get ambientSleepTimerOff => 'Apagado';

  @override
  String ambientSleepTimerMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get ambientSaveMix => 'Guardar mezcla';

  @override
  String get ambientMixName => 'Nombre de la mezcla';

  @override
  String get ambientSavedMixes => 'Mezclas guardadas';

  @override
  String get ambientSave => 'Guardar';

  @override
  String get ambientCancel => 'Cancelar';

  @override
  String get ambientAllowDuringQuran => 'Seguir sonando en modo Corán';

  @override
  String get discordRichPresenceTitle => 'Presencia enriquecida de Discord';

  @override
  String get discordRichPresenceSubtitle =>
      'Muestra la canción que suena en tu perfil';

  @override
  String get discordRichPresenceStatus => 'Estado de la presencia enriquecida';

  @override
  String get discordStatusStreaming => 'Activa (enviando a Discord)';

  @override
  String get discordStatusInactive => 'Desactivada';

  @override
  String get discordTokenRequiredFirst =>
      'Introduce primero tu token de usuario de Discord';

  @override
  String get discordUserTokenLabel => 'Token de usuario de Discord';

  @override
  String get discordEnterTokenLabel => 'Introduce el token de Discord';

  @override
  String get discordTokenHelp =>
      'El token de usuario de tu cuenta de Discord (cabecera Authorization). Se guarda localmente en los ajustes de la aplicación.';

  @override
  String get discordTokenHint => 'Pega el token aquí…';

  @override
  String get discordUpdateToken => 'Actualizar token';

  @override
  String get discordConnectAccount => 'Conectar cuenta';

  @override
  String discordConnectedAs(String name, String username) {
    return 'Conectado como $name (@$username)';
  }

  @override
  String get discordTokenVerifyFailed =>
      'No se pudo verificar el token. Revísalo e inténtalo de nuevo.';

  @override
  String get updateAvailableTitle => 'Actualización disponible';

  @override
  String updateCurrentVersionSuffix(String version) {
    return '(Actual: $version)';
  }

  @override
  String get updateDownloading => 'Descargando actualización…';

  @override
  String get updateLater => 'Más tarde';

  @override
  String get updateInstallNow => 'Instalar ahora';

  @override
  String get updateDownloadAndInstall => 'Descargar e instalar';

  @override
  String get updateChecking => 'Comprobando actualizaciones…';

  @override
  String updateUpToDate(String version) {
    return 'Ya tienes la última versión ($version)';
  }

  @override
  String get pureIntegrityCheckFailed =>
      'La comprobación de integridad de Pulsr Pure ha fallado: esta compilación puede acceder a la red.';

  @override
  String get backgroundMediaControlsUnavailable =>
      'Los controles de medios en segundo plano no están disponibles en esta sesión. La reproducción funciona, pero los controles de la pantalla de bloqueo no pudieron iniciarse.';

  @override
  String get discordTokenEmpty => 'El token no puede estar vacío';

  @override
  String get radioCardsTitle => 'Tarjetas de radio';

  @override
  String get radioCardsRestoreHint =>
      'Puedes restaurarlas cuando quieras desde la página de Radio';

  @override
  String get hideRadioCardsFromHome => 'Ocultar tarjetas de radio de Inicio';

  @override
  String get hideRadioCardsSubtitle =>
      'Oculta el carrusel de radio de tu pantalla de inicio';

  @override
  String get radioCardsHiddenToast =>
      'Tarjetas de radio ocultas. Puedes volver a mostrarlas desde la página de Radio.';

  @override
  String get radioCardsVisibleOnHome =>
      'Las tarjetas de radio son visibles en Inicio';

  @override
  String get holyQuranRadio => 'Radio del Santo Corán';

  @override
  String get radioNowPlayingSemantics =>
      'Reproduciendo, toca dos veces para pausar';

  @override
  String get radioTapToPlaySemantics =>
      'Toca dos veces para reproducir la transmisión';

  @override
  String get radioLiveOnAirBadge => 'EN DIRECTO';

  @override
  String get radioLiveShortBadge => 'DIRECTO';

  @override
  String get radioListenNow => 'Escucha ahora';

  @override
  String get viewAllRadioStations => 'Ver todas las emisoras de radio';

  @override
  String get radioCardsHiddenFromHome =>
      'Las tarjetas de radio están ocultas de Inicio';

  @override
  String get tapToRestoreRadioCards =>
      'Toca para restaurar el carrusel de radio en Inicio';

  @override
  String get radioCardsRestoredToast =>
      'Tarjetas de radio restauradas en la pantalla de Inicio';

  @override
  String get pinRadioCardToFirst => 'Fijar al inicio';

  @override
  String get pinRadioCardToFirstSubtitle =>
      'Mantener esta emisora al principio del carrusel';

  @override
  String get unpinRadioCard => 'Desfijar';

  @override
  String get unpinRadioCardSubtitle =>
      'Devolver esta emisora a su posición ordenada';

  @override
  String get radioCardPinnedToast => 'Emisora fijada al principio';

  @override
  String get radioCardUnpinnedToast => 'Emisora desfijada';

  @override
  String get sortRadioCardsTitle => 'Orden';

  @override
  String get sortRadioCardsDefault => 'Predeterminado';

  @override
  String get sortRadioCardsAlphabetical => 'A–Z';

  @override
  String get sortRadioCardsRecent => 'Recientes';

  @override
  String get resetRadioCardOrder => 'Restablecer';

  @override
  String get radioCardOrderResetToast => 'Orden de tarjetas restablecido';

  @override
  String get radioShowAction => 'Mostrar';

  @override
  String get radioShowCardsTooltip => 'Mostrar tarjetas de radio en Inicio';

  @override
  String get radioCancelImageAction => 'Cancelar imagen';

  @override
  String get ambientEffectRain => 'Lluvia';

  @override
  String get ambientEffectFire => 'Fuego';

  @override
  String get ambientEffectForest => 'Bosque';

  @override
  String get ambientEffectOcean => 'Océano';

  @override
  String get ambientEffectWind => 'Viento';

  @override
  String get ambientEffectThunder => 'Truenos';

  @override
  String get ambientEffectBirds => 'Aves';

  @override
  String get ambientEffectCafe => 'Café';

  @override
  String get ambientEffectWhiteNoise => 'Ruido blanco';

  @override
  String get mediaControlUnfavorite => 'Quitar de favoritos';

  @override
  String get ytmFallbackTrackTitle => 'Pista de YouTube';

  @override
  String get fileIntentAudioFile => 'Archivo de audio';

  @override
  String get fileIntentExternalAudio => 'Audio externo';

  @override
  String get fileIntentFilesAlbum => 'Archivos';

  @override
  String dupReasonTitleArtist(int count) {
    return 'Título y artista idénticos ($count copias)';
  }

  @override
  String get dupReasonChecksum =>
      'Contenido de audio idéntico (checksum verificado)';

  @override
  String get ytmBrowseChartsTitle => 'Listas top y tendencias';

  @override
  String get ytmBrowseChartsSubtitle => 'Las pistas más reproducidas ahora';

  @override
  String get ytmBrowseNewReleasesTitle => 'Novedades';

  @override
  String get ytmBrowseNewReleasesSubtitle =>
      'Álbumes y sencillos recién publicados';

  @override
  String get ytmBrowseMoodsTitle => 'Ánimos y géneros';

  @override
  String get ytmBrowseMoodsSubtitle =>
      'Pistas populares de ánimos y géneros de YouTube Music';

  @override
  String get ytmUnknownTitle => 'Título desconocido';

  @override
  String get ytmAutoPlaylistAuthor => 'Lista automática';

  @override
  String get ytmFallbackPlaylistTitle => 'Lista de reproducción';

  @override
  String get suggestionHeavyRotationTitle => 'Mixen rotación alta';

  @override
  String get suggestionHeavyRotationDesc =>
      'Tus pistas más reproducidas en bucle';

  @override
  String get suggestionForgottenFavoritesTitle => 'Favoritas olvidadas';

  @override
  String get suggestionForgottenFavoritesDesc =>
      'Joyas destacadas que no has oído últimamente';

  @override
  String get suggestionHiResTitle => 'Escaparate audiophile de alta resolución';

  @override
  String get suggestionHiResDesc =>
      'Fidelidad sin pérdidas de master de estudio a 24 bits';

  @override
  String get suggestionEnergyBoostTitle => 'Subidón de energía rápido';

  @override
  String get suggestionEnergyBoostDesc =>
      'Pistas rápidas y enérgicas para impulsar tu día';

  @override
  String get downloadErrorGeneric => 'La descarga falló';

  @override
  String fileIntentLoadTrackFailed(String detail) {
    return 'No se pudo cargar la pista de YouTube: $detail';
  }

  @override
  String get karaokeScoreLabel => 'Puntuación';

  @override
  String eqWetMixPercent(String pct) {
    return '$pct% húmedo';
  }

  @override
  String wizardStepLabel(int step, int total) {
    return 'Paso $step de $total';
  }

  @override
  String get wizardUsbDacTitle => 'DAC USB / Dongle';

  @override
  String get wizardUsbDacSubtitle =>
      'DAC externo con soporte bit-perfect y DSD';

  @override
  String get wizardBluetoothTitle => 'Audio Bluetooth';

  @override
  String get wizardBluetoothSubtitle =>
      'Auriculares inalámbricos, earbuds TWS o audio del coche';

  @override
  String get wizardSpeakerTitle => 'Altavoz / Integrado';

  @override
  String get wizardSpeakerSubtitle =>
      'Altavoces del teléfono con ecualización y sonoridad del sistema';

  @override
  String get wizardWiredTitle => 'Auriculares con cable';

  @override
  String get wizardWiredSubtitle =>
      'Clavija de 3,5 mm o auricular analógico pasivo';

  @override
  String get wizardCrossfadeSubtitle => 'Fusión fluida de 3,0 s entre pistas';

  @override
  String get wizardNoOverlapSubtitle =>
      'Separación estándar de pistas sin solapamiento';

  @override
  String get rcSnrExcellent => 'Excelente';

  @override
  String get rcSnrGood => 'Bueno';

  @override
  String get rcSnrModerate => 'Ruido moderado';

  @override
  String get rcPointListeningCenter => 'Posición de escucha (centro)';

  @override
  String get rcPointOneMeterLeft => '1 metro a la izquierda';

  @override
  String get rcPointOneMeterRight => '1 metro a la derecha';

  @override
  String rcMeasuringPoint(String point) {
    return 'Midiendo $point';
  }

  @override
  String rcPointOfTotal(int point, int total) {
    return 'Punto $point de $total';
  }

  @override
  String rcPositionOfTotal(int point, int total) {
    return 'Posición $point de $total';
  }

  @override
  String rcMoveDeviceTo(String point) {
    return 'Lleva tu dispositivo a: $point';
  }

  @override
  String rcMeasurePosition(int point) {
    return 'Medir posición $point';
  }

  @override
  String rcFinishWithMeasurements(int count) {
    return 'Terminar con las mediciones actuales ($count/3)';
  }

  @override
  String rcSnrReading(String db, String label) {
    return 'SNR: $db dB ($label)';
  }

  @override
  String rcMaxDeviation(String db) {
    return 'máx. $db dB';
  }

  @override
  String get dspPrefNativeSubtitle =>
      'DSP propio en tiempo real de 64 bits con ecualizador paramétrico, limitador, reverberación por convolución y audio Bit-Perfect.';

  @override
  String get dspPrefSystemSubtitle =>
      'Efectos de hardware del fabricante (Dolby Atmos, Dirac, Xiaomi Sound, etc.) mediante los efectos del sistema Android.';

  @override
  String get dspPrefAutoSubtitle =>
      'Usa el DSP Native Studio de forma predeterminada y recurre a AudioFX del sistema cuando el motor nativo no está disponible.';

  @override
  String get badgeRecommended => 'RECOMENDADO';

  @override
  String get badgeSystem => 'SISTEMA';

  @override
  String get badgeAuto => 'AUTO';

  @override
  String get proxyPresetLocalHttp => 'HTTP local (8080)';

  @override
  String get proxyPresetLocalSocks => 'SOCKS5 local (1080)';

  @override
  String get semanticsStateOn => 'Activado';

  @override
  String get semanticsStateOff => 'Desactivado';

  @override
  String get autoEqLabel => 'AutoEq';

  @override
  String get outputBluetooth => 'Bluetooth';

  @override
  String get outputUsbDac => 'DAC USB';

  @override
  String get quranAutoDetectRecitations =>
      'Detectar recitaciones automáticamente';

  @override
  String get autoPreampActiveClipping =>
      'Preamplificador automático: activo (protegido contra recorte)';

  @override
  String get spotifyImportHelp =>
      'Pega el enlace o el URI de una lista pública de Spotify para emparejarla e importar sus pistas a tu biblioteca de Pulsr.';

  @override
  String get spotifyImporting => 'Importando lista de reproducción…';

  @override
  String spotifyUnmatchedTracks(int count) {
    return 'Pistas sin emparejar ($count)';
  }

  @override
  String get spotifyImportFailed =>
      'Se produjo un error durante la importación.';

  @override
  String get partyYouLabel => '(Tú)';

  @override
  String get partyCodeHint => 'CÓDIGO DE 6 CARACTERES';

  @override
  String get speedPickerAutomixTitle => 'Automix / Transiciones inteligentes';

  @override
  String get speedPickerAutomixDesc =>
      'Iguala el tempo, alinea las rejillas de punto y intercambia los graves';

  @override
  String get listenTogetherPartyMode => 'Escuchar juntos (modo fiesta)';

  @override
  String get onboardingAudioEngine => 'Motor de audio Pulsr';

  @override
  String tagEditorBatchInterrupted(int count) {
    return 'No se actualizaron $count archivos porque el lote se interrumpió.';
  }

  @override
  String tagEditorRetryRemaining(int count) {
    return 'Reintentar $count archivos restantes';
  }

  @override
  String get smartPlaylistValueLabel => 'Valor';

  @override
  String get smartPlaylistNameHint =>
      'p. ej. Éxitos rock de los 80, Rotación alta…';

  @override
  String get smartPlaylistTitleHint => 'p. ej. Bohemian, Love…';

  @override
  String get outputRouteUnverified => 'Ruta de salida sin verificar';

  @override
  String get defaultAudioOutput => 'Salida de audio predeterminada';

  @override
  String get containerAverageEstimated => 'Media del contenedor (estimada)';

  @override
  String get losslessOutputFidelityNote =>
      'Fuente sin pérdidas (la fidelidad de salida es aparte)';

  @override
  String get ytmQualityHighBitrate => 'Alta • 160k';

  @override
  String get ytmQualityMediumBitrate => 'Media • 128k';

  @override
  String get ytmQualityLowBitrate => 'Baja • 64k';

  @override
  String get outputRateUnknown => 'Frecuencia desconocida';

  @override
  String exclusiveMixerPrefix(String detail) {
    return 'Mezclador exclusivo • $detail';
  }

  @override
  String get smartPlaylistAlbumHint => 'p. ej. Discovery, Rumours…';

  @override
  String get smartPlaylistGenreHint => 'p. ej. Rock, Pop, Jazz…';

  @override
  String get smartPlaylistHintDays => 'p. ej. 30 (días)';

  @override
  String get smartPlaylistHintBetween => 'p. ej. 5, 20 o 5..20';

  @override
  String get smartPlaylistHintPlayCount => 'p. ej. 5';

  @override
  String get smartPlaylistHintArtist => 'p. ej. Queen, Daft Punk…';

  @override
  String get smartPlaylistHintYear => 'p. ej. 2024';

  @override
  String get smartPlaylistHintDecade => 'p. ej. 1980, 1990, 2000, 2020…';

  @override
  String get smartPlaylistHintLossless => 'FLAC, WAV, ALAC';

  @override
  String get smartPlaylistHintDateAdded => 'p. ej. 30';

  @override
  String get smartPlaylistHintDuration => 'p. ej. 300000 (ms = 5 min)';

  @override
  String get smartPlaylistHintLastPlayed => 'p. ej. 7';

  @override
  String get smartPlaylistHintRating => 'p. ej. 4 (estrellas 0–5)';

  @override
  String get smartPlaylistHintValueDefault => 'Valor…';

  @override
  String bitDepthValue(String bit) {
    return '$bit bits';
  }

  @override
  String get depthUnknown => 'Profundidad desconocida';

  @override
  String usbDacConnectedSummary(String device, String uac) {
    return 'DAC USB: $device ($uac)';
  }

  @override
  String get exclusiveMixerLabel => 'Mezclador exclusivo';

  @override
  String get errQuranSaveStyleAdjustments =>
      'No se pudieron guardar los ajustes de estilo del Corán';

  @override
  String get errQuranSaveModeSetting =>
      'No se pudo guardar el ajuste del modo Corán';

  @override
  String get errQuranApplyAudioProfile =>
      'No se pudo aplicar el perfil de audio del Corán';

  @override
  String get errQuranRestoreSettings =>
      'No se pudieron restaurar los ajustes de audio del modo Corán';

  @override
  String get errQuranSaveReciterStyle =>
      'No se pudo guardar el estilo del recitador';

  @override
  String get errQuranResetStyleAdjustments =>
      'No se pudieron restablecer los ajustes de estilo';

  @override
  String get errQuranSetLearningSpeed =>
      'No se pudo ajustar la velocidad de aprendizaje';

  @override
  String get errQuranSetVocalWarmth => 'No se pudo ajustar la calidez vocal';

  @override
  String get errQuranSetAmbience => 'No se pudo ajustar el ambiente';

  @override
  String get autoplayBadgeLabel => 'REPRODUCCIÓN AUTOMÁTICA';

  @override
  String get lyricsEditorFirstLine => 'Primera línea de la letra…';

  @override
  String get lyricsEditorNewLine => 'Nueva línea…';

  @override
  String lyricsShareCardSaved(String path) {
    return 'Tarjeta guardada en: $path';
  }

  @override
  String get canvasEnabled => 'Canvas y carátula en movimiento activados';

  @override
  String get canvasDisabled => 'Canvas desactivado';

  @override
  String aboutStatusLine(String version) {
    return 'Pulsr $version • Motor audiófilo';
  }

  @override
  String get widgetNothingPlaying => 'Nada en reproducción';

  @override
  String get conflictLiveOrLossyNotBitPerfect =>
      'Las transmisiones de radio en vivo y con pérdidas no se pueden reproducir en Bit-Perfect.';

  @override
  String get uac1RateReadbackUnsupported =>
      'Este DAC no admite la lectura de frecuencia de muestreo UAC1; Strict Bit-Perfect requiere frecuencias verificadas.';

  @override
  String get uac3Unsupported =>
      'USB Audio Class 3 (UAC3) no es compatible con la reproducción Bit-Perfect.';

  @override
  String get conflictSource32BitIntegerNotBitPerfect =>
      'El audio entero de 32 bits necesita una etapa float32 antes del DAC y no puede reproducirse con bit-perfect.';

  @override
  String get conflictSource32BitFloatNotBitPerfect =>
      'El audio de punto flotante de 32 bits requiere una conversión con pérdidas y no se puede reproducir en Bit-Perfect.';

  @override
  String get bpDigitalVolumeAttenuation =>
      'Volumen digital por debajo del 100%: bit-perfect requiere ganancia unitaria';

  @override
  String get bpSourceCodecUnconfirmed => 'Códec de origen no confirmado';

  @override
  String get dspLimitedForHeadroom => 'Limitado por margen dinámico';

  @override
  String strictBitPerfectRefusedNotice(int sampleRate, int bitDepth) {
    return 'Strict Bit-Perfect desactivado: la salida no soporta $sampleRate Hz / $bitDepth bits.';
  }

  @override
  String get directUsbFollowFormatSuspendedNotice =>
      'USB directo suspendido: el formato de pista requiere seguir la frecuencia de muestreo.';

  @override
  String directUsbUnsupportedRateNotice(int sampleRate) {
    return 'USB directo suspendido: $sampleRate Hz no es compatible con el DAC USB.';
  }

  @override
  String get testToneBypassesDspNotice => 'Audición directa (omite DSP)';

  @override
  String get simulatedPitchBadge => 'SIM';

  @override
  String get audioQualityAuto => 'Automático';

  @override
  String get audioQualitySystemManaged => 'Gestionado por el sistema';

  @override
  String get audioQualityBestEffort => 'Mejor esfuerzo';

  @override
  String get audioQualityAutoKbps => 'kbps auto';

  @override
  String get audioQualityMobile => 'Móvil';

  @override
  String get audioQualityStandard => 'Estándar';

  @override
  String get audioQualityMaximum => 'Máximo';

  @override
  String get outputDeviceUsbHiResDac => 'DAC USB Hi-Res';

  @override
  String get outputDeviceInternalDac => 'DAC interno';

  @override
  String sleepTimerTimeRemaining(String remaining) {
    return 'Temporizador: quedan $remaining';
  }

  @override
  String get downloadLabel => 'Descargar';

  @override
  String get badgeLossless => 'Sin pérdida';

  @override
  String get badgeHiRes => 'Alta res.';

  @override
  String get badgeHiResLossless => 'Hi-Res sin pérdida';

  @override
  String get viperStopSweep => 'Detener barrido';

  @override
  String get viperTestTone => 'Tono de prueba (1k+barrido)';

  @override
  String viperAbBypassed(String gainDb) {
    return 'A/B: Omitido (nivel igualado $gainDb dB)';
  }

  @override
  String get viperAbActive => 'A/B: ViPER-DDC activo';

  @override
  String get viperAbBypassedShort => 'Omitido (Igualado)';

  @override
  String get viperAbCompare => 'Comparar A/B';

  @override
  String loopPointALabel(String time) {
    return 'Punto A: $time';
  }

  @override
  String loopPointBLabel(String time) {
    return 'Punto B: $time';
  }

  @override
  String dspEffectsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count efectos',
      one: '1 efecto',
    );
    return '$_temp0';
  }

  @override
  String get dspEffectsPausedSuffix => '(En pausa)';

  @override
  String get autoPreampOffHint =>
      'Preamplificador auto: Desactivado (Toca para evitar saturación)';

  @override
  String autoPreampManualOverride(String gainDb) {
    return 'Anulación manual (AutoEQ sugiere $gainDb dB)';
  }

  @override
  String get preampOutputGainHint =>
      'Ganancia de salida aplicada antes del ecualizador';

  @override
  String get tabletSplitViewHint =>
      'Toca el botón del inspector en la barra del reproductor para abrir la vista dividida';

  @override
  String get setLoopPointAHint => 'Fijar punto de bucle A';

  @override
  String get setLoopPointBHint => 'Fijar punto de bucle B';

  @override
  String get settingsClusterAudioDsp => 'Audio y DSP';

  @override
  String get settingsClusterOnlineDownloads => 'En línea y descargas';

  @override
  String get settingsClusterIntegrations => 'Integraciones';

  @override
  String get settingsClusterDataBackup => 'Datos y copias';

  @override
  String get audioQualityTabOutput => 'Salida';

  @override
  String get audioQualityTabDiagnostics => 'Diagnósticos';

  @override
  String get audioQualityShowDiagnostics => 'Mostrar diagnósticos';

  @override
  String get audioQualityDiagnosticsProHint =>
      'Cadena de señal, certificado de custodia y sonda USB';

  @override
  String queueSlotTooltip(int slot) {
    return 'Cambiar a ranura de cola $slot';
  }

  @override
  String get gesturesGuideTitle => 'Guía de gestos';

  @override
  String get gesturesGuideSubtitle =>
      'Cada deslizamiento, toque, pellizco y atajo analógico en Pulsr';

  @override
  String get gestureSurfaceMiniPlayer => 'Minirreproductor';

  @override
  String get gestureSurfaceDock => 'Barra inferior';

  @override
  String get gestureSurfaceNowPlaying => 'Reproduciendo ahora';

  @override
  String get gestureSurfacePlatter => 'Tocadiscos y CD';

  @override
  String get gestureSurfaceWaveform => 'Barra de forma de onda';

  @override
  String get gestureSurfaceLyrics => 'Letras';

  @override
  String get gestureMiniSwipeHorizTitle =>
      'Desliza el minirreproductor a izquierda o derecha';

  @override
  String get gestureMiniSwipeHorizDesc =>
      'Avanza o retrocede en tu cola o activa acciones personalizadas';

  @override
  String get gestureMiniSwipeUpTitle =>
      'Desliza hacia arriba en el minirreproductor';

  @override
  String get gestureMiniSwipeUpDesc =>
      'Expande la pantalla completa de Reproducción';

  @override
  String get gestureDockSwipeDownTitle =>
      'Desliza hacia abajo o mantén pulsada la barra';

  @override
  String get gestureDockSwipeDownDesc =>
      'Elige el estilo de apilamiento entre minirreproductor y navegación';

  @override
  String get gestureArtworkTapTitle => 'Toca la carátula';

  @override
  String get gestureArtworkTapDesc =>
      'Muestra u oculta las letras sincronizadas (o reproducir/pausar en tocadiscos)';

  @override
  String get gestureArtworkDoubleTapTitle => 'Toca dos veces la carátula';

  @override
  String get gestureArtworkDoubleTapDesc =>
      'Marca o desmarca como favorita la pista actual (configurable en Ajustes)';

  @override
  String get gestureArtworkSwipeTitle =>
      'Desliza la carátula a izquierda o derecha';

  @override
  String get gestureArtworkSwipeDesc =>
      'Salta a la pista siguiente o anterior de la cola';

  @override
  String get gestureNowPlayingDismissTitle =>
      'Desliza hacia abajo en Reproduciendo';

  @override
  String get gestureNowPlayingDismissDesc =>
      'Cierra el reproductor y vuelve a tu biblioteca';

  @override
  String get gesturePlatterScrubTitle =>
      'Arrastra en círculo el plato de Vinilo o CD';

  @override
  String get gesturePlatterScrubDesc =>
      'Avance o retroceso analógico sobre el disco con respuesta háptica';

  @override
  String get gestureRpmBadgeTitle => 'Toca la insignia 33⅓ RPM / Espera';

  @override
  String get gestureRpmBadgeDesc =>
      'Abre directamente el selector de velocidad de reproducción';

  @override
  String get gestureWaveformPinchTitle =>
      'Pellizca la barra de forma de onda (o toca dos veces)';

  @override
  String get gestureWaveformPinchDesc =>
      'Haz zoom para buscar con precisión; toca dos veces para restablecer';

  @override
  String get gestureLyricsOffsetTitle =>
      'Controles − / + de sincronización y etiqueta de desfase';

  @override
  String get gestureLyricsOffsetDesc =>
      'Adelanta (−100 ms) o retrasa (+100 ms) las letras con deshacer, o toca el chip';

  @override
  String get viewAllGestures => 'Ver todos los gestos';

  @override
  String get gesturesGuideSubtitleShort =>
      'Deslizamientos, plato, RPM y letras';

  @override
  String get lyricsOffsetEarlier => 'Adelantar letras (-100 ms)';

  @override
  String get lyricsOffsetLater => 'Retrasar letras (+100 ms)';

  @override
  String lyricsOffsetAdjusted(String offset) {
    return 'Desfase de letras ajustado a $offset';
  }

  @override
  String get lyricsOffsetChipTooltip =>
      'Toca para ajustar con precisión la sincronización';

  @override
  String get visualDensityTitle => 'Densidad visual';

  @override
  String get visualDensitySubtitle =>
      'Reduce brillos, capas de degradado y líneas especulares en la interfaz';

  @override
  String get visualDensityComfortable => 'Cómodo';

  @override
  String get visualDensityCalm => 'Calmado';

  @override
  String get signalPathTitle => 'Ruta de señal de audio';

  @override
  String get signalPathSubtitle =>
      'Custodia en tiempo real de frecuencia, bits y salida';

  @override
  String get dspDecoderOutput => 'Salida del decodificador';

  @override
  String get signalPathActiveRoute => 'Ruta de salida activa';

  @override
  String get signalPathCopyTooltip => 'Copiar traza de señal';

  @override
  String get signalPathCopied => 'Traza de señal copiada';

  @override
  String get signalPathEncodingsLabel => 'Codificaciones';

  @override
  String get signalPathChannelsLabel => 'Canales';

  @override
  String get seekBarSliderStyleTitle => 'Estilo de barra de progreso';

  @override
  String get audioRouteRequestedWaiting =>
      'Ruta solicitada • esperando confirmación de reproducción';

  @override
  String audioRouteActive(String spec) {
    return 'Ruta activa • $spec';
  }

  @override
  String audioRouteAvailable(String deviceType) {
    return '$deviceType • salida disponible';
  }

  @override
  String get appStreamFormatUnverified =>
      'Formato de transmisión de la app no verificado';

  @override
  String appStreamFormatSpec(String rate, int bitDepth, String encoding) {
    return 'Transmisión de la app: $rate / $bitDepth-bit $encoding';
  }

  @override
  String appStreamPrimaryBufferHint(String ms) {
    return 'búfer primario ~$ms ms';
  }

  @override
  String get bitPerfectSourcePreservedUnmeasured =>
      'Formato de origen conservado; identidad de muestra del DAC no medida';

  @override
  String get bitPerfectRequestsExclusiveUsb =>
      'Solicita mezcla USB exclusiva donde sea compatible';

  @override
  String get bitPerfectUnsupportedDevice =>
      'La salida Bit-Perfect no es compatible con el dispositivo de salida actual.';

  @override
  String hardwareFormatReportedByPlatform(
      String dacLabel, String rate, int bitDepth) {
    return '$dacLabel • $rate / $bitDepth-bit reportado por la plataforma';
  }

  @override
  String hardwareFormatNotVerified(String dacLabel) {
    return '$dacLabel • formato de hardware no verificado';
  }

  @override
  String get receiverVolumeUnknown => 'Volumen del receptor desconocido';

  @override
  String directStreamDiagnostics(String detail) {
    return 'Diagnóstico de transmisión directa ($detail)';
  }

  @override
  String directStreamCode(String code) {
    return 'Código: $code';
  }

  @override
  String get directStreamRefused => 'Rechazado';

  @override
  String get spatialEmulated => 'Emulado';

  @override
  String get spatialVirtualizerDesc =>
      'Expansión del campo estéreo mediante virtualizador de hardware';

  @override
  String get spatialHardwareDetected => 'Espacializador de hardware detectado';

  @override
  String get spatialEmulatedMode => 'Modo de ampliación 3D emulado';

  @override
  String get spatialMultiChannelDesc =>
      'API Spatializer de Android con escenario sonoro multicanal';

  @override
  String get spatialVirtualizerActiveDesc =>
      'Ampliación de campo estéreo activa mediante virtualizador de hardware';

  @override
  String get dspBlockedBadge => 'Bloqueado';

  @override
  String balanceLeftPercent(int percent) {
    return 'Izquierda $percent%';
  }

  @override
  String balanceRightPercent(int percent) {
    return 'Derecha $percent%';
  }

  @override
  String dspWetPercent(int percent) {
    return '$percent% efecto';
  }

  @override
  String dspPunchPercent(int percent) {
    return '$percent% impacto';
  }

  @override
  String get bassBoostBypassed => 'Refuerzo de graves omitido';

  @override
  String hardwareGainPlusDb(String db) {
    return '+$db dB de ganancia de hardware';
  }

  @override
  String get hardwareGainBypassed => 'Ganancia de hardware omitida';

  @override
  String autoHeadroomValue(String db) {
    return 'Margen automático: $db dB';
  }

  @override
  String get eqAutoHeadroomTitle => 'Margen automático del ecualizador';

  @override
  String get eqPresetFlat => 'Plano';

  @override
  String get eqPresetBassBoost => 'Refuerzo de graves';

  @override
  String get eqPresetVocal => 'Voz';

  @override
  String get eqPresetTreble => 'Agudos';

  @override
  String get eqPresetCustom => 'Personalizado';

  @override
  String get dspRequiresPcmPath => 'Requiere ruta PCM DSP; aún no audible';

  @override
  String viperChangeProfile(String name) {
    return 'Cambiar perfil: $name';
  }

  @override
  String get viperSelectLoadProfile => 'Seleccionar / cargar perfil .vdc...';

  @override
  String get bioUnavailable => 'Biografía no disponible';

  @override
  String smartRuleMatchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count coincidencias',
      one: '1 coincidencia',
      zero: '0 coincidencias',
    );
    return '$_temp0';
  }

  @override
  String get smartRuleOpContains => 'contiene';

  @override
  String get smartRuleOpNotContains => 'no contiene';

  @override
  String get smartRuleOpEquals => 'es exactamente';

  @override
  String get smartRuleOpStartsWith => 'empieza por';

  @override
  String get smartRuleOpGreaterThan => 'mayor que';

  @override
  String get smartRuleOpLessThan => 'menor que';

  @override
  String get smartRuleMatchAllAnd => 'Coincidir con todas las reglas (Y)';

  @override
  String get smartRuleMatchAnyOr => 'Coincidir con cualquier regla (O)';

  @override
  String get smartCriteriaFieldPlayCount => 'Reproducciones';

  @override
  String get smartCriteriaFieldDecade => 'Década';

  @override
  String get smartCriteriaFieldLossless => 'Solo sin pérdida';

  @override
  String get smartCriteriaFieldDateAdded => 'Fecha de adición';

  @override
  String get smartCriteriaFieldRating => 'Valoración (estrellas)';

  @override
  String get smartCriteriaFieldLastPlayed => 'Última reproducción';

  @override
  String get smartCriteriaFieldBpm => 'BPM / Tempo';

  @override
  String get smartCriteriaFieldLra => 'Rango dinámico LRA';

  @override
  String get smartCriteriaFieldBitrate => 'Tasa de bits (kbps)';

  @override
  String get smartCriteriaOpWithinDays => 'En los últimos días';

  @override
  String get smartCriteriaOpBetween => 'Entre';

  @override
  String get smartPlaylistDescRecentlyAdded =>
      'Pistas añadidas a tu biblioteca en los últimos 30 días';

  @override
  String get smartPlaylistDescMostPlayed =>
      'Tus pistas más reproducidas en bucle';

  @override
  String get smartPlaylistDescRecentlyPlayed =>
      'Tu historial reciente de reproducción';

  @override
  String get smartPlaylistDescLongTracks =>
      'Pistas largas y mezclas extendidas de más de 5 minutos';

  @override
  String get smartPlaylistDescForgotten =>
      'Pistas que te encantaban pero no has escuchado recientemente';

  @override
  String get smartPlaylistDescTopRated =>
      'Tus pistas mejor valoradas y destacadas';

  @override
  String get smartPlaylistDescChill =>
      'Pistas relajantes y suaves para desconectar';

  @override
  String get smartPlaylistDescWorkout =>
      'Pistas con mucha energía para mantener el ritmo del entrenamiento';

  @override
  String get smartPlaylistDescLossless =>
      'Pistas sin pérdida de alta fidelidad en tu biblioteca';

  @override
  String get smartPlaylistDesc90s =>
      'Pistas clásicas y nostalgia de los años 90';

  @override
  String get smartPlaylistDescDefault =>
      'Lista inteligente dinámica actualizada automáticamente según reglas';

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String durationMinutesOnly(int minutes) {
    return '$minutes min';
  }

  @override
  String get singleReleaseLabel => 'Sencillo';

  @override
  String downloadSpeedKbps(String speed) {
    return '$speed KB/s';
  }

  @override
  String queueSlotShort(int slot) {
    return 'C$slot';
  }

  @override
  String losslessCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sin pérdida',
      one: '1 sin pérdida',
    );
    return '$_temp0';
  }

  @override
  String flacHiResCountLabel(int count) {
    return '$count FLAC/Hi-Res';
  }

  @override
  String presetAppliedMessage(String label) {
    return '$label aplicado';
  }

  @override
  String spotifyImportResolvedSummary(String title, int matched, int total) {
    return 'Lista de reproducción \"$title\" creada correctamente con $matched de $total pistas resueltas.';
  }

  @override
  String get sliderStyleCapsuleTitle => 'Cápsula (Apple Music)';

  @override
  String get sliderStyleCapsuleDesc =>
      'Barra de progreso tipo cápsula elegante y continua sin botón saliente';

  @override
  String get sliderStyleNormalShort => 'Clásico (perilla)';

  @override
  String get sliderStyleNormalTitle => 'Clásico (botón circular)';

  @override
  String get sliderStyleNormalDesc =>
      'Pista de reproductor tradicional con botón circular prominente';

  @override
  String get sliderStyleWavyTitle => 'Ondulado (onda sinusoidal)';

  @override
  String get sliderStyleWavyDesc =>
      'Pista animada de onda sinusoidal que reacciona a la reproducción';

  @override
  String get sliderStyleMinimalTitle => 'Minimalista (línea fina)';

  @override
  String get sliderStyleMinimalDesc =>
      'Línea de progreso moderna ultrafina con indicador sutil de desplazamiento';

  @override
  String get custodyCertificateHeader =>
      'Certificado de cadena de custodia de Pulsr';

  @override
  String get badgePro => 'PRO';

  @override
  String get playbackPlayingAnnouncement => 'Reproduciendo';

  @override
  String get playbackPausedAnnouncement => 'Pausado';

  @override
  String queueSongRemoved(String title) {
    return 'Se eliminó \"$title\" de la cola';
  }

  @override
  String get commandPaletteTitle => 'Paleta de comandos';

  @override
  String get commandPaletteHint => 'Escribe un comando o busca...';

  @override
  String get commandPaletteNoResults =>
      'No se encontraron comandos coincidentes';

  @override
  String get commandPaletteSectionRoutes => 'Navegación';

  @override
  String get commandPaletteSectionActions => 'Reproducción y acciones';

  @override
  String get commandPaletteSectionSettings => 'Configuración';

  @override
  String get commandPaletteSectionRecents => 'Pistas recientes';

  @override
  String get commandPaletteActionPlay => 'Reproducir / Pausar';

  @override
  String get commandPaletteActionShuffle => 'Reproducir todo aleatoriamente';

  @override
  String get commandPaletteActionSleepTimer => 'Temporizador de apagado';

  @override
  String get commandPaletteActionThemeSwitch => 'Cambiar tema';

  @override
  String get commandPaletteActionEqualizer => 'Abrir ecualizador';

  @override
  String get commandPaletteActionAudioQuality => 'Calidad de audio y salida';

  @override
  String get commandPaletteNavRadioSubtitle =>
      'Transmitir estaciones de radio en línea';

  @override
  String get commandPaletteNavDiagnostics => 'Diagnósticos';

  @override
  String get commandPaletteNavDiagnosticsSubtitle =>
      'Registros del sistema, verificaciones de audio USB y modo seguro';

  @override
  String get commandPaletteNavAudioProfiles => 'Perfiles de audio';

  @override
  String get commandPaletteNavAudioProfilesSubtitle =>
      'Ajustes preestablecidos de sonido y DSP guardados';

  @override
  String get commandPaletteNavDlna => 'Transmisión DLNA / UPnP';

  @override
  String get commandPaletteNavDlnaSubtitle =>
      'Transmitir audio a renderizadores y altavoces de red';

  @override
  String get commandPaletteNavPodcasts => 'Podcasts y audiolibros';

  @override
  String get commandPaletteNavPodcastsSubtitle =>
      'Palabra hablada de formato largo con marcadores de posición';

  @override
  String get coachMarkDspTitle => 'DSP esencial y de estudio';

  @override
  String get coachMarkDspBody =>
      'Alterna entre controles simples seleccionados y herramientas de masterización de estudio profesional.';

  @override
  String get coachMarkUsbDacTitle => 'Salida de audio Bit-Perfect';

  @override
  String get coachMarkUsbDacBody =>
      'Transmisión directa por hardware activa. Se omite el remuestreador del sistema para una reproducción exacta.';

  @override
  String get coachMarkDockSwipeTitle => 'Estilos de base personalizables';

  @override
  String get coachMarkDockSwipeBody =>
      'Desliza hacia arriba en el mini reproductor o mantén presionado para personalizar los modos de acoplamiento.';

  @override
  String get databaseHealth => 'Salud de la base de datos';

  @override
  String get databaseHealthChecking => 'Comprobando…';

  @override
  String get databaseHealthHealthy => 'Correcta';

  @override
  String get databaseHealthIssues => 'Problemas detectados';

  @override
  String databaseHealthEncryption(String state) {
    return 'Cifrado: $state';
  }

  @override
  String get databaseEncryptionEncrypted => 'Cifrada';

  @override
  String get databaseEncryptionPlaintext => 'Texto plano';

  @override
  String get databaseEncryptionUnavailable => 'No disponible';

  @override
  String get databaseEncryptionDisabled => 'Desactivado';

  @override
  String get databaseHealthRepairSearch => 'Reparar índice de búsqueda';

  @override
  String get databaseHealthSearchRepaired => 'Índice de búsqueda reparado';

  @override
  String get databaseHealthSearchRepairFailed =>
      'Error al reparar el índice de búsqueda';

  @override
  String get radioRecommendations => 'Recomendaciones de radio';

  @override
  String get alwaysOnRadio => 'Siempre en la radio';

  @override
  String get alwaysOnRadioDesc =>
      'Activar automáticamente con la radio; desactivar para pistas locales y en línea';

  @override
  String get styleDefaultNotice =>
      'Predeterminado: Tayweed • Se guarda tu elección como predeterminada';

  @override
  String ambientVolumePercent(int percent) {
    return 'Volumen: $percent%';
  }

  @override
  String get badgeExclusive => 'EXCLUSIVO';

  @override
  String get multichannelSpeakerAlignment =>
      'Alineación de altavoces multicanal';

  @override
  String get multichannelSubtitle =>
      'Ajuste por canal, retardo de alineación y filtro LFE';

  @override
  String get multichannelInfoTooltip => 'Información multicanal';

  @override
  String get multichannelBypassedByBitPerfect =>
      'Omitido por el modo Bit-Perfect';

  @override
  String get multichannelAaudioNote =>
      'AAudio está limitado a 2 canales en Android; los flujos multicanal (>2 ch) se enrutan por la ruta AudioTrack flotante de 32 bits de Pulsr para un sonido envolvente real.';

  @override
  String get multichannelSpeakerLayout => 'Configuración de altavoces';

  @override
  String multichannelChannelsShort(int count) {
    return '$count ch';
  }

  @override
  String multichannelLayoutSummary(String layoutName, int count) {
    return '$layoutName ($count canales)';
  }

  @override
  String multichannelLayoutChipLabel(String layoutName, int count) {
    return '$layoutName ($count ch)';
  }

  @override
  String get multichannelSelectChannel => 'Seleccionar canal de altavoz';

  @override
  String multichannelChannelShort(int index) {
    return 'CH $index';
  }

  @override
  String multichannelChannelFull(int index) {
    return 'Canal $index';
  }

  @override
  String get multichannelGainTrim => 'Ajuste de ganancia';

  @override
  String get multichannelAlignmentDelay => 'Retardo de alineación';

  @override
  String get multichannelLfeTitle => 'Filtro LFE y gestión de graves';

  @override
  String get multichannelLfeSubtitle =>
      'HPF de satélites y filtro dedicado de subwoofer';

  @override
  String get multichannelLfeInfoTooltip => 'Información del filtro LFE';

  @override
  String get multichannelLfeDescription =>
      'El filtro Linkwitz-Riley aplica un paso alto a los canales satélite y redirige las bajas frecuencias al canal LFE dedicado.';

  @override
  String get multichannelSatelliteCrossover => 'Corte de satélites (HPF)';

  @override
  String get multichannelSubwooferLowPass => 'Paso bajo de subwoofer (LPF)';

  @override
  String get multichannelFilterSlope => 'Pendiente del filtro de corte';

  @override
  String get multichannelSlopeLr2 => '12 dB/oct (LR2)';

  @override
  String get multichannelSlopeLr4 => '24 dB/oct (LR4)';

  @override
  String get multichannelLfeGainTrim => 'Ajuste de ganancia del canal LFE';

  @override
  String get multichannelRedirectSatelliteBass =>
      'Redirigir graves de satélites';

  @override
  String get multichannelRedirectSatelliteBassDesc =>
      'Suma las frecuencias de los satélites por debajo del corte en LFE con normalización de potencia 1/√(N-1).';

  @override
  String get hrtfTitle => 'Espacializador binaural 3D HRTF';

  @override
  String get hrtfSubtitle =>
      'Convolución particionada SOFA/HRIR para realismo 3D';

  @override
  String hrtfBlockedByBitPerfect(String reason) {
    return 'Bloqueado por Bit-Perfect ($reason)';
  }

  @override
  String get hrtfCrossfeedConflict =>
      'Mutuamente excluyente: activar HRTF desactiva el Crossfeed de auriculares.';

  @override
  String get hrtfVirtualSpeakerAzimuth => 'Acimut del altavoz virtual';

  @override
  String get hrtfDirectionLeft => 'Izquierda';

  @override
  String get hrtfDirectionRight => 'Derecha';

  @override
  String get hrtfDirectionCenter => 'Centro';

  @override
  String hrtfAngleDirection(String degrees, String direction) {
    return '$degrees° ($direction)';
  }

  @override
  String get hrtfVirtualSpeakerElevation => 'Elevación del altavoz virtual';

  @override
  String get hrtfElevationBelow => 'Abajo';

  @override
  String get hrtfElevationAbove => 'Arriba';

  @override
  String get hrtfElevationEarLevel => 'Nivel del oído';

  @override
  String hrtfSofaLoadedLabel(String fileName) {
    return 'SOFA: $fileName';
  }

  @override
  String get hrtfLoadCustomSofa => 'Cargar SOFA / WAV personalizado...';

  @override
  String get hrtfResetTooltip => 'Restablecer acimut / elevación / conjunto';

  @override
  String hrtfDatasetLoadedToast(String name) {
    return 'Conjunto HRTF cargado: $name';
  }

  @override
  String get hrtfDatasetLoadFailedToast =>
      'Error al cargar el conjunto SOFA/HRIR';

  @override
  String get remasterSuiteTitle => 'Suite de remasterización';

  @override
  String get remasterSuiteSubtitle =>
      'Sobremuestreo de salida, filtros de reconstrucción y PCM→DSD';

  @override
  String get remasterPcmOversampling => 'Sobremuestreo de salida PCM';

  @override
  String get remasterOff1x => 'Desactivado (1x)';

  @override
  String remasterMultiplierValue(int factor) {
    return '${factor}x';
  }

  @override
  String get remasterFilterKernel => 'Núcleo del filtro de reconstrucción';

  @override
  String get remasterKernelSharp => 'Brusco';

  @override
  String get remasterKernelSlowRolloff => 'Caída lenta';

  @override
  String get remasterKernelMinPhase => 'Fase mín.';

  @override
  String get remasterKernelApodizing => 'Apodizante';

  @override
  String get remasterPcmToDsdModulator => 'Modulador PCM → DSD';

  @override
  String get remasterOfflineSdmNote =>
      'Motor SDM sin conexión (aún sin ruta de reproducción)';

  @override
  String get remasterDsdRate => 'Tasa DSD';

  @override
  String get remasterDsdRate64 => 'DSD64';

  @override
  String remasterDsdRateValue(int rate) {
    return '$rate';
  }

  @override
  String get remasterSdmOrder => 'Orden SDM (1-5)';

  @override
  String remasterSdmOrderValue(int order) {
    return '$order';
  }

  @override
  String get remasterStatusPcmToDsd =>
      'PCM → DSD solicitado · solo motor sin conexión, fuera de la ruta de reproducción';

  @override
  String remasterStatusOversampling(int multiplier) {
    return 'Sobremuestreo ${multiplier}x solicitado · No es Bit-Perfect (DSP de reconstrucción en ruta)';
  }

  @override
  String get remasterStatusPassthrough =>
      'Compatible con Bit-Perfect (paso directo)';

  @override
  String get telemetryDspPowerConsumption => 'Consumo de energía DSP';

  @override
  String get telemetryLowPowerBypassBadge =>
      '⚡ 0.0 mAh/h (Entero bajo consumo)';

  @override
  String telemetryPowerDrainEstimate(String mah) {
    return '~$mah mAh/h';
  }

  @override
  String get telemetryLowPowerBypassDesc =>
      'Ruta entera de bajo consumo activa: el procesador DSP flotante se omite por completo para PCM entero Bit-Perfect.';

  @override
  String get telemetryStageDrainBreakdown =>
      'Desglose de consumo de etapas DSP activas:';

  @override
  String telemetryStageDrainItem(String stageName, String mah) {
    return '$stageName: +$mah mAh/h';
  }

  @override
  String get telemetryAllStagesIdle =>
      'Todas las etapas DSP inactivas (~0.0 mAh/h).';

  @override
  String get telemetryBandLow => 'Graves';

  @override
  String get telemetryBandLoMid => 'Med.-graves';

  @override
  String get telemetryBandHiMid => 'Med.-agudos';

  @override
  String get telemetryBandHigh => 'Agudos';

  @override
  String telemetryDynEqBandShort(int index) {
    return 'B$index';
  }

  @override
  String telemetryDbValue(String value) {
    return '$value dB';
  }

  @override
  String get extrasTitle => 'Herramientas y extras';

  @override
  String get extrasLoading => 'Cargando herramientas…';

  @override
  String get extrasLoadFailed =>
      'Algunas herramientas no pudieron iniciarse. Desliza para actualizar o reintenta abajo.';

  @override
  String get extrasUnknownDevice => 'Dispositivo de salida desconocido';

  @override
  String get extrasToolUnavailable => 'No se pudo iniciar esta herramienta.';

  @override
  String get extrasSettingsCategoryTitle => 'Herramientas y extras';

  @override
  String get extrasSettingsCategorySubtitle =>
      'Anuncios, comportamiento del sistema, ergonomía de DAC USB, salida de red, perfiles y diagnósticos.';

  @override
  String get extrasPlaybackTitle => 'Extras de reproducción';

  @override
  String get extrasPlaybackSubtitle =>
      'Anuncios, comportamiento del sistema y ergonomía de DAC USB.';

  @override
  String get extrasAnnouncementsTitle => 'Anuncios de pista';

  @override
  String get extrasAnnouncementsSubtitle =>
      'Pronunciar título, artista y álbum cuando inicia una pista.';

  @override
  String get extrasSystemBehaviorTitle => 'Comportamiento del sistema';

  @override
  String get extrasSystemBehaviorSubtitle =>
      'Liberación de enfoque de audio, pausa por notificación, desvanecimiento y pasos de volumen.';

  @override
  String get extrasUsbTitle => 'Ergonomía de DAC USB';

  @override
  String get extrasUsbSubtitle =>
      'Silencio de inicio de pista, reinicio de configuración alternativa, forzar 16 bits, teclas HID y sondeo de velocidad de bus por dispositivo.';

  @override
  String get extrasOutputTitle => 'Red y salida';

  @override
  String get extrasOutputSubtitle =>
      'Reproducir en renderizadores DLNA/UPnP o explorar bibliotecas SMB/WebDAV/FTP.';

  @override
  String get extrasDlnaTitle => 'Salida DLNA / UPnP';

  @override
  String get extrasDlnaSubtitle =>
      'Descubre receptores AV, Sonos, Kodi y televisores en la red local.';

  @override
  String get extrasRemoteTitle => 'Bibliotecas de red';

  @override
  String get extrasRemoteSubtitle =>
      'Recursos compartidos SMB2/3, WebDAV y FTP como fuentes reproducibles, con caché local.';

  @override
  String get extrasSupportTitle => 'Configuraciones y soporte';

  @override
  String get extrasSupportSubtitle =>
      'Mueve una configuración ajustada entre dispositivos o exporta un paquete de diagnóstico.';

  @override
  String get extrasAssistantTitle => 'Asistente y búsqueda';

  @override
  String get extrasAssistantSubtitle =>
      'Acepta sugerencias de reproducción local en la búsqueda del sistema; nada sale del dispositivo.';

  @override
  String get extrasProfilesTitle => 'Perfiles de audio';

  @override
  String get extrasProfilesSubtitle =>
      'Captura la cadena DSP, ecualizador, crossfeed y modo de salida como un solo archivo.';

  @override
  String get extrasDiagnosticsTitle => 'Diagnósticos y modo seguro';

  @override
  String get extrasDiagnosticsSubtitle =>
      'Contadores de ruta de salida, registros recientes y respaldo automático tras fallos reiterados.';

  @override
  String get extrasRemoteUnavailableTitle =>
      'Bibliotecas de red no disponibles';

  @override
  String get extrasRemoteUnavailableBody =>
      'Pulsr no pudo abrir el puerto de transmisión local. Cierra otras aplicaciones VPN o proxy e inténtalo de nuevo.';

  @override
  String get extrasRemotePlaybackFailed =>
      'Ese archivo no se pudo reproducir desde el recurso compartido. Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get extrasRemoteAlbumLabel => 'Biblioteca de red';

  @override
  String get selectTracks => 'Seleccionar pistas';

  @override
  String get moreRecoveryOptions => 'Más opciones de recuperación';

  @override
  String get retryingCleanSession =>
      'Reintentando inicio de sesión con una sesión limpia…';

  @override
  String reloadingIdentity(String identity) {
    return 'Recargando con la identidad de navegador $identity…';
  }

  @override
  String get browserIdentityChromeDesktop => 'Chrome para escritorio';

  @override
  String get browserIdentityChromeMobile => 'Chrome móvil';

  @override
  String get browserIdentitySafariMobile => 'Safari móvil';

  @override
  String get browserIdentityFirefoxDesktop => 'Firefox para escritorio';

  @override
  String get copyCodeAndOpenBrowser => 'Copiar código y abrir navegador';

  @override
  String get partyServerUrlEmpty => 'La URL del servidor no puede estar vacía';

  @override
  String get partyServerUrlInvalid =>
      'Introduce una URL válida (http, https, ws o wss)';

  @override
  String get castDefaultDevice => 'dispositivo';

  @override
  String get paste => 'Pegar';

  @override
  String get spotifyInvalidUrl =>
      'URL de lista de Spotify no válida. Comprueba el enlace e inténtalo de nuevo.';

  @override
  String get spotifyFetchingMetadata =>
      'Obteniendo metadatos de la lista de Spotify...';

  @override
  String spotifyMatchingTracks(int completed, int total) {
    return 'Buscando coincidencias en YouTube Music ($completed/$total)...';
  }

  @override
  String get spotifyImportComplete => 'Importación completada';

  @override
  String get assistantFavoritesTitle => 'Favoritos';

  @override
  String get assistantLastAlbumTitle => 'Último álbum';

  @override
  String get assistantArtistRadioGeneric => 'Radio del artista';

  @override
  String assistantArtistRadioNamed(String artist) {
    return 'Radio de $artist';
  }

  @override
  String get assistantNothingMatchedGeneric =>
      'Nada en tu biblioteca coincide con esa solicitud.';

  @override
  String assistantNothingMatchedTerm(String term) {
    return 'Nada en tu biblioteca coincide con \"$term\".';
  }

  @override
  String get assistantNoFavorites => 'Aún no hay pistas favoritas.';

  @override
  String get assistantNoLastAlbum =>
      'No hay ningún álbum reciente para reanudar.';

  @override
  String get assistantLibraryUnavailable =>
      'No se pudo leer tu biblioteca. Inténtalo de nuevo.';

  @override
  String get assistantSettingsTitle => 'Asistente y búsqueda';

  @override
  String get assistantSuggestionsTitle => 'Sugerencias de búsqueda';

  @override
  String get assistantSuggestionsSubtitle =>
      'Muestra pistas recientes de la biblioteca en el cuadro de búsqueda del sistema. Desactivado por defecto: la caché es legible por la interfaz de búsqueda privilegiada.';

  @override
  String get assistantSuggestionsSection => 'Búsqueda del sistema';

  @override
  String get assistantSuggestionsOffNotice =>
      'Las sugerencias están desactivadas. Se borraron las filas en caché.';

  @override
  String get annScreenTitle => 'Anuncios';

  @override
  String get annSectionAnnouncements => 'Anuncios';

  @override
  String get annMasterTitle => 'Leer detalles de la pista';

  @override
  String get annMasterSubtitle =>
      'Lee en voz alta los detalles seleccionados cuando empieza una pista.';

  @override
  String get annSectionElements => 'Qué anunciar';

  @override
  String get annElementsSubtitle =>
      'Los elementos se leen en el orden en que aparecen.';

  @override
  String get annSectionTiming => 'Tiempo y volumen';

  @override
  String get annSectionTimingSubtitle =>
      'Se aplica a cada anuncio en este dispositivo.';

  @override
  String get annDelayLabel => 'Retraso antes de hablar';

  @override
  String get annDelaySubtitle =>
      'Espera brevemente para que la pista suene antes de que comience la voz.';

  @override
  String get annVolumeLabel => 'Volumen de anuncios';

  @override
  String get annVolumeSubtitle => 'Independiente del volumen de la música.';

  @override
  String get annMaxLengthLabel => 'Longitud máxima';

  @override
  String get annMaxLengthSubtitle =>
      'Los detalles más largos se acortan a este número de caracteres.';

  @override
  String get annDuckAudioTitle => 'Atenuar la música al hablar';

  @override
  String get annDuckAudioSubtitle =>
      'Baja la música para que la voz se entienda con claridad.';

  @override
  String get annSectionSkip => 'Omitir anuncios';

  @override
  String get annSectionSkipSubtitle =>
      'Algunas salidas nunca deben ser interrumpidas por una voz.';

  @override
  String get annSkipCastingTitle => 'Al transmitir';

  @override
  String get annSkipCastingSubtitle =>
      'Los receptores de transmisión ya muestran los detalles de la pista en pantalla.';

  @override
  String get annSkipBitPerfectTitle => 'Durante la reproducción bit-perfect';

  @override
  String get annSkipBitPerfectSubtitle =>
      'Mantiene la salida exclusiva libre del audio del sistema.';

  @override
  String get annSectionVoice => 'Voz';

  @override
  String get annSectionVoiceSubtitle =>
      'Las voces las proporciona el motor de voz de la plataforma.';

  @override
  String get annVoiceLabel => 'Voz del sistema';

  @override
  String get annVoiceSystemDefault => 'Predeterminada del sistema';

  @override
  String get annVoiceLoading => 'Cargando voces instaladas…';

  @override
  String get annVoiceNoneInstalled => 'No hay voces adicionales instaladas.';

  @override
  String get annTestTitle => 'Probar anuncio';

  @override
  String get annTestSubtitle =>
      'Lee la selección actual con el volumen guardado.';

  @override
  String get annTestButton => 'Hablar prueba';

  @override
  String get annPreviewTrackTitle => 'Pulsr Music';

  @override
  String get annPreviewTrackArtist => 'Prueba de anuncio';

  @override
  String get annEmptySelection =>
      'Selecciona al menos un elemento para anunciar.';

  @override
  String get annUnavailableTitle => 'No disponible en esta plataforma';

  @override
  String get annUnavailableBody =>
      'Los anuncios hablados requieren el motor de texto a voz de Android. El resto de ajustes sigue funcionando.';

  @override
  String get annElementTitle => 'Título';

  @override
  String get annElementArtist => 'Artista';

  @override
  String get annElementAlbum => 'Álbum';

  @override
  String get annElementYear => 'Año';

  @override
  String get annElementTrackNumber => 'Número de pista';

  @override
  String get annElementSubtitleTitle => '«Blue in Green»';

  @override
  String get annElementSubtitleArtist => '«Miles Davis»';

  @override
  String get annElementSubtitleAlbum => '«Kind of Blue»';

  @override
  String get annElementSubtitleYear => 'Se lee como «de 1959».';

  @override
  String get annElementSubtitleTrackNumber => 'Se lee como «pista 4».';

  @override
  String get annDelayOff => 'Desactivado';

  @override
  String annDelaySeconds(String seconds) {
    return '$seconds s';
  }

  @override
  String annMaxLengthValue(int characters) {
    return '$characters caracteres';
  }

  @override
  String get annVoiceRefresh => 'Actualizar voces';

  @override
  String get sysBehavScreenTitle => 'Comportamiento del sistema';

  @override
  String get sysBehavSectionFocus => 'Foco de audio';

  @override
  String get sysBehavSectionUsb => 'Salida USB';

  @override
  String get sysBehavSectionVolume => 'Volumen';

  @override
  String get sysBehavSectionLifecycle => 'Fundido y ciclo de vida';

  @override
  String get sysBehavPauseOnNotifTitle => 'Pausar con sonidos de notificación';

  @override
  String get sysBehavPauseOnNotifSubtitle =>
      'Pausa en lugar de atenuar cuando suena una alerta del sistema o una indicación de navegación. Desactívalo para mantener la música a un volumen reducido.';

  @override
  String get sysBehavResumeAfterCallTitle => 'Reanudar tras llamadas';

  @override
  String get sysBehavResumeAfterCallSubtitle =>
      'Continúa la reproducción cuando termina una llamada u otra interrupción, siempre que nada más haya tomado el foco de audio mientras tanto.';

  @override
  String get sysBehavUsbReleaseTitle => 'Liberar USB al perder el foco';

  @override
  String get sysBehavUsbReleaseSubtitle =>
      'Libera el control exclusivo de USB cuando otra app o una llamada toma el foco de audio, para que el DAC pueda reclamarse después.';

  @override
  String get sysBehavUsbReleaseNever => 'Nunca';

  @override
  String get sysBehavUsbReleasePermanent => 'Permanente';

  @override
  String get sysBehavUsbReleaseTransient => 'Temporal';

  @override
  String get sysBehavUsbReleaseNeverIconLabel =>
      'Mantener USB en cualquier pérdida de foco';

  @override
  String get sysBehavUsbReleasePermanentIconLabel =>
      'Liberar USB en pérdida de foco permanente';

  @override
  String get sysBehavUsbReleaseTransientIconLabel =>
      'Liberar USB en cualquier pérdida de foco';

  @override
  String get sysBehavCloseUsbBgTitle => 'Cerrar USB en segundo plano';

  @override
  String get sysBehavCloseUsbBgSubtitle =>
      'Libera el control exclusivo cuando la app pasa a segundo plano, para que otra app del dispositivo pueda usar el DAC.';

  @override
  String get sysBehavVolumeRockerTitle =>
      'Doble pulsación de volumen para saltar';

  @override
  String get sysBehavVolumeRockerSubtitle =>
      'Una doble pulsación en los botones físicos de volumen salta a la siguiente pista en lugar de cambiar el volumen dos veces.';

  @override
  String get sysBehavVolumeCurveTitle => 'Curva de volumen';

  @override
  String get sysBehavVolumeCurveSubtitle =>
      'Lineal aplica la misma ganancia por paso. Logarítmica aplica el mismo cambio de sonoridad percibida, manteniendo suaves los primeros pasos y útiles los últimos.';

  @override
  String get sysBehavCurveLinear => 'Lineal';

  @override
  String get sysBehavCurveLogarithmic => 'Logarítmica';

  @override
  String get sysBehavCurveLinearIconLabel => 'Usar una curva de volumen lineal';

  @override
  String get sysBehavCurveLogarithmicIconLabel =>
      'Usar una curva de volumen logarítmica';

  @override
  String get sysBehavVolumeStepTitle => 'Paso de volumen';

  @override
  String get sysBehavVolumeStepSubtitle =>
      'Cuánto avanza un paso de volumen, como porcentaje de la escala completa.';

  @override
  String get sysBehavFadeOutPauseTitle => 'Fundido de salida antes de pausar';

  @override
  String get sysBehavFadeOutPauseSubtitle =>
      'Reduce el volumen gradualmente a cero antes de pausar para evitar cortes bruscos. Ponlo en 0 para pausar de inmediato.';

  @override
  String get sysBehavFadeOffValue => 'Desactivado';

  @override
  String get sysBehavStopTaskRemovedTitle => 'Detener al deslizar la app';

  @override
  String get sysBehavStopTaskRemovedSubtitle =>
      'Detiene la reproducción al quitar la app de recientes en lugar de pausar y conservar la cola.';

  @override
  String get sysBehavAndroidOnlyLimit =>
      'Solo Android: esta plataforma no notifica al quitar la app de recientes, por lo que el ajuste no tiene efecto aquí.';

  @override
  String get sysBehavUsbOnlyLimit =>
      'Solo Android: la salida USB exclusiva no existe en esta plataforma, por lo que el ajuste no tiene efecto aquí.';

  @override
  String get sysBehavVolumeRockerLimit =>
      'Solo Android: las teclas físicas de volumen no llegan a la app en esta plataforma, por lo que el ajuste no tiene efecto aquí.';

  @override
  String sysBehavFadeValueMs(int milliseconds) {
    return '$milliseconds ms';
  }

  @override
  String sysBehavVolumeStepValue(int percent) {
    return '$percent %';
  }

  @override
  String get dlnaTitle => 'Reproductores DLNA';

  @override
  String get dlnaSubtitle =>
      'Reproduce en un televisor o altavoz de tu red Wi-Fi.';

  @override
  String get dlnaScan => 'Buscar dispositivos';

  @override
  String get dlnaCastFile => 'Transmitir archivo';

  @override
  String get dlnaCastCurrentTrack => 'Transmitir pista actual';

  @override
  String get dlnaCastFileSemantics =>
      'Elige un archivo de audio local para transmitirlo al reproductor';

  @override
  String get dlnaCastCurrentSemantics =>
      'Transmite la pista que suena actualmente en este dispositivo al reproductor';

  @override
  String get dlnaScanning => 'Buscando reproductores';

  @override
  String get dlnaNoDevices =>
      'No se encontraron reproductores DLNA. Comprueba que tu televisor o altavoz esté en la misma red y tenga habilitado el uso compartido multimedia.';

  @override
  String get dlnaConnect => 'Conectar';

  @override
  String get dlnaConnected => 'Conectado';

  @override
  String get dlnaNothingPlaying => 'Nada en reproducción';

  @override
  String get dlnaPause => 'Pausar';

  @override
  String get dlnaPrevious => 'Anterior';

  @override
  String get dlnaNext => 'Siguiente';

  @override
  String get dlnaResume => 'Reanudar';

  @override
  String get dlnaStop => 'Detener';

  @override
  String get dlnaSeek => 'Buscar posición';

  @override
  String get dlnaNowPlaying => 'Reproduciendo ahora';

  @override
  String get dlnaRetry => 'Reintentar';

  @override
  String get dlnaErrorTitle => 'No se pudo conectar con el dispositivo';

  @override
  String get dlnaPollLost =>
      'Se perdió el contacto con el reproductor. El estado mostrado puede estar desactualizado; reintenta para reconectar.';

  @override
  String get dlnaScanSemantics =>
      'Explorar la red en busca de reproductores DLNA';

  @override
  String dlnaConnectTo(String deviceName) {
    return 'Conectar con $deviceName';
  }

  @override
  String get dlnaStateStale => 'Conexión perdida';

  @override
  String get dlnaStateReady => 'Listo';

  @override
  String get dlnaStateScanning => 'Buscando';

  @override
  String get dlnaStateConnecting => 'Conectando';

  @override
  String get dlnaStatePlaying => 'Reproduciendo';

  @override
  String get dlnaStatePaused => 'En pausa';

  @override
  String get dlnaStateStopped => 'Detenido';

  @override
  String get dlnaStateError => 'Error';

  @override
  String get remoteSrcTitle => 'Fuentes remotas';

  @override
  String get remoteSrcIntro =>
      'Reproduce música almacenada en un NAS, un servidor WebDAV o un host FTP.';

  @override
  String get remoteSrcAddSource => 'Añadir fuente';

  @override
  String get remoteSrcAddSourceTooltip => 'Añadir una fuente remota';

  @override
  String get remoteSrcEmptyTitle => 'Aún no hay fuentes remotas';

  @override
  String get remoteSrcEmptyBody =>
      'Añade una biblioteca WebDAV, FTP o SMB para explorarla desde aquí.';

  @override
  String get remoteSrcLoadFailed =>
      'No se pudieron leer las fuentes guardadas. Se conservaron en el disco.';

  @override
  String get remoteSrcRetry => 'Reintentar';

  @override
  String get remoteSrcLoadMore => 'Cargar más';

  @override
  String get remoteSrcActionsTooltip => 'Acciones de la fuente';

  @override
  String get remoteSrcEditSource => 'Editar';

  @override
  String get remoteSrcDeleteSource => 'Eliminar';

  @override
  String get remoteSrcTestConnection => 'Probar conexión';

  @override
  String get remoteSrcTestConnectionTooltip => 'Probar esta conexión';

  @override
  String get remoteSrcTesting => 'Probando…';

  @override
  String get remoteSrcBrowse => 'Explorar';

  @override
  String get remoteSrcEditorAddTitle => 'Añadir una fuente remota';

  @override
  String get remoteSrcEditorEditTitle => 'Editar fuente remota';

  @override
  String get remoteSrcKindLabel => 'Tipo';

  @override
  String get remoteSrcNameLabel => 'Nombre';

  @override
  String get remoteSrcNameHint => 'NAS del salón';

  @override
  String get remoteSrcHostLabel => 'Servidor';

  @override
  String get remoteSrcHostHint => '192.168.1.10 o nas.local';

  @override
  String get remoteSrcPortLabel => 'Puerto';

  @override
  String get remoteSrcTlsLabel => 'Usar HTTPS';

  @override
  String get remoteSrcCleartextWarning =>
      'HTTPS está desactivado: tu contraseña y el tráfico de la biblioteca se enviarán sin cifrar. Actívalo salvo que el servidor no admita TLS.';

  @override
  String get remoteSrcRootLabel => 'Carpeta raíz';

  @override
  String get remoteSrcRootHint => '/Music';

  @override
  String get remoteSrcRootHintShare => '/Share/Folder';

  @override
  String get remoteSrcUsernameLabel => 'Usuario';

  @override
  String get remoteSrcPasswordLabel => 'Contraseña';

  @override
  String get remoteSrcPasswordKeepHint =>
      'Déjalo vacío para conservar la guardada';

  @override
  String get remoteSrcSubsonicUrlLabel => 'URL del servidor';

  @override
  String get remoteSrcSubsonicUrlHint => 'https://music.example.com';

  @override
  String get remoteSrcSubsonicUrlInvalid =>
      'Introduce la URL completa del servidor, por ejemplo https://music.example.com.';

  @override
  String get remoteSrcCancel => 'Cancelar';

  @override
  String get remoteSrcSave => 'Guardar';

  @override
  String get remoteSrcSaveFailed => 'No se pudo guardar la fuente.';

  @override
  String get remoteSrcCredentialsFailed =>
      'La fuente se guardó, pero no se pudo almacenar la contraseña de forma segura.';

  @override
  String get remoteSrcHostRequired => 'El servidor es obligatorio.';

  @override
  String get remoteSrcPortRange => 'El puerto debe estar entre 1 y 65535.';

  @override
  String get remoteSrcNameRequired => 'El nombre es obligatorio.';

  @override
  String get remoteSrcRootRequired => 'Indica una raíz, por ejemplo /Music.';

  @override
  String get remoteSrcShareRequired =>
      'SMB necesita un recurso compartido en la raíz, por ejemplo /Music.';

  @override
  String get remoteSrcConnectedIn => 'Conectado en';

  @override
  String get remoteSrcNotTested => 'Aún no probado';

  @override
  String get remoteSrcAnonymous => 'Anónimo';

  @override
  String get remoteSrcBrowserTitle => 'Explorar';

  @override
  String get remoteSrcRootCrumb => 'Raíz';

  @override
  String get remoteSrcEmptyFolder => 'Esta carpeta está vacía.';

  @override
  String get remoteSrcFolderLoadFailed => 'No se pudo leer esta carpeta.';

  @override
  String get remoteSrcClose => 'Cerrar';

  @override
  String get remoteSrcFileNameUnknown => 'Archivo';

  @override
  String get remoteSrcFolderLabel => 'Carpeta';

  @override
  String get remoteSrcSearchLibrary => 'Buscar en la biblioteca';

  @override
  String get remoteSrcSearchHint => 'Buscar artistas, álbumes, canciones…';

  @override
  String get remoteSrcSearchClear => 'Borrar búsqueda';

  @override
  String get remoteSrcNoSearchResults => 'No se encontraron resultados.';

  @override
  String get remoteSrcArtistsHeader => 'Artistas';

  @override
  String get remoteSrcAlbumsHeader => 'Álbumes';

  @override
  String get remoteSrcSongsHeader => 'Canciones';

  @override
  String get remoteSrcCacheTitle => 'Audio en caché';

  @override
  String get remoteSrcCacheBody =>
      'Los archivos que reproduces se guardan para una búsqueda rápida.';

  @override
  String get remoteSrcClearCache => 'Borrar caché';

  @override
  String get remoteSrcClearCacheTooltip => 'Eliminar audio en caché';

  @override
  String get remoteSrcCacheCleared => 'Audio en caché eliminado.';

  @override
  String get remoteSrcCalculating => 'Calculando…';

  @override
  String get remoteSrcUpnpTitle => 'Servidores multimedia UPnP';

  @override
  String get remoteSrcUpnpIntro =>
      'Encuentra un servidor multimedia DLNA en esta red y explóralo aquí.';

  @override
  String get remoteSrcUpnpSearch => 'Buscar servidores';

  @override
  String get remoteSrcUpnpSearching => 'Buscando servidores multimedia…';

  @override
  String get remoteSrcUpnpNone => 'No se encontró ningún servidor multimedia';

  @override
  String get remoteSrcUpnpUse => 'Usar este servidor';

  @override
  String get remoteSrcUpnpFailed =>
      'No se pudieron descubrir servidores multimedia. Comprueba que este dispositivo esté en la misma red.';

  @override
  String get remoteSrcDeleteTitle => '¿Eliminar esta fuente?';

  @override
  String get remoteSrcDeleteBody =>
      'También se eliminarán su contraseña guardada y el audio en caché.';

  @override
  String get remoteSrcKindWebdavDesc => 'Nextcloud, ownCloud, Apache mod_dav';

  @override
  String get remoteSrcKindFtpDesc => 'Servidores FTP estándar y routers';

  @override
  String get remoteSrcKindSmbDesc =>
      'Recursos compartidos de Windows y Samba (solo Android)';

  @override
  String get remoteSrcKindSubsonicDesc =>
      'Navidrome, Airsonic, Gonic y otros servidores Subsonic';

  @override
  String get remoteSrcKindUpnpDesc =>
      'Servidores multimedia DLNA descubiertos en tu red';

  @override
  String remoteSrcConnectedInMs(int milliseconds) {
    return 'Conectado en $milliseconds ms';
  }

  @override
  String remoteSrcDeleteConfirmTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String get audioProfScreenTitle => 'Perfiles de audio';

  @override
  String get audioProfCaptureAction => 'Guardar configuración actual';

  @override
  String get audioProfImportAction => 'Importar';

  @override
  String get audioProfRefreshTooltip => 'Recargar perfiles';

  @override
  String get audioProfDeviceLabelPrefix => 'Dispositivo actual';

  @override
  String get audioProfDeviceUnknown =>
      'No se detectó ningún dispositivo de salida';

  @override
  String get audioProfCaptureDialogTitle => 'Nombrar este perfil';

  @override
  String get audioProfCaptureDialogMessage =>
      'Guarda los ajustes actuales de EQ, DSP, salida y bit-perfect en un archivo que puedes compartir.';

  @override
  String get audioProfCaptureDialogHint => 'p. ej. USB DAC - neutro';

  @override
  String get audioProfCaptureConfirm => 'Guardar';

  @override
  String get audioProfNameRequired => 'Introduce un nombre para el perfil.';

  @override
  String get audioProfCaptureSaved => 'Perfil guardado.';

  @override
  String get audioProfCaptureFailed => 'Error al guardar el perfil.';

  @override
  String get audioProfImportSaved => 'Perfil importado.';

  @override
  String get audioProfImportFailed =>
      'No se pudo importar ese archivo de perfil.';

  @override
  String get audioProfImportMissing => 'Ese archivo ya no existe.';

  @override
  String get audioProfApplyConfirm => 'Aplicar';

  @override
  String get audioProfApplyDialogTitle => '¿Aplicar perfil?';

  @override
  String get audioProfApplyFailed => 'Error al aplicar el perfil.';

  @override
  String get audioProfApplyTooltip => 'Aplicar perfil';

  @override
  String get audioProfShareTooltip => 'Compartir perfil';

  @override
  String get audioProfDeleteTooltip => 'Eliminar perfil';

  @override
  String get audioProfDefaultTooltip => 'Perfil predeterminado';

  @override
  String get audioProfDefaultDialogTitle => 'Perfil predeterminado';

  @override
  String get audioProfDefaultDialogMessage =>
      'Elige el perfil marcado como predeterminado para este dispositivo. Borrarlo deja tus ajustes actuales intactos.';

  @override
  String get audioProfDefaultNone => 'Sin predeterminado';

  @override
  String get audioProfDefaultSaved => 'Perfil predeterminado guardado.';

  @override
  String get audioProfDefaultCleared => 'Perfil predeterminado borrado.';

  @override
  String get audioProfDefaultMissing =>
      'Ese perfil ya no está disponible en este dispositivo.';

  @override
  String get audioProfDefaultBadge => 'Perfil predeterminado';

  @override
  String get audioProfCancelAction => 'Cancelar';

  @override
  String get audioProfDeleteConfirm => 'Eliminar';

  @override
  String get audioProfDeleteDialogTitle => '¿Eliminar perfil?';

  @override
  String get audioProfDeleted => 'Perfil eliminado.';

  @override
  String get audioProfDeleteFailed => 'Error al eliminar el perfil.';

  @override
  String get audioProfShareFailed => 'Error al compartir el perfil.';

  @override
  String get audioProfEmptyTitle => 'Aún no hay perfiles de audio';

  @override
  String get audioProfEmptySubtitle =>
      'Guarda tu configuración actual para reutilizarla en otro dispositivo o auriculares.';

  @override
  String get audioProfErrorTitle => 'No se pudieron cargar los perfiles';

  @override
  String get audioProfErrorSubtitle =>
      'Es posible que el almacenamiento de la app no esté disponible. Inténtalo en un momento.';

  @override
  String get audioProfRetry => 'Reintentar';

  @override
  String get audioProfFormatCorrupt =>
      'Este archivo no es un perfil de audio válido de Pulsr.';

  @override
  String get audioProfFormatMissingVersion =>
      'Al perfil le falta su versión de formato.';

  @override
  String get audioProfFormatTooLarge =>
      'El archivo de perfil supera el límite de 512 KB.';

  @override
  String get audioProfFormatTooManyValues =>
      'El perfil contiene más de 200 ajustes.';

  @override
  String get audioProfFormatEmptyKey =>
      'El perfil contiene un nombre de ajuste vacío.';

  @override
  String get audioProfFormatInvalidId =>
      'El identificador del perfil no es válido.';

  @override
  String get audioProfStoreFailed => 'No se pudo guardar el perfil.';

  @override
  String audioProfApplyDialogBody(String name) {
    return 'Esto reemplaza tus ajustes de audio actuales por «$name». Primero se guarda automáticamente una copia de seguridad para poder revertir si falla parcialmente.';
  }

  @override
  String get audioProfApplyDoneOne => 'Se aplicó 1 ajuste.';

  @override
  String audioProfApplyDoneMany(int count) {
    return 'Se aplicaron $count ajustes.';
  }

  @override
  String audioProfApplyDoneWithSkippedOne(String appliedMessage) {
    return '$appliedMessage Se omitió 1 ajuste no compatible.';
  }

  @override
  String audioProfApplyDoneWithSkippedMany(String appliedMessage, int skipped) {
    return '$appliedMessage Se omitieron $skipped ajustes no compatibles.';
  }

  @override
  String get audioProfApplyFailedRolledBackOne =>
      'No se pudo escribir un ajuste; se restauraron tus ajustes anteriores.';

  @override
  String audioProfApplyFailedRolledBackMany(int failed) {
    return 'No se pudieron escribir $failed ajustes; se restauraron tus ajustes anteriores.';
  }

  @override
  String get audioProfApplyFailedRollbackIncompleteOne =>
      'No se pudo escribir un ajuste y no se pudieron restaurar por completo los ajustes anteriores.';

  @override
  String audioProfApplyFailedRollbackIncompleteMany(int failed) {
    return 'No se pudieron escribir $failed ajustes y no se pudieron restaurar por completo los ajustes anteriores.';
  }

  @override
  String get audioProfImportSavedSkippedOne =>
      'Perfil importado. Se omitió 1 ajuste no compatible.';

  @override
  String audioProfImportSavedSkippedMany(int skipped) {
    return 'Perfil importado. Se omitieron $skipped ajustes no compatibles.';
  }

  @override
  String audioProfDeleteDialogBody(String name) {
    return '«$name» se eliminará de este dispositivo. Esta acción no se puede deshacer.';
  }

  @override
  String audioProfShareText(String name) {
    return 'Perfil de audio de Pulsr: $name';
  }

  @override
  String get audioProfSummaryOne => '1 ajuste';

  @override
  String audioProfSummaryMany(int settings) {
    return '$settings ajustes';
  }

  @override
  String audioProfBackupOf(String name) {
    return 'Antes de $name';
  }

  @override
  String audioProfFormatNewerVersion(int version) {
    return 'Este perfil usa el formato $version, más reciente que el admitido por esta versión. Actualiza Pulsr para importarlo.';
  }

  @override
  String audioProfFormatInvalidVersionNumber(int version) {
    return 'El formato $version no es una versión de perfil compatible.';
  }

  @override
  String audioProfFormatInvalidValue(String key) {
    return 'El ajuste «$key» tiene un valor que esta versión no puede leer.';
  }

  @override
  String get usbErgoScreenTitle => 'Ergonomía USB';

  @override
  String get usbErgoSectionDevice => 'DAC conectado';

  @override
  String get usbErgoSectionQuirks => 'Ajustes del dispositivo';

  @override
  String get usbErgoSectionDiagnostics => 'Diagnóstico';

  @override
  String get usbErgoSectionJson => 'JSON del perfil';

  @override
  String get usbErgoJsonHint =>
      'Cópialo o compártelo para reproducir la configuración en otro dispositivo.';

  @override
  String get usbErgoNoDeviceTitle => 'No hay ningún DAC USB conectado';

  @override
  String get usbErgoNoDeviceSubtitle =>
      'Conecta un dispositivo de audio USB para editar sus ajustes.';

  @override
  String get usbErgoRefreshAction => 'Comprobar de nuevo';

  @override
  String get usbErgoUnknownDevice => 'USB DAC';

  @override
  String get usbErgoHidTitle => 'Teclas multimedia HID';

  @override
  String get usbErgoHidHint =>
      'Lee reproducir/pausar, saltar y volumen desde los botones del DAC.';

  @override
  String get usbErgoAudioSectionTitle => 'Ajustes de transporte de audio';

  @override
  String get usbErgoAudioSectionHint =>
      'Se aplica solo a la ruta USB directa. Los valores que alteran la semántica bit-perfect se informan en el estado del flujo.';

  @override
  String get usbErgoForce16Title => 'Forzar salida de 16 bits';

  @override
  String get usbErgoForce16Hint =>
      'Trunca fuentes de mayor profundidad; el flujo ya no puede considerarse bit-perfect.';

  @override
  String get usbErgoAltResetTitle =>
      'Restablecer ajuste alternativo al detener';

  @override
  String get usbErgoAltResetHint =>
      'Devuelve el DAC al ajuste alternativo 0 antes de liberar la interfaz.';

  @override
  String get usbErgoDisableFeedbackTitle => 'Ignorar punto de retorno';

  @override
  String get usbErgoDisableFeedbackHint =>
      'Para DAC con flujo de retorno defectuoso; la deriva se compensa automáticamente.';

  @override
  String get usbErgoUac1ReassertTitle => 'Reafirmar frecuencia UAC1';

  @override
  String get usbErgoUac1ReassertHint =>
      'Vuelve a escribir la frecuencia de muestreo tras seleccionar el ajuste alternativo.';

  @override
  String get usbErgoDisableClockSwitchTitle => 'No programar el reloj UAC2';

  @override
  String get usbErgoDisableClockSwitchHint =>
      'El DAC mantiene su propio reloj; no se puede verificar bit-perfect.';

  @override
  String get usbErgoSilenceLabel => 'Silencio antes de iniciar (ms)';

  @override
  String get usbErgoTransferSizeLabel =>
      'Tamaño de transferencia (bytes, 0 = auto)';

  @override
  String get usbErgoBufferLabel => 'Objetivo de búfer (ms, 0 = auto)';

  @override
  String get usbErgoSelectorPinLabel => 'Pin selector de reloj (vacío = auto)';

  @override
  String get usbErgoVolumeCalibrationLabel =>
      'Calibración de volumen (dB, -24.0 a +24.0)';

  @override
  String get usbErgoNumberInvalid =>
      'Introduce un número dentro del rango permitido.';

  @override
  String get usbErgoProbeAction => 'Medir velocidad del bus';

  @override
  String get usbErgoProbeTooltip => 'Medir la velocidad del bus USB';

  @override
  String get usbErgoBusSpeedUnknown => 'Sin medir';

  @override
  String get usbErgoHidStatusLabel => 'Estado HID';

  @override
  String get usbErgoHidNotClaimed => 'No reclamado';

  @override
  String get usbErgoHidClaimed => 'Reclamado, controles multimedia listos';

  @override
  String get usbErgoHidClaimedNoConsumer => 'Reclamado, sin informe multimedia';

  @override
  String get usbErgoResetAltAction => 'Restablecer ajuste alternativo';

  @override
  String get usbErgoResetAltTooltip =>
      'Devolver el DAC al ajuste alternativo 0';

  @override
  String get usbErgoSaveAction => 'Guardar perfil';

  @override
  String get usbErgoSaveTooltip => 'Guardar este perfil de dispositivo';

  @override
  String get usbErgoDeleteAction => 'Eliminar perfil';

  @override
  String get usbErgoDeleteTooltip => 'Eliminar este perfil de dispositivo';

  @override
  String get usbErgoExportTooltip => 'Exportar JSON';

  @override
  String get usbErgoCopyTooltip => 'Copiar JSON';

  @override
  String get usbErgoCopied => 'JSON del perfil copiado';

  @override
  String get usbErgoSaved => 'Perfil guardado y aplicado';

  @override
  String get usbErgoDeleted =>
      'Perfil eliminado, usando valores predeterminados';

  @override
  String get usbErgoActiveProfileLabel => 'Perfil activo';

  @override
  String get usbErgoNoProfileStored => 'Predeterminados (nada guardado)';

  @override
  String get usbErgoSaveFailed => 'No se pudo guardar el perfil.';

  @override
  String get usbErgoDeleteFailed => 'No se pudo eliminar el perfil.';

  @override
  String get usbErgoNoDeviceId =>
      'El DAC no informa IDs USB, por lo que no se puede guardar ningún perfil.';

  @override
  String get usbErgoApplyFailed => 'Falló la llamada nativa de ergonomía USB.';

  @override
  String get usbErgoBusSpeedUnavailable =>
      'Este dispositivo no informa la velocidad del bus.';

  @override
  String get usbErgoResetAltFailed =>
      'Error al restablecer el ajuste alternativo.';

  @override
  String get usbErgoExportUnavailable =>
      'La exportación no está disponible en esta pantalla.';

  @override
  String get diagScreenTitle => 'Diagnóstico';

  @override
  String get diagRefreshTooltip => 'Actualizar diagnóstico';

  @override
  String get diagRetry => 'Reintentar';

  @override
  String get diagBuildModeDebug => 'depuración';

  @override
  String get diagBuildModeProfile => 'perfilado';

  @override
  String get diagBuildModeRelease => 'lanzamiento';

  @override
  String get diagDeviceTitle => 'Dispositivo de salida';

  @override
  String get diagDeviceUnknown => 'Dispositivo de salida desconocido';

  @override
  String get diagUsbUnavailable => 'Diagnóstico USB no disponible';

  @override
  String get diagPathsTitle => 'Rutas de salida';

  @override
  String get diagPathsNativeNotReported => 'no-informado-nativo';

  @override
  String get diagPathsUnavailable =>
      'El motor nativo de esta compilación no informa contadores xrun. Los ceros abajo significan «no medido», no «sin cortes».';

  @override
  String get diagDspTitle => 'Etapas DSP';

  @override
  String get diagDspNone => 'No hay etapas DSP activadas';

  @override
  String get diagSafeModeTitle => 'Modo seguro';

  @override
  String get diagSafeModeOn => 'El modo seguro está activo';

  @override
  String get diagSafeModeOff => 'El modo seguro está desactivado';

  @override
  String get diagSafeModeReset => 'Restablecer modo seguro';

  @override
  String get diagSafeModeEnter => 'Activar modo seguro';

  @override
  String get diagSafeModeExit => 'Salir del modo seguro';

  @override
  String get diagSafeModeEntered =>
      'El modo seguro está activado. AAudio, el volumen USB y bit-perfect estricto están desactivados.';

  @override
  String get diagSafeModeExited =>
      'El modo seguro está desactivado. Se restauraron tus ajustes de salida anteriores.';

  @override
  String get diagSafeModeResetDone => 'Se restableció el modo seguro.';

  @override
  String get diagSafeModeResetFailed => 'Error al restablecer el modo seguro.';

  @override
  String get diagSafeModePersistFailed =>
      'No se pudo guardar el estado del modo seguro.';

  @override
  String get diagLogsTitle => 'Registro reciente';

  @override
  String get diagLogsEmpty => 'Aún no hay entradas de registro almacenadas.';

  @override
  String get diagExportAction => 'Exportar paquete';

  @override
  String get diagExportFailed => 'Error al exportar el paquete de diagnóstico.';

  @override
  String get diagShareText => 'Paquete de diagnóstico de Pulsr';

  @override
  String get diagSelfTestAction => 'Volver a ejecutar autoprueba';

  @override
  String get diagSelfTestRunning => 'Ejecutando la autoprueba...';

  @override
  String get diagErrorTitle => 'Diagnóstico no disponible';

  @override
  String get diagErrorSubtitle =>
      'No se pudo generar el paquete. Reintenta en un momento.';

  @override
  String diagAppSummary(String version, String platform, String mode) {
    return 'Pulsr $version - $platform - compilación $mode';
  }

  @override
  String diagCounterSummary(int xruns, int underruns) {
    return 'xruns $xruns - subdesbordamientos $underruns';
  }

  @override
  String get diagCountersReported => 'Informado por el motor nativo';

  @override
  String get diagCountersNotReported => 'No informado por el motor nativo';

  @override
  String diagDspSummary(int enabled, int total) {
    return '$enabled de $total etapas activadas';
  }

  @override
  String get diagSafeModeFailuresOne => '1 fallo de salida consecutivo';

  @override
  String diagSafeModeFailuresMany(int count) {
    return '$count fallos de salida consecutivos';
  }

  @override
  String diagSafeModeThreshold(int threshold) {
    return 'Vuelve al modo seguro tras $threshold fallos consecutivos.';
  }

  @override
  String diagSafeModeFallbackDescription(String device, int failures) {
    return 'Se desactivaron la salida directa AAudio, el volumen por hardware USB y bit-perfect estricto, y se cambió DSD a PCM para $device tras $failures fallos de salida consecutivos.';
  }

  @override
  String diagSelfTestPassed(int sections, int elapsedMs) {
    return 'Autoprueba superada: $sections secciones recopiladas en $elapsedMs ms.';
  }

  @override
  String diagSelfTestFailed(String message) {
    return 'Error en la autoprueba: $message';
  }

  @override
  String get onboardingStartListening => 'Empezar a escuchar';

  @override
  String quranAyahsCount(int count) {
    return '$count aleyas';
  }

  @override
  String quranAyahProgress(int current, int total) {
    return 'Aleya $current / $total';
  }

  @override
  String quranVersesCount(int count) {
    return '$count versículos';
  }

  @override
  String get dspTools => 'Herramientas DSP';

  @override
  String syncPipelineFramesDetail(int frames, String khz) {
    return '$frames cuadros @ $khz kHz';
  }

  @override
  String syncUsbUnderrunsOverrunsDetail(int underruns, int overruns) {
    return 'Subdesbordamientos: $underruns | Desbordamientos: $overruns';
  }

  @override
  String get vdcInvalidFile => 'Archivo no válido o inaccesible';

  @override
  String get vdcInvalidFileSize =>
      'Tamaño de archivo no válido (debe ser > 0 y < 2 MB)';

  @override
  String get lyricsSourceExternalLrc => 'Archivo LRC';

  @override
  String annFromYear(int year) {
    return 'de $year';
  }

  @override
  String annTrackNumber(int number) {
    return 'pista $number';
  }

  @override
  String quranAyahRange(int start, int end) {
    return 'Aleya $start-$end';
  }

  @override
  String get ringtoneAndroidOnly =>
      'La configuración de tono de llamada solo es compatible en Android';

  @override
  String get onboardingHiResSampleSpec => '24 bits / 192 kHz • FLAC';

  @override
  String get rcStartMultiPoint => 'Iniciar calibración de 3 puntos';

  @override
  String get discordStatusActiveTrack => 'Activo • Mostrando la pista actual';

  @override
  String get discordStatusConfiguredTap => 'Configurado • Toca para activar';

  @override
  String get discordActiveBadge => 'ACTIVO';

  @override
  String get settingsCanvasTitle => 'Spotify Canvas / Portada animada';

  @override
  String get settingsCanvasSubtitle =>
      'Reproducir fondos de video en bucle para pistas compatibles (Spotify, Apple Music, Tidal)';

  @override
  String get settingsCanvasBackdropTitle =>
      'Fondo ambiental a pantalla completa';

  @override
  String get settingsCanvasBackdropSubtitle =>
      'Mostrar video en bucle difuminado detrás de los controles en lugar de dentro de la carátula';

  @override
  String crossfadeBlendDesc(String seconds) {
    return 'Las canciones se mezclarán durante $seconds segundos';
  }

  @override
  String get crossfadeDisabledDesc =>
      'Fundido cruzado desactivado (las canciones terminan de forma natural)';

  @override
  String get automixDetailedSubtitle =>
      'Sincronización inteligente de ritmo DJ, ajuste de tempo y alineación de compás';

  @override
  String get usbClockVerified => 'Reloj verificado';

  @override
  String get usbMuteDac => 'Silenciar DAC';

  @override
  String get usbUnmuteDac => 'Activar sonido del DAC';

  @override
  String get checkForUpdatesTitle => 'Buscar actualizaciones';

  @override
  String get checkForUpdatesSubtitle =>
      'Buscar nuevas versiones en las publicaciones de GitHub';

  @override
  String get settingsQuickControls => 'Controles rápidos';

  @override
  String get settingsDisableBlurTitle => 'Desactivar desenfoque';

  @override
  String get settingsDisableBlurSubtitle =>
      'Desactiva el desenfoque de fondo en pantallas y hojas para un rendimiento más fluido';
}
