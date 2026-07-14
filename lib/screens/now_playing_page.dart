import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../controllers/music_library_controller.dart';
import '../theme/aurora_theme.dart';
import '../widgets/aurora_background.dart';
import '../widgets/track_artwork.dart';

class NowPlayingPage extends StatelessWidget {
  const NowPlayingPage({required this.controller, super.key});

  final MusicLibraryController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final track = controller.currentTrack;
        if (track == null) {
          return const SizedBox.shrink();
        }

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              const AuroraBackground(),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 650;
                    final artworkSize = math
                        .min(
                          constraints.maxWidth - 64,
                          constraints.maxHeight * (compact ? .32 : .41),
                        )
                        .clamp(compact ? 160.0 : 190.0, compact ? 235.0 : 330.0)
                        .toDouble();

                    return Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
                      child: Column(
                        children: [
                          _PlayerHeader(onClose: () => Navigator.of(context).pop()),
                          if (compact)
                            const SizedBox(height: 12)
                          else
                            const Spacer(flex: 2),
                          VinylDisc(
                            key: ValueKey(track.id),
                            isPlaying: controller.isPlaying,
                            size: artworkSize,
                            heroTag: 'now-playing-${track.id}',
                          ),
                          if (compact)
                            const SizedBox(height: 12)
                          else
                            const Spacer(flex: 2),
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.3,
                                ),
                          ),
                          SizedBox(height: compact ? 16 : 26),
                          _ProgressSection(controller: controller),
                          SizedBox(height: compact ? 6 : 12),
                          _PlaybackModeButton(controller: controller),
                          SizedBox(height: compact ? 4 : 10),
                          _PlaybackControls(controller: controller),
                          if (compact)
                            const SizedBox(height: 10)
                          else
                            const Spacer(),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlayerHeader extends StatelessWidget {
  const _PlayerHeader({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _GlassIconButton(
          icon: CupertinoIcons.chevron_down,
          onPressed: onClose,
          semanticLabel: '收起播放页',
        ),
        Expanded(
          child: Text(
            '正在播放',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AuroraColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        const SizedBox(width: 44),
      ],
    );
  }
}

class _ProgressSection extends StatelessWidget {
  const _ProgressSection({required this.controller});

  final MusicLibraryController controller;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: controller.positionStream,
      initialData: controller.position,
      builder: (context, snapshot) {
        final duration = controller.duration ?? Duration.zero;
        final position = snapshot.data ?? Duration.zero;
        final maxMillis = math.max(duration.inMilliseconds, 1).toDouble();
        final value = position.inMilliseconds.clamp(0, maxMillis.toInt()).toDouble();

        return Column(
          children: [
            Slider(
              value: value,
              max: maxMillis,
              onChanged: duration == Duration.zero
                  ? null
                  : (newValue) {
                      controller.seek(Duration(milliseconds: newValue.round()));
                    },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_formatDuration(position)),
                  Text('-${_formatDuration(_remaining(duration, position))}'),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Duration _remaining(Duration duration, Duration position) {
    return duration > position ? duration - position : Duration.zero;
  }
}

class _PlaybackControls extends StatelessWidget {
  const _PlaybackControls({required this.controller});

  final MusicLibraryController controller;

  @override
  Widget build(BuildContext context) {
    final loading = controller.isLoadingTrack;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CupertinoButton(
          padding: const EdgeInsets.all(12),
          onPressed: loading ? null : controller.playPrevious,
          child: const Icon(
            CupertinoIcons.backward_fill,
            color: AuroraColors.textPrimary,
            size: 33,
          ),
        ),
        const SizedBox(width: 26),
        CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: loading ? null : controller.togglePlayback,
          child: Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AuroraColors.goldGradient,
              boxShadow: [
                BoxShadow(
                  color: AuroraColors.gold.withValues(alpha: .32),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: loading
                ? const CupertinoActivityIndicator(
                    color: Color(0xFF251F15), radius: 13)
                : Icon(
                    controller.isPlaying
                        ? CupertinoIcons.pause_fill
                        : CupertinoIcons.play_fill,
                    color: const Color(0xFF251F15),
                    size: 34,
                  ),
          ),
        ),
        const SizedBox(width: 26),
        CupertinoButton(
          padding: const EdgeInsets.all(12),
          onPressed: loading ? null : controller.playNext,
          child: const Icon(
            CupertinoIcons.forward_fill,
            color: AuroraColors.textPrimary,
            size: 33,
          ),
        ),
      ],
    );
  }
}

class _PlaybackModeButton extends StatelessWidget {
  const _PlaybackModeButton({required this.controller});

  final MusicLibraryController controller;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (controller.playbackMode) {
      PlaybackMode.sequential => (CupertinoIcons.list_bullet, '顺序播放'),
      PlaybackMode.repeatOne => (CupertinoIcons.repeat_1, '单曲循环'),
      PlaybackMode.shuffle => (CupertinoIcons.shuffle, '随机播放'),
    };

    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size.zero,
      onPressed: controller.cyclePlaybackMode,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: AuroraColors.gold.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AuroraColors.gold.withValues(alpha: .28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AuroraColors.accent, size: 16),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AuroraColors.accent,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .3,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        child: GlassPanel(
          borderRadius: 22,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, color: AuroraColors.textPrimary, size: 19),
          ),
        ),
      ),
    );
  }
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
