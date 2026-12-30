import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'dart:io';

import 'notebook.dart';

part 'dialogs.dart';
part 'editor.dart';

void main() => runApp(const ProviderScope(child: NoteDesk()));

const ink = Color(0xff5446da);
const bold = FontWeight.w600;
const curve = BorderRadius.all(Radius.circular(13));
const gap = SizedBox(width: 12);
const space = SizedBox(height: 16);

extension Palette on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  bool get dark => colors.brightness == Brightness.dark;
  Color get line => dark ? const Color(0xff363845) : const Color(0xffdfe2ec);
  Color get quiet => dark ? const Color(0xffb3b6ca) : const Color(0xff60657a);
  Color get accent => dark ? const Color(0xffb6adff) : ink;
  Color get tint => dark ? const Color(0xff363154) : const Color(0xffeeebff);
  BoxDecoration get panel => BoxDecoration(
    color: colors.surface,
    borderRadius: curve,
    border: Border.all(color: line),
  );
}

class NoteDesk extends ConsumerWidget {
  const NoteDesk({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(themeProvider);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: ink,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          surface: dark ? const Color(0xff222430) : Colors.white,
          primary: dark ? const Color(0xffb6adff) : ink,
        );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NoteDesk',
      theme: ThemeData(
        platform: TargetPlatform.windows,
        fontFamily: 'Segoe UI',
        colorScheme: scheme,
        scaffoldBackgroundColor: dark
            ? const Color(0xff171822)
            : const Color(0xfff5f6fb),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: dark ? const Color(0xff6857ed) : ink,
            foregroundColor: Colors.white,
            minimumSize: const Size(88, 44),
            shape: shape,
            textStyle: const TextStyle(
              fontFamily: 'Segoe UI',
              fontSize: 15,
              fontWeight: bold,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(88, 44),
            foregroundColor: scheme.onSurface,
            backgroundColor: scheme.surface,
            side: BorderSide(color: scheme.outlineVariant),
            shape: shape,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: scheme.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: shape.borderRadius as BorderRadius,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
      home: const Library(),
    );
  }
}

class Frame extends ConsumerWidget {
  final Widget child;
  const Frame(this.child, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(cloudMode);
    final narrow = MediaQuery.sizeOf(context).width < 660;
    return Scaffold(
      body: Column(
        children: [
          Container(
            height: 66,
            padding: EdgeInsets.symmetric(horizontal: narrow ? 16 : 28),
            decoration: BoxDecoration(
              color: context.colors.surface,
              border: Border(bottom: BorderSide(color: context.line)),
            ),
            child: Row(
              children: [
                Image.asset('assets/notedesk.png', width: 38, height: 38),
                gap,
                const Text(
                  'NoteDesk',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                  ),
                ),
                const Spacer(),
                if (ModalRoute.of(context)?.isFirst == true)
                  TextButton.icon(
                    onPressed: ref.read(cloudMode.notifier).toggle,
                    icon: Icon(
                      cloud ? Icons.cloud_outlined : Icons.computer_outlined,
                      size: 19,
                    ),
                    label: Text(cloud ? 'PastyX ▾' : 'On this PC ▾'),
                  )
                else
                  Text(
                    cloud ? 'PastyX' : 'On this PC',
                    style: TextStyle(color: context.quiet),
                  ),
                gap,
                IconButton(
                  tooltip: context.dark ? 'Light mode' : 'Dark mode',
                  onPressed: ref.read(themeProvider.notifier).toggle,
                  icon: Icon(
                    context.dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    narrow ? 16 : 34,
                    22,
                    narrow ? 16 : 34,
                    14,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  cloud ? Icons.lock_outline_rounded : Icons.folder_outlined,
                  color: context.quiet,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    cloud
                        ? 'Encrypted before upload to PastyX. Note names are visible.'
                        : 'Notes are saved locally on this PC. No cloud sync.',
                    style: TextStyle(fontSize: 13, color: context.quiet),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Library extends ConsumerStatefulWidget {
  const Library({super.key});
  @override
  ConsumerState<Library> createState() => _LibraryState();
}

class _LibraryState extends ConsumerState<Library> {
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  bool checking = false;
  Future<void> act(ActionType action, [String? target]) async {
    if (checking) return;
    final book = ref.read(bookProvider);
    final name =
        target ??
        await showDialog<String>(
          context: context,
          builder: (_) => AddressDialog(action, book),
        );
    if (!mounted || name == null) return;
    final deleting = action == ActionType.delete;
    late final bool creating;
    setState(() => checking = true);
    try {
      creating = !await book.check(name);
      if (!creating && action == ActionType.create) {
        throw const NoteError(
          'This name is already taken. Choose another name.',
        );
      }
      if (creating && deleting) {
        throw const NoteError('This note no longer exists.');
      }
    } on NoteError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    } finally {
      if (mounted) setState(() => checking = false);
    }
    if (!mounted || ref.read(bookProvider) != book) return;
    final session = await showDialog<Session>(
      barrierDismissible: false,
      context: context,
      builder: (_) => Unlock(name, action, book, creating),
    );
    if (!mounted || session == null) return;
    bool? saved;
    if (!deleting) {
      saved = await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => Editor(session)));
    }
    if (!mounted) return;
    setState(() {
      book.refresh();
      if (action == ActionType.add || creating) search.clear();
    });
    if (saved == true) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              book is CloudBook ? 'Saved on PastyX' : 'Saved on this PC',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
    } else if (deleting) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            book is CloudBook
                ? '“$name” deleted from PastyX.'
                : '“$name” deleted from this PC.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(cloudMode);
    final items = ref
        .watch(bookProvider)
        .names
        .where((e) => e.toLowerCase().contains(search.text.toLowerCase()))
        .toList();
    final small = MediaQuery.sizeOf(context).width < 710;
    return Frame(
      Column(
        children: [
          Row(
            children: [
              Text(
                'My notes',
                style: TextStyle(
                  fontSize: small ? 23 : 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.7,
                ),
              ),
              const Spacer(),
              if (checking) ...[
                const SizedBox.square(
                  dimension: 19,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                gap,
              ],
              FilledButton.icon(
                onPressed: () => act(ActionType.create),
                icon: const Icon(Icons.add),
                label: const Text('New note'),
              ),
            ],
          ),
          space,
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search notes',
              prefixIcon: const Icon(Icons.search_rounded, size: 22),
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      onPressed: () => setState(search.clear),
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          space,
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                decoration: context.panel,
                clipBehavior: Clip.antiAlias,
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          search.text.isEmpty
                              ? (cloud
                                    ? 'Create or add a PastyX note to get started.'
                                    : 'Create a local note to get started.')
                              : 'No notes found',
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: context.line, indent: 74),
                        itemBuilder: (_, i) {
                          final name = items[i];
                          final shade = [
                            context.accent,
                            context.dark
                                ? Colors.tealAccent
                                : const Color(0xff0a8679),
                            context.dark
                                ? Colors.orangeAccent
                                : const Color(0xffbc681b),
                            context.dark
                                ? Colors.lightBlueAccent
                                : const Color(0xff2567c1),
                          ][i % 4];
                          return Material(
                            key: ValueKey(name),
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => act(ActionType.open, name),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: shade.withValues(alpha: 0.11),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        Icons.description_outlined,
                                        color: shade,
                                        size: 23,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Text(
                                        name,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: bold,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: cloud
                                          ? 'Delete from PastyX and list'
                                          : 'Delete from this PC',
                                      hoverColor: context.colors.errorContainer,
                                      onPressed: () =>
                                          act(ActionType.delete, name),
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        color: context.quiet,
                                        size: 21,
                                      ),
                                    ),
                                    gap,
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: context.quiet,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ),
          space,
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => act(ActionType.add),
                  icon: Icon(
                    Icons.playlist_add_rounded,
                    color: context.accent,
                    size: 23,
                  ),
                  label: Text(small ? 'Add to list' : 'Add existing note'),
                ),
              ),
              gap,
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => act(ActionType.temporary),
                  icon: Icon(
                    Icons.open_in_new_rounded,
                    color: context.accent,
                    size: 19,
                  ),
                  label: Text(small ? 'Open once' : 'Open without adding'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final cloudMode = NotifierProvider<CloudMode, bool>(CloudMode.new);

class CloudMode extends Notifier<bool> {
  @override
  bool build() => true;
  void toggle() => state = !state;
}

final bookProvider = Provider<Notebook>(
  (ref) => ref.watch(cloudMode)
      ? CloudBook(
          Directory('${Platform.environment['LOCALAPPDATA']!}/NoteDesk/PastyX'),
        )
      : ref.watch(localProvider),
);
final localProvider = Provider(
  (ref) => Notebook(
    Directory('${Platform.environment['LOCALAPPDATA']!}/NoteDesk/Notes'),
  ),
);
final themeProvider = NotifierProvider<DarkMode, bool>(DarkMode.new);

class DarkMode extends Notifier<bool> {
  @override
  bool build() => true;
  void toggle() => state = !state;
}
