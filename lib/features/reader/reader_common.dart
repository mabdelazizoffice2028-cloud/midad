import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Shared chrome for the integrated PDF/EPUB readers (BRD §5.7.2):
/// Amiri type and the approved palette always come from [Theme], never
/// from hard-coded reader colours, except the explicit reader-only sepia
/// surface the EPUB settings offer.

/// Result of the note/quotation dialog. [isQuote] keeps a saved quotation
/// distinct from a personal note, per the book-details data model.
class ReaderNoteDraft {
  const ReaderNoteDraft({required this.text, required this.isQuote});
  final String text;
  final bool isQuote;
}

/// Asks for a note or quotation. When [selectedText] is present it is shown
/// as the quoted source; otherwise this is a manual note anchored to
/// [locationLabel] (current PDF page or EPUB chapter/location), which is
/// how scanned PDFs and non-selectable content are annotated.
Future<ReaderNoteDraft?> showReaderNoteDialog(
  BuildContext context, {
  required String locationLabel,
  String? selectedText,
}) => showDialog<ReaderNoteDraft>(
  context: context,
  builder: (_) => _ReaderNoteDialog(
    locationLabel: locationLabel,
    selectedText: selectedText,
  ),
);

class _ReaderNoteDialog extends StatefulWidget {
  const _ReaderNoteDialog({required this.locationLabel, this.selectedText});
  final String locationLabel;
  final String? selectedText;

  @override
  State<_ReaderNoteDialog> createState() => _ReaderNoteDialogState();
}

class _ReaderNoteDialogState extends State<_ReaderNoteDialog> {
  final _controller = TextEditingController();
  late bool _isQuote =
      widget.selectedText != null && widget.selectedText!.trim().isNotEmpty;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final selectedText = widget.selectedText;
    return AlertDialog(
      title: Text(_isQuote ? 'حفظ اقتباس' : 'ملاحظة قراءة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.locationLabel,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (selectedText != null && selectedText.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.softSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border(
                    right: BorderSide(color: palette.primary, width: 4),
                  ),
                ),
                child: Text(
                  selectedText.trim(),
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    height: 1.7,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.note_alt_outlined),
                  label: Text('ملاحظة'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.format_quote_outlined),
                  label: Text('اقتباس'),
                ),
              ],
              selected: {_isQuote},
              onSelectionChanged: (values) =>
                  setState(() => _isQuote = values.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 2,
              maxLines: 5,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                labelText: _isQuote
                    ? 'تعليقك على الاقتباس (اختياري)'
                    : 'نص الملاحظة',
                hintText: _isQuote
                    ? 'يمكنك الحفظ دون تعليق'
                    : 'اكتب ملاحظتك هنا',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () {
            final text = _controller.text.trim();
            if (!_isQuote && text.isEmpty) return;
            Navigator.of(context)
                .pop(ReaderNoteDraft(text: text, isQuote: _isQuote));
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

/// Full-screen loading state with an Arabic explanation.
class ReaderLoading extends StatelessWidget {
  const ReaderLoading({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen error/recovery state. The message explains what happened in
/// Arabic; [onRetry] reopens the document without touching the saved
/// reading position.
class ReaderError extends StatelessWidget {
  const ReaderError({
    super.key,
    required this.message,
    this.onRetry,
    this.icon = Icons.menu_book_outlined,
  });

  final String message;
  final VoidCallback? onRetry;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: palette.muted),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'لم يتغيّر موضع قراءتك المحفوظ.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small non-colour-only status strip (icon + text), used for the
/// scanned-PDF notice and similar reader states.
class ReaderNoticeBar extends StatelessWidget {
  const ReaderNoticeBar({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.softSurface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: palette.heading, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  height: 1.5,
                  color: palette.text,
                ),
              ),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
      ),
    );
  }
}

/// Whether the platform asks for reduced motion; reader animations then
/// become instant jumps.
bool readerReducedMotion(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;
