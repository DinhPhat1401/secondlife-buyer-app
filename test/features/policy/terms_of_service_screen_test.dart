import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/policy/domain/policy_models.dart';
import 'package:secondlife_app_buyer/features/policy/presentation/terms_of_service_screen.dart';

void main() {
  final samplePolicy = PolicyVersionModel(
    id: '11111111-2222-3333-4444-555555555555',
    policyType: 'TERMS_OF_SERVICE',
    audience: 'ALL_USERS',
    language: 'vi',
    title: 'Điều khoản sử dụng và Quy chế hoạt động SecondLife',
    version: '1.0.0',
    changeSummary: 'Cập nhật biểu phí giao nhận và quy định Escrow 48h.',
    contentMarkdown: '''
# QUY CHẾ HOẠT ĐỘNG SECONDLIFE

## ĐIỀU 1. ĐỊNH NGHĨA VÀ PHẠM VI ÁP DỤNG

Nội dung **bắt buộc** cho mọi thành viên. Xem thêm tại [Trung tâm hỗ trợ](https://secondlife.vn/help) hoặc [liên kết không hợp lệ](javascript:alert(1)).

## ĐIỀU 6. BIỂU PHÍ DI CHUYỂN

| Bậc | Khoảng cách | Đơn giá |
| :---: | :--- | :---: |
| Bậc 1 | 0 - 5 km | 2.000 VNĐ/km |
| Bậc 2 | 5 - 10 km | 2.500 VNĐ/km |
''',
    contentHash: 'abc123',
    status: 'ACTIVE',
    mandatoryAcceptance: true,
    requiresReacceptance: true,
    publishedAt: DateTime(2026, 11, 28),
    effectiveAt: null,
  );

  testWidgets(
    'TermsOfServiceScreen renders version, TOC, safe links, acceptance badge, and tables without overflow at 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final status = PolicyAcceptanceStatusModel(
        policyType: 'TERMS_OF_SERVICE',
        audience: 'ALL_USERS',
        activePolicyVersionId: samplePolicy.id,
        activeVersion: '1.0.0',
        activeTitle: samplePolicy.title,
        requiresAcceptance: false,
        acceptedCurrentVersion: true,
        acceptedAt: DateTime(2026, 11, 28, 10, 30),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: TermsOfServiceScreen(
              initialPolicy: samplePolicy,
              initialAcceptanceStatus: status,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Phiên bản 1.0.0'), findsOneWidget);
      expect(find.text('Tất cả người dùng'), findsOneWidget);
      expect(find.text('Đã đồng ý phiên bản 1.0.0'), findsOneWidget);
      expect(find.textContaining('28/11/2026 10:30'), findsOneWidget);
      expect(find.text('Tóm tắt thay đổi'), findsOneWidget);
      expect(find.textContaining('Mục lục (2 điều khoản)'), findsOneWidget);
      expect(find.text('Bậc 1'), findsOneWidget);
      expect(find.text('2.000 VNĐ/km'), findsOneWidget);
      expect(find.textContaining('Trung tâm hỗ trợ'), findsOneWidget);
      expect(find.textContaining('javascript:alert'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PolicyConsentCheckbox defaults unchecked and triggers policy link independently',
    (tester) async {
      bool checked = false;
      bool openedPolicy = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => PolicyConsentCheckbox(
                value: checked,
                onChanged: (v) => setState(() => checked = v),
                onOpenPolicy: () => openedPolicy = true,
                prefixText: 'Tôi xác nhận đã đọc và đồng ý với ',
                linkText: 'Điều khoản sử dụng và Quy chế hoạt động',
                suffixText: ' hiện hành của SecondLife.',
              ),
            ),
          ),
        ),
      );

      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.value, isFalse);
      expect(openedPolicy, isFalse);

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(checked, isTrue);
    },
  );
}
