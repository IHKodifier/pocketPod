import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Stitch search pill supporting inline list filtering (36 dp) and focused
/// global library search (38 dp with blue border & optional Cancel action).
class SearchInputPill extends StatefulWidget {
  const SearchInputPill({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText = 'Filter songs, artists, albums...',
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.onCancel,
    this.showCancelButton = false,
    this.autofocus = false,
    this.emphasized = false,
    this.readOnly = false,
    this.onTap,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final VoidCallback? onCancel;
  final bool showCancelButton;
  final bool autofocus;

  /// Uses the active global search styling (`38 dp`, focused blue border/icon).
  final bool emphasized;
  final bool readOnly;
  final VoidCallback? onTap;

  @override
  State<SearchInputPill> createState() => _SearchInputPillState();
}

/// Alias matching DESIGN_SYSTEM.md §6.7.
typedef PocketPodSearchBar = SearchInputPill;

class _SearchInputPillState extends State<SearchInputPill> {
  TextEditingController? _internalController;
  FocusNode? _internalFocusNode;
  bool _hasFocus = false;

  TextEditingController get _controller =>
      widget.controller ?? (_internalController ??= TextEditingController());

  FocusNode get _focusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
    _hasFocus = _focusNode.hasFocus;
  }

  @override
  void didUpdateWidget(covariant SearchInputPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onTextChanged);
      _controller.addListener(_onTextChanged);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChanged);
      _focusNode.addListener(_onFocusChanged);
      _hasFocus = _focusNode.hasFocus;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    _internalController?.dispose();
    _internalFocusNode?.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  void _onFocusChanged() {
    if (mounted && _hasFocus != _focusNode.hasFocus) {
      setState(() => _hasFocus = _focusNode.hasFocus);
    }
  }

  void _handleClear() {
    _controller.clear();
    widget.onChanged?.call('');
    widget.onClear?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final active = widget.emphasized || _hasFocus;
    final height = widget.emphasized ? 38.0 : 36.0;
    final hasText = _controller.text.isNotEmpty;

    final pill = AnimatedContainer(
      duration: PocketPodMotion.rowSelection,
      curve: PocketPodMotion.pressCurve,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: PocketPodSpacing.space12),
      decoration: BoxDecoration(
        color: colors.searchBg,
        borderRadius: BorderRadius.circular(PocketPodRadii.full),
        border: Border.all(
          color: active ? colors.searchBorderFocused : colors.searchBorder,
          width: active ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 17,
            color: active ? colors.accentText : colors.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: widget.autofocus,
              readOnly: widget.readOnly,
              onTap: widget.onTap,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              textInputAction: TextInputAction.search,
              style: PocketPodTypography.inputBody(
                color: colors.textPrimary,
                weight: widget.emphasized ? FontWeight.w600 : FontWeight.w500,
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: widget.hintText,
                hintStyle: PocketPodTypography.inputBody(
                  color: colors.textSecondary,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          ),
          if (hasText)
            GestureDetector(
              onTap: _handleClear,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 20,
                height: 20,
                margin: const EdgeInsets.only(left: 6),
                decoration: BoxDecoration(
                  color: colors.chipBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: colors.chipText,
                ),
              ),
            ),
        ],
      ),
    );

    if (!widget.showCancelButton) {
      return pill;
    }

    return Row(
      children: [
        Expanded(child: pill),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: widget.onCancel,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Text(
              'Cancel',
              style: PocketPodTypography.inputBody(
                color: colors.accentText,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
