import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers/device_settings_provider.dart';

/// Whether the desktop shell's side panes are hidden. Two switches:
/// [sidebarHidden] hides just the folders sidebar; [focus] hides the
/// sidebar and the notes list so the editor fills the window.
class PaneVisibility {
  const PaneVisibility({this.sidebarHidden = false, this.focus = false});

  final bool sidebarHidden;
  final bool focus;

  bool get showsSidebar => !sidebarHidden && !focus;
  bool get showsNotesList => !focus;
}

/// [PaneVisibility], remembered on this device.
class PaneVisibilityNotifier extends Notifier<PaneVisibility> {
  @override
  PaneVisibility build() {
    bool read(String key) =>
        ref.watch(deviceSettingsProvider.select((s) => s.value?[key])) ==
        'true';
    return PaneVisibility(
      sidebarHidden: read(DeviceSettingKeys.sidebarHidden),
      focus: read(DeviceSettingKeys.focusMode),
    );
  }

  /// Shows or hides the folders sidebar. Leaving focus mode this way
  /// brings back the sidebar (and the notes list with it).
  void toggleSidebar() {
    if (state.focus) {
      _set(const PaneVisibility());
    } else {
      _set(PaneVisibility(sidebarHidden: !state.sidebarHidden));
    }
  }

  /// Hides both side panes, or brings back what was showing before.
  void toggleFocus() => _set(
    PaneVisibility(sidebarHidden: state.sidebarHidden, focus: !state.focus),
  );

  void _set(PaneVisibility value) {
    state = value;
    final write = ref.read(writeDeviceSettingProvider);
    write(DeviceSettingKeys.sidebarHidden, '${value.sidebarHidden}');
    write(DeviceSettingKeys.focusMode, '${value.focus}');
  }
}

final paneVisibilityProvider =
    NotifierProvider<PaneVisibilityNotifier, PaneVisibility>(
      PaneVisibilityNotifier.new,
    );

bool get _apple =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// ⌘\ on macOS, Ctrl+\ elsewhere.
SingleActivator get toggleSidebarShortcut => SingleActivator(
  LogicalKeyboardKey.backslash,
  meta: _apple,
  control: !_apple,
);

/// ⌘⇧\ on macOS, Ctrl+Shift+\ elsewhere.
SingleActivator get toggleFocusShortcut => SingleActivator(
  LogicalKeyboardKey.backslash,
  meta: _apple,
  control: !_apple,
  shift: true,
);

String get toggleSidebarShortcutLabel => _apple ? '⌘\\' : 'Ctrl+\\';
String get toggleFocusShortcutLabel => _apple ? '⌘⇧\\' : 'Ctrl+Shift+\\';
