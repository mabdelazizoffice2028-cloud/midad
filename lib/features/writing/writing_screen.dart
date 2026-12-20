import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';

class WritingScreen extends StatefulWidget {
  final MidadStore store;
  const WritingScreen({super.key, required this.store});
  @override
  State<WritingScreen> createState() => _WritingState();
}

class _WritingState extends State<WritingScreen> {
  int tab = 0; // 0 entries, 1 ideas
  String query = '';
  String sort = 'modified';
  String? category;
  String? tag;
  final searchCtl = TextEditingController();
  final selected = <String>{};
  bool selecting = false;

  List<WritingEntry> get entries {
    final list = widget.store.writings
        .where(
          (w) =>
              matchesQuery(query, [w.title, w.body, w.category, ...w.tags]) &&
              (category == null || w.category == category) &&
              (tag == null || w.tags.contains(tag)),
        )
        .toList();
    switch (sort) {
      case 'created':
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case 'title':
        list.sort((a, b) => a.title.compareTo(b.title));
      default:
        list.sort((a, b) {
          if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
          return b.updatedAt.compareTo(a.updatedAt);
        });
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
        body: ListView(
          key: const PageStorageKey('writing'),
          padding: const EdgeInsets.all(16),
          children: [
            const PageHeader(title: AppStrings.writingNotebook),
            Row(
              children: [
                Expanded(
                  child: MidadPrimaryButton(
                    label: AppStrings.newWriting,
                    icon: Icons.edit_outlined,
                    height: 52,
                    onPressed: () => openEditor(context, store),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MidadSecondaryButton(
                    label: AppStrings.quickIdea,
                    icon: Icons.lightbulb_outline,
                    height: 52,
                    onPressed: () => _ideaDialog(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            MidadSearchField(
              hint: AppStrings.searchWritings,
              controller: searchCtl,
              onChanged: (v) => setState(() => query = v),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FilterChipX(
                  label: AppStrings.writingsTab,
                  selected: tab == 0,
                  onTap: () => setState(() => tab = 0),
                ),
                const SizedBox(width: 8),
                FilterChipX(
                  label: AppStrings.quickIdeas,
                  selected: tab == 1,
                  onTap: () => setState(() => tab = 1),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  tooltip: AppStrings.sortModified,
                  initialValue: sort,
                  onSelected: (v) => setState(() => sort = v),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'modified',
                      child: Text(AppStrings.sortModified),
                    ),
                    PopupMenuItem(
                      value: 'created',
                      child: Text(AppStrings.sortCreated),
                    ),
                    PopupMenuItem(
                      value: 'title',
                      child: Text(AppStrings.sortTitle),
                    ),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.sort, size: 18),
                    label: Text(AppStrings.sortModified),
                  ),
                ),
              ],
            ),
            if (store.allCategories.isNotEmpty || store.allTags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in store.allCategories)
                      FilterChipX(
                        label: c,
                        selected: category == c,
                        onTap: () =>
                            setState(() => category = category == c ? null : c),
                      ),
                    for (final t in store.allTags)
                      TagChip(
                        label: t,
                        selected: tag == t,
                        onTap: () => setState(() => tag = tag == t ? null : t),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            if (tab == 0) ...[
              Row(
                children: [
                  Text(
                    AppStrings.writingsTab,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: context.palette.heading,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() {
                      selecting = !selecting;
                      selected.clear();
                    }),
                    child: Text(AppStrings.selectForExport),
                  ),
                ],
              ),
              if (selecting && selected.isNotEmpty)
                Row(
                  children: [
                    Expanded(
                      child: MidadSecondaryButton(
                        label: '${AppStrings.exportSelected} Markdown',
                        height: 36,
                        onPressed: () => _exportSelected(markdown: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MidadSecondaryButton(
                        label: '${AppStrings.exportSelected} TXT',
                        height: 36,
                        onPressed: () => _exportSelected(markdown: false),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              if (entries.isEmpty)
                EmptyState(
                  message: AppStrings.writingsEmpty,
                  icon: Icons.edit_note_outlined,
                  actionLabel: AppStrings.newWriting,
                  onAction: () => openEditor(context, store),
                )
              else
                for (final w in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        if (selecting)
                          Checkbox(
                            value: selected.contains(w.id),
                            onChanged: (v) => setState(
                              () => v == true
                                  ? selected.add(w.id)
                                  : selected.remove(w.id),
                            ),
                          ),
                        Expanded(
                          child: WritingCard(
                            title: w.title.isEmpty
                                ? AppStrings.untitledEntry
                                : w.title,
                            excerpt: w.body.replaceAll(RegExp(r'[*#]'), ''),
                            category: w.category,
                            dateLabel: fmtDate(w.updatedAt),
                            draft: w.status != 'complete',
                            onTap: () => openEditor(context, store, entry: w),
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (v) => _entryAction(context, w, v),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'pin',
                              child: Text(
                                w.pinned
                                    ? AppStrings.unpinAction
                                    : AppStrings.pinAction,
                              ),
                            ),
                            PopupMenuItem(
                              value: 'copy',
                              child: Text(AppStrings.copy),
                            ),
                            PopupMenuItem(
                              value: 'exportMd',
                              child: Text(AppStrings.exportWritingMd),
                            ),
                            PopupMenuItem(
                              value: 'exportTxt',
                              child: Text(AppStrings.exportWritingTxt),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(AppStrings.delete),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
            ] else ...[
              if (store.ideas.isEmpty)
                EmptyState(
                  message: AppStrings.sparksEmpty,
                  icon: Icons.lightbulb_outline,
                  actionLabel: AppStrings.quickIdea,
                  onAction: () => _ideaDialog(context),
                )
              else
                for (final idea in store.ideas.where(
                  (i) => matchesQuery(query, [i.text]),
                ))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: BaseCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.lightbulb_outline,
                                color: context.palette.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  idea.text,
                                  style: AppTypography.writing(
                                    context.palette,
                                    store.prefs.writingTextSize,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            children: [
                              TextButton(
                                onPressed: () =>
                                    _ideaDialog(context, existing: idea),
                                child: Text(AppStrings.edit),
                              ),
                              TextButton(
                                onPressed: () {
                                  final entry = store.convertIdeaToEntry(idea);
                                  midadSnack(context, AppStrings.ideaKept);
                                  openEditor(context, store, entry: entry);
                                },
                                child: Text(AppStrings.convertIdea),
                              ),
                              TextButton(
                                onPressed: () => _linkIdea(context, idea),
                                child: Text(AppStrings.linkIdea),
                              ),
                              TextButton(
                                onPressed: () {
                                  store.deleteIdea(idea.id);
                                  midadSnack(context, AppStrings.movedToTrash);
                                },
                                child: Text(AppStrings.delete),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  void _exportSelected({required bool markdown}) {
    final chosen = widget.store.writings
        .where((w) => selected.contains(w.id))
        .toList();
    Clipboard.setData(
      ClipboardData(
        text: widget.store.exportWritings(chosen, markdown: markdown),
      ),
    );
    midadSnack(context, AppStrings.exportCopied);
  }

  void _entryAction(BuildContext context, WritingEntry w, String v) {
    final store = widget.store;
    switch (v) {
      case 'pin':
        store.togglePin(w);
      case 'copy':
        Clipboard.setData(ClipboardData(text: '${w.title}\n${w.body}'));
        midadSnack(context, AppStrings.writingCopied);
      case 'exportMd':
        Clipboard.setData(
          ClipboardData(text: store.exportWritings([w], markdown: true)),
        );
        midadSnack(context, AppStrings.exportCopied);
      case 'exportTxt':
        Clipboard.setData(
          ClipboardData(text: store.exportWritings([w], markdown: false)),
        );
        midadSnack(context, AppStrings.exportCopied);
      case 'delete':
        store.deleteWriting(w.id);
        midadSnack(
          context,
          AppStrings.movedToTrash,
          onUndo: store.undoDeleteWriting,
        );
    }
  }

  Future<void> _ideaDialog(BuildContext context, {QuickIdea? existing}) async {
    final ctl = TextEditingController(text: existing?.text ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(AppStrings.quickIdea),
        content: TextField(
          controller: ctl,
          autofocus: true,
          maxLines: 4,
          decoration: InputDecoration(hintText: AppStrings.quickIdeaHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(AppStrings.save),
          ),
        ],
      ),
    );
    if (ok == true && ctl.text.trim().isNotEmpty && context.mounted) {
      widget.store.upsertIdea(
        QuickIdea(
          id: existing?.id,
          text: ctl.text.trim(),
          linkedWritingId: existing?.linkedWritingId,
          createdAt: existing?.createdAt,
        ),
      );
      midadSnack(context, AppStrings.ideaSaved);
    }
  }

  Future<void> _linkIdea(BuildContext context, QuickIdea idea) async {
    final entry = await midadSheet<WritingEntry>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CompactHeader(title: AppStrings.linkIdea),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final w in widget.store.writings)
                  ListTile(
                    title: Text(
                      w.title.isEmpty ? AppStrings.untitledEntry : w.title,
                    ),
                    onTap: () => Navigator.pop(context, w),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (entry != null && context.mounted) {
      widget.store.linkIdeaToEntry(idea, entry);
      midadSnack(context, AppStrings.ideaKept);
    }
  }
}

void openEditor(BuildContext context, MidadStore store, {WritingEntry? entry}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => WritingEditorPage(store: store, existing: entry),
    ),
  );
}

/// Page-like Amiri editor, markdown-style formatting, debounced autosave
/// with honest Saving/Saved/Failed states (BRD §6.3–6.4).
class WritingEditorPage extends StatefulWidget {
  final MidadStore store;
  final WritingEntry? existing;
  const WritingEditorPage({super.key, required this.store, this.existing});
  @override
  State<WritingEditorPage> createState() => _EditorState();
}

enum _SaveState { idle, saving, saved, failed }

class _EditorState extends State<WritingEditorPage> {
  late final WritingEntry entry =
      widget.existing ?? WritingEntry(title: '', body: '');
  late final titleCtl = TextEditingController(text: entry.title);
  late final bodyCtl = TextEditingController(text: entry.body);
  late final categoryCtl = TextEditingController(text: entry.category);
  late final tagsCtl = TextEditingController(text: entry.tags.join('، '));
  Timer? debounce;
  _SaveState saveState = _SaveState.idle;
  bool preview = false;
  int writeSeq = 0;

  @override
  void dispose() {
    debounce?.cancel();
    // Final flush so navigation never loses the draft.
    _syncEntry();
    if (entry.title.trim().isNotEmpty || entry.body.trim().isNotEmpty) {
      widget.store.autosaveWriting(entry);
    }
    super.dispose();
  }

  void _syncEntry() {
    entry
      ..title = titleCtl.text
      ..body = bodyCtl.text
      ..category = categoryCtl.text.trim()
      ..tags = tagsCtl.text
          .split(RegExp(r'[,،]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
  }

  void _scheduleSave() {
    debounce?.cancel();
    setState(() => saveState = _SaveState.saving);
    debounce = Timer(const Duration(milliseconds: 700), _save);
  }

  Future<void> _save() async {
    _syncEntry();
    if (entry.title.trim().isEmpty && entry.body.trim().isEmpty) {
      if (mounted) setState(() => saveState = _SaveState.idle);
      return;
    }
    final seq = ++writeSeq;
    final ok = await widget.store.autosaveWriting(entry);
    if (!mounted || seq != writeSeq) return; // older write never wins UI
    setState(() => saveState = ok ? _SaveState.saved : _SaveState.failed);
  }

  void _wrap(String before, String after) {
    final sel = bodyCtl.selection;
    final text = bodyCtl.text;
    final start = sel.start < 0 ? text.length : sel.start;
    final end = sel.end < 0 ? text.length : sel.end;
    final selectedText = text.substring(start, end);
    bodyCtl.value = TextEditingValue(
      text: text.replaceRange(start, end, '$before$selectedText$after'),
      selection: TextSelection(
        baseOffset: start + before.length,
        extentOffset: start + before.length + selectedText.length,
      ),
    );
    _scheduleSave();
  }

  void _linePrefix(String prefix) {
    final text = bodyCtl.text;
    final cursor = bodyCtl.selection.start < 0
        ? text.length
        : bodyCtl.selection.start;
    final lineStart = text.lastIndexOf('\n', cursor - 1) + 1;
    bodyCtl.value = TextEditingValue(
      text: text.replaceRange(lineStart, lineStart, prefix),
      selection: TextSelection.collapsed(offset: cursor + prefix.length),
    );
    _scheduleSave();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final p = context.palette;
    final size = store.prefs.writingTextSize;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.writingNotebook),
        actions: [
          if (store.prefs.autosaveIndicator)
            Center(
              child: Semantics(
                liveRegion: true,
                label: switch (saveState) {
                  _SaveState.saving => AppStrings.editorSaving,
                  _SaveState.saved => AppStrings.editorSaved,
                  _SaveState.failed => AppStrings.editorSaveFailed,
                  _SaveState.idle => '',
                },
                child: Text(
                  switch (saveState) {
                    _SaveState.saving => AppStrings.editorSaving,
                    _SaveState.saved => AppStrings.editorSaved,
                    _SaveState.failed => AppStrings.editorSaveFailed,
                    _SaveState.idle => '',
                  },
                  style: TextStyle(
                    color: saveState == _SaveState.failed ? p.danger : p.muted,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          if (saveState == _SaveState.failed)
            TextButton(onPressed: _save, child: Text(AppStrings.retrySave)),
          MidadIconButton(
            icon: preview ? Icons.edit_outlined : Icons.visibility_outlined,
            label: preview ? AppStrings.editMode : AppStrings.preview,
            onPressed: () => setState(() => preview = !preview),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!preview)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  _tool(
                    Icons.title_outlined,
                    AppStrings.fmtHeading,
                    () => _linePrefix('# '),
                  ),
                  _tool(
                    Icons.format_bold,
                    AppStrings.fmtBold,
                    () => _wrap('**', '**'),
                  ),
                  _tool(
                    Icons.format_italic,
                    AppStrings.fmtItalic,
                    () => _wrap('*', '*'),
                  ),
                  _tool(
                    Icons.format_list_bulleted,
                    AppStrings.fmtBullets,
                    () => _linePrefix('- '),
                  ),
                  _tool(
                    Icons.format_list_numbered,
                    AppStrings.fmtNumbered,
                    () => _linePrefix('1. '),
                  ),
                  _tool(Icons.copy_outlined, AppStrings.copy, () {
                    Clipboard.setData(
                      ClipboardData(text: '${titleCtl.text}\n${bodyCtl.text}'),
                    );
                    midadSnack(context, AppStrings.writingCopied);
                  }),
                ],
              ),
            ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.border.withValues(alpha: 0.6)),
              ),
              child: preview
                  ? SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (titleCtl.text.isNotEmpty)
                            Text(
                              titleCtl.text,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: p.heading,
                              ),
                            ),
                          const SizedBox(height: 12),
                          MarkdownPreview(text: bodyCtl.text, fontSize: size),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        TextField(
                          controller: titleCtl,
                          onChanged: (_) => _scheduleSave(),
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: p.heading,
                          ),
                          decoration: InputDecoration(
                            hintText: AppStrings.entryTitleField,
                            border: InputBorder.none,
                            filled: false,
                          ),
                        ),
                        const Divider(),
                        Expanded(
                          child: TextField(
                            controller: bodyCtl,
                            onChanged: (_) => _scheduleSave(),
                            expands: true,
                            maxLines: null,
                            minLines: null,
                            textAlignVertical: TextAlignVertical.top,
                            style: AppTypography.writing(p, size),
                            decoration: InputDecoration(
                              hintText: AppStrings.writingHint,
                              border: InputBorder.none,
                              filled: false,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: categoryCtl,
                    onChanged: (_) => _scheduleSave(),
                    decoration: InputDecoration(
                      labelText: AppStrings.writingCategoryField,
                      hintText: AppStrings.writingCategoryHint,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: tagsCtl,
                    onChanged: (_) => _scheduleSave(),
                    decoration: InputDecoration(
                      labelText: AppStrings.tagsField,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                DropdownButton<String>(
                  value: entry.status,
                  items: [
                    DropdownMenuItem(
                      value: 'draft',
                      child: Text(AppStrings.statusDraft),
                    ),
                    DropdownMenuItem(
                      value: 'complete',
                      child: Text(AppStrings.statusComplete),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => entry.status = v ?? 'draft');
                    _scheduleSave();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tool(IconData icon, String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 6),
    child: OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
    ),
  );
}

/// Minimal markdown-style renderer: headings, bold, italic, lists.
class MarkdownPreview extends StatelessWidget {
  final String text;
  final double fontSize;
  const MarkdownPreview({
    super.key,
    required this.text,
    required this.fontSize,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lines = text.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _line(context, line, p),
          ),
      ],
    );
  }

  Widget _line(BuildContext context, String line, AppPalette p) {
    var content = line;
    var style = AppTypography.writing(p, fontSize);
    var prefix = '';
    if (line.startsWith('## ')) {
      content = line.substring(3);
      style = style.copyWith(
        fontSize: fontSize + 4,
        fontWeight: FontWeight.bold,
        color: p.heading,
      );
    } else if (line.startsWith('# ')) {
      content = line.substring(2);
      style = style.copyWith(
        fontSize: fontSize + 8,
        fontWeight: FontWeight.bold,
        color: p.heading,
      );
    } else if (line.startsWith('- ')) {
      content = line.substring(2);
      prefix = '• ';
    }
    return Text.rich(
      TextSpan(
        children: [
          if (prefix.isNotEmpty) TextSpan(text: prefix, style: style),
          ..._inline(content, style),
        ],
      ),
    );
  }

  List<TextSpan> _inline(String s, TextStyle base) {
    final spans = <TextSpan>[];
    final pattern = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*');
    var last = 0;
    for (final m in pattern.allMatches(s)) {
      if (m.start > last) {
        spans.add(TextSpan(text: s.substring(last, m.start), style: base));
      }
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: base.copyWith(fontWeight: FontWeight.bold),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: m.group(2),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      last = m.end;
    }
    if (last < s.length) {
      spans.add(TextSpan(text: s.substring(last), style: base));
    }
    if (spans.isEmpty) spans.add(TextSpan(text: s, style: base));
    return spans;
  }
}
