import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:note_desk/main.dart';
import 'package:note_desk/notebook.dart';

class TestSession implements Session {
  @override
  String get name => 'example';
  @override
  String? saved = 'original';
  final response = Completer<void>();
  @override
  Future<void> save(String text) async {
    await response.future;
    saved = text;
  }

  @override
  Future<void> remove() async {}
}

class TestBook extends Notebook {
  TestBook() : super(Directory.current);
  final session = TestSession();
  @override
  void refresh() {
    names
      ..clear()
      ..add('example');
  }

  @override
  Future<bool> check(String name) async => true;
  @override
  Future<Session> unlock(
    String name,
    String password, {
    required bool create,
    required bool listed,
  }) async => session;
}

void main() {
  for (final mode in ['Save', 'Ctrl+S', 'error']) {
    testWidgets('Editor navigation after $mode', (t) async {
      final book = TestBook();
      await t.pumpWidget(
        ProviderScope(
          overrides: [bookProvider.overrideWithValue(book)],
          child: const NoteDesk(),
        ),
      );
      expect(
        t.widget<MaterialApp>(find.byType(MaterialApp)).theme!.brightness,
        Brightness.dark,
      );
      if (mode == 'Ctrl+S') {
        await t.tap(find.byTooltip('Light mode'));
        await t.pumpAndSettle();
        expect(
          t.widget<MaterialApp>(find.byType(MaterialApp)).theme!.brightness,
          Brightness.light,
        );
      }
      await t.tap(find.text('example'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'test');
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'my changes');
      if (mode == 'Ctrl+S') {
        await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await t.sendKeyEvent(LogicalKeyboardKey.keyS);
        await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      } else {
        await t.tap(find.text('Save'));
      }
      await t.pump();
      expect(find.text('Saving…'), findsOneWidget);
      expect(find.byType(Editor), findsOneWidget);
      if (mode == 'error') {
        book.session.response.completeError(const NoteError('Connection lost'));
        await t.pumpAndSettle();
        expect(find.text('Connection lost'), findsOneWidget);
        expect(find.text('my changes'), findsOneWidget);
        expect(t.widget<TextField>(find.byType(TextField)).readOnly, isFalse);
      } else {
        book.session.response.complete();
        await t.pumpAndSettle();
        expect(book.session.saved, 'my changes');
        expect(find.byType(Editor), findsNothing);
        expect(find.text('My notes'), findsOneWidget);
        expect(find.text('example'), findsOneWidget);
      }
    });
  }
}
