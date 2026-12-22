import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/chat/domain/chat_safety_models.dart';
import 'package:secondlife_app_buyer/features/chat/presentation/widgets/chat_safety_widgets.dart';

void main() {
  test('parses HTTP 422 CHAT_SAFETY_BLOCKED DioException accurately', () {
    final err = DioException(
      requestOptions: RequestOptions(path: '/api/v1/chats/room-1/messages'),
      response: Response(
        requestOptions: RequestOptions(path: '/api/v1/chats/room-1/messages'),
        statusCode: 422,
        data: {
          'success': false,
          'code': 'CHAT_SAFETY_BLOCKED',
          'message': 'Phát hiện số điện thoại',
          'details': {
            'violationCode': 'PHONE_NUMBER_DETECTED',
            'warningTitle': 'Phát hiện dấu hiệu chia sẻ số điện thoại',
            'warningMessage': 'Tin nhắn chứa số điện thoại ngụy trang.',
            'strikeCount': 2,
            'maxStrikesBeforeMute': 3,
            'remainingMuteSeconds': 0,
            'blockedMessage': {
              'id': 'blocked-1',
              'conversationId': 'room-1',
              'senderId': 'user-1',
              'messageContent': 'khống chín tám bảy...',
              'sentAt': '2026-12-22T06:00:00Z',
              'deliveryStatus': 'BLOCKED',
              'safetyWarning': true,
              'safetyWarningCode': 'PHONE_NUMBER_DETECTED',
              'blockedReason': 'Tin nhắn chứa số điện thoại ngụy trang.',
            },
          },
        },
      ),
    );

    final parsed = ChatSafetyBlockedException.tryFromDio(err);
    expect(parsed, isNotNull);
    expect(parsed!.violationCode, 'PHONE_NUMBER_DETECTED');
    expect(parsed.strikeCount, 2);
    expect(parsed.maxStrikesBeforeMute, 3);
    expect(parsed.isMuted, isFalse);
    expect(parsed.blockedMessage, isNotNull);
    expect(parsed.blockedMessage!.isBlocked, isTrue);
    expect(getChatViolationLabel(parsed.violationCode), contains('số điện thoại'));
  });

  testWidgets('ChatSafetyPinnedBanner and ChatBlockedMessageBubble render without overflow on 360x800 screen', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                ChatSafetyPinnedBanner(
                  status: null,
                  remainingMuteSeconds: 0,
                  onTapRules: () {},
                ),
                const ChatSafetyPinnedBanner(
                  status: null,
                  remainingMuteSeconds: 895,
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: ChatBlockedMessageBubble(
                    text: 'khỏng chịn tạm chín bạy bộn sâu, sậu bộn không',
                    timeLabel: '13:05',
                    violationCode: 'PHONE_NUMBER_DETECTED',
                    blockedReason: 'Phát hiện số điện thoại viết bằng chữ. (Cảnh báo lần 1/3).',
                    onEditDraft: () {},
                    onTapRules: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Quy tắc'), findsOneWidget);
    expect(find.textContaining('14:55'), findsOneWidget);
    expect(find.text('Không thể gửi'), findsOneWidget);
    expect(find.text('Đưa lại vào ô nhập để sửa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
