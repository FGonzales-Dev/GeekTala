import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../providers/pane_visibility_provider.dart';

/// Shows or hides the folders sidebar — sits at the left of the notes
/// list header.
class SidebarToggleButton extends ConsumerWidget {
  const SidebarToggleButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(paneVisibilityProvider).showsSidebar;
    return _PaneButton(
      tooltip:
          '${shown ? 'Hide' : 'Show'} folders ($toggleSidebarShortcutLabel)',
      // Material's sidebar icon has its panel on the right; ours is left.
      icon: Transform.flip(
        flipX: true,
        child: Icon(
          Icons.view_sidebar_outlined,
          size: 15,
          color: _color(context),
        ),
      ),
      onTap: ref.read(paneVisibilityProvider.notifier).toggleSidebar,
    );
  }
}

/// Hides both side panes so the editor fills the window, or brings them
/// back — sits at the left of the editor's top bar.
class FocusToggleButton extends ConsumerWidget {
  const FocusToggleButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = ref.watch(paneVisibilityProvider).focus;
    return _PaneButton(
      tooltip:
          '${focus ? 'Show' : 'Hide'} side panes ($toggleFocusShortcutLabel)',
      icon: Icon(
        focus ? Icons.close_fullscreen : Icons.open_in_full,
        size: 14,
        color: _color(context),
      ),
      onTap: ref.read(paneVisibilityProvider.notifier).toggleFocus,
    );
  }
}

Color _color(BuildContext context) => context.nooteColors.textFaint;

class _PaneButton extends StatelessWidget {
  const _PaneButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: SizedBox(width: 22, height: 22, child: Center(child: icon)),
      ),
    );
  }
}
