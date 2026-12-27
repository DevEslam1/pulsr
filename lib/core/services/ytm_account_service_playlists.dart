part of 'ytm_account_service.dart';

extension _YtmAccountPlaylists on YtmAccountService {
  Future<List<YtmTrack>> _fetchLikedSongsImpl(
      {int maxTracks = kYtmMaxPlaylistTracks}) async {
    try {
      await _maybeHydrateNativeCookies();

      final headers = _buildHeaders();
      final orderedBrowseIds = {
        if (_cachedLikedSongsBrowseId != null) _cachedLikedSongsBrowseId!,
        'VLLM',
        'FEmusic_liked_videos',
        'FEmusic_liked_tracks',
        'LM',
        'VLSE',
      }.toList();

      for (final bId in orderedBrowseIds) {
        try {
          final body = jsonEncode({
            'context': _buildClientContext('WEB_REMIX'),
            'browseId': bId,
          });

          final response = await _postWithRetry(
            Uri.parse('${YtmAccountService._innertubeBrowseUrl}&key=$_apiKey'),
            headers: headers,
            body: body,
          );

          debugPrint(
              '[YTM_ACCOUNT] Liked songs query $bId: HTTP ${response.statusCode}, body length=${response.body.length}');

          if (response.statusCode == 200) {
            var json = jsonDecode(response.body) as Map<String, dynamic>;
            if (_isUnauthenticatedResponse(json)) {
              debugPrint(
                  '[YTM_ACCOUNT] Liked songs returned unauthenticated on $bId, trying next candidate');
              continue;
            }

            _harvestSessionState(json);
            final tracks = _parsePlaylistTracks(json);
            debugPrint(
                '[YTM_ACCOUNT] Liked songs query $bId parsed ${tracks.length} tracks'
                ' (top-level keys: ${json.keys.take(8).join(', ')})');

            if (tracks.isEmpty) {
              debugPrint(
                  '[YTM_ACCOUNT] Liked songs query $bId returned 0 tracks '
                  '(${response.body.length} B, keys: ${json.keys.take(8).join(', ')})');
              // YouTube Music frequently delivers the liked-songs list only via
              // continuation — the initial browse response is a header shell.
              final initToken = _extractPlaylistContinuationToken(json);
              if (initToken != null && initToken.isNotEmpty) {
                debugPrint(
                    '[YTM_ACCOUNT] Initial browse had 0 tracks but continuation found, fetching...');
                final contBody = jsonEncode({
                  'context': _buildClientContext('WEB_REMIX'),
                  'continuation': initToken,
                });
                final contRes = await _postWithRetry(
                  Uri.parse(
                      '${YtmAccountService._innertubeBrowseUrl}&key=$_apiKey'),
                  headers: headers,
                  body: contBody,
                );
                if (contRes.statusCode == 200) {
                  final contJson =
                      jsonDecode(contRes.body) as Map<String, dynamic>;
                  final contTracks = _parsePlaylistTracks(contJson);
                  debugPrint(
                      '[YTM_ACCOUNT] Browse initial continuation parsed ${contTracks.length} tracks');
                  if (contTracks.isNotEmpty) {
                    tracks.addAll(contTracks);
                    // Continue pagination from the continuation response,
                    // not the header shell (its token is already consumed).
                    json = contJson;
                  } else {
                    debugPrint(
                        '[YTM_ACCOUNT] Continuation body returned 0 tracks '
                        '(${contRes.body.length} B, keys: ${contJson.keys.take(8).join(', ')})');
                  }
                }
              }
            }

            if (tracks.isNotEmpty) {
              _cachedLikedSongsBrowseId = bId;
              final allTracks = List<YtmTrack>.from(tracks);
              // NOTE: when the initial browse was a header shell, `tracks`
              // already contains the first continuation page. `currentJson`
              // must continue from the last continuation response, otherwise
              // pagination replays the consumed token and stalls on duplicates.
              // `json` is reassigned below when that path is taken.
              var currentJson = json;

              final seenVideoIds = tracks.map((t) => t.videoId).toSet();

              // Fetch continuation pages until maxTracks is satisfied.
              var pageCount = 0;
              const maxPages = 100;
              var consecutiveEmptyPages = 0;
              while (allTracks.length < maxTracks && pageCount < maxPages) {
                pageCount++;
                try {
                  final ctoken = _extractPlaylistContinuationToken(currentJson);
                  if (ctoken == null || ctoken.isEmpty) break;

                  final contBody = jsonEncode({
                    'context': _buildClientContext('WEB_REMIX'),
                    'continuation': ctoken,
                  });

                  final contResponse = await _postWithRetry(
                    Uri.parse(
                        '${YtmAccountService._innertubeBrowseUrl}&key=$_apiKey'),
                    headers: headers,
                    body: contBody,
                  );

                  if (contResponse.statusCode == 200) {
                    currentJson =
                        jsonDecode(contResponse.body) as Map<String, dynamic>;
                    final contTracks = _parsePlaylistTracks(currentJson);
                    final newTracks = contTracks
                        .where((t) => seenVideoIds.add(t.videoId))
                        .toList();
                    if (newTracks.isEmpty) {
                      consecutiveEmptyPages++;
                      if (consecutiveEmptyPages >= 3) break;
                      continue;
                    }
                    consecutiveEmptyPages = 0;
                    allTracks.addAll(newTracks);
                  } else {
                    break;
                  }
                } catch (e) {
                  debugPrint(
                      '[YTM_ACCOUNT] Liked songs continuation error on page $pageCount: $e');
                  break;
                }
              }
              if (pageCount >= maxPages) {
                debugPrint(
                    '[YTM_ACCOUNT] Hit max continuation pages ($maxPages)');
              }

              return allTracks.take(maxTracks).toList();
            }
          }
        } catch (e) {
          if (e is YtmException && e.isAuth) rethrow;
          debugPrint('[YTM_ACCOUNT] Liked songs fetch failed for $bId: $e');
          if (e is YtmException &&
              (e.isBotBlocked || e.isThrottled || e.isIpBlocked)) {
            break;
          }
        }
      }

      final breaker =
          getIt.isRegistered<YtmService>() ? getIt<YtmService>().breaker : null;
      final isBlocked = breaker != null &&
          (!breaker.shouldAllow(YtmBlockSignal.botChallenge) ||
              !breaker.shouldAllow(YtmBlockSignal.rateLimited) ||
              !breaker.shouldAllow(YtmBlockSignal.ipBlocked));

      if (!isBlocked) {
        // Try /next with playlistId: 'LM' / 'VLLM' (YouTube Music Queue / Liked playlist endpoint)
        final nextPlaylistIds = ['LM', 'VLLM', 'FEmusic_liked_videos'];
        for (final pId in nextPlaylistIds) {
          try {
            final body = jsonEncode({
              'context': _buildClientContext('WEB_REMIX'),
              'playlistId': pId,
              'enablePersistentPlaylistPanel': true,
              'isAudioOnly': true,
            });
            final response = await _postWithRetry(
              Uri.parse(
                  'https://music.youtube.com/youtubei/v1/next?prettyPrint=false&key=$_apiKey'),
              headers: headers,
              body: body,
            );
            debugPrint(
                '[YTM_ACCOUNT] Next endpoint query $pId: HTTP ${response.statusCode}, length=${response.body.length}');
            if (response.statusCode == 200) {
              final json = jsonDecode(response.body) as Map<String, dynamic>;
              final tracks = _parseInnertubePlaylistTracks(json);
              debugPrint(
                  '[YTM_ACCOUNT] Next endpoint query $pId parsed ${tracks.length} tracks');
              if (tracks.isNotEmpty) {
                return tracks.take(maxTracks).toList();
              } else {
                debugPrint('[YTM_ACCOUNT] Next endpoint $pId parsed nothing '
                    '(${response.body.length} B, keys: ${json.keys.take(8).join(', ')})');
              }
            }
          } catch (e) {
            debugPrint('[YTM_ACCOUNT] Next endpoint query error for $pId: $e');
            if (e is YtmException &&
                (e.isBotBlocked || e.isThrottled || e.isIpBlocked)) {
              break;
            }
          }
        }

        // Fallback: discover Liked Songs playlist directly from user's account library
        try {
          final playlists = await fetchAccountPlaylists();
          debugPrint(
              '[YTM_ACCOUNT] Discovered ${playlists.length} account playlists for liked songs resolution');
          for (final p in playlists) {
            final lowerTitle = p.title.toLowerCase();
            final isLiked = p.playlistId.contains('LM') ||
                lowerTitle.contains('like') ||
                lowerTitle.contains('aimé') ||
                lowerTitle.contains('favori') ||
                lowerTitle.contains('j\'aime') ||
                lowerTitle.contains('liebling');
            if (isLiked) {
              debugPrint(
                  '[YTM_ACCOUNT] Found Liked Music playlist in account: ${p.playlistId} (${p.title})');
              final candidateIds = [p.playlistId, 'VL${p.cleanPlaylistId}'];
              for (final cId in candidateIds) {
                final body = jsonEncode({
                  'context': _buildClientContext('WEB_REMIX'),
                  'browseId': cId,
                });
                final res = await _postWithRetry(
                  Uri.parse(
                      '${YtmAccountService._innertubeBrowseUrl}&key=$_apiKey'),
                  headers: headers,
                  body: body,
                );
                if (res.statusCode == 200) {
                  final json = jsonDecode(res.body) as Map<String, dynamic>;
                  final tracks = _parseInnertubePlaylistTracks(json);
                  if (tracks.isNotEmpty) {
                    return tracks.take(maxTracks).toList();
                  }
                }
              }
            }
          }
        } catch (e) {
          debugPrint(
              '[YTM_ACCOUNT] Account playlists liked resolution error: $e');
        }

        // Try Native Kotlin Innertube browse with full WebView cookie jar
        try {
          debugPrint(
              '[YTM_ACCOUNT] Attempting Native Kotlin Innertube fallback for liked songs...');
          final ytmService = _ytmService;
          final nativeTracks = ytmService == null
              ? const <YtmTrack>[]
              : await ytmService.getPlaylistTracks('VLLM', limit: maxTracks);
          if (nativeTracks.isNotEmpty) {
            debugPrint(
                '[YTM_ACCOUNT] Native Kotlin fallback returned ${nativeTracks.length} liked songs');
            return nativeTracks.take(maxTracks).toList();
          }
        } catch (e) {
          debugPrint('[YTM_ACCOUNT] Native Kotlin fallback failed: $e');
        }
      }

      return [];
    } catch (e) {
      rethrow;
    }
  }

