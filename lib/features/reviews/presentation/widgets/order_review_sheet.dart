import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/error_handler.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/order_review_models.dart';
import '../order_review_providers.dart';

const _quickReviewTags = <String>[
  'Đúng mô tả',
  'Máy hoạt động tốt',
  'Đóng gói cẩn thận',
  'Giao hàng nhanh',
  'Người bán nhiệt tình',
  'Giá hợp lý',
  'Kiểm định tại trung tâm chuẩn xác',
];

Future<bool?> showOrderReviewSheet(
  BuildContext context, {
  required String orderId,
  required String productTitle,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) =>
        OrderReviewSheet(orderId: orderId, productTitle: productTitle),
  );
}

class OrderReviewSheet extends ConsumerStatefulWidget {
  final String orderId;
  final String productTitle;

  const OrderReviewSheet({
    super.key,
    required this.orderId,
    required this.productTitle,
  });

  @override
  ConsumerState<OrderReviewSheet> createState() => _OrderReviewSheetState();
}

class _OrderReviewSheetState extends ConsumerState<OrderReviewSheet> {
  final _commentCtrl = TextEditingController();
  final _picker = ImagePicker();
  int _rating = 5;
  final Set<String> _selectedTags = {};
  final List<String> _photos = [];
  bool _initialized = false;
  bool _isUploading = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  void _hydrateFromExisting(OrderReviewModel? existing) {
    if (_initialized || existing == null) return;
    _initialized = true;
    _rating = existing.rating.clamp(1, 5);
    _commentCtrl.text = existing.comment;
    _selectedTags
      ..clear()
      ..addAll(existing.tags);
    _photos
      ..clear()
      ..addAll(existing.photos);
  }

  Future<void> _pickAndUploadPhoto() async {
    if (_photos.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tối đa 5 ảnh đính kèm cho đánh giá.')),
      );
      return;
    }
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1280,
    );
    if (picked == null) return;

    setState(() => _isUploading = true);
    try {
      final url = await ref
          .read(orderReviewRepositoryProvider)
          .uploadReviewPhoto(picked.path);
      if (mounted) {
        setState(() => _photos.add(url));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AppException ? e.message : 'Không thể tải ảnh lên: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _submit(OrderReviewModel? existing) async {
    if (_commentCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập nhận xét của bạn về sản phẩm.'),
        ),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final repo = ref.read(orderReviewRepositoryProvider);
      if (existing == null) {
        await repo.createReview(
          orderId: widget.orderId,
          rating: _rating,
          comment: _commentCtrl.text.trim(),
          tags: _selectedTags.toList(),
          photos: _photos,
        );
      } else {
        await repo.updateReview(
          orderId: widget.orderId,
          rating: _rating,
          comment: _commentCtrl.text.trim(),
          tags: _selectedTags.toList(),
          photos: _photos,
        );
      }
      ref.invalidate(orderReviewProvider(widget.orderId));
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? 'Cảm ơn bạn đã gửi đánh giá sản phẩm!'
                  : 'Đã cập nhật đánh giá thành công!',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AppException ? e.message : 'Không thể gửi đánh giá: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _deleteReview() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa đánh giá?'),
        content: const Text(
          'Bạn có chắc muốn xóa đánh giá cho đơn hàng này không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(orderReviewRepositoryProvider)
          .deleteReview(widget.orderId);
      ref.invalidate(orderReviewProvider(widget.orderId));
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã xóa đánh giá thành công.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AppException ? e.message : 'Không thể xóa đánh giá: $e',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String get _ratingLabel => switch (_rating) {
    1 => 'Rất tệ',
    2 => 'Không hài lòng',
    3 => 'Bình thường',
    4 => 'Hài lòng',
    _ => 'Tuyệt vời',
  };

  @override
  Widget build(BuildContext context) {
    final reviewAsync = ref.watch(orderReviewProvider(widget.orderId));

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: reviewAsync.when(
        loading: () => const SizedBox(
          height: 220,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (_, _) => _buildBody(null),
        data: (existing) {
          _hydrateFromExisting(existing);
          return _buildBody(existing);
        },
      ),
    );
  }

  Widget _buildBody(OrderReviewModel? existing) {
    final isReadOnly = existing != null && !existing.canEdit;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: Colors.amber, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  existing == null
                      ? 'Đánh Giá Sản Phẩm'
                      : (existing.canEdit
                            ? 'Chỉnh Sửa Đánh Giá'
                            : 'Đánh Giá Của Bạn'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (existing != null && existing.canDelete)
                IconButton(
                  onPressed: _isSubmitting ? null : _deleteReview,
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  tooltip: 'Xóa đánh giá',
                ),
            ],
          ),
          Text(
            widget.productTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
          if (existing != null && !existing.canEdit) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Đánh giá đã hết hạn chỉnh sửa (48h) hoặc đã đạt giới hạn 1 lần sửa.',
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Star rating selector
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final star = index + 1;
              return IconButton(
                onPressed: isReadOnly
                    ? null
                    : () => setState(() => _rating = star),
                icon: Icon(
                  star <= _rating
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: Colors.amber,
                  size: 36,
                ),
              );
            }),
          ),
          Center(
            child: Text(
              '$_rating/5 sao — $_ratingLabel',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Color(0xFFB45309),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Quick tags
          const Text(
            'Chọn nhanh nhận xét:',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _quickReviewTags.map((tag) {
              final selected = _selectedTags.contains(tag);
              return FilterChip(
                label: Text(tag, style: const TextStyle(fontSize: 12)),
                selected: selected,
                onSelected: isReadOnly
                    ? null
                    : (v) {
                        setState(() {
                          if (v) {
                            _selectedTags.add(tag);
                          } else {
                            _selectedTags.remove(tag);
                          }
                        });
                      },
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          // Comment input
          TextField(
            controller: _commentCtrl,
            readOnly: isReadOnly,
            maxLines: 4,
            maxLength: 1000,
            decoration: InputDecoration(
              labelText: 'Nhận xét chi tiết *',
              hintText:
                  'Chia sẻ trải nghiệm của bạn về tình trạng máy, đóng gói và người bán...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Photos strip
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Ảnh thực tế (${_photos.length}/5)',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!isReadOnly)
                TextButton.icon(
                  onPressed: _isUploading ? null : _pickAndUploadPhoto,
                  icon: _isUploading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_a_photo_outlined, size: 16),
                  label: const Text('Thêm ảnh', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          if (_photos.isNotEmpty)
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          _photos[idx],
                          width: 76,
                          height: 76,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 76,
                            height: 76,
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.broken_image, size: 20),
                          ),
                        ),
                      ),
                      if (!isReadOnly)
                        Positioned(
                          top: 2,
                          right: 2,
                          child: GestureDetector(
                            onTap: () => setState(() => _photos.removeAt(idx)),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),

          const SizedBox(height: 18),
          if (!isReadOnly)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _isSubmitting ? null : () => _submit(existing),
              child: _isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      existing == null ? 'Gửi Đánh Giá' : 'Lưu Thay Đổi',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
        ],
      ),
    );
  }
}
