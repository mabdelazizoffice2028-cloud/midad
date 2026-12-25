import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/reliability/editor_draft_file.dart';
import '../../data/platform/file_picker_adapter.dart';
import '../../data/repositories/midad_store.dart';
import '../v14/v14_hub.dart';

class WritingScreen extends StatefulWidget {
  final MidadStore store;
  final FilePickerAdapter filePicker;
  const WritingScreen({
    super.key,
    required this.store,
    this.filePicker = const SystemFilePickerAdapter(),
  });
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
                    onPressed: () => openEditor(
                      context,
                      store,
                      filePicker: widget.filePicker,
                    ),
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
                  onAction: () =>
                      openEditor(context, store, filePicker: widget.filePicker),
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
                            onTap: () => openEditor(
                              context,
                              store,
                              entry: w,
                              filePicker: widget.filePicker,
                            ),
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
                                  openEditor(
                                    context,
                                    store,
                                    entry: entry,
                                    filePicker: widget.filePicker,
                                  );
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

void openEditor(
  BuildContext context,
  MidadStore store, {
  WritingEntry? entry,
  FilePickerAdapter filePicker = const SystemFilePickerAdapter(),
}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => WritingEditorPage(
        store: store,
        existing: entry,
        filePicker: filePicker,
      ),
    ),
  );
}

/// Page-like Amiri editor, markdown-style formatting, debounced autosave
/// with honest Saving/Saved/Failed states (BRD §6.3–6.4).
///
/// Report item 3-1: a keystroke no longer rewrites the whole
/// library. Typing only marks the draft dirty; the draft is written
/// to its own small file after [draftDebounce] (and at most every
/// [draftMaxWait] during continuous typing), and the canonical
/// whole-library save runs after [canonicalDebounce] of quiet, on
/// exit, or on retry. Version-history snapshots are taken at most
/// every [snapshotInterval] while editing, plus once on exit when
/// the content changed since the last snapshot, so the retained
/// history spans sessions instead of the last few pauses.
class WritingEditorPage extends StatefulWidget {
  final MidadStore store;
  final WritingEntry? existing;
  final FilePickerAdapter filePicker;

  /// Injectable for tests; production writes per-record draft files
  /// under the application documents directory.
  final EditorDraftFileStore? draftStore;
  final Duration draftDebounce;
  final Duration draftMaxWait;
  final Duration canonicalDebounce;
  final Duration snapshotInterval;

  const WritingEditorPage({
    super.key,
    required this.store,
    this.existing,
    this.filePicker = const SystemFilePickerAdapter(),
    this.draftStore,
    this.draftDebounce = const Duration(milliseconds: 1200),
    this.draftMaxWait = const Duration(seconds: 10),
    this.canonicalDebounce = const Duration(seconds: 4),
    this.snapshotInterval = const Duration(minutes: 5),
  });
  @override
  State<WritingEditorPage> createState() => _EditorState();
}

enum _SaveState { idle, saving, saved, failed }

