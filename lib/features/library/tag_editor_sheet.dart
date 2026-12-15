import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/scanner/tag_editor_service.dart';
import 'track_action_sheet.dart';

/// Opens a Stitch-styled Daylight & Smoked Charcoal modal bottom sheet for
/// editing ID3 / container audio metadata tags on [track].
///
/// Returns the resulting [TagSaveResult] if the user saved changes, or `null`
/// if dismissed.
Future<TagSaveResult?> showTagEditorSheet(
  BuildContext context,
  WidgetRef ref,
  Track track,
) {
  return showModalBottomSheet<TagSaveResult>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (sheetContext) => _TagEditorSheet(
      track: track,
      parentContext: context,
      ref: ref,
    ),
  );
}

class _TagEditorSheet extends StatefulWidget {
  const _TagEditorSheet({
    required this.track,
    required this.parentContext,
    required this.ref,
  });

  final Track track;
  final BuildContext parentContext;
  final WidgetRef ref;

  @override
  State<_TagEditorSheet> createState() => _TagEditorSheetState();
}

class _TagEditorSheetState extends State<_TagEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _albumController;
  late final TextEditingController _albumArtistController;
  late final TextEditingController _trackNumberController;
  late final TextEditingController _discNumberController;
  late final TextEditingController _yearController;
  late final TextEditingController _genreController;

  bool _saving = false;
  bool _yearTouched = false;
  bool _genreTouched = false;
  String? _errorMessage;
  bool _canWriteToDisk = false;
  String? _fileBasename;

  @override
  void initState() {
    super.initState();
    final track = widget.track;
    _titleController = TextEditingController(text: track.title);
    _artistController = TextEditingController(text: track.artist);
    _albumController = TextEditingController(text: track.album);
    _albumArtistController = TextEditingController(
      text: track.albumArtist ?? '',
    );
    _trackNumberController = TextEditingController(
      text: track.trackNumber != null ? track.trackNumber.toString() : '',
    );
    _discNumberController = TextEditingController(
      text: track.discNumber != null ? track.discNumber.toString() : '',
    );
    _yearController = TextEditingController();
    _genreController = TextEditingController();

    final rawPath = track.filePath?.trim();
    if (!track.isDemo && rawPath != null && rawPath.isNotEmpty) {
      _fileBasename = p.basename(rawPath);
      try {
        _canWriteToDisk = File(rawPath).existsSync();
      } catch (_) {
        _canWriteToDisk = false;
      }
    }

    _hydrateExtendedTags();
  }

  Future<void> _hydrateExtendedTags() async {
    try {
      final initial = await widget.ref
          .read(tagEditorServiceProvider)
          .loadInitialTags(widget.track);
      if (!mounted) return;

      if (!_yearTouched &&
          _yearController.text.isEmpty &&
          initial.year != null) {
        _yearController.text = initial.year.toString();
      }
      if (!_genreTouched &&
          _genreController.text.isEmpty &&
          initial.genre != null &&
          initial.genre!.isNotEmpty) {
        _genreController.text = initial.genre!;
      }
      if (_albumArtistController.text.isEmpty &&
          initial.albumArtist != null &&
          initial.albumArtist!.isNotEmpty) {
        _albumArtistController.text = initial.albumArtist!;
      }
      if (_trackNumberController.text.isEmpty && initial.trackNumber != null) {
        _trackNumberController.text = initial.trackNumber.toString();
      }
      if (_discNumberController.text.isEmpty && initial.discNumber != null) {
        _discNumberController.text = initial.discNumber.toString();
      }
    } catch (_) {
      // Keep base DB fields if extended tag lookup fails.
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    _albumArtistController.dispose();
    _trackNumberController.dispose();
    _discNumberController.dispose();
    _yearController.dispose();
    _genreController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _errorMessage = 'Title is required.';
      });
      return;
    }

    final rawYear = _yearController.text.trim();
    int? parsedYear;
    if (rawYear.isNotEmpty) {
      parsedYear = TagEditorService.parseOptionalYear(rawYear);
      if (parsedYear == null) {
        setState(() {
          _errorMessage = 'Enter a valid 4-digit year (e.g. 2001).';
        });
        return;
      }
    }

    final rawTrack = _trackNumberController.text.trim();
    int? parsedTrack;
    if (rawTrack.isNotEmpty) {
      parsedTrack = TagEditorService.parseOptionalPositiveInt(rawTrack);
      if (parsedTrack == null) {
        setState(() {
          _errorMessage = 'Track # must be a positive number.';
        });
        return;
      }
    }

    final rawDisc = _discNumberController.text.trim();
    int? parsedDisc;
    if (rawDisc.isNotEmpty) {
      parsedDisc = TagEditorService.parseOptionalPositiveInt(rawDisc);
      if (parsedDisc == null) {
        setState(() {
          _errorMessage = 'Disc # must be a positive number.';
        });
        return;
      }
    }

    final edit = TrackTagEdit(
      title: title,
      artist: _artistController.text.trim(),
      album: _albumController.text.trim(),
      albumArtist: _albumArtistController.text.trim().isEmpty
          ? null
          : _albumArtistController.text.trim(),
      trackNumber: parsedTrack,
      discNumber: parsedDisc,
      year: parsedYear,
      genre: _genreController.text.trim().isEmpty
          ? null
          : _genreController.text.trim(),
    );

    final parentContext = widget.parentContext;
    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      final service = widget.ref.read(tagEditorServiceProvider);
      final result = await service.updateTrackTags(widget.track, edit);
      try {
        await widget.ref
            .read(audioControllerProvider)
            .refreshTrackMetadata(result.updatedTrack);
      } catch (_) {
        // Audio controller may not be overridden in isolated tests.
      }
      widget.ref.read(libraryRevisionProvider.notifier).state++;

      if (mounted) {
        Navigator.of(context).pop(result);
      }

      if (parentContext.mounted) {
        final String feedback;
        if (result.wroteToFile) {
          feedback = 'ID3 tags saved to file & library';
        } else if (widget.track.isDemo) {
          feedback = 'Tags updated in library (demo track)';
        } else if (result.hasWarning) {
          feedback = result.warningMessage!;
        } else {
          feedback = 'Tags updated in library';
        }
        showPocketPodFeedback(parentContext, feedback);
      }
    } on ArgumentError catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message?.toString() ?? 'Invalid metadata value.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to save tags: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;
    final track = widget.track;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with artwork, title, and audio format badge
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        AlbumArtwork(
                          artworkPath: track.artworkPath,
                          artworkBytes: track.artworkBytes,
                          title: track.album,
                          artist: track.artist,
                          size: 48,
                          borderRadius: PocketPodRadii.md,
                        ),
                        const SizedBox(width: PocketPodSpacing.space12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Edit ID3 Tags',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.cardTitleLarge(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                track.audioSpecsSummary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.captionMeta(
                                  color: colors.textSecondary,
                                  tabular: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: PocketPodSpacing.space8),
                        QualityBadge.fromTrack(
                          track,
                          compact: false,
                          style: QualityBadgeStyle.neutral,
                        ),
                      ],
                    ),
                    const SizedBox(height: PocketPodSpacing.space10),
                    _SourceStatusBanner(
                      isDemo: track.isDemo,
                      canWriteToDisk: _canWriteToDisk,
                      fileBasename: _fileBasename,
                    ),
                  ],
                ),
              ),

              Divider(height: 1, thickness: 1, color: colors.rowDivider),

              // Scrollable metadata form
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: PocketPodSpacing.space12,
                            vertical: PocketPodSpacing.space10,
                          ),
                          decoration: BoxDecoration(
                            color: colors.statusDanger.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(
                              PocketPodRadii.lg,
                            ),
                            border: Border.all(
                              color: colors.statusDanger.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 16,
                                color: colors.statusDanger,
                              ),
                              const SizedBox(width: PocketPodSpacing.space8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: PocketPodTypography.captionMeta(
                                    color: colors.statusDanger,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: PocketPodSpacing.space12),
                      ],

                      _TagTextField(
                        label: 'Title',
                        requiredField: true,
                        controller: _titleController,
                        hintText: 'Track title',
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.sentences,
                        enabled: !_saving,
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() => _errorMessage = null);
                          }
                        },
                      ),
                      const SizedBox(height: PocketPodSpacing.space12),

                      _TagTextField(
                        label: 'Artist',
                        controller: _artistController,
                        hintText: TagEditorService.defaultArtist,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        enabled: !_saving,
                      ),
                      const SizedBox(height: PocketPodSpacing.space12),

                      _TagTextField(
                        label: 'Album',
                        controller: _albumController,
                        hintText: TagEditorService.defaultAlbum,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        enabled: !_saving,
                      ),
                      const SizedBox(height: PocketPodSpacing.space12),

                      _TagTextField(
                        label: 'Album Artist',
                        controller: _albumArtistController,
                        hintText: 'Optional (e.g. Various Artists)',
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        enabled: !_saving,
                      ),
                      const SizedBox(height: PocketPodSpacing.space12),

                      Row(
                        children: [
                          Expanded(
                            child: _TagTextField(
                              label: 'Track #',
                              controller: _trackNumberController,
                              hintText: 'e.g. 1',
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              tabular: true,
                              enabled: !_saving,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                              ],
                            ),
                          ),
                          const SizedBox(width: PocketPodSpacing.space10),
                          Expanded(
                            child: _TagTextField(
                              label: 'Disc #',
                              controller: _discNumberController,
                              hintText: 'e.g. 1',
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              tabular: true,
                              enabled: !_saving,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(3),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: PocketPodSpacing.space12),

                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: _TagTextField(
                              label: 'Year',
                              controller: _yearController,
                              hintText: 'e.g. 2001',
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              tabular: true,
                              enabled: !_saving,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                              ],
                              onChanged: (_) {
                                _yearTouched = true;
                                if (_errorMessage != null) {
                                  setState(() => _errorMessage = null);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: PocketPodSpacing.space10),
                          Expanded(
                            flex: 3,
                            child: _TagTextField(
                              label: 'Genre',
                              controller: _genreController,
                              hintText: 'e.g. Electronic',
                              textInputAction: TextInputAction.done,
                              textCapitalization: TextCapitalization.words,
                              enabled: !_saving,
                              onChanged: (_) => _genreTouched = true,
                              onSubmitted: (_) => _save(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              Divider(height: 1, thickness: 1, color: colors.rowDivider),

              // Footer Cancel & Apple Blue Save Tags actions
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _SheetActionButton(
                        label: 'Cancel',
                        primary: false,
                        enabled: !_saving,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: PocketPodSpacing.space10),
                    Expanded(
                      flex: 3,
                      child: _SheetActionButton(
                        label: _saving ? 'Saving...' : 'Save Tags',
                        primary: true,
                        loading: _saving,
                        enabled: !_saving,
                        icon: Icons.check_rounded,
                        onTap: _save,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceStatusBanner extends StatelessWidget {
  const _SourceStatusBanner({
    required this.isDemo,
    required this.canWriteToDisk,
    required this.fileBasename,
  });

  final bool isDemo;
  final bool canWriteToDisk;
  final String? fileBasename;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    final IconData icon;
    final String headline;
    final String detail;
    final Color bgColor;
    final Color fgColor;

    if (isDemo) {
      icon = Icons.library_music_outlined;
      headline = 'Demo track · Library only';
      detail = 'Bundled demo audio is read-only; edits save to PocketPod.';
      bgColor = colors.sdBadgeBg;
      fgColor = colors.sdBadgeText;
    } else if (canWriteToDisk) {
      icon = Icons.description_outlined;
      headline = fileBasename ?? 'Local audio file';
      detail = 'Writes ID3 tags directly to disk & PocketPod library';
      bgColor = colors.badgeBg;
      fgColor = colors.badgeText;
    } else {
      icon = Icons.info_outline_rounded;
      headline = fileBasename ?? 'Library entry only';
      detail = 'Audio file unavailable on disk; edits save to PocketPod.';
      bgColor = colors.sdBadgeBg;
      fgColor = colors.sdBadgeText;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PocketPodSpacing.space12,
        vertical: PocketPodSpacing.space8,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(PocketPodRadii.lg),
        border: Border.all(color: colors.hairlineBorder, width: 1),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: fgColor),
          const SizedBox(width: PocketPodSpacing.space8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.captionMeta(
                    color: fgColor,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.microLabel(
                    color: colors.textSecondary,
                    weight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TagTextField extends StatelessWidget {
  const _TagTextField({
    required this.label,
    required this.controller,
    required this.hintText,
    this.requiredField = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.tabular = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;
  final bool requiredField;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final bool tabular;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final radius = BorderRadius.circular(PocketPodRadii.lg);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 5),
          child: Row(
            children: [
              Text(
                label.toUpperCase(),
                style: PocketPodTypography.sectionEyebrow(
                  color: colors.sectionLabel,
                ),
              ),
              if (requiredField) ...[
                const SizedBox(width: 4),
                Text(
                  '*',
                  style: PocketPodTypography.sectionEyebrow(
                    color: colors.accentText,
                  ),
                ),
              ],
            ],
          ),
        ),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: PocketPodTypography.inputBody(
            color: colors.textPrimary,
            weight: FontWeight.w500,
            tabular: tabular,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            filled: true,
            fillColor: colors.elevatedSurface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: PocketPodSpacing.space12,
              vertical: 11,
            ),
            border: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(color: colors.searchBorder, width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(color: colors.searchBorder, width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: radius,
              borderSide: BorderSide(
                color: colors.searchBorderFocused,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetActionButton extends StatelessWidget {
  const _SheetActionButton({
    required this.label,
    required this.primary,
    required this.onTap,
    this.icon,
    this.loading = false,
    this.enabled = true,
  });

  final String label;
  final bool primary;
  final VoidCallback onTap;
  final IconData? icon;
  final bool loading;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final radius = BorderRadius.circular(PocketPodRadii.full);
    final fg = primary ? PocketPodPalette.pureWhite : colors.chipText;

    return Opacity(
      opacity: enabled ? 1.0 : 0.65,
      child: DecoratedBox(
        decoration: primary
            ? BoxDecoration(
                gradient: colors.appleBlueGradient,
                borderRadius: radius,
                border: Border.all(
                  color: PocketPodPalette.whiteGlass30,
                  width: 0.75,
                ),
                boxShadow: PocketPodShadows.appleBluePill,
              )
            : BoxDecoration(
                color: colors.chipBg,
                borderRadius: radius,
              ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: radius,
            child: SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading) ...[
                    SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(fg),
                      ),
                    ),
                    const SizedBox(width: PocketPodSpacing.space8),
                  ] else if (icon != null) ...[
                    Icon(icon, size: 17, color: fg),
                    const SizedBox(width: PocketPodSpacing.space6),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PocketPodTypography.bodyMedium(
                      color: fg,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
