import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/platform/file_picker_adapter.dart';
import '../../data/repositories/midad_store.dart';
import '../library/library_screen.dart';
import '../writing/writing_screen.dart';
import '../v14/v14_hub.dart';

String salonStatusLabel(String status) => switch (status) {
  'ready' => AppStrings.salonReady,
  'held' => AppStrings.salonHeld,
  'archived' => AppStrings.salonArchived,
  _ => AppStrings.salonPreparing,
};

String salonTypeLabel(String type) => switch (type) {
  'book' => AppStrings.sessionTypeBook,
  'review' => AppStrings.sessionTypeReview,
  _ => AppStrings.sessionTypeTopic,
};

class SalonScreen extends StatefulWidget {
  final MidadStore store;
  final FilePickerAdapter filePicker;
  const SalonScreen({
    super.key,
    required this.store,
    this.filePicker = const SystemFilePickerAdapter(),
  });
  @override
  State<SalonScreen> createState() => _SalonState();
}

class _SalonState extends State<SalonScreen> {
  String tab = 'book';
  String query = '';
  final searchCtl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list =
            store.salonDrafts
                .where(
                  (d) =>
                      d.type == tab &&
                      matchesQuery(query, [
                        d.title,
                        d.body,
                        d.question,
                        d.summary,
                        d.keyIdeas,
                      ]),
                )
                .toList()
              ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        return Scaffold(
          body: ListView(
            key: const PageStorageKey('salon'),
            padding: const EdgeInsets.all(16),
            children: [
              const PageHeader(
                title: AppStrings.salon,
                description: AppStrings.salonIntro,
              ),
              Wrap(
                spacing: 6,
                children: [
                  StatusChip(label: AppStrings.salonPrivate),
                  StatusChip(label: AppStrings.salonOffline),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: MidadPrimaryButton(
                  label: AppStrings.newSessionSalon,
                  icon: Icons.add,
                  height: 52,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          SalonFormPage(store: store, initialType: tab),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              MidadSearchField(
                hint: AppStrings.searchTitle,
                controller: searchCtl,
                onChanged: (v) => setState(() => query = v),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (key, label) in [
                      ('book', AppStrings.salonBookSessions),
                      ('topic', AppStrings.salonTopicSessions),
                      ('review', AppStrings.salonReviews),
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: FilterChipX(
                          label: label,
                          selected: tab == key,
                          onTap: () => setState(() => tab = key),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (list.isEmpty)
                EmptyState(
                  message: AppStrings.salonEmpty,
                  icon: Icons.forum_outlined,
                  actionLabel: AppStrings.newSessionSalon,
                  onAction: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          SalonFormPage(store: store, initialType: tab),
                    ),
                  ),
                )
              else
                for (final d in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: SalonCard(
                            title: d.title,
                            typeLabel: salonTypeLabel(d.type),
                            excerpt: d.summary.isEmpty ? d.body : d.summary,
                            dateLabel: fmtDate(d.updatedAt),
                            statusLabel: salonStatusLabel(d.status),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SalonDetailPage(
                                  store: store,
                                  sessionId: d.id,
                                  filePicker: widget.filePicker,
                                ),
                              ),
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'copy') {
                              Clipboard.setData(
                                ClipboardData(
                                  text: '${d.title}\n${d.body}\n${d.summary}',
                                ),
                              );
                              midadSnack(context, AppStrings.draftCopied);
                            } else if (v == 'delete') {
                              store.deleteSalonDraft(d.id);
                              midadSnack(
                                context,
                                AppStrings.movedToTrash,
                                onUndo: store.undoDeleteSalon,
                              );
                            }
                          },
                          itemBuilder: (_) => [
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
            ],
          ),
        );
      },
    );
  }
}

class SalonDetailPage extends StatelessWidget {
  final MidadStore store;
  final String sessionId;
  final FilePickerAdapter filePicker;
  const SalonDetailPage({
    super.key,
    required this.store,
    required this.sessionId,
    this.filePicker = const SystemFilePickerAdapter(),
  });
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        SalonSession? d;
        for (final e in store.salonDrafts) {
          if (e.id == sessionId) d = e;
        }
        if (d == null) {
          return Scaffold(
            appBar: AppBar(title: Text(AppStrings.salon)),
            body: EmptyState(message: AppStrings.resultUnavailable),
          );
        }
        final session = d;
        final p = context.palette;
        final size = store.prefs.readingTextSize;
        Widget block(String title, String body) => body.isEmpty
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(title: title),
                  BaseCard(
                    child: Text(
                      body,
                      style: TextStyle(fontSize: size, height: 1.85),
                    ),
                  ),
                ],
              );
        return Scaffold(
          appBar: AppBar(
            title: Text(session.title),
            actions: [
              MidadIconButton(
                icon: Icons.edit_outlined,
                label: AppStrings.edit,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        SalonFormPage(store: store, existing: session),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 6,
                children: [
                  CategoryChip(label: salonTypeLabel(session.type)),
                  StatusChip(label: salonStatusLabel(session.status)),
                  StatusChip(label: fmtDate(session.updatedAt)),
                ],
              ),
              if (session.bookId != null &&
                  store.bookById(session.bookId) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: QuickActionCard(
                    label: store.bookById(session.bookId)!.title,
                    icon: Icons.menu_book_outlined,
                    onTap: () => openBook(
                      context,
                      store,
                      store.bookById(session.bookId)!,
                      filePicker: filePicker,
                    ),
                  ),
                ),
              if (session.externalBookTitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    session.externalBookTitle,
                    style: TextStyle(color: p.muted, fontSize: 18),
                  ),
                ),
              block(AppStrings.salonQuestion, session.question),
              block(AppStrings.salonPointsField, session.body),
              block(AppStrings.salonKeyIdeas, session.keyIdeas),
              block(AppStrings.salonSummaryField, session.summary),
              V14(
                store,
                filePicker: filePicker,
              ).attachmentSection(context, 'salon', session.id, session.title),
              const SectionHeader(title: AppStrings.linkedItems),
              for (final id in session.linkedBookIds)
                if (store.bookById(id) != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: QuickActionCard(
                      label: store.bookById(id)!.title,
                      icon: Icons.menu_book_outlined,
                      onTap: () => openBook(
                        context,
                        store,
                        store.bookById(id)!,
                        filePicker: filePicker,
                      ),
                    ),
                  ),
              for (final id in session.linkedQuoteIds)
                for (final q in store.quotes.where((q) => q.id == id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: QuoteCard(
                      text: q.text,
                      author: q.author,
                      source: q.source,
                      page: q.page,
                      fontSize: size,
                    ),
                  ),
              for (final id in session.linkedWritingIds)
                for (final w in store.writings.where((w) => w.id == id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: WritingCard(
                      title: w.title,
                      excerpt: w.body,
                      category: w.category,
                      dateLabel: fmtDate(w.updatedAt),
                      draft: w.status != 'complete',
                      onTap: () => openEditor(
                        context,
                        store,
                        entry: w,
                        filePicker: filePicker,
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class SalonFormPage extends StatefulWidget {
  final MidadStore store;
  final SalonSession? existing;
  final String initialType;
  const SalonFormPage({
    super.key,
    required this.store,
    this.existing,
    this.initialType = 'topic',
  });
  @override
  State<SalonFormPage> createState() => _SalonFormState();
}

class _SalonFormState extends State<SalonFormPage> {
  late String type = widget.existing?.type ?? widget.initialType;
  late final title = TextEditingController(text: widget.existing?.title ?? '');
  late final question = TextEditingController(
    text: widget.existing?.question ?? '',
  );
  late final body = TextEditingController(
    text:
        widget.existing?.body ??
        (widget.existing == null ? AppStrings.salonTemplate : ''),
  );
  late final keyIdeas = TextEditingController(
    text: widget.existing?.keyIdeas ?? '',
  );
  late final summary = TextEditingController(
    text: widget.existing?.summary ?? '',
  );
  late final external = TextEditingController(
    text: widget.existing?.externalBookTitle ?? '',
  );
  late String? bookId = widget.existing?.bookId;
  late String status = widget.existing?.status ?? 'preparing';
  late final linkedBooks = <String>{...?widget.existing?.linkedBookIds};
  late final linkedQuotes = <String>{...?widget.existing?.linkedQuoteIds};
  late final linkedWritings = <String>{...?widget.existing?.linkedWritingIds};
  DateTime? sessionDate;

  @override
  void initState() {
    super.initState();
    sessionDate = widget.existing?.sessionDate;
  }

  void _save() {
    if (title.text.trim().isEmpty) {
      midadSnack(context, AppStrings.enterTopicTitle);
      return;
    }
    widget.store.upsertSalonDraft(
      SalonSession(
        id: widget.existing?.id,
        title: title.text.trim(),
        type: type,
        question: question.text.trim(),
        body: body.text,
        keyIdeas: keyIdeas.text.trim(),
        summary: summary.text.trim(),
        bookId: bookId,
        externalBookTitle: external.text.trim(),
        linkedBookIds: linkedBooks.toList(),
        linkedQuoteIds: linkedQuotes.toList(),
        linkedWritingIds: linkedWritings.toList(),
        sessionDate: sessionDate,
        status: status,
        createdAt: widget.existing?.createdAt,
      ),
    );
    Navigator.pop(context);
  }

  Future<void> _pickLinks(String kind) async {
    final store = widget.store;
    await midadSheet<void>(
      context,
      StatefulBuilder(
        builder: (c, setSheet) {
          final items = switch (kind) {
            'books' => [
              for (final b in store.books) (b.id, b.title, linkedBooks),
            ],
            'quotes' => [
              for (final q in store.quotes) (q.id, q.text, linkedQuotes),
            ],
            _ => [
              for (final w in store.writings) (w.id, w.title, linkedWritings),
            ],
          };
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CompactHeader(
                title: kind == 'books'
                    ? AppStrings.linkBooks
                    : kind == 'quotes'
                    ? AppStrings.linkQuotes
                    : AppStrings.linkWritings,
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (id, label, set) in items)
                      CheckboxListTile(
                        title: Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        value: set.contains(id),
                        onChanged: (v) => setSheet(
                          () => v == true ? set.add(id) : set.remove(id),
                        ),
                      ),
                  ],
                ),
              ),
              sheetPrimary(c, AppStrings.close, () => Navigator.pop(c)),
            ],
          );
        },
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null
              ? AppStrings.newSessionSalon
              : AppStrings.editSalonDraft,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final t in ['book', 'topic', 'review'])
                FilterChipX(
                  label: salonTypeLabel(t),
                  selected: type == t,
                  onTap: () => setState(() => type = t),
                ),
            ],
          ),
          const SizedBox(height: 14),
          MidadTextField(label: AppStrings.salonTopicField, controller: title),
          if (type == 'book' || type == 'review') ...[
            DropdownButtonFormField<String?>(
              initialValue: bookId,
              decoration: InputDecoration(
                labelText: AppStrings.bookFromLibraryField,
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('—')),
                for (final b in store.books)
                  DropdownMenuItem(value: b.id, child: Text(b.title)),
              ],
              onChanged: (v) => setState(() => bookId = v),
            ),
            const SizedBox(height: 12),
            MidadTextField(
              label: AppStrings.salonExternalBook,
              controller: external,
            ),
          ],
          MidadTextField(
            label: AppStrings.salonQuestion,
            controller: question,
            maxLines: 2,
          ),
          MidadTextField(
            label: AppStrings.salonPointsField,
            controller: body,
            hint: AppStrings.salonPointsHint,
            maxLines: 8,
          ),
          MidadTextField(
            label: AppStrings.salonKeyIdeas,
            controller: keyIdeas,
            maxLines: 3,
          ),
          MidadTextField(
            label: AppStrings.salonSummaryField,
            controller: summary,
            maxLines: 3,
          ),
          ListTile(
            title: Text(
              AppStrings.dateLabel(
                sessionDate == null ? '—' : fmtDate(sessionDate!),
              ),
            ),
            trailing: const Icon(Icons.calendar_month_outlined),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: sessionDate ?? DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (d != null) setState(() => sessionDate = d);
            },
          ),
          const CompactHeader(title: AppStrings.salonStatusField),
          Wrap(
            spacing: 6,
            children: [
              for (final (v, l) in [
                ('preparing', AppStrings.salonPreparing),
                ('ready', AppStrings.salonReady),
                ('held', AppStrings.salonHeld),
                ('archived', AppStrings.salonArchived),
              ])
                FilterChipX(
                  label: l,
                  selected: status == v,
                  onTap: () => setState(() => status = v),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              MidadSecondaryButton(
                label: '${AppStrings.linkBooks} (${linkedBooks.length})',
                height: 36,
                onPressed: () => _pickLinks('books'),
              ),
              MidadSecondaryButton(
                label: '${AppStrings.linkQuotes} (${linkedQuotes.length})',
                height: 36,
                onPressed: () => _pickLinks('quotes'),
              ),
              MidadSecondaryButton(
                label: '${AppStrings.linkWritings} (${linkedWritings.length})',
                height: 36,
                onPressed: () => _pickLinks('writings'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            AppStrings.salonDraftLocalOnly,
            style: TextStyle(color: context.palette.muted),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: MidadPrimaryButton(
              label: AppStrings.saveDraft,
              height: 52,
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }
}
