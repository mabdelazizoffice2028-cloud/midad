import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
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
  WritingKind kind = WritingKind.entry;
  String query = '';

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final entries = store
        .writingsOfKind(kind)
        .where((w) => matchesQuery(query, [w.title, w.body]))
        .toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WritingFormPage(store: store, kind: kind),
          ),
        ),
        icon: Icon(Icons.add),
        label: Text(
          kind == WritingKind.entry ? AppStrings.newEntry : AppStrings.newSpark,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<WritingKind>(
              segments: [
                ButtonSegment(
                  value: WritingKind.entry,
                  icon: Icon(Icons.edit_note),
                  label: Text(AppStrings.writingsTab),
                ),
                ButtonSegment(
                  value: WritingKind.spark,
                  icon: Icon(Icons.auto_awesome),
                  label: Text(AppStrings.sparksTab),
                ),
              ],
              selected: {kind},
              onSelectionChanged: (s) => setState(() => kind = s.first),
            ),
          ),
          searchField(
            kind == WritingKind.entry
                ? AppStrings.searchWritings
                : AppStrings.searchSparks,
            (v) => setState(() => query = v),
          ),
          Expanded(
            child: entries.isEmpty
                ? emptyState(
                    kind == WritingKind.entry
                        ? AppStrings.writingsEmpty
                        : AppStrings.sparksEmpty,
                    kind == WritingKind.entry
                        ? Icons.edit_note
                        : Icons.auto_awesome_outlined,
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 90),
                    itemCount: entries.length,
                    itemBuilder: (_, i) {
                      final w = entries[i];
                      return Card(
                        color: w.pinned ? AppColors.sand : AppColors.card,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WritingFormPage(
                                store: store,
                                kind: w.kind,
                                entry: w,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(18, 14, 8, 14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          if (w.pinned) ...[
                                            Icon(
                                              Icons.push_pin,
                                              size: 16,
                                              color: AppColors.gold,
                                            ),
                                            SizedBox(width: 4),
                                          ],
                                          Expanded(
                                            child: Text(
                                              w.title,
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                                color: AppColors.blue,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 6),
                                      Text(
                                        w.body,
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(height: 1.8),
                                      ),
                                      SizedBox(height: 6),
                                      Text(
                                        '${fmtDate(w.updatedAt)} · ${AppStrings.wordCountLabel(w.wordCount)}${w.category.isEmpty ? '' : ' · ${w.category}'} · ${w.status == 'complete' ? AppStrings.statusComplete : AppStrings.statusDraft}',
                                        style: TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (v) async {
                                    if (v == 'convert') {
                                      store.convertSparkToEntry(w);
                                      snack(
                                        context,
                                        AppStrings.convertedToEntry,
                                      );
                                    } else if (v == 'pin') {
                                      store.togglePin(w);
                                    } else if (v == 'copy') {
                                      await Clipboard.setData(
                                        ClipboardData(
                                          text: '${w.title}\n\n${w.body}',
                                        ),
                                      );
                                      if (context.mounted) {
                                        snack(
                                          context,
                                          AppStrings.writingCopied,
                                        );
                                      }
                                    } else if (v == 'delete' &&
                                        await confirmDelete(
                                          context,
                                          '«${w.title}»',
                                        )) {
                                      store.deleteWriting(w.id);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(AppStrings.deleted),
                                            action: SnackBarAction(
                                              label: AppStrings.undo,
                                              onPressed:
                                                  store.undoDeleteWriting,
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    if (w.kind == WritingKind.spark)
                                      PopupMenuItem(
                                        value: 'convert',
                                        child: Text(AppStrings.convertToEntry),
                                      ),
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
                                      value: 'delete',
                                      child: Text(AppStrings.delete),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class WritingFormPage extends StatefulWidget {
  final MidadStore store;
  final WritingKind kind;
  final WritingEntry? entry;
  const WritingFormPage({
    super.key,
    required this.store,
    required this.kind,
    this.entry,
  });
  @override
  State<WritingFormPage> createState() => _WritingFormState();
}

class _WritingFormState extends State<WritingFormPage> {
  late final title = TextEditingController(text: widget.entry?.title ?? '');
  late final body = TextEditingController(text: widget.entry?.body ?? '');
  late final category = TextEditingController(
    text: widget.entry?.category ?? '',
  );
  late bool pinned = widget.entry?.pinned ?? false;
  late String status = widget.entry?.status ?? 'draft';
  late final WritingEntry entry =
      widget.entry ?? WritingEntry(title: '', body: '', kind: widget.kind);

  void _autosave() {
    if (body.text.trim().isEmpty && title.text.trim().isEmpty) return;
    final isSpark = widget.kind == WritingKind.spark;
    entry
      ..title = title.text.trim().isEmpty
          ? (isSpark ? AppStrings.untitledSpark : AppStrings.untitledEntry)
          : title.text.trim()
      ..body = body.text.trim()
      ..pinned = pinned
      ..category = category.text.trim()
      ..status = status;
    widget.store.upsertWriting(entry);
  }

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    category.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSpark = widget.kind == WritingKind.spark;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.entry == null
              ? (isSpark ? AppStrings.newSpark : AppStrings.newEntry)
              : (isSpark ? AppStrings.editSpark : AppStrings.editEntry),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          TextField(
            controller: title,
            onChanged: (_) => _autosave(),
            decoration: fieldDec(
              isSpark ? AppStrings.sparkTitleField : AppStrings.entryTitleField,
            ),
          ),
          SizedBox(height: 12),
          TextField(
            controller: body,
            onChanged: (_) => setState(_autosave),
            maxLines: isSpark ? 4 : 14,
            decoration: fieldDec(
              isSpark ? AppStrings.sparkBodyField : AppStrings.entryBodyField,
              hint: AppStrings.writingHint,
            ),
            style: TextStyle(height: 1.9, fontSize: 16),
          ),
          SizedBox(height: 12),
          TextField(
            controller: category,
            onChanged: (_) => _autosave(),
            decoration: fieldDec(
              AppStrings.writingCategoryField,
              hint: AppStrings.writingCategoryHint,
            ),
          ),
          SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(AppStrings.statusDraft),
                selected: status == 'draft',
                onSelected: (_) => setState(() {
                  status = 'draft';
                  _autosave();
                }),
              ),
              ChoiceChip(
                label: Text(AppStrings.statusComplete),
                selected: status == 'complete',
                onSelected: (_) => setState(() {
                  status = 'complete';
                  _autosave();
                }),
              ),
            ],
          ),
          SwitchListTile(
            title: Text(AppStrings.pinnedLabel),
            value: pinned,
            onChanged: (v) => setState(() {
              pinned = v;
              _autosave();
            }),
          ),
          Text(
            '${AppStrings.wordCountLabel(body.text.trim().isEmpty ? 0 : body.text.trim().split(RegExp(r'\s+')).length)} · ${AppStrings.autosaved}',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          SizedBox(height: 16),
          FilledButton.icon(
            icon: Icon(Icons.save_outlined),
            label: Text(AppStrings.save),
            onPressed: () {
              if (body.text.trim().isEmpty) {
                snack(context, AppStrings.writeSomethingFirst);
                return;
              }
              _autosave();
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