class _EditorState extends State<WritingEditorPage>
    with WidgetsBindingObserver {
  late final WritingEntry entry =
      widget.existing ?? WritingEntry(title: '', body: '');
  late final titleCtl = TextEditingController(text: entry.title);
  late final bodyCtl = TextEditingController(text: entry.body);
  late final categoryCtl = TextEditingController(text: entry.category);
  late final tagsCtl = TextEditingController(text: entry.tags.join('، '));
  late final EditorDraftFileStore draftStore =
      widget.draftStore ?? EditorDraftFileStore();
  Timer? draftTimer;
  Timer? canonicalTimer;
  _SaveState saveState = _SaveState.idle;
  bool preview = false;

  /// Focus mode: only the page (title + body) and the word count.
  bool focusMode = false;
  int writeSeq = 0;

  /// Last content confirmed by a canonical save. Advances after
  /// every successful save so a later draft is always bound to the
  /// document it actually diverged from.
  late String baseTitle = entry.title;
  late String baseBody = entry.body;
  late final String sessionId = newId();

  /// When the current unsaved burst started (bounds draft latency
  /// during continuous typing), and when the last version snapshot
  /// was taken in this session.
  DateTime? dirtySince;
  bool userEdited = false;
  DateTime? lastSnapshotAt;
  bool snapshotDirty = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerRecovery());
  }

  /// Offers the newest recoverable draft: the per-record draft file
  /// first, then a legacy in-library checkpoint from before the
  /// draft file existed. A draft bound to different confirmed
  /// content is stale and is discarded, never applied silently.
  Future<void> _offerRecovery() async {
    if (!mounted) return;
    final base = MidadStore.strongChecksumOf({
      'title': entry.title,
      'body': entry.body,
    });
    bool bound(String? sha, int? length) =>
        sha == null || (sha == base.sha256 && length == base.length);

    final draft = await draftStore.read(entry.id);
    if (!mounted) return;
    // The user already started typing: never interrupt or overwrite.
    if (userEdited) return;
    if (draft != null) {
      if (!bound(draft.baseSha256, draft.baseLength)) {
        await draftStore.delete(entry.id);
      } else if (draft.title != entry.title ||
          draft.body != entry.body ||
          draft.category != entry.category ||
          draft.status != entry.status ||
          draft.tags.join('، ') != entry.tags.join('، ')) {
        final restore = await _confirmRestore();
        if (!mounted) return;
        if (restore) {
          titleCtl.text = draft.title;
          bodyCtl.text = draft.body;
          categoryCtl.text = draft.category;
          tagsCtl.text = draft.tags.join('، ');
          setState(() => entry.status = draft.status);
          _scheduleSave();
        } else {
          await draftStore.delete(entry.id);
          widget.store.clearCheckpoint(entry.id);
        }
        return;
      } else {
        // Draft identical to the confirmed document: nothing to do.
        await draftStore.delete(entry.id);
        return;
      }
    }

    final cp = widget.store.checkpointFor(entry.id);
    if (cp == null) return;
    if (!bound(cp['baseSha256'] as String?, cp['baseLength'] as int?)) {
      widget.store.clearCheckpoint(entry.id);
      return;
    }
    if (cp['body'] == entry.body && cp['title'] == entry.title) return;
    final restore = await _confirmRestore();
    if (!mounted) return;
    if (restore) {
      titleCtl.text = '${cp['title'] ?? ''}';
      bodyCtl.text = '${cp['body'] ?? ''}';
      _scheduleSave();
    } else {
      widget.store.clearCheckpoint(entry.id);
    }
  }

  Future<bool> _confirmRestore() => confirmDialog(
    context,
    title: 'مسودة قابلة للاسترداد',
    body: 'وجد مداد مسودة أحدث من آخر حفظ مؤكد لهذا النص. استعادتها؟',
    confirmLabel: 'استعادة المسودة',
    destructive: false,
  );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // Flush only the small draft file, not the whole library:
      // backgrounding must stay cheap, and the draft is enough to
      // recover if the system kills the app while it is away.
      _flushDraft();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    draftTimer?.cancel();
    canonicalTimer?.cancel();
    // Final flush so navigation never loses the draft: one exit
    // snapshot (when due) plus the canonical save. The draft file
    // is removed only after that save is confirmed; if the app is
    // killed first, the draft remains recoverable on next open.
    _syncEntry();
    if (entry.title.trim().isNotEmpty || entry.body.trim().isNotEmpty) {
      _snapshotIfDue(onExit: true);
      final savedTitle = entry.title;
      final savedBody = entry.body;
      widget.store.autosaveWriting(entry).then((ok) {
        if (ok) {
          widget.store.clearCheckpoint(entry.id);
          // Only clear the draft if it still holds what was saved.
          draftStore.read(entry.id).then((draft) {
            if (draft != null &&
                draft.title == savedTitle &&
                draft.body == savedBody) {
              draftStore.delete(entry.id);
            }
          });
        }
      });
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

  /// Keystroke path (report item 3-1): no serialisation, no hashing
  /// of the library, no store write — just timers. The save
  /// indicator flips to "saving" once per burst, not per keystroke.
  void _scheduleSave() {
    userEdited = true;
    dirtySince ??= DateTime.now();
    snapshotDirty = true;
    if (saveState != _SaveState.saving && mounted) {
      setState(() => saveState = _SaveState.saving);
    }
    final waited = DateTime.now().difference(dirtySince!);
    final draftDelay = waited >= widget.draftMaxWait
        ? Duration.zero
        : widget.draftDebounce;
    draftTimer?.cancel();
    draftTimer = Timer(draftDelay, _flushDraft);
    canonicalTimer?.cancel();
    canonicalTimer = Timer(widget.canonicalDebounce, _save);
  }

  /// Writes only this record's draft file, bound to the last
  /// confirmed content.
  void _flushDraft() {
    draftTimer?.cancel();
    if (dirtySince == null) return;
    _syncEntry();
    final base = MidadStore.strongChecksumOf({
      'title': baseTitle,
      'body': baseBody,
    });
    draftStore.write(
      EditorDraft(
        recordId: entry.id,
        title: entry.title,
        body: entry.body,
        category: entry.category,
        tags: List.of(entry.tags),
        status: entry.status,
        baseSha256: base.sha256,
        baseLength: base.length,
        sessionId: sessionId,
        at: DateTime.now(),
      ),
    );
    // The draft now covers everything typed so far; a new burst
    // starts its own max-wait window.
    dirtySince = null;
  }

  void _snapshotIfDue({bool onExit = false}) {
    if (!snapshotDirty) return;
    final last = lastSnapshotAt;
    final due =
        onExit ||
        last == null ||
        DateTime.now().difference(last) >= widget.snapshotInterval;
    if (!due) return;
    _syncEntry();
    widget.store.snapshotVersion(
      'writing',
      entry.id,
      entry.toJson(),
      'autosaveCheckpoint',
    );
    lastSnapshotAt = DateTime.now();
    snapshotDirty = false;
  }

  Future<void> _save() async {
    canonicalTimer?.cancel();
    _syncEntry();
    if (entry.title.trim().isEmpty && entry.body.trim().isEmpty) {
      // Nothing to save and nothing to recover later.
      dirtySince = null;
      draftStore.delete(entry.id);
      widget.store.clearCheckpoint(entry.id);
      if (mounted) setState(() => saveState = _SaveState.idle);
      return;
    }
    final seq = ++writeSeq;
    final savedTitle = entry.title;
    final savedBody = entry.body;
    final savedCategory = entry.category;
    final savedTags = entry.tags.join('، ');
    final savedStatus = entry.status;
    _snapshotIfDue();
    final ok = await widget.store.autosaveWriting(entry);
    if (ok) {
      // Advance the base: later drafts bind to this confirmed
      // content, and the draft/checkpoint that led here are done
      // unless the user kept typing during the save.
      baseTitle = savedTitle;
      baseBody = savedBody;
      final stillCurrent =
          titleCtl.text == savedTitle &&
          bodyCtl.text == savedBody &&
          categoryCtl.text.trim() == savedCategory &&
          tagsCtl.text
                  .split(RegExp(r'[,،]'))
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .join('، ') ==
              savedTags &&
          entry.status == savedStatus;
      if (stillCurrent) {
        dirtySince = null;
        widget.store.clearCheckpoint(entry.id);
        draftStore.delete(entry.id);
      } else {
        _flushDraftSoon();
      }
    }
    if (!mounted || seq != writeSeq) return; // older write never wins UI
    setState(() => saveState = ok ? _SaveState.saved : _SaveState.failed);
  }

  void _flushDraftSoon() {
    draftTimer?.cancel();
    draftTimer = Timer(widget.draftDebounce, _flushDraft);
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
            icon: focusMode
                ? Icons.fullscreen_exit_outlined
                : Icons.center_focus_strong_outlined,
            label: focusMode ? 'إظهار الأدوات' : 'وضع التركيز',
            selected: focusMode,
            onPressed: () => setState(() => focusMode = !focusMode),
          ),
          MidadIconButton(
            icon: preview ? Icons.edit_outlined : Icons.visibility_outlined,
            label: preview ? AppStrings.editMode : AppStrings.preview,
            onPressed: () => setState(() => preview = !preview),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!preview && !focusMode)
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
                  _tool(Icons.attach_file_outlined, 'المرفقات', () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (c) => SafeArea(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: V14(store, filePicker: widget.filePicker)
                              .attachmentSection(
                                c,
                                'writing',
                                entry.id,
                                entry.title,
                              ),
                        ),
                      ),
                    );
                  }),
                  _tool(Icons.history_outlined, 'سجل الإصدارات', () {
                    V14(store, filePicker: widget.filePicker).openHistory(
                      context,
                      'writing',
                      entry.id,
                      (payload) {
                        store.snapshotVersion(
                          'writing',
                          entry.id,
                          entry.toJson(),
                          'preRestoreSnapshot',
                        );
                        widget.store.clearCheckpoint(entry.id);
                        draftStore.delete(entry.id);
                        titleCtl.text = '${payload['title'] ?? ''}';
                        bodyCtl.text = '${payload['body'] ?? ''}';
                        _scheduleSave();
                      },
                    );
                  }),
                  _tool(Icons.archive_outlined, 'حزمة تصدير', () {
                    _syncEntry();
                    V14(store, filePicker: widget.filePicker).exportPackage(
                      context,
                      name: 'midad-writing-${entry.id}',
                      data: {
                        'writing': entry.toJson(),
                        'markdown': store.exportWritings([entry]),
                      },
                      included: V14(
                        store,
                        filePicker: widget.filePicker,
                      ).forParent('writing', entry.id),
                    );
                  }),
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
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: AnimatedBuilder(
              animation: Listenable.merge([titleCtl, bodyCtl]),
              builder: (context, _) {
                final words = countWords(bodyCtl.text);
                final chars = bodyCtl.text.length;
                return Semantics(
                  liveRegion: true,
                  label: '${AppStrings.wordCountLabel(words)}، $chars حرفًا',
                  child: Row(
                    children: [
                      Icon(
                        Icons.text_fields_outlined,
                        size: 16,
                        color: p.muted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${AppStrings.wordCountLabel(words)} · $chars حرفًا',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (!focusMode)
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
