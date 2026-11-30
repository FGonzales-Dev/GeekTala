import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../data/models/note.dart';
import '../../../data/models/note_search.dart';
import '../../../data/providers/folders_providers.dart';
import '../../../data/providers/notes_providers.dart';
import '../../../data/providers/search_provider.dart';
import '../../../data/providers/tags_providers.dart';
import '../../note_editor/markdown_io.dart';
import '../../shell/providers/pane_widths_provider.dart';
import '../../shell/providers/selected_folder_provider.dart';
import '../../shell/providers/selected_tag_provider.dart';
import '../../shell/widgets/pane_toggle_buttons.dart';
import '../providers/note_selection_provider.dart';
import 'note_list_tile.dart';

/// `.notes-list` — desktop/web pane between the sidebar and the editor.
/// [selectedNoteId] comes from the current route (`/notes/:noteId`) — the
/// URL is the source of truth for which note is open, not local state.
///
/// ⌘-click (Ctrl-click) and Shift-click select several notes, to drag or
/// move/delete together — see `noteSelectionProvider`.
class NotesListPane extends ConsumerWidget {
  const NotesListPane({super.key, this.selectedNoteId});

  final String? selectedNoteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final folderId = ref.watch(selectedFolderIdProvider);
    final folders = ref.watch(allFoldersProvider).value ?? const [];
    final folder = folders.where((f) => f.id == folderId).firstOrNull;
    final tags = ref.watch(allTagsProvider).value ?? const [];
    final tagsById = {for (final t in tags) t.id: t};
    final query = ref.watch(searchQueryProvider);
    final searching = query.trim().isNotEmpty;
    final selectedTagId = ref.watch(selectedTagIdProvider);
    final taggedTag = tagsById[selectedTagId];

    // Precedence: search > tag > folder — search and tag are both global
    // (sidebar-level) filters, so either one takes over from the current
    // folder scope; typing in search additionally takes over from a tag.
    final List<Note> notes;
    final String headerLabel;
    if (searching) {
      notes = searchNotes(
        ref.watch(allNotesProvider).value ?? const [],
        query,
        tagsById: tagsById,
      );
      headerLabel = 'Search results';
    } else if (taggedTag != null) {
      notes = (ref.watch(allNotesProvider).value ?? const [])
          .where((n) => n.tagIds.contains(taggedTag.id))
          .toList();
      headerLabel = '#${taggedTag.name}';
    } else {
      notes = ref.watch(notesInFolderProvider(folderId)).value ?? const [];
      headerLabel = folder?.name ?? 'Notes';
    }
    final showEmptyState = notes.isEmpty && (searching || taggedTag != null);
    final width = ref.watch(notesListWidthProvider);

    // A different list ends the selection.
    void clearSelection(Object? _, Object? _) =>
        ref.read(noteSelectionProvider.notifier).clear();
    ref.listen<String?>(selectedFolderIdProvider, clearSelection);
    ref.listen<String?>(selectedTagIdProvider, clearSelection);
    ref.listen<String>(searchQueryProvider, clearSelection);

    final visibleIds = [for (final n in notes) n.id];
    final selection = ref
        .watch(noteSelectionProvider)
        .idsFor(selectedNoteId)
        .where(visibleIds.contains)
        .toSet();
    final selectedNotes = [
      for (final n in notes)
        if (selection.contains(n.id)) n,
    ];

    void onTap(Note note) {
      final selector = ref.read(noteSelectionProvider.notifier);
      if (HardwareKeyboard.instance.isShiftPressed) {
        selector.selectRange(visibleIds, note.id, openNoteId: selectedNoteId);
      } else if (isToggleSelectPressed()) {
        selector.toggle(note.id, openNoteId: selectedNoteId);
      } else {
        selector.clear();
        context.go('/notes/${note.id}');
      }
    }

    return Container(
      width: width,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: theme.colorScheme.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const SidebarToggleButton(),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    headerLabel,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                if (!searching && taggedTag == null) ...[
                  _ImportMarkdownButton(folderId: folderId),
                  const SizedBox(width: 6),
                  _NewNoteButton(folderId: folderId),
                ],
              ],
            ),
          ),
          Expanded(
            child: showEmptyState
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        searching
                            ? 'No notes match "$query"'
                            : 'No notes tagged $headerLabel',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: context.nooteColors.textFaint,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    children: [
                      for (final note in notes)
                        NoteListTile(
                          key: ValueKey(note.id),
                          note: note,
                          tagsById: tagsById,
                          selected: selection.isEmpty
                              ? note.id == selectedNoteId
                              : selection.contains(note.id),
                          // Dragging a selected note takes the whole selection.
                          group: selection.contains(note.id)
                              ? selectedNotes
                              : const [],
                          searchTerms: searching
                              ? highlightTerms(query)
                              : const [],
                          onTap: () => onTap(note),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ImportMarkdownButton extends ConsumerWidget {
  const _ImportMarkdownButton({required this.folderId});

  final String? folderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.nooteColors;
    // A file into the current folder, or a whole folder of them.
    return PopupMenuButton<String>(
      tooltip: 'Import Markdown',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 200),
      onSelected: (value) => switch (value) {
        'folder' => importMarkdownFolder(context, ref),
        _ => importMarkdownNote(context, ref, folderId: folderId),
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'file',
          child: Text('Import Markdown File…'),
        ),
        if (canImportFolders)
          const PopupMenuItem(value: 'folder', child: Text('Import Folder…')),
      ],
      child: SizedBox(
        width: 22,
        height: 22,
        child: Center(
          child: Icon(
            Icons.file_upload_outlined,
            size: 14,
            color: colors.textFaint,
          ),
        ),
      ),
    );
  }
}

class _NewNoteButton extends ConsumerWidget {
  const _NewNoteButton({required this.folderId});

  final String? folderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.primary,
      borderRadius: BorderRadius.circular(AppRadius.small),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.small),
        onTap: () async {
          final id = await ref
              .read(notesRepositoryProvider)
              .createNote(folderId: folderId);
          if (context.mounted) context.go('/notes/$id');
        },
        child: SizedBox(
          width: 22,
          height: 22,
          child: Center(
            child: AppIcon(
              AppIconName.add,
              size: 12,
              color: theme.colorScheme.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