  Map<String, String?> _extractPlaylistHeaderInfo(Map<String, dynamic> root) {
    String? title;
    String? author;
    String? artwork;

    void checkHeaderNode(Map<String, dynamic> header) {
      if (title == null) {
        if (header['title'] is String) {
          final t = (header['title'] as String).trim();
          if (t.isNotEmpty && t != 'YouTube Playlist' && t != 'Playlist') {
            title = t;
          }
        } else if (header['title'] is Map) {
          final titleObj = header['title'] as Map<String, dynamic>;
          final titleRuns = titleObj['runs'] as List<dynamic>?;
          if (titleRuns != null && titleRuns.isNotEmpty) {
            final t =
                titleRuns.map((r) => r['text']?.toString() ?? '').join().trim();
            if (t.isNotEmpty && t != 'YouTube Playlist' && t != 'Playlist') {
              title = t;
            }
          }
          if (title == null && titleObj['simpleText'] != null) {
            final t = titleObj['simpleText'].toString().trim();
            if (t.isNotEmpty && t != 'YouTube Playlist' && t != 'Playlist') {
              title = t;
            }
          }
          if (title == null && titleObj['text'] != null) {
            final t = titleObj['text'].toString().trim();
            if (t.isNotEmpty && t != 'YouTube Playlist' && t != 'Playlist') {
              title = t;
            }
          }
        }
      }

      // Prioritize straplineTextOne / straplineText / owner as they contain the actual author/creator
      final straplineRuns = (header['straplineTextOne']?['runs'] ??
          header['straplineText']?['runs'] ??
          header['strapline']?['runs'] ??
          header['owner']?['runs'] ??
          header['shortBylineText']?['runs']) as List<dynamic>?;
      if (straplineRuns != null && straplineRuns.isNotEmpty && author == null) {
        final text = straplineRuns
            .map((r) => r['text']?.toString().trim() ?? '')
            .where((t) => t.isNotEmpty && t != '•' && t != '·')
            .join(' ');
        if (text.isNotEmpty) author = text;
      }

      final subRuns = (header['subtitle']?['runs'] ??
          header['secondSubtitle']?['runs']) as List<dynamic>?;
      if (subRuns != null && subRuns.isNotEmpty && author == null) {
        // Filter out metadata keywords like "Playlist", "Public", "Private", "Unlisted", or 4-digit years
        final filteredRuns = subRuns.where((r) {
          final t = r['text']?.toString().trim() ?? '';
          final lower = t.toLowerCase();
          return t.isNotEmpty &&
              t != '•' &&
              t != '·' &&
              lower != 'playlist' &&
              lower != 'public' &&
              lower != 'private' &&
              lower != 'unlisted' &&
              !RegExp(r'^\d{4}$').hasMatch(t);
        }).toList();

        if (filteredRuns.isNotEmpty) {
          author = filteredRuns
              .map((r) => r['text']?.toString().trim() ?? '')
              .join(' ');
        } else {
          final text = subRuns
              .map((r) => r['text']?.toString().trim() ?? '')
              .where((t) => t.isNotEmpty && t != '•' && t != '·')
              .join(' ');
          if (text.isNotEmpty) author = text;
        }
      }

      final thumbRenderer = header['thumbnail']
              ?['croppedSquareThumbnailRenderer'] ??
          header['thumbnail']?['musicThumbnailRenderer'];
      final thumbs = (thumbRenderer?['thumbnail']?['thumbnails'] ??
          header['thumbnail']?['thumbnails']) as List<dynamic>?;
      if (thumbs != null && thumbs.isNotEmpty && artwork == null) {
        artwork = thumbs.last['url'] as String?;
      }
    }

    void traverse(dynamic node) {
      if (node is Map<String, dynamic>) {
        const headerKeys = [
          'musicDetailHeaderRenderer',
          'musicResponsiveHeaderRenderer',
          'musicVisualHeaderRenderer',
          'musicHeaderRenderer',
          'playlistHeaderRenderer',
          'playlistPanelRenderer',
          'playlistPanelHeaderRenderer',
        ];
        for (final k in headerKeys) {
          if (node.containsKey(k) && node[k] is Map<String, dynamic>) {
            checkHeaderNode(node[k] as Map<String, dynamic>);
          }
        }
        if (node.containsKey('musicEditablePlaylistDetailHeaderRenderer')) {
          final ed = node['musicEditablePlaylistDetailHeaderRenderer']
              as Map<String, dynamic>;
          final inner = ed['header']?['musicResponsiveHeaderRenderer']
              as Map<String, dynamic>?;
          if (inner != null) checkHeaderNode(inner);
        }
        for (final entry in node.entries) {
          if (entry.key.endsWith('HeaderRenderer') &&
              entry.value is Map<String, dynamic>) {
            checkHeaderNode(entry.value as Map<String, dynamic>);
          }
        }
        for (final v in node.values) {
          traverse(v);
        }
      } else if (node is List) {
        for (final item in node) {
          traverse(item);
        }
      }
    }

    traverse(root);
    return {'title': title, 'author': author, 'artwork': artwork};
  }
}
