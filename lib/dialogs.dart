part of 'main.dart';

class Prompt extends StatelessWidget {
  const Prompt(
    this.title,
    this.icon,
    this.message,
    this.button,
    this.submit, {
    this.field,
    this.danger = false,
    super.key,
  });
  final String title, message, button;
  final IconData icon;
  final VoidCallback submit;
  final Widget? field;
  final bool danger;
  @override
  Widget build(BuildContext context) => Dialog(
    constraints: const BoxConstraints(maxWidth: 430),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    backgroundColor: context.colors.surface,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              borderRadius: curve,
              color: danger ? context.colors.errorContainer : context.tint,
            ),
            child: Icon(
              icon,
              color: danger ? context.colors.onErrorContainer : context.accent,
            ),
          ),
          space,
          Text(
            title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(color: context.quiet, fontSize: 15, height: 1.4),
          ),
          if (field != null) ...[space, field!],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: button == 'Working…'
                    ? null
                    : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              gap,
              FilledButton(
                onPressed: submit,
                style: danger
                    ? FilledButton.styleFrom(
                        backgroundColor: const Color(0xffbd303d),
                      )
                    : null,
                child: Text(button),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class AddressDialog extends StatefulWidget {
  const AddressDialog(this.action, this.book, {super.key});
  final ActionType action;
  final Notebook book;
  @override
  State<AddressDialog> createState() => _AddressDialogState();
}

class _AddressDialogState extends State<AddressDialog> {
  final input = TextEditingController();
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void submit() {
    final name = widget.book is CloudBook
        ? cloudName(input.text)
        : suffix(input.text);
    final book = widget.book;
    final create = widget.action == ActionType.create;
    String? issue;
    if (name == null) {
      issue = book is CloudBook
          ? 'Use 1–60 lowercase letters or digits, separated by single hyphens.'
          : 'Use 1–64 letters, digits, dots, hyphens or underscores.';
    } else if (create && book is! CloudBook && book.exists(name)) {
      issue = 'This name is taken. Try another.';
    } else if (widget.action == ActionType.add && book.names.contains(name)) {
      issue = 'This note is already in your list.';
    }
    if (issue != null) {
      setState(() => error = issue);
      return;
    }
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final create = widget.action == ActionType.create;
    final add = widget.action == ActionType.add;
    return Prompt(
      create
          ? 'New note'
          : add
          ? 'Add to list'
          : 'Open without adding',
      create
          ? Icons.note_add_outlined
          : add
          ? Icons.playlist_add_rounded
          : Icons.open_in_new_rounded,
      widget.book is CloudBook
          ? (create
                ? 'Choose a public name for your encrypted note. Only the text is encrypted.'
                : 'Enter a NoteDesk name or PastyX link. Only notes encrypted by NoteDesk can be opened.')
          : create
          ? 'Choose a name for your note. It will appear in your list when you save it.'
          : add
          ? 'Enter a local note name. If it does not exist, you can create it.'
          : 'Open or create a local note by name without changing your list.',
      'Continue',
      submit,
      field: TextField(
        controller: input,
        autofocus: true,
        onSubmitted: (_) => submit(),
        decoration: InputDecoration(
          labelText: 'Note name',
          hintText: 'mysecret',
          errorText: error,
          errorMaxLines: 2,
        ),
      ),
    );
  }
}

class Unlock extends StatefulWidget {
  const Unlock(this.name, this.action, this.book, this.create, {super.key});
  final String name;
  final ActionType action;
  final Notebook book;
  final bool create;
  @override
  State<Unlock> createState() => _UnlockState();
}

class _UnlockState extends State<Unlock> {
  bool hidden = true, busy = false;
  String? error;
  final password = TextEditingController();
  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (password.text.trim().isEmpty) {
      setState(() => error = 'Enter a password.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final session = await widget.book.unlock(
        widget.name,
        password.text,
        create: widget.create,
        listed: widget.action != ActionType.temporary,
      );
      if (!mounted) return;
      password.clear();
      if (widget.action == ActionType.delete) {
        await session.remove();
      } else if (widget.book is! CloudBook &&
          widget.action == ActionType.add &&
          !widget.create) {
        await session.save(session.saved!);
      }
      if (mounted) Navigator.pop(context, session);
    } catch (failure) {
      if (!mounted) return;
      password.clear();
      setState(() {
        busy = false;
        error = failure is NoteError
            ? failure.message
            : widget.create
            ? 'Could not create the note. Check the name and try again.'
            : 'Incorrect password or unreadable note.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cloud = widget.book is CloudBook;
    final deleting = widget.action == ActionType.delete;
    final name = widget.name;
    final create = widget.create;
    return PopScope(
      canPop: !busy,
      child: Prompt(
        deleting
            ? 'Delete note?'
            : create
            ? 'Set a password'
            : 'Enter password',
        deleting ? Icons.delete_outline_rounded : Icons.lock_outline_rounded,
        deleting
            ? cloud
                  ? 'Permanently delete “$name” from PastyX and your list? This cannot be undone.'
                  : 'Delete “$name” from this PC? This cannot be undone.'
            : create
            ? cloud
                  ? '“$name” is available on PastyX. Use a long, unique password. You will need it to reopen this note. There is no password recovery.'
                  : 'No local note named “$name” exists. Choose a password now to save without another prompt. Lost passwords cannot be recovered.'
            : 'Enter the password for “$name”.',
        busy
            ? 'Working…'
            : deleting
            ? 'Delete'
            : create
            ? 'Create'
            : 'Open',
        submit,
        danger: deleting,
        field: TextField(
          controller: password,
          enabled: !busy,
          obscureText: hidden,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => submit(),
          decoration: InputDecoration(
            labelText: create ? 'New password' : 'Password',
            errorText: error,
            errorMaxLines: 2,
            suffixIcon: IconButton(
              tooltip: hidden ? 'Show password' : 'Hide password',
              onPressed: () => setState(() => hidden = !hidden),
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 21,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
