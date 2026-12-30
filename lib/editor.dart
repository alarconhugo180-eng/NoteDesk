part of 'main.dart';

class Editor extends StatefulWidget {
  const Editor(this.session, {super.key});
  final Session session;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final text = TextEditingController(text: widget.session.saved);
  bool get dirty => widget.session.saved != text.text;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  bool saving = false;
  Future<void> save() async {
    if (saving || ModalRoute.of(context)?.isCurrent != true) return;
    setState(() => saving = true);
    try {
      await widget.session.save(text.text);
    } catch (failure) {
      if (mounted) {
        setState(() => saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              failure is NoteError ? failure.message : 'Save failed. Check disk access or reopen the note after copying your text.',
            ),
          ),
        );
      }
      return;
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> close() async {
    if (saving) return;
    if (dirty) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (ctx) => Prompt(
          'Discard changes?',
          Icons.edit_off_outlined,
          'Your latest edits will be lost.',
          'Close',
          () => Navigator.pop(ctx, true),
          danger: true,
        ),
      );
      if (leave != true || !mounted) return;
    }
    Navigator.pop(context, false);
  }

  Future<void> copy() async {
    await Clipboard.setData(ClipboardData(text: text.text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Text copied'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final cloud = widget.session is CloudSession;
    final small = MediaQuery.sizeOf(context).width < 650;
    final count = text.text.characters.length;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): save,
        const SingleActivator(LogicalKeyboardKey.escape): close,
      },
      child: Frame(
        Column(
          children: [
            Row(
              children: [
                Icon(Icons.description_outlined, color: context.accent),
                gap,
                Expanded(
                  child: Text(
                    widget.session.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  saving
                      ? 'Saving…'
                      : dirty
                      ? 'Unsaved changes'
                      : cloud
                      ? 'PastyX'
                      : 'On this PC',
                  style: TextStyle(color: context.quiet),
                ),
              ],
            ),
            space,
            Expanded(
              child: Container(
                decoration: context.panel,
                child: Column(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: text,
                        readOnly: saving,
                        autofocus: true,
                        expands: true,
                        maxLines: null,
                        minLines: null,
                        keyboardType: TextInputType.multiline,
                        textAlignVertical: TextAlignVertical.top,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 17, height: 1.55),
                        decoration:
                            const InputDecoration.collapsed(
                              hintText: 'Start writing…',
                              filled: false,
                            ).copyWith(
                              contentPadding: const EdgeInsets.all(22),
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                      ),
                    ),
                    Divider(height: 1, color: context.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Text(
                            '$count characters',
                            style: TextStyle(
                              color: context.quiet,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Ctrl + S',
                            style: TextStyle(
                              color: context.quiet,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            space,
            Row(
              children: [
                OutlinedButton(
                  onPressed: saving ? null : close,
                  child: const Text('Close'),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: copy,
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: Text(small ? 'Copy' : 'Copy text'),
                ),
                gap,
                FilledButton.icon(
                  onPressed: saving ? null : save,
                  icon: const Icon(Icons.save_outlined, size: 20),
                  label: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
