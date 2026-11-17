import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/user_report_repository.dart';
import '../domain/user_report_model.dart';

final userReportRepositoryProvider = Provider<UserReportRepository>((ref) {
  return UserReportRepository(ref.watch(apiClientProvider));
});

final buyerReportsProvider = FutureProvider<List<UserReportModel>>((ref) async {
  return ref.watch(userReportRepositoryProvider).getMine();
});
