import 'dart:ui';
import 'package:flutter/material.dart';
import '../utils/constants.dart';

/// Phase 1 — Apple-Standard Dynamic Search
///
/// Idle State:
///   A compact, glass-morphic field inset within the map view.
///   Shows search icon + "Search" hint text in a pill container.
///
/// Active State (Focus):
///   Upon tap, the bar expands horizontally to the safe area margins.
///   A "Cancel" button slides in from the right using SlideTransition.
///   A BackdropFilter is applied to the background map for focus.
///
/// The expansion uses an AnimatedContainer with Curves.easeOutCubic
/// and the Cancel button uses a SlideTransition for a staggered reveal.
class ExpandableSearchBar extends StatefulWidget {
  final Function(String) onSearch;
  final VoidCallback? onCancel;

  const ExpandableSearchBar({
    super.key,
    required this.onSearch,
    this.onCancel,
  });

  @override
  State<ExpandableSearchBar> createState() => _ExpandableSearchBarState();
}

class _ExpandableSearchBarState extends State<ExpandableSearchBar>
    with TickerProviderStateMixin {
  bool _isExpanded = false;
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();

  late AnimationController _slideCtrl;
  late Animation<Offset> _cancelSlide;

  late AnimationController _blurCtrl;
  late Animation<double> _blurAnim;

  @override
  void initState() {
    super.initState();

    // Cancel button slide-in from right
    _slideCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _cancelSlide = Tween<Offset>(
      begin: const Offset(1.0, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic));

    // Backdrop blur fade-in
    _blurCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _blurAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _blurCtrl, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _slideCtrl.dispose();
    _blurCtrl.dispose();
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _expand() {
    setState(() => _isExpanded = true);
    _slideCtrl.forward();
    _blurCtrl.forward();
    Future.delayed(const Duration(milliseconds: 200), () {
      _focusNode.requestFocus();
    });
  }

  void _collapse() {
    _focusNode.unfocus();
    _slideCtrl.reverse();
    _blurCtrl.reverse();
    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted) {
        setState(() {
          _isExpanded = false;
          _searchCtrl.clear();
        });
        widget.onCancel?.call();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenW = MediaQuery.of(context).size.width;
    final safeLeft = MediaQuery.of(context).padding.left + 24;
    final safeRight = MediaQuery.of(context).padding.right + 24;

    final compactW = 140.0;
    final expandedW = screenW - safeLeft - safeRight;

    final textColor = isDark ? Colors.white : AppColors.lightOnBackground;
    final hintColor = isDark
        ? Colors.white.withValues(alpha: 0.50)
        : AppColors.lightOnBackground.withValues(alpha: 0.40);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // ── Backdrop blur overlay (visible when expanded) ──────────────
        if (_isExpanded)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _blurAnim,
              builder: (context, _) => GestureDetector(
                onTap: _collapse,
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 8.0 * _blurAnim.value,
                    sigmaY: 8.0 * _blurAnim.value,
                  ),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.15 * _blurAnim.value),
                  ),
                ),
              ),
            ),
          ),

        // ── Search Bar Container ──────────────────────────────────────
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated expanding glass field
            GestureDetector(
              onTap: _isExpanded ? null : _expand,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                width: _isExpanded ? expandedW - 80 : compactW,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.10),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 25.0, sigmaY: 25.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? [
                                  Colors.white.withValues(alpha: 0.15),
                                  Colors.transparent,
                                ]
                              : [
                                  Colors.white.withValues(alpha: 0.40),
                                  Colors.white.withValues(alpha: 0.08),
                                ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.20),
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: hintColor,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _isExpanded
                                ? TextField(
                                    controller: _searchCtrl,
                                    focusNode: _focusNode,
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 16,
                                      fontFamily: AppFonts.body,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'Search destination…',
                                      hintStyle: TextStyle(
                                        color: hintColor,
                                        fontFamily: AppFonts.body,
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    onSubmitted: widget.onSearch,
                                  )
                                : Text(
                                    'Search',
                                    style: TextStyle(
                                      color: hintColor,
                                      fontSize: 16,
                                      fontFamily: AppFonts.body,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // ── Cancel Button (slides in from right) ─────────────────
            if (_isExpanded)
              SlideTransition(
                position: _cancelSlide,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: GestureDetector(
                    onTap: _collapse,
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xFF818CF8)
                            : const Color(0xFF4F46E5),
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        fontFamily: AppFonts.body,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
