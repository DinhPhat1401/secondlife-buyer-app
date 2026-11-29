import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/policy_repository.dart';
import '../domain/policy_models.dart';

class TermsOfServiceScreen extends ConsumerStatefulWidget {
  final PolicyVersionModel? initialPolicy;
  final PolicyAcceptanceStatusModel? initialAcceptanceStatus;
  final List<PolicyVersionModel>? initialVersions;

  const TermsOfServiceScreen({
    super.key,
    this.initialPolicy,
    this.initialAcceptanceStatus,
    this.initialVersions,
  });

  @override
  ConsumerState<TermsOfServiceScreen> createState() =>
      _TermsOfServiceScreenState();
}

class _TermsOfServiceScreenState extends ConsumerState<TermsOfServiceScreen> {
  PolicyVersionModel? _policy;
  PolicyAcceptanceStatusModel? _acceptanceStatus;
  List<PolicyVersionModel> _versions = const [];
  bool _loading = true;
  bool _loadingVersion = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _acceptanceStatus = widget.initialAcceptanceStatus;
    _versions = widget.initialVersions ?? const [];
    if (widget.initialPolicy != null) {
      _policy = widget.initialPolicy;
      _loading = false;
    } else {
      _loadPolicy();
    }
  }

  Future<void> _loadPolicy({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(policyRepositoryProvider);
      final data = await repo.getCurrentPolicy(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _policy = data;
        _loading = false;
      });
      _loadSupplementaryData(data);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _loadSupplementaryData(PolicyVersionModel currentPolicy) async {
    final repo = ref.read(policyRepositoryProvider);

    // Best-effort published version history for optional version switcher
    try {
      final versions = await repo.listPublishedVersions(
        type: currentPolicy.policyType,
        audience: currentPolicy.audience,
        language: currentPolicy.language,
      );
      if (mounted && versions.isNotEmpty) {
        setState(() => _versions = versions);
      }
    } catch (_) {
      // Optional enhancement: never block reading active Terms
    }

    // Best-effort acceptance badge when authenticated
    if (!mounted) return;
    final isAuthenticated = ref.read(authNotifierProvider).isAuthenticated;
    if (!isAuthenticated) return;

    final cachedStatuses =
        ref.read(policyConsentNotifierProvider).allApplicablePolicies;
    final matching = cachedStatuses.where(
      (s) => s.policyType == currentPolicy.policyType,
    );
    if (matching.isNotEmpty && mounted) {
      setState(() => _acceptanceStatus = matching.first);
    }

    try {
      final freshStatus = await repo.getAcceptanceStatus(
        type: currentPolicy.policyType,
        audience: currentPolicy.audience,
        language: currentPolicy.language,
      );
      if (mounted) {
        setState(() => _acceptanceStatus = freshStatus);
      }
    } catch (_) {
      // Keep cached status if available
    }
  }

  Future<void> _selectVersion(PolicyVersionModel summary) async {
    if (_policy?.id == summary.id || _loadingVersion) return;
    setState(() => _loadingVersion = true);
    try {
      final detail = await ref
          .read(policyRepositoryProvider)
          .getPolicyVersion(summary.id);
      if (!mounted) return;
      setState(() {
        _policy = detail;
        _loadingVersion = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingVersion = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'Chờ công bố ngày hiệu lực chính thức';
    return DateFormat('dd/MM/yyyy').format(dt);
  }

  String _formatDateTime(DateTime dt) {
    return DateFormat('dd/MM/yyyy HH:mm').format(dt);
  }

  PolicyAcceptanceStatusModel? _resolveAcceptanceStatus(
    PolicyVersionModel policy,
  ) {
    if (_acceptanceStatus != null) return _acceptanceStatus;
    final all = ref.watch(
      policyConsentNotifierProvider.select((s) => s.allApplicablePolicies),
    );
    for (final item in all) {
      if (item.policyType == policy.policyType) {
        return item;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final surfaceColor = isDark ? colorScheme.surface : Colors.white;
    final borderColor = isDark ? colorScheme.outlineVariant : AppColors.border;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Điều khoản & Quy chế'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _loadPolicy(forceRefresh: true),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null || _policy == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 48,
                        color: colorScheme.error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _error ??
                            'Không thể tải Điều khoản sử dụng hiện hành.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => _loadPolicy(forceRefresh: true),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              )
            : _buildContent(
                context,
                _policy!,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                isDark: isDark,
              ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    PolicyVersionModel policy, {
    required Color surfaceColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final isAuthenticated = ref.watch(
      authNotifierProvider.select((s) => s.isAuthenticated),
    );
    final acceptanceStatus = (isAuthenticated || widget.initialAcceptanceStatus != null)
        ? _resolveAcceptanceStatus(policy)
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Metadata Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.gavel_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            policy.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Phiên bản ${policy.version}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (policy.audience.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    PolicyLabels.audienceLabel(policy.audience),
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              if (policy.status.toUpperCase() != 'ACTIVE')
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    PolicyLabels.statusLabel(policy.status),
                                    style: TextStyle(
                                      color: Colors.orange.shade800,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: borderColor),
                const SizedBox(height: 10),
                PolicyMetaRow(
                  icon: Icons.schedule_rounded,
                  label: 'Ngày công bố:',
                  value: _formatDate(policy.publishedAt ?? policy.updatedAt),
                ),
                const SizedBox(height: 6),
                PolicyMetaRow(
                  icon: Icons.event_available_rounded,
                  label: 'Ngày hiệu lực:',
                  value: _formatDate(policy.effectiveAt),
                ),
                if (acceptanceStatus != null) ...[
                  const SizedBox(height: 10),
                  _buildAcceptanceBadge(context, acceptanceStatus),
                ],
                if (_versions.length > 1) ...[
                  const SizedBox(height: 12),
                  Divider(height: 1, color: borderColor),
                  const SizedBox(height: 10),
                  _buildVersionSwitcher(context, policy, borderColor),
                ],
              ],
            ),
          ),

          if (policy.changeSummary != null &&
              policy.changeSummary!.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            PolicyChangeSummaryBox(summary: policy.changeSummary!),
          ],

          if (_loadingVersion) ...[
            const SizedBox(height: 16),
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            ),
          ] else ...[
            const SizedBox(height: 14),
            PolicyMarkdownView(
              markdown: policy.contentMarkdown,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              isDark: isDark,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAcceptanceBadge(
    BuildContext context,
    PolicyAcceptanceStatusModel status,
  ) {
    final isAccepted = status.acceptedCurrentVersion;
    final badgeColor = isAccepted ? const Color(0xFF15803D) : Colors.amber.shade800;
    final bgColor = isAccepted
        ? const Color(0xFFDCFCE7)
        : Colors.amber.withValues(alpha: 0.14);

    final acceptedAt = status.acceptedAt ?? status.lastAcceptedAt;
    final primaryLine = isAccepted
        ? 'Đã đồng ý phiên bản ${status.activeVersion}'
        : status.lastAcceptedVersion != null
        ? 'Đã đồng ý bản ${status.lastAcceptedVersion} • Chưa xác nhận bản ${status.activeVersion}'
        : 'Chưa xác nhận phiên bản ${status.activeVersion}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isAccepted
                ? Icons.verified_user_rounded
                : Icons.pending_actions_rounded,
            size: 18,
            color: badgeColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  primaryLine,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
                if (acceptedAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Thời điểm xác nhận: ${_formatDateTime(acceptedAt)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: badgeColor.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVersionSwitcher(
    BuildContext context,
    PolicyVersionModel currentPolicy,
    Color borderColor,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.history_rounded,
              size: 16,
              color: AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              'Lịch sử phiên bản đã công bố',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: _versions.map((v) {
            final isSelected = v.id == currentPolicy.id;
            final isActive = v.status.toUpperCase() == 'ACTIVE';
            return ChoiceChip(
              label: Text(
                isActive ? 'v${v.version} (Hiện hành)' : 'v${v.version}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              selected: isSelected,
              onSelected: (_) => _selectVersion(v),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class PolicyChangeSummaryBox extends StatelessWidget {
  final String summary;

  const PolicyChangeSummaryBox({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.new_releases_outlined,
            size: 20,
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tóm tắt thay đổi',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  summary,
                  style: theme.textTheme.bodySmall?.copyWith(
                    height: 1.45,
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

class PolicyMarkdownView extends StatefulWidget {
  final String markdown;
  final Color? surfaceColor;
  final Color? borderColor;
  final bool? isDark;
  final bool showToc;

  const PolicyMarkdownView({
    super.key,
    required this.markdown,
    this.surfaceColor,
    this.borderColor,
    this.isDark,
    this.showToc = true,
  });

  @override
  State<PolicyMarkdownView> createState() => _PolicyMarkdownViewState();
}

class _PolicyMarkdownViewState extends State<PolicyMarkdownView> {
  bool _tocExpanded = false;
  final Map<String, GlobalKey> _sectionKeys = {};

  void _scrollToSection(String id) {
    setState(() => _tocExpanded = false);
    final key = _sectionKeys[id];
    final targetContext = key?.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignment: 0.05,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = widget.isDark ?? theme.brightness == Brightness.dark;
    final surfaceColor =
        widget.surfaceColor ?? (isDark ? colorScheme.surface : Colors.white);
    final borderColor =
        widget.borderColor ??
        (isDark ? colorScheme.outlineVariant : AppColors.border);

    final parsed = _parseMarkdown(widget.markdown);
    for (final item in parsed.toc) {
      _sectionKeys.putIfAbsent(item.id, () => GlobalKey());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showToc && parsed.toc.isNotEmpty) ...[
          Container(
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _tocExpanded = !_tocExpanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.toc_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mục lục (${parsed.toc.length} điều khoản)',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          _tocExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_tocExpanded) ...[
                  Divider(height: 1, color: borderColor),
                  for (final item in parsed.toc)
                    InkWell(
                      onTap: () => _scrollToSection(item.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.title,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: parsed.blocks
                .map((b) => _buildBlock(context, b, borderColor, isDark))
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildBlock(
    BuildContext context,
    _MdBlock block,
    Color borderColor,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final textColor =
        theme.textTheme.bodyMedium?.color ?? AppColors.textPrimary;

    switch (block.type) {
      case _MdType.h1:
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            block.text,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      case _MdType.h2:
        return Container(
          key: _sectionKeys[block.id],
          margin: const EdgeInsets.only(top: 18, bottom: 8),
          padding: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
          ),
          child: Text(
            block.text,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
        );
      case _MdType.h3:
        return Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Text(
            block.text,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      case _MdType.hr:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Divider(height: 1, color: borderColor),
        );
      case _MdType.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _InlineFormattedText(text: block.text, baseColor: textColor),
        );
      case _MdType.ul:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: block.items
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '•  ',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        Expanded(
                          child: _InlineFormattedText(
                            text: item,
                            baseColor: textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        );
      case _MdType.ol:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < block.items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '${i + 1}.',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _InlineFormattedText(
                          text: block.items[i],
                          baseColor: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      case _MdType.table:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                border: TableBorder.all(color: borderColor, width: 1),
                children: [
                  TableRow(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.primary.withValues(alpha: 0.28)
                          : const Color(0xFF24263E),
                    ),
                    children: block.headers
                        .map(
                          (h) => Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            child: Text(
                              h,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  for (var r = 0; r < block.rows.length; r++)
                    TableRow(
                      decoration: BoxDecoration(
                        color: r.isOdd
                            ? (isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : const Color(0xFFFAF8F5))
                            : Colors.transparent,
                      ),
                      children: [
                        for (var c = 0; c < block.headers.length; c++)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: _InlineFormattedText(
                              text: c < block.rows[r].length
                                  ? block.rows[r][c]
                                  : '',
                              baseColor: textColor,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
    }
  }
}

class PolicyMetaRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const PolicyMetaRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: style,
              children: [
                TextSpan(
                  text: '$label ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineFormattedText extends StatefulWidget {
  final String text;
  final Color baseColor;
  final double fontSize;

  const _InlineFormattedText({
    required this.text,
    required this.baseColor,
    this.fontSize = 13.5,
  });

  @override
  State<_InlineFormattedText> createState() => _InlineFormattedTextState();
}

class _InlineFormattedTextState extends State<_InlineFormattedText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  bool _isSafeLinkUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    return scheme == 'https' || scheme == 'http' || scheme == 'mailto';
  }

  void _handleLinkTap(String url) {
    Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(
        content: Text('Đã sao chép liên kết: $url'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final regex = RegExp(
      r'(\[[^\]]+\]\([^)]+\)|\*\*[^*]+\*\*|`[^`]+`|\*[^*]+\*)',
    );
    final spans = <InlineSpan>[];
    var start = 0;

    for (final match in regex.allMatches(widget.text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: widget.text.substring(start, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('[') && token.contains('](') && token.endsWith(')')) {
        final linkMatch = RegExp(r'^\[([^\]]+)\]\(([^)]+)\)$').firstMatch(token);
        if (linkMatch != null) {
          final label = linkMatch.group(1)!;
          final rawUrl = linkMatch.group(2)!.trim();
          if (_isSafeLinkUrl(rawUrl)) {
            final recognizer = TapGestureRecognizer()
              ..onTap = () => _handleLinkTap(rawUrl);
            _recognizers.add(recognizer);
            spans.add(
              TextSpan(
                text: label,
                recognizer: recognizer,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.primary,
                ),
              ),
            );
          } else {
            // Render unsafe schemes (e.g. javascript:) as plain label only
            spans.add(TextSpan(text: label));
          }
        } else {
          spans.add(TextSpan(text: token));
        }
      } else if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
              fontSize: widget.fontSize - 0.5,
            ),
          ),
        );
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      start = match.end;
    }

    if (start < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(start)));
    }

    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontSize: widget.fontSize,
          height: 1.5,
          color: widget.baseColor,
        ),
        children: spans,
      ),
    );
  }
}

class PolicyConsentCheckbox extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback onOpenPolicy;
  final String prefixText;
  final String linkText;
  final String suffixText;
  final String? errorText;

  const PolicyConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onOpenPolicy,
    required this.prefixText,
    required this.linkText,
    required this.suffixText,
    this.errorText,
  });

  @override
  State<PolicyConsentCheckbox> createState() => _PolicyConsentCheckboxState();
}

class _PolicyConsentCheckboxState extends State<PolicyConsentCheckbox> {
  late final TapGestureRecognizer _linkRecognizer;

  @override
  void initState() {
    super.initState();
    _linkRecognizer = TapGestureRecognizer()..onTap = widget.onOpenPolicy;
  }

  @override
  void dispose() {
    _linkRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor =
        theme.textTheme.bodyMedium?.color ?? AppColors.textPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: widget.value,
                activeColor: AppColors.primary,
                onChanged: (v) => widget.onChanged(v ?? false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: textColor,
                  ),
                  children: [
                    TextSpan(text: widget.prefixText),
                    TextSpan(
                      text: widget.linkText,
                      recognizer: _linkRecognizer,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.primary,
                      ),
                    ),
                    TextSpan(text: widget.suffixText),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (widget.errorText != null && widget.errorText!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 34, top: 6),
            child: Text(
              widget.errorText!,
              style: TextStyle(
                color: theme.colorScheme.error,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

enum _MdType { h1, h2, h3, hr, paragraph, ul, ol, table }

class _MdBlock {
  final _MdType type;
  final String id;
  final String text;
  final List<String> items;
  final List<String> headers;
  final List<List<String>> rows;

  const _MdBlock({
    required this.type,
    this.id = '',
    this.text = '',
    this.items = const [],
    this.headers = const [],
    this.rows = const [],
  });
}

class _TocEntry {
  final String id;
  final String title;
  const _TocEntry(this.id, this.title);
}

class _ParsedMd {
  final List<_MdBlock> blocks;
  final List<_TocEntry> toc;
  const _ParsedMd(this.blocks, this.toc);
}

List<String> _splitTableRow(String line) {
  var trimmed = line.trim();
  if (trimmed.startsWith('|')) trimmed = trimmed.substring(1);
  if (trimmed.endsWith('|')) trimmed = trimmed.substring(0, trimmed.length - 1);
  return trimmed.split('|').map((c) => c.trim()).toList();
}

bool _isTableSep(String line) {
  final t = line.trim();
  if (!t.contains('|')) return false;
  final cells = _splitTableRow(t);
  return cells.isNotEmpty &&
      cells.every((c) => RegExp(r'^:?-{3,}:?$').hasMatch(c));
}

_ParsedMd _parseMarkdown(String markdown) {
  final lines = markdown.replaceAll('\r\n', '\n').split('\n');
  final blocks = <_MdBlock>[];
  final toc = <_TocEntry>[];
  var headingCount = 0;
  var i = 0;

  while (i < lines.length) {
    final line = lines[i].trim();
    if (line.isEmpty) {
      i++;
      continue;
    }
    if (RegExp(r'^-{3,}$').hasMatch(line) ||
        RegExp(r'^\*{3,}$').hasMatch(line)) {
      blocks.add(const _MdBlock(type: _MdType.hr));
      i++;
      continue;
    }
    final hMatch = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(line);
    if (hMatch != null) {
      final level = hMatch.group(1)!.length;
      final text = hMatch.group(2)!.trim();
      headingCount++;
      final id = 'sec_$headingCount';
      final type = level == 1
          ? _MdType.h1
          : level == 2
          ? _MdType.h2
          : _MdType.h3;
      blocks.add(_MdBlock(type: type, id: id, text: text));
      if (type == _MdType.h2) {
        toc.add(_TocEntry(id, text));
      }
      i++;
      continue;
    }
    if (line.contains('|') &&
        i + 1 < lines.length &&
        _isTableSep(lines[i + 1])) {
      final headers = _splitTableRow(line);
      i += 2;
      final rows = <List<String>>[];
      while (i < lines.length && lines[i].trim().contains('|')) {
        rows.add(_splitTableRow(lines[i]));
        i++;
      }
      blocks.add(_MdBlock(type: _MdType.table, headers: headers, rows: rows));
      continue;
    }
    if (RegExp(r'^[-*•]\s+').hasMatch(line)) {
      final items = <String>[];
      while (i < lines.length &&
          RegExp(r'^\s*[-*•]\s+').hasMatch(lines[i])) {
        items.add(lines[i].trim().replaceFirst(RegExp(r'^[-*•]\s+'), ''));
        i++;
      }
      blocks.add(_MdBlock(type: _MdType.ul, items: items));
      continue;
    }
    if (RegExp(r'^\d+\.\s+').hasMatch(line)) {
      final items = <String>[];
      while (i < lines.length &&
          RegExp(r'^\s*\d+\.\s+').hasMatch(lines[i])) {
        items.add(lines[i].trim().replaceFirst(RegExp(r'^\d+\.\s+'), ''));
        i++;
      }
      blocks.add(_MdBlock(type: _MdType.ol, items: items));
      continue;
    }
    final para = <String>[line];
    i++;
    while (i < lines.length) {
      final next = lines[i].trim();
      if (next.isEmpty ||
          RegExp(r'^#{1,3}\s+').hasMatch(next) ||
          RegExp(r'^-{3,}$').hasMatch(next) ||
          RegExp(r'^[-*•]\s+').hasMatch(next) ||
          RegExp(r'^\d+\.\s+').hasMatch(next) ||
          (next.contains('|') &&
              i + 1 < lines.length &&
              _isTableSep(lines[i + 1]))) {
        break;
      }
      para.add(next);
      i++;
    }
    blocks.add(_MdBlock(type: _MdType.paragraph, text: para.join(' ')));
  }

  return _ParsedMd(blocks, toc);
}
