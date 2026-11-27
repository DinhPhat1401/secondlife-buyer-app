import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/checkout_models.dart';
import '../checkout_providers.dart';

class DeliveryAddressPickerScreen extends ConsumerStatefulWidget {
  final DeliveryAddressModel initialAddress;

  const DeliveryAddressPickerScreen({super.key, required this.initialAddress});

  @override
  ConsumerState<DeliveryAddressPickerScreen> createState() =>
      _DeliveryAddressPickerScreenState();
}

class _DeliveryAddressPickerScreenState
    extends ConsumerState<DeliveryAddressPickerScreen> {
  late final MapController _mapController;
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late LatLng _location;
  Timer? _mapLookupDebounce;
  String? _resolvedAddress;
  String? _errorMessage;
  bool _isSearching = false;
  bool _isResolving = false;
  bool _isLocating = false;
  int _lookupRequestId = 0;

  static const LatLng _defaultLocation = LatLng(10.7769, 106.7009);

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _nameController = TextEditingController(text: widget.initialAddress.name);
    _phoneController = TextEditingController(text: widget.initialAddress.phone);
    _location =
        widget.initialAddress.latitude != 0 &&
            widget.initialAddress.longitude != 0
        ? LatLng(
            widget.initialAddress.latitude,
            widget.initialAddress.longitude,
          )
        : _defaultLocation;
    final initialAddress = widget.initialAddress.address.trim();
    _resolvedAddress = initialAddress.isEmpty ? null : initialAddress;
    _addressController = TextEditingController(text: initialAddress);
  }

  @override
  void dispose() {
    _mapLookupDebounce?.cancel();
    _mapController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (!hasGesture) return;
    _lookupRequestId++;
    _location = camera.center;
    _mapLookupDebounce?.cancel();
    setState(() {
      _resolvedAddress = null;
      _errorMessage = null;
      _isResolving = true;
    });
    _mapLookupDebounce = Timer(const Duration(milliseconds: 650), () {
      _reverseLookup(_location);
    });
  }

  Future<void> _reverseLookup(LatLng location) async {
    final requestId = ++_lookupRequestId;
    try {
      final address = await ref
          .read(checkoutRepositoryProvider)
          .reverseGeocode(location.latitude, location.longitude);
      if (!mounted || requestId != _lookupRequestId) return;
      setState(() {
        _resolvedAddress = address;
        _addressController.text = address;
        _isResolving = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted || requestId != _lookupRequestId) return;
      setState(() {
        _resolvedAddress = null;
        _isResolving = false;
        _errorMessage = _messageFromError(
          error,
          'Không thể xác định địa chỉ cho ghim này. Hãy thử vị trí khác.',
        );
      });
    }
  }

  Future<void> _searchAddress() async {
    final query = _addressController.text.trim();
    if (query.length < 4 || query.length > 500) {
      setState(() => _errorMessage = 'Nhập địa chỉ từ 4 đến 500 ký tự.');
      return;
    }

    final requestId = ++_lookupRequestId;
    setState(() {
      _isSearching = true;
      _errorMessage = null;
    });
    try {
      final result = await ref
          .read(checkoutRepositoryProvider)
          .geocodeAddress(query);
      if (!mounted || requestId != _lookupRequestId) return;
      final location = LatLng(result.latitude, result.longitude);
      setState(() {
        _location = location;
        _resolvedAddress = result.address;
        _addressController.text = result.address;
        _isSearching = false;
      });
      _mapController.move(location, 16);
    } catch (error) {
      if (!mounted || requestId != _lookupRequestId) return;
      setState(() {
        _isSearching = false;
        _resolvedAddress = null;
        _errorMessage = _messageFromError(
          error,
          'Không tìm thấy vị trí. Hãy nhập địa chỉ chi tiết hơn.',
        );
      });
    }
  }

  Future<void> _moveToCurrentGps() async {
    _lookupRequestId++;
    setState(() {
      _isLocating = true;
      _errorMessage = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Hãy bật dịch vụ định vị trên điện thoại.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Cần cấp quyền vị trí để lấy địa chỉ hiện tại.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      final location = LatLng(position.latitude, position.longitude);
      _mapLookupDebounce?.cancel();
      setState(() {
        _location = location;
        _resolvedAddress = null;
        _isResolving = true;
        _isLocating = false;
      });
      _mapController.move(location, 16);
      await _reverseLookup(location);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        _isResolving = false;
        _errorMessage = _messageFromError(
          error,
          'Không thể lấy vị trí hiện tại.',
        );
      });
    }
  }

  String _messageFromError(Object error, String fallback) {
    final message = error.toString().replaceFirst('Exception: ', '').trim();
    return message.isEmpty ? fallback : message;
  }

  void _onAddressChanged(String _) {
    _lookupRequestId++;
    setState(() {
      _isSearching = false;
      _errorMessage = null;
    });
  }

  bool get _canConfirm =>
      !_isSearching &&
      !_isResolving &&
      !_isLocating &&
      _resolvedAddress != null &&
      _addressController.text.trim() == _resolvedAddress &&
      _nameController.text.trim().isNotEmpty &&
      DeliveryAddressModel.isValidPhone(_phoneController.text);

  void _confirm() {
    if (!_canConfirm) return;
    Navigator.of(context).pop(
      DeliveryAddressModel(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        latitude: _location.latitude,
        longitude: _location.longitude,
        address: _resolvedAddress!,
      ),
    );
  }

  Future<void> _pickSavedAddress() async {
    try {
      final addresses =
          await ref.read(checkoutRepositoryProvider).getDeliveryAddresses();
      if (!mounted) return;
      if (addresses.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bạn chưa lưu địa chỉ nhận hàng.')),
        );
        return;
      }
      final selection = await showModalBottomSheet<DeliveryAddressModel>(
        context: context,
        useSafeArea: true,
        builder: (sheetContext) => ListView(
          shrinkWrap: true,
          children: [
            for (final row in addresses)
              ListTile(
                title: Text(row.address.address),
                subtitle: Text('${row.address.name} · ${row.address.phone}'),
                leading: Icon(row.isDefault ? Icons.home : Icons.place_outlined),
                onTap: () => Navigator.pop(sheetContext, row.address),
              ),
          ],
        ),
      );
      if (mounted && selection != null) Navigator.pop(context, selection);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể tải danh bạ địa chỉ.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Địa chỉ nhận hàng'),
        actions: [
          IconButton(
            tooltip: 'Chọn địa chỉ đã lưu',
            onPressed: _pickSavedAddress,
            icon: const Icon(Icons.bookmark_outline),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Tên người nhận',
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'Số điện thoại',
                          isDense: true,
                          errorText:
                              _phoneController.text.trim().isNotEmpty &&
                                  !DeliveryAddressModel.isValidPhone(
                                    _phoneController.text,
                                  )
                              ? 'SĐT chưa hợp lệ'
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _addressController,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          labelText: 'Tìm địa chỉ tại Việt Nam',
                          hintText: 'Số nhà, đường, phường/xã, thành phố',
                          isDense: true,
                          errorText: _errorMessage,
                        ),
                        onChanged: _onAddressChanged,
                        onSubmitted: (_) => _searchAddress(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Tìm địa chỉ',
                      onPressed: _isSearching ? null : _searchAddress,
                      icon: _isSearching
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.search),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _location,
                    initialZoom: 14,
                    onPositionChanged: _onPositionChanged,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://{s}.tile.openstreetmap.fr/osmfr/{z}/{x}/{y}.png',
                      subdomains: const ['a', 'b', 'c'],
                      userAgentPackageName:
                          'com.secondlife.secondlife_app_buyer',
                      tileProvider: NetworkTileProvider(
                        headers: {
                          'User-Agent':
                              'SecondLifeBuyerApp/1.0 (com.secondlife.secondlife_app_buyer)',
                        },
                      ),
                    ),
                    RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution('OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
                const IgnorePointer(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 36),
                    child: Icon(
                      Icons.location_pin,
                      size: 44,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Positioned(
                  right: 14,
                  bottom: 16,
                  child: FloatingActionButton.small(
                    heroTag: 'buyer-current-location',
                    onPressed: _isLocating ? null : _moveToCurrentGps,
                    child: _isLocating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isResolving
                      ? 'Đang xác định địa chỉ của ghim…'
                      : (_resolvedAddress ??
                            'Tìm địa chỉ hoặc di chuyển bản đồ để đặt ghim.'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: _resolvedAddress == null
                        ? Colors.grey.shade700
                        : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _canConfirm ? _confirm : null,
                    icon: const Icon(Icons.check),
                    label: const Text('Xác nhận địa chỉ'),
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
