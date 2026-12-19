import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:diary/domain/diary_entry.dart';
import 'package:diary/data/diary_repository.dart';
import 'package:diary/domain/diary_settings.dart';
import 'package:diary/pages/chat/chat_page.dart';
import 'package:diary/domain/diary_place.dart';
import 'package:diary/widgets/diary_audio_player.dart';
import 'package:diary/widgets/diary_video_player.dart';
import 'package:diary/widgets/rich_text_viewer.dart';

void main() {
  testWidgets('conversation keeps rich formatting and attached photos', (
    tester,
  ) async {
    final entry = DiaryEntry(
      id: 'rich-message',
      createdAt: DateTime(2026, 9, 28),
      updatedAt: DateTime(2026, 9, 28),
      title: '完整日记',
      content: jsonEncode([
        {
          'insert': '加粗的文字',
          'attributes': {'bold': true},
        },
        {'insert': '\n'},
      ]),
      contentText: '加粗的文字',
      editorType: DiaryEditorType.richText,
      category: '生活',
      imagePaths: const ['photo.jpg'],
    );
    await tester.pumpWidget(_ChatHarness(entries: [entry]));
    await tester.pumpAndSettle();

    expect(find.byType(DiaryRichTextViewer), findsOneWidget);
    expect(
      find.byKey(const Key('diary-image-thumbnail-rich-message-0')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('embedded rich-text image paths are identified', () {
    expect(
      richTextImagePaths(
        jsonEncode([
          {
            'insert': {'image': 'photo.jpg'},
          },
          {'insert': '\n'},
        ]),
      ),
      {'photo.jpg'},
    );
  });

  testWidgets('location menu sends the selected place as a separate message', (
    tester,
  ) async {
    DiaryPlace? sent;
    await tester.pumpWidget(
      _ChatHarness(
        amapAndroidKey: 'configured-key',
        pickLocation: () async => const DiaryPlace(
          name: '人民公园',
          address: '上海市黄浦区南京西路',
          latitude: 31.23,
          longitude: 121.47,
        ),
        onSendLocation: (place) async => sent = place,
      ),
    );
    await tester.tap(find.byKey(const Key('chat-add-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('位置'));
    await tester.pumpAndSettle();
    expect(sent?.name, '人民公园');
    expect(sent?.latitude, 31.23);
  });

  testWidgets('location picker suspends the app lock while the map is open', (
    tester,
  ) async {
    final calls = <String>[];
    await tester.pumpWidget(
      _ChatHarness(
        amapAndroidKey: 'configured-key',
        onSendLocation: (_) async {},
        pickLocation: () async {
          calls.add('picker');
          return null;
        },
        onExternalActivityStart: () => calls.add('start'),
        onExternalActivityEnd: () => calls.add('end'),
      ),
    );
    await tester.tap(find.byKey(const Key('chat-add-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('位置'));
    await tester.pumpAndSettle();

    expect(calls, ['start', 'picker', 'end']);
  });

  testWidgets('a saved location opens its map without opening the diary', (
    tester,
  ) async {
    DiaryEntry? opened;
    await tester.pumpWidget(
      _ChatHarness(
        entries: [
          DiaryEntry(
            id: 'place-message',
            createdAt: DateTime(2026, 9, 24),
            updatedAt: DateTime(2026, 9, 24),
            title: '人民公园',
            content: '',
            contentText: '',
            category: '生活',
            positions: const ['人民公园', '上海市黄浦区南京西路'],
            latitude: 31.23,
            longitude: 121.47,
          ),
        ],
        onOpenLocation: (entry) => opened = entry,
      ),
    );
    await tester.tap(find.byKey(const Key('chat-location-place-message')));
    await tester.pumpAndSettle();
    expect(opened?.id, 'place-message');
  });

  testWidgets('location card matches the widest message and shows its avatar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ChatPageDestination? destination;
    final timestamp = DateTime(2026, 9, 24, 12);
    final entries = [
      DiaryEntry(
        id: 'width-text',
        createdAt: timestamp,
        updatedAt: timestamp,
        title: '普通消息',
        content: '这是一条足够长的普通消息，用来验证对话卡片能够达到当前页面允许的最大宽度。',
        contentText: '这是一条足够长的普通消息，用来验证对话卡片能够达到当前页面允许的最大宽度。',
        category: '生活',
      ),
      DiaryEntry(
        id: 'width-place',
        createdAt: timestamp.add(const Duration(minutes: 1)),
        updatedAt: timestamp.add(const Duration(minutes: 1)),
        title: '人民公园',
        content: '',
        contentText: '',
        category: '生活',
        positions: const ['人民公园', '上海市黄浦区南京西路'],
        latitude: 31.23,
        longitude: 121.47,
      ),
    ];

    await tester.pumpWidget(
      _ChatHarness(
        entries: entries,
        showChatAvatar: true,
        onNavigate: (value) => destination = value,
      ),
    );
    await tester.pumpAndSettle();

    final location = find.byKey(const Key('chat-location-width-place'));
    final message = find.byKey(const Key('chat-bubble-width-text'));
    final avatar = find.byKey(
      const ValueKey('chat-profile-avatar-width-place'),
    );
    expect(avatar, findsOneWidget);
    expect(tester.getSize(avatar), const Size.square(40));
    expect(
      (tester.getSize(location).width - tester.getSize(message).width).abs(),
      lessThan(1),
    );
    expect(
      (tester.getRect(location).right - tester.getRect(message).right).abs(),
      lessThan(1),
    );
    await tester.tap(avatar);
    expect(destination, ChatPageDestination.profile);

    tester.view.physicalSize = const Size(800, 1200);
    await tester.pumpAndSettle();
    expect(
      (tester.getSize(location).width - tester.getSize(message).width).abs(),
      lessThan(1),
    );
  });

  testWidgets('legacy map-center location displays its saved address', (
    tester,
  ) async {
    await tester.pumpWidget(
      _ChatHarness(
        entries: [
          DiaryEntry(
            id: 'old-place-message',
            createdAt: DateTime(2026, 9, 24),
            updatedAt: DateTime(2026, 9, 24),
            title: '地图中心位置',
            content: '',
            contentText: '',
            category: '生活',
            positions: const ['地图中心位置', '深圳市布吉一村'],
            latitude: 22.5,
            longitude: 114.1,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('chat-location-old-place-message')),
      findsOneWidget,
    );
    expect(find.text('深圳市布吉一村'), findsOneWidget);
    expect(find.text('地图中心位置'), findsNothing);
  });

  testWidgets('restores an unsent chat draft and clears it after sending', (
    tester,
  ) async {
    DraftPayload? savedDraft;
    final harness = _ChatHarness(
      onLoadDraft: (_) async => savedDraft,
      onSaveDraft: (draft) async {
        savedDraft = draft;
      },
      onClearDraft: (_) async {
        savedDraft = null;
      },
    );
    await tester.pumpWidget(harness);
    await tester.enterText(
      find.byKey(const Key('chat-message-field')),
      '还没发出的想法',
    );
    await tester.pump(const Duration(milliseconds: 501));
    expect(savedDraft?.payload['content'], '还没发出的想法');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(harness);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('chat-message-field')))
          .controller
          ?.text,
      '还没发出的想法',
    );

    await tester.tap(find.byKey(const Key('chat-send-button')));
    await tester.pumpAndSettle();
    expect(savedDraft, isNull);
  });

  testWidgets('keeps the message field clear of the keyboard', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(const _ChatHarness());
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('chat-message-field'));
    expect(tester.getBottomLeft(field).dy, lessThanOrEqualTo(484));
  });

  testWidgets('opening the keyboard does not grow the composer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(const _ChatHarness());
    await tester.pumpAndSettle();
    final composer = find.byKey(const Key('chat-composer'));
    final surface = find.byKey(const Key('chat-input-surface'));
    final initialHeight = tester.getSize(composer).height;
    final initialInputHeight = tester.getSize(surface).height;

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getSize(composer).height, initialHeight);
    expect(tester.getSize(surface).height, initialInputHeight);

    await tester.enterText(find.byKey(const Key('chat-message-field')), '你好');
    await tester.pumpAndSettle();
    expect(tester.getSize(composer).height, initialHeight);
    expect(tester.getSize(surface).height, initialInputHeight);
  });

  testWidgets('opening the keyboard keeps the latest message visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(_ChatHarness(entries: _keyboardConversation()));
    await tester.pumpAndSettle();

    final list = find.byKey(const Key('chat-message-list'));
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.pixels, closeTo(0, 1));

    await tester.drag(list, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(120));

    await tester.tap(find.byKey(const Key('chat-message-field')));
    for (var inset = 30; inset <= 300; inset += 30) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset.toDouble());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(position.pixels, closeTo(position.minScrollExtent, 1));
    }
  });

  testWidgets(
    'keyboard frames preserve history and reopening returns to latest',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(_ChatHarness(entries: _keyboardConversation()));
      await tester.pumpAndSettle();
      final list = find.byKey(const Key('chat-message-list'));
      final scrollable = find.descendant(
        of: list,
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      final field = find.byKey(const Key('chat-message-field'));
      await tester.tap(field);
      tester.view.viewInsets = const FakeViewPadding(bottom: 30);
      await tester.pumpAndSettle();

      await tester.drag(list, const Offset(0, 200));
      await tester.pumpAndSettle();
      final readingOffset = position.pixels;
      expect(readingOffset, greaterThan(120));
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);

      for (final inset in [60, 120, 180, 240, 300, 240, 180, 120, 60, 0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset.toDouble());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        expect(position.pixels, closeTo(readingOffset, 1));
      }
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);

      tester.view.viewInsets = const FakeViewPadding(bottom: 30);
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(position.minScrollExtent, 1));
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    },
  );

  testWidgets('keyboard frames do not cancel a history drag', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(_ChatHarness(entries: _keyboardConversation()));
    await tester.pumpAndSettle();
    final list = find.byKey(const Key('chat-message-list'));
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    await tester.tap(find.byKey(const Key('chat-message-field')));
    tester.view.viewInsets = const FakeViewPadding(bottom: 30);
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(tester.getCenter(list));
    await gesture.moveBy(const Offset(0, 100));
    await tester.pump(const Duration(milliseconds: 16));
    expect(position.isScrollingNotifier.value, isTrue);
    var previousOffset = position.pixels;
    expect(previousOffset, greaterThan(0));

    for (var inset = 60; inset <= 300; inset += 30) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset.toDouble());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(position.isScrollingNotifier.value, isTrue);
      expect(position.pixels, closeTo(previousOffset, 1));
      await gesture.moveBy(const Offset(0, 15));
      await tester.pump(const Duration(milliseconds: 16));
      expect(position.pixels, greaterThan(previousOffset));
      previousOffset = position.pixels;
    }
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'continued typing saves the latest draft without rebuilding controls',
    (tester) async {
      DraftPayload? saved;
      await tester.pumpWidget(
        _ChatHarness(
          onSaveDraft: (draft) async {
            saved = draft;
          },
        ),
      );
      final field = find.byKey(const Key('chat-message-field'));
      final mood = find.byKey(const Key('chat-mood-button'));
      await tester.enterText(field, '一');
      await tester.pumpAndSettle();
      final button = tester.widget<IconButton>(mood);
      for (final text in ['一天', '一天结束', '一天结束了']) {
        await tester.enterText(field, text);
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.widget<IconButton>(mood), same(button));
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(saved?.payload['content'], '一天结束了');
      await tester.enterText(field, '   ');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-add-button')), findsOneWidget);
      expect(find.byKey(const Key('chat-send-button')), findsNothing);
    },
  );

  testWidgets('composer controls keep equal size and stable spacing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const _ChatHarness());
    await tester.pumpAndSettle();

    final record = find.byKey(const Key('chat-record-button'));
    final mood = find.byKey(const Key('chat-mood-button'));
    final add = find.byKey(const Key('chat-add-button'));
    final field = find.byKey(const Key('chat-message-field'));
    final surface = find.byKey(const Key('chat-input-surface'));
    for (final control in [record, mood, add]) {
      expect(tester.getSize(control), const Size(40, 40));
    }
    final oneLineHeight = tester.getSize(surface).height;
    expect(oneLineHeight, lessThanOrEqualTo(42));
    expect(tester.getTopLeft(record).dy, tester.getTopLeft(mood).dy);
    expect(tester.getTopLeft(add).dy, tester.getTopLeft(mood).dy);
    final fieldWidth = tester.getSize(field).width;
    expect(fieldWidth, greaterThan(110));
    expect(tester.getTopLeft(record).dx, 8);
    expect(tester.getTopLeft(surface).dx - tester.getTopRight(record).dx, 8);
    expect(tester.getTopRight(add).dx, 312);
    expect(
      tester.getTopLeft(add).dx - tester.getTopRight(mood).dx,
      greaterThanOrEqualTo(2),
    );
    final recordIcon = find.descendant(
      of: record,
      matching: find.byIcon(Icons.mic_rounded),
    );
    expect(tester.getSize(recordIcon), const Size.square(20));
    expect(
      tester.getTopLeft(surface).dx - tester.getTopRight(recordIcon).dx,
      tester.getTopLeft(recordIcon).dx,
    );

    await tester.enterText(field, '测试输入');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getSize(field).width, fieldWidth);
    await tester.pumpAndSettle();
    expect(tester.getSize(surface).height, oneLineHeight);
    final editable = tester.state<EditableTextState>(find.byType(EditableText));
    final renderEditable = editable.renderEditable;
    final caret = renderEditable.getLocalRectForCaret(
      const TextPosition(offset: 4),
    );
    final caretCenter = renderEditable.localToGlobal(caret.center).dy;
    expect(caretCenter - tester.getCenter(surface).dy, closeTo(0, 2));
    final send = find.byKey(const Key('chat-send-button'));
    expect(tester.getSize(send), const Size(52, 40));
    expect(tester.getTopLeft(send).dy, tester.getTopLeft(mood).dy);
    expect(tester.getTopRight(send).dx, 312);
    expect(tester.getSize(field).width, fieldWidth);
    expect(find.text('发送'), findsOneWidget);
    expect(
      tester.widget<TextField>(field).selectionControls!.getHandleSize(20),
      const Size(14, 14),
    );

    await tester.enterText(field, '第一行\n第二行\n第三行');
    await tester.pumpAndSettle();
    expect(tester.getSize(surface).height, greaterThan(oneLineHeight));

    await tester.enterText(field, '');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getSize(field).width, fieldWidth);
    await tester.pumpAndSettle();
    expect(tester.getSize(field).width, fieldWidth);
  });

  testWidgets('send label stays white in dark mode', (tester) async {
    await tester.pumpWidget(_ChatHarness(theme: ThemeData.dark()));
    await tester.enterText(find.byKey(const Key('chat-message-field')), '测试');
    await tester.pumpAndSettle();

    final button = tester.widget<FilledButton>(
      find.byKey(const Key('chat-send-button')),
    );
    expect(button.style?.foregroundColor?.resolve({}), Colors.white);
  });

  testWidgets('sends a text message through the shared diary callback', (
    tester,
  ) async {
    String? sentContent;
    await tester.pumpWidget(
      _ChatHarness(
        onSend: (content, images, audio, videos, mood, moodLabel) async {
          sentContent = content;
          expect(images, isEmpty);
          expect(audio, isEmpty);
          expect(videos, isEmpty);
          expect(mood, .5);
          expect(moodLabel, isNull);
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('我的日记'), findsOneWidget);
    expect(find.byKey(const Key('chat-more-menu')), findsOneWidget);
    expect(find.byKey(const Key('chat-add-button')), findsOneWidget);
    expect(find.byKey(const Key('chat-send-button')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('chat-message-field')),
      '下班路上看到很好看的晚霞。',
    );
    await tester.pump();
    expect(find.byKey(const Key('chat-send-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('chat-send-button')));
    await tester.pumpAndSettle();

    expect(sentContent, '下班路上看到很好看的晚霞。');
    expect(find.text('从一句话开始'), findsOneWidget);
  });

  testWidgets('sending keeps the keyboard open and preserves new typing', (
    tester,
  ) async {
    final sendFinished = Completer<void>();
    await tester.pumpWidget(
      _ChatHarness(
        onSend: (content, images, audio, videos, mood, moodLabel) async {
          expect(content, '第一条');
          await sendFinished.future;
        },
      ),
    );
    final field = find.byKey(const Key('chat-message-field'));
    await tester.tap(field);
    await tester.enterText(field, '第一条');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('chat-send-button')));
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(find.byKey(const Key('chat-sending-indicator')), findsOneWidget);
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.widget<TextField>(field).readOnly, isFalse);

    await tester.enterText(field, '下一条');
    sendFinished.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '下一条');
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('failed send restores text without losing new typing', (
    tester,
  ) async {
    final sendFinished = Completer<void>();
    await tester.pumpWidget(
      _ChatHarness(
        onSend: (content, images, audio, videos, mood, moodLabel) =>
            sendFinished.future,
      ),
    );
    final field = find.byKey(const Key('chat-message-field'));
    await tester.enterText(field, '未发出的消息');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chat-send-button')));
    await tester.pump();
    await tester.enterText(field, '后来输入的内容');

    sendFinished.completeError(StateError('save failed'));
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(field).controller!.text, '未发出的消息\n后来输入的内容');
    expect(find.text('发送失败，请稍后重试'), findsOneWidget);
  });

  testWidgets('keyboard send action keeps the field focused', (tester) async {
    await tester.pumpWidget(const _ChatHarness());
    final field = find.byKey(const Key('chat-message-field'));
    await tester.tap(field);
    await tester.enterText(field, '第一条');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('groups diary entries by date and offers edit on long press', (
    tester,
  ) async {
    var edited = false;
    final entry = DiaryEntry(
      id: 'chat-entry',
      createdAt: DateTime(2026, 9, 19, 18, 30),
      updatedAt: DateTime(2026, 9, 19, 18, 30),
      title: '晚霞',
      content: '今天的晚霞很温柔。',
      contentText: '今天的晚霞很温柔。',
      mood: .7,
      moodLabel: '平静',
      category: '生活',
    );
    await tester.pumpWidget(
      _ChatHarness(
        entries: [entry],
        onEdit: (_) async {
          edited = true;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('09/19 18:30'), findsOneWidget);
    expect(find.text('平静'), findsOneWidget);
    await tester.longPress(find.text('今天的晚霞很温柔。'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑这条日记'));
    await tester.pumpAndSettle();

    expect(edited, isTrue);
  });

  testWidgets('shows the configured chat title without a subtitle', (
    tester,
  ) async {
    await tester.pumpWidget(const _ChatHarness(chatTitle: '晚安日记'));
    await tester.pumpAndSettle();

    expect(find.text('晚安日记'), findsOneWidget);
    expect(find.text('只给自己看的对话'), findsNothing);
  });

  testWidgets('header back button returns to the timeline', (tester) async {
    ChatPageDestination? destination;
    await tester.pumpWidget(
      _ChatHarness(onNavigate: (value) => destination = value),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('chat-back-to-timeline')));

    expect(destination, ChatPageDestination.timeline);
  });

  testWidgets('chat title opens the profile without a second text line', (
    tester,
  ) async {
    ChatPageDestination? destination;
    await tester.pumpWidget(
      _ChatHarness(
        chatTitle: '晚安日记',
        onNavigate: (value) => destination = value,
      ),
    );
    await tester.tap(find.byKey(const Key('chat-title-profile-button')));
    expect(destination, ChatPageDestination.profile);
    expect(find.text('晚安日记'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('chat-title-profile-button')),
        matching: find.byIcon(Icons.chevron_right_rounded),
      ),
      findsNothing,
    );
  });

  testWidgets('chat navigation menu fades in without a scale popup', (
    tester,
  ) async {
    ChatPageDestination? destination;
    await tester.pumpWidget(
      _ChatHarness(onNavigate: (value) => destination = value),
    );
    final field = tester.widget<TextField>(
      find.byKey(const Key('chat-message-field')),
    );
    await tester.tap(find.byKey(const Key('chat-message-field')));
    await tester.pump();
    expect(field.focusNode?.hasFocus, isTrue);
    await tester.tap(find.byKey(const Key('chat-more-menu')));
    await tester.pump();

    expect(find.byType(PopupMenuButton<ChatPageDestination>), findsNothing);
    expect(find.text('日历'), findsOneWidget);
    expect(field.focusNode?.hasFocus, isTrue);
    await tester.pumpAndSettle();
    await tester.tap(find.text('日历'));
    await tester.pump();
    expect(destination, isNull);
    await tester.pumpAndSettle();
    expect(destination, ChatPageDestination.calendar);
  });

  testWidgets('shows the configured wallpaper behind the conversation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const _ChatHarness(
        chatBackground: DiaryChatBackground(imagePath: 'wallpaper.jpg'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('chat-background-image-wallpaper.jpg')),
      findsOneWidget,
    );
  });

  testWidgets('shows the profile avatar beside messages only when enabled', (
    tester,
  ) async {
    ChatPageDestination? destination;
    final entry = DiaryEntry(
      id: 'avatar-message',
      createdAt: DateTime(2026, 9, 20, 19),
      updatedAt: DateTime(2026, 9, 20, 19),
      title: '头像消息',
      content: '这条消息应该显示头像。',
      contentText: '这条消息应该显示头像。',
      category: '生活',
    );

    await tester.pumpWidget(
      _ChatHarness(
        entries: [entry],
        showChatAvatar: true,
        profileAvatarPath: 'missing-avatar.jpg',
        onNavigate: (value) => destination = value,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('chat-profile-avatar-avatar-message')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('chat-profile-avatar-avatar-message')),
    );
    expect(destination, ChatPageDestination.profile);

    await tester.pumpWidget(
      _ChatHarness(entries: [entry], showChatAvatar: false),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('chat-profile-avatar-avatar-message')),
      findsNothing,
    );
  });

  testWidgets('uses a readable 40 pixel avatar beside outgoing messages', (
    tester,
  ) async {
    final entry = DiaryEntry(
      id: 'avatar-size',
      createdAt: DateTime(2026, 9, 20, 19),
      updatedAt: DateTime(2026, 9, 20, 19),
      title: '头像尺寸',
      content: '头像不应挤压对话内容。',
      contentText: '头像不应挤压对话内容。',
      category: '生活',
    );

    await tester.pumpWidget(
      _ChatHarness(
        entries: [entry],
        showChatAvatar: true,
        profileAvatarPath: 'missing-avatar.jpg',
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(
        find.byKey(const ValueKey('chat-profile-avatar-avatar-size')),
      ),
      const Size.square(40),
    );
  });
  testWidgets('a mood can be sent as its own diary record', (tester) async {
    double? sentMood;
    String? sentMoodLabel;
    await tester.pumpWidget(
      _ChatHarness(
        onSend: (content, images, audio, videos, mood, moodLabel) async {
          expect(content, isEmpty);
          expect(images, isEmpty);
          expect(audio, isEmpty);
          expect(videos, isEmpty);
          sentMood = mood;
          sentMoodLabel = moodLabel;
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('chat-mood-button')));
    await tester.pumpAndSettle();
    expect(find.text('此刻的心情'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chat-mood-choice-平静')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chat-send-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('chat-send-button')));
    await tester.pumpAndSettle();

    expect(sentMood, .7);
    expect(sentMoodLabel, '平静');
    expect(find.byKey(const Key('chat-add-button')), findsOneWidget);
  });

  testWidgets('chat photos use the in-app gallery picker flow', (tester) async {
    var requestedMaximum = 0;
    await tester.pumpWidget(
      _ChatHarness(
        pickGalleryPhotos: (maxAssets) async {
          requestedMaximum = maxAssets;
          return const ['selected-photo.jpg'];
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('chat-add-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('从相册添加图片'));
    await tester.pumpAndSettle();

    expect(requestedMaximum, 9);
    expect(find.text('已选 1 张'), findsOneWidget);
  });

  testWidgets('chat camera option imports a captured photo', (tester) async {
    var cameraCalls = 0;
    var externalStarts = 0;
    var externalEnds = 0;
    await tester.pumpWidget(
      _ChatHarness(
        pickCameraPhoto: () async {
          cameraCalls++;
          return 'camera-photo.jpg';
        },
        onExternalActivityStart: () => externalStarts++,
        onExternalActivityEnd: () => externalEnds++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('chat-add-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('拍照'));
    await tester.pumpAndSettle();

    expect(cameraCalls, 1);
    expect(externalStarts, 1);
    expect(externalEnds, 1);
    expect(find.text('已选 1 张'), findsOneWidget);
  });

  testWidgets('renders a mood-only diary record as an unwrapped event', (
    tester,
  ) async {
    final entry = DiaryEntry(
      id: 'mood-only-entry',
      createdAt: DateTime(2026, 9, 19, 19),
      updatedAt: DateTime(2026, 9, 19, 19),
      title: '19:00 的心情',
      content: '',
      contentText: '',
      mood: .9,
      moodLabel: '明亮',
      category: '生活',
    );
    await tester.pumpWidget(_ChatHarness(entries: [entry]));
    await tester.pumpAndSettle();

    expect(find.text('此刻 · 明亮'), findsOneWidget);
    expect(find.text('明亮'), findsNothing);
    expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
  });

  for (final (label, value) in const [
    ('阴天', .1),
    ('低落', .3),
    ('平常', .5),
    ('平静', .7),
    ('明亮', .9),
  ]) {
    testWidgets('standalone $label remains visible after a label-free sync', (
      tester,
    ) async {
      final entry = DiaryEntry(
        id: 'mood',
        createdAt: DateTime(2026, 9, 19, 19),
        updatedAt: DateTime(2026, 9, 19, 19),
        title: '19:00 的心情',
        content: '',
        contentText: '',
        mood: value,
        moodLabel: label,
        category: '生活',
      );
      await tester.pumpWidget(
        _ChatHarness(entries: [entry], showChatAvatar: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('此刻 · $label'), findsOneWidget);

      // Older v2 servers return the numeric mood without its optional label.
      final refreshed = DiaryEntry.fromJson(
        entry.toJson()..remove('moodLabel'),
      );
      await tester.pumpWidget(
        _ChatHarness(entries: [refreshed], showChatAvatar: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('此刻 · $label').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('renders an image-only diary record without message chrome', (
    tester,
  ) async {
    ChatPageDestination? destination;
    final entry = DiaryEntry(
      id: 'image-only-entry',
      createdAt: DateTime(2026, 9, 19, 19, 10),
      updatedAt: DateTime(2026, 9, 19, 19, 10),
      title: '照片',
      content: '',
      contentText: '',
      category: '生活',
      imagePaths: const ['assets/brand/diary_logo.png'],
    );
    await tester.pumpWidget(
      _ChatHarness(
        entries: [entry],
        showChatAvatar: true,
        onNavigate: (value) => destination = value,
      ),
    );
    final thumbnail = find.byKey(
      const Key('diary-image-thumbnail-image-only-entry-0'),
    );
    final image = tester.widget<Image>(
      find.descendant(of: thumbnail, matching: find.byType(Image)),
    );
    expect(image.image, isA<ResizeImage>());
    final decode = image.image as ResizeImage;
    expect(decode.policy, ResizeImagePolicy.fit);
    expect(decode.width, lessThanOrEqualTo(1024));
    expect(decode.height, decode.width);
    final loadingPreview = image.frameBuilder!(
      tester.element(thumbnail),
      const SizedBox.expand(),
      null,
      false,
    );
    expect((loadingPreview as ColoredBox).child, isA<AnimatedOpacity>());
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('chat-image-message-image-only-entry')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('diary-image-thumbnail-image-only-entry-0')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('chat-profile-avatar-image-only-entry')),
    );
    expect(destination, ChatPageDestination.profile);
  });

  testWidgets('renders a playable video cover in the conversation', (
    tester,
  ) async {
    final entry = DiaryEntry(
      id: 'video-entry',
      createdAt: DateTime(2026, 9, 19, 19, 15),
      updatedAt: DateTime(2026, 9, 19, 19, 15),
      title: '街边的风',
      content: '',
      contentText: '',
      category: '生活',
      videoPaths: const ['street.mp4'],
    );
    await tester.pumpWidget(_ChatHarness(entries: [entry]));
    await tester.pumpAndSettle();

    expect(find.byType(DiaryVideoPreview), findsOneWidget);
    expect(find.byKey(const Key('chat-video-video-entry-0')), findsOneWidget);
    expect(find.text('视频'), findsOneWidget);
  });

  testWidgets('stacks multiple chat photos and labels their count', (
    tester,
  ) async {
    final entry = DiaryEntry(
      id: 'multi-image-entry',
      createdAt: DateTime(2026, 9, 19, 19, 20),
      updatedAt: DateTime(2026, 9, 19, 19, 20),
      title: '三张照片',
      content: '',
      contentText: '',
      category: '生活',
      imagePaths: const ['one.jpg', 'two.jpg', 'three.jpg'],
    );
    await tester.pumpWidget(_ChatHarness(entries: [entry]));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('chat-image-stack-multi-image-entry')),
      findsOneWidget,
    );
    expect(find.text('3 张'), findsOneWidget);
    expect(
      find.byKey(const Key('diary-image-thumbnail-multi-image-entry-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('diary-image-thumbnail-multi-image-entry-1')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('diary-image-thumbnail-multi-image-entry-0')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diary-image-viewer')), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    await tester.tap(find.byTooltip('下一张'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
  });

  testWidgets('newly added messages enter with a brief transition', (
    tester,
  ) async {
    var entries = <DiaryEntry>[];
    late StateSetter updateEntries;
    final entry = DiaryEntry(
      id: 'animated-entry',
      createdAt: DateTime(2026, 9, 19, 20),
      updatedAt: DateTime(2026, 9, 19, 20),
      title: '动画消息',
      content: '这条消息有顺滑的入场效果。',
      contentText: '这条消息有顺滑的入场效果。',
      category: '生活',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              updateEntries = setState;
              return ChatPage(
                entries: entries,
                onSend:
                    (content, images, audio, videos, mood, moodLabel) async {},
                onOpenEntry: (_) {},
                onEdit: (_) async {},
                onDelete: (_) async {},
                onOpenEditor: () {},
                onImportAttachments: (paths) async => paths,
                onNavigate: (_) {},
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    updateEntries(() => entries = [entry]);
    await tester.pump();

    expect(
      find.byKey(const ValueKey('chat-entry-animated-entry')),
      findsOneWidget,
    );
    final entrance = find.descendant(
      of: find.byKey(const ValueKey('chat-entry-animated-entry')),
      matching: find.byType(FadeTransition),
    );
    expect(entrance, findsOneWidget);
    expect(tester.widget<FadeTransition>(entrance).opacity.value, lessThan(1));
    expect(find.text('这条消息有顺滑的入场效果。'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<FadeTransition>(entrance).opacity.value, 1);
    expect(find.text('这条消息有顺滑的入场效果。'), findsOneWidget);
  });

  testWidgets('loaded history does not play a message entrance animation', (
    tester,
  ) async {
    var entries = <DiaryEntry>[];
    var loading = true;
    late StateSetter updateEntries;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              updateEntries = setState;
              return ChatPage(
                entries: entries,
                entriesLoading: loading,
                onSend:
                    (content, images, audio, videos, mood, moodLabel) async {},
                onOpenEntry: (_) {},
                onEdit: (_) async {},
                onDelete: (_) async {},
                onOpenEditor: () {},
                onImportAttachments: (paths) async => paths,
                onNavigate: (_) {},
              );
            },
          ),
        ),
      ),
    );
    expect(find.text('正在读取对话…'), findsOneWidget);
    expect(find.text('从一句话开始'), findsNothing);
    updateEntries(() {
      entries = [
        DiaryEntry(
          id: 'loaded-entry',
          createdAt: DateTime(2026, 9, 19, 20),
          updatedAt: DateTime(2026, 9, 19, 20),
          title: '历史消息',
          content: '历史消息',
          contentText: '历史消息',
          category: '生活',
        ),
      ];
      loading = false;
    });
    await tester.pump();

    expect(find.text('历史消息'), findsWidgets);
    expect(find.text('正在读取对话…'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('chat-entry-loaded-entry')),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
  });

  testWidgets('sending does not re-sort unchanged chat history', (
    tester,
  ) async {
    var reads = 0;
    final history = List.generate(
      1000,
      (i) => _TimedEntry(1000 - i, () => reads++),
    );
    await tester.pumpWidget(_ChatHarness(entries: history));
    await tester.pumpAndSettle();
    reads = 0;
    final newest = _TimedEntry(1001, () => reads++);
    await tester.pumpWidget(_ChatHarness(entries: [newest, ...history]));
    await tester.pumpAndSettle();
    expect(find.text('记录 1001'), findsOneWidget);
    expect(reads, lessThan(history.length));

    // A simultaneous edit must still replace the original row.
    await tester.pumpWidget(
      _ChatHarness(
        entries: [
          _TimedEntry(1002, () => reads++),
          newest.copyWith(contentText: '已编辑'),
          ...history,
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('已编辑'), findsOneWidget);
    expect(find.text('记录 1001'), findsNothing);
  });

  testWidgets(
    'opens at the latest message and reveals older messages in pages',
    (tester) async {
      final entries = [
        for (var index = 0; index < 100; index++)
          DiaryEntry(
            id: 'paged-message-$index',
            createdAt: DateTime(2026, 9, 19, 8).add(Duration(minutes: index)),
            updatedAt: DateTime(2026, 9, 19, 8).add(Duration(minutes: index)),
            title: '消息 $index',
            content: '消息 $index',
            contentText: '消息 $index',
            category: '生活',
          ),
      ];
      await tester.pumpWidget(_ChatHarness(entries: entries));
      await tester.pumpAndSettle();

      final list = find.byKey(const Key('chat-message-list'));
      final scrollable = find.descendant(
        of: list,
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      int visibleCount() =>
          tester.widget<ListView>(list).childrenDelegate.estimatedChildCount!;

      expect(position.pixels, closeTo(0, 1));
      expect(find.text('消息 99'), findsOneWidget);
      expect(visibleCount(), 40);

      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(visibleCount(), 80);

      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(visibleCount(), 100);
    },
  );

  testWidgets('keeps the reading position when older messages are in view', (
    tester,
  ) async {
    final entries = [
      for (var index = 0; index < 40; index++)
        DiaryEntry(
          id: 'message-$index',
          createdAt: DateTime(2026, 9, 19, 8, index),
          updatedAt: DateTime(2026, 9, 19, 8, index),
          title: '消息 $index',
          content: '消息 $index',
          contentText: '消息 $index',
          category: '生活',
        ),
    ];
    await tester.pumpWidget(_ChatHarness(entries: entries));
    await tester.pumpAndSettle();

    final list = find.byKey(const Key('chat-message-list'));
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.pixels, closeTo(0, 1));
    position.jumpTo(60);
    await tester.pumpAndSettle();
    final olderTime = DateTime(2026, 9, 19, 7);
    final syncedHistory = [
      ...entries,
      entries.first.copyWith(
        id: 'older-synced-message',
        createdAt: olderTime,
        updatedAt: olderTime,
        occurredAt: olderTime,
      ),
    ];
    await tester.pumpWidget(_ChatHarness(entries: syncedHistory));
    await tester.pumpAndSettle();
    expect(position.pixels, closeTo(60, 1));

    await tester.drag(list, const Offset(0, 450));
    await tester.pumpAndSettle();
    final readingOffset = position.pixels;
    expect(position.pixels, greaterThan(120));

    await tester.pumpWidget(
      _ChatHarness(
        entries: [
          ...syncedHistory,
          DiaryEntry(
            id: 'new-message',
            createdAt: DateTime(2026, 9, 19, 9),
            updatedAt: DateTime(2026, 9, 19, 9),
            title: '新消息',
            content: '新消息',
            contentText: '新消息',
            category: '生活',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(position.pixels, closeTo(readingOffset, 1));
  });

  testWidgets('chat audio keeps a 48px target around a compact play icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 180,
            child: DiaryAudioPlayer(
              path: 'voice-note.m4a',
              chatStyle: true,
              chatStyleHighContrast: true,
              loadMetadata: false,
              loadWaveform: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('语音'), findsNothing);
    expect(find.textContaining('0:00'), findsNothing);
    final play = find.byTooltip('播放');
    expect(tester.getSize(play).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(play).height, greaterThanOrEqualTo(48));
    final icon = find.descendant(
      of: play,
      matching: find.byIcon(Icons.play_arrow_rounded),
    );
    expect(tester.getSize(icon), const Size.square(18));
    expect(
      find.ancestor(
        of: icon,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SizedBox && widget.width == 32 && widget.height == 32,
        ),
      ),
      findsOneWidget,
    );
  });
}

List<DiaryEntry> _keyboardConversation() => [
  for (var index = 0; index < 40; index++)
    DiaryEntry(
      id: 'keyboard-message-$index',
      createdAt: DateTime(2026, 9, 19, 8, index),
      updatedAt: DateTime(2026, 9, 19, 8, index),
      title: '消息 $index',
      content: '消息 $index',
      contentText: '消息 $index',
      category: '生活',
    ),
];

class _TimedEntry extends DiaryEntry {
  _TimedEntry(int index, this.onTimeRead)
    : super(
        id: 'timed-$index',
        createdAt: DateTime(2026, 1, 1, 0, index),
        updatedAt: DateTime(2026, 1, 1, 0, index),
        title: '',
        content: '记录 $index',
        contentText: '记录 $index',
        category: '生活',
      );

  final VoidCallback onTimeRead;

  @override
  DateTime get effectiveOccurredAt {
    onTimeRead();
    return super.effectiveOccurredAt;
  }
}

class _ChatHarness extends StatelessWidget {
  const _ChatHarness({
    this.theme,
    this.entries = const [],
    this.onSend,
    this.onSendLocation,
    this.pickLocation,
    this.onOpenLocation,
    this.amapAndroidKey = '',
    this.onEdit,
    this.pickGalleryPhotos,
    this.pickCameraPhoto,
    this.chatTitle = diaryDefaultChatTitle,
    this.chatBackground = const DiaryChatBackground(),
    this.onNavigate,
    this.showChatAvatar = false,
    this.profileAvatarPath,
    this.onExternalActivityStart,
    this.onExternalActivityEnd,
    this.onLoadDraft,
    this.onSaveDraft,
    this.onClearDraft,
  });

  final List<DiaryEntry> entries;
  final ThemeData? theme;
  final ChatMessageSender? onSend;
  final Future<void> Function(DiaryPlace place)? onSendLocation;
  final Future<DiaryPlace?> Function()? pickLocation;
  final ValueChanged<DiaryEntry>? onOpenLocation;
  final String amapAndroidKey;
  final Future<void> Function(DiaryEntry entry)? onEdit;
  final Future<List<String>> Function(int maxAssets)? pickGalleryPhotos;
  final Future<String?> Function()? pickCameraPhoto;
  final String chatTitle;
  final DiaryChatBackground chatBackground;
  final ValueChanged<ChatPageDestination>? onNavigate;
  final bool showChatAvatar;
  final String? profileAvatarPath;
  final VoidCallback? onExternalActivityStart;
  final VoidCallback? onExternalActivityEnd;
  final Future<DraftPayload?> Function(String id)? onLoadDraft;
  final Future<void> Function(DraftPayload draft)? onSaveDraft;
  final Future<void> Function(String id)? onClearDraft;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: theme,
      home: Scaffold(
        body: ChatPage(
          entries: entries,
          title: chatTitle,
          chatBackground: chatBackground,
          showChatAvatar: showChatAvatar,
          profileAvatarPath: profileAvatarPath,
          onSend:
              onSend ??
              (content, images, audio, videos, mood, moodLabel) async {},
          onSendLocation: onSendLocation,
          pickLocation: pickLocation,
          onOpenLocation: onOpenLocation,
          amapAndroidKey: amapAndroidKey,
          onOpenEntry: (_) {},
          onEdit: onEdit ?? (_) async {},
          onDelete: (_) async {},
          onOpenEditor: () {},
          onImportAttachments: (paths) async => paths,
          pickGalleryPhotos: pickGalleryPhotos,
          pickCameraPhoto: pickCameraPhoto,
          onExternalActivityStart: onExternalActivityStart,
          onExternalActivityEnd: onExternalActivityEnd,
          onLoadDraft: onLoadDraft,
          onSaveDraft: onSaveDraft,
          onClearDraft: onClearDraft,
          onNavigate: onNavigate ?? (_) {},
        ),
      ),
    );
  }
}
