/// Cover image widget for [PracticePosterWidget].
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/theme/generative_media_cover.dart';
import 'package:enjoy_player/features/player/application/local_thumbnail_provider.dart';
import 'package:enjoy_player/features/share_poster/domain/practice_poster_data.dart';

class PracticePosterCover extends StatefulWidget {
  const PracticePosterCover({super.key, required this.data, this.onCoverReady});

  final PracticePosterData data;
  final VoidCallback? onCoverReady;

  @override
  State<PracticePosterCover> createState() => _PracticePosterCoverState();
}

class _PracticePosterCoverState extends State<PracticePosterCover> {
  var _readyNotified = false;

  void _notifyReadyOnce() {
    if (_readyNotified) return;
    _readyNotified = true;
    widget.onCoverReady?.call();
  }

  Widget _coverFallback() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyReadyOnce();
    });
    return GenerativeMediaCover(
      seed: widget.data.coverSeed,
      isVideo: widget.data.isVideo,
    );
  }

  @override
  Widget build(BuildContext context) {
    const coverDecodeWidth = 912;
    final echoBytes = widget.data.echoCoverBytes;
    if (echoBytes != null && echoBytes.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _notifyReadyOnce();
      });
      return Image.memory(
        echoBytes,
        fit: BoxFit.cover,
        cacheWidth: coverDecodeWidth,
      );
    }

    return Consumer(
      builder: (context, ref, _) {
        final thumbAsync = ref.watch(
          localThumbnailFileProvider(widget.data.localThumbnailPath),
        );
        if (thumbAsync.isLoading) {
          return GenerativeMediaCover(
            seed: widget.data.coverSeed,
            isVideo: widget.data.isVideo,
          );
        }
        final file = thumbAsync.value;
        if (file != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _notifyReadyOnce();
          });
          return Image.file(
            file,
            fit: BoxFit.cover,
            cacheWidth: coverDecodeWidth,
          );
        }

        final url = widget.data.networkThumbnailUrl;
        if (url != null && url.isNotEmpty) {
          return CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            memCacheWidth: coverDecodeWidth,
            placeholder: (_, _) => GenerativeMediaCover(
              seed: widget.data.coverSeed,
              isVideo: widget.data.isVideo,
            ),
            errorWidget: (_, _, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _notifyReadyOnce();
              });
              return GenerativeMediaCover(
                seed: widget.data.coverSeed,
                isVideo: widget.data.isVideo,
              );
            },
            imageBuilder: (context, imageProvider) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _notifyReadyOnce();
              });
              return DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: imageProvider,
                    fit: BoxFit.cover,
                  ),
                ),
              );
            },
          );
        }

        return _coverFallback();
      },
    );
  }
}
