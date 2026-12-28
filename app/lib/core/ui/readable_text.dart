import 'package:material_ui/material_ui.dart';

/// Text to read and to copy from: selectable, and plain text to a screen reader.
///
/// `SelectableText` is a read-only text field to assistive technology, and in the
/// browser such a field holds its text only while it has the focus: a screen reader
/// found an empty, disabled text box where the one-time password, the invitation
/// code or the server's log stood. Inside a [SelectionArea] a plain [Text] can be
/// selected all the same.
class ReadableText extends StatelessWidget {
  const ReadableText(String this.text, {super.key, this.style}) : span = null;

  const ReadableText.rich(InlineSpan this.span, {super.key, this.style})
    : text = null;

  final String? text;
  final InlineSpan? span;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SelectionArea(
    child: switch (span) {
      final span? => Text.rich(span, style: style),
      null => Text(text ?? '', style: style),
    },
  );
}
