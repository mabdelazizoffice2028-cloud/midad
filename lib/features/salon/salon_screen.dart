import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/repositories/midad_store.dart';

/// Literary salon placeholder: disciplined by design.
/// Drafts are prepared locally and reviewed by the owner; the app never
/// publishes anything automatically and has no network access at all.
class SalonScreen extends StatelessWidget {
  final MidadStore store;
  const SalonScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SalonDraftFormPage(store: store)),
        ),
        icon: Icon(Icons.add),
        label: Text(AppStrings.newSalonDraft),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          Card(
            color: AppColors.sand,
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.forum_outlined, color: AppColors.brown),
                      SizedBox(width: 8),
                      Text(
                        AppStrings.salonTitle,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.brown,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  Text(AppStrings.salonIntro, style: TextStyle(height: 1.9)),
                  SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: Icon(Icons.lock_outline, size: 16),
                        label: Text(AppStrings.salonNoAutoPublish),
                      ),
                      Chip(
                        avatar: Icon(Icons.wifi_off, size: 16),
                        label: Text(AppStrings.salonOffline),
                      ),
                      Chip(
                        avatar: Icon(Icons.rate_review_outlined, size: 16),
                        label: Text(AppStrings.salonReviewFirst),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          sectionTitle(AppStrings.salonDrafts, icon: Icons.drafts_outlined),
          if (store.salonDrafts.isEmpty)
            emptyState(AppStrings.salonEmpty, Icons.forum_outlined)
          else
            ...store.salonDrafts.map(
              (d) => Card(
                child: ListTile(
                  leading: Icon(Icons.drafts_outlined, color: AppColors.blue),
                  title: Text(d.title),
                  subtitle: Text(
                    '${fmtDate(d.createdAt)}${d.body.isEmpty ? '' : '\n${d.body}'}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: d.body.isNotEmpty,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          SalonDraftFormPage(store: store, draft: d),
                    ),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'copy') {
                        await Clipboard.setData(
                          ClipboardData(text: '${d.title}\n\n${d.body}'),
                        );
                        if (context.mounted) {
                          snack(context, AppStrings.draftCopied);
                        }
                      } else if (v == 'delete' &&
                          await confirmDelete(context, '«${d.title}»')) {
                        store.deleteSalonDraft(d.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(AppStrings.deleted),
                              action: SnackBarAction(
                                label: AppStrings.undo,
                                onPressed: store.undoDeleteSalon,
                              ),
                            ),
                          );
                        }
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
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SalonDraftFormPage extends StatefulWidget {
  final MidadStore store;
  final SalonDraft? draft;
  const SalonDraftFormPage({super.key, required this.store, this.draft});
  @override
  State<SalonDraftFormPage> createState() => _SalonDraftFormState();
}

class _SalonDraftFormState extends State<SalonDraftFormPage> {
  late final title = TextEditingController(text: widget.draft?.title ?? '');
  late final body = TextEditingController(
    text: widget.draft?.body ?? AppStrings.salonTemplate,
  );
  late final summary = TextEditingController(text: widget.draft?.summary ?? '');
  late String status = widget.draft?.status ?? 'preparing';

  @override
  void dispose() {
    title.dispose();
    body.dispose();
    summary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.draft == null
              ? AppStrings.newSalonDraftTitle
              : AppStrings.editSalonDraft,
        ),
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          TextField(
            controller: title,
            decoration: fieldDec(AppStrings.salonTopicField),
          ),
          SizedBox(height: 12),
          TextField(
            controller: body,
            maxLines: 10,
            decoration: fieldDec(
              AppStrings.salonPointsField,
              hint: AppStrings.salonPointsHint,
            ),
            style: TextStyle(height: 1.9),
          ),
          SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in [
                ('preparing', AppStrings.salonPreparing),
                ('ready', AppStrings.salonReady),
                ('held', AppStrings.salonHeld),
                ('archived', AppStrings.salonArchived),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: status == value,
                  onSelected: (_) => setState(() => status = value),
                ),
            ],
          ),
          SizedBox(height: 12),
          TextField(
            controller: summary,
            maxLines: 4,
            decoration: fieldDec(AppStrings.salonSummaryField),
          ),
          Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              AppStrings.salonDraftLocalOnly,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
          SizedBox(height: 20),
          FilledButton.icon(
            icon: Icon(Icons.save_outlined),
            label: Text(AppStrings.saveDraft),
            onPressed: () {
              if (title.text.trim().isEmpty) {
                snack(context, AppStrings.enterTopicTitle);
                return;
              }
              final draft = widget.draft ?? SalonDraft(title: '');
              draft
                ..title = title.text.trim()
                ..body = body.text.trim()
                ..status = status
                ..summary = summary.text.trim();
              widget.store.upsertSalonDraft(draft);
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
