// lib/view/nearby_agencies_screen.dart
// FIX: Lưu lat/lng vào variable ngay trong initState thay vì dùng getter
// FIX: Không gọi context.read trong getter property
import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/models/sos_model.dart';
import 'package:appcaucuu/service/location_service.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class NearbyAgenciesScreen extends StatefulWidget {
  final String agencyType;
  const NearbyAgenciesScreen({super.key, required this.agencyType});
  @override
  State<NearbyAgenciesScreen> createState() => _NearbyAgenciesScreenState();
}

class _NearbyAgenciesScreenState extends State<NearbyAgenciesScreen> {
  GoogleMapController? _mapController;
  List<Agency> _agencies = [];
  List<Agency> _filtered = [];
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  int? _selectedIdx;

  // FIX: Lưu lat/lng vào state variable - không dùng getter gọi context
  double _userLat = 10.7769;
  double _userLng = 106.7009;

  String get _title {
    switch (widget.agencyType) {
      case 'police':   return 'Cơ quan Công an';
      case 'fire':     return 'Phòng cháy chữa cháy';
      case 'hospital': return 'Cơ sở Y tế';
      default:         return 'Cơ quan gần đây';
    }
  }

  Color get _color {
    switch (widget.agencyType) {
      case 'police':   return AppColors.policeBlue;
      case 'fire':     return AppColors.fireOrange;
      case 'hospital': return AppColors.medicalGreen;
      default:         return AppColors.primary;
    }
  }

  IconData get _icon {
    switch (widget.agencyType) {
      case 'police':   return Icons.local_police;
      case 'fire':     return Icons.local_fire_department;
      case 'hospital': return Icons.local_hospital;
      default:         return Icons.business;
    }
  }

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(_filter);
    // FIX: Lấy position trong initState sau frame đầu
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAndLoad();
    });
  }

  Future<void> _initAndLoad() async {
    if (!mounted) return;

    // FIX: Đọc context an toàn trong addPostFrameCallback
    final provider = context.read<AppProvider>();
    _userLat = provider.currentPosition?.latitude ?? 10.7769;
    _userLng = provider.currentPosition?.longitude ?? 106.7009;

    // Nếu chưa có vị trí, thử lấy real GPS
    if (provider.currentPosition == null) {
      final pos = await LocationService.instance.getCurrentPosition();
      if (pos != null && mounted) {
        _userLat = pos.latitude;
        _userLng = pos.longitude;
      }
    }

    _loadAgencies();
  }

  @override
  void dispose() {
    _mapController?.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _loadAgencies() {
    if (!mounted) return;
    final agencies =
    LocationService.getNearbyAgencies(_userLat, _userLng, widget.agencyType);
    setState(() {
      _agencies = agencies;
      _filtered = agencies;
      _loading = false;
    });
  }

  void _filter() {
    if (!mounted) return;
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = q.isEmpty
          ? _agencies
          : _agencies
          .where((a) =>
      a.name.toLowerCase().contains(q) ||
          a.address.toLowerCase().contains(q))
          .toList();
    });
  }

  Set<Marker> get _markers {
    final markers = <Marker>{};

    markers.add(Marker(
      markerId: const MarkerId('user'),
      position: LatLng(_userLat, _userLng),
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      infoWindow: const InfoWindow(title: 'Vị trí của bạn'),
    ));

    for (int i = 0; i < _filtered.length; i++) {
      final a = _filtered[i];
      markers.add(Marker(
        markerId: MarkerId('agency_$i'),
        position: LatLng(a.latitude, a.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          widget.agencyType == 'police'
              ? BitmapDescriptor.hueBlue
              : widget.agencyType == 'fire'
              ? BitmapDescriptor.hueOrange
              : BitmapDescriptor.hueGreen,
        ),
        infoWindow: InfoWindow(title: a.name, snippet: '📞 ${a.phone}'),
        onTap: () => setState(() => _selectedIdx = i),
      ));
    }
    return markers;
  }

  Future<void> _callPhone(String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _openDirections(Agency agency) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
          '&origin=$_userLat,$_userLng'
          '&destination=${agency.latitude},${agency.longitude}'
          '&travelmode=driving',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _focusOn(Agency agency) {
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(
          LatLng(agency.latitude, agency.longitude), 15),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_title),
        backgroundColor: _color,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _loading = true);
              _loadAgencies();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // MAP
          SizedBox(
            height: 240,
            child: _loading
                ? Center(
                child: CircularProgressIndicator(color: _color))
                : GoogleMap(
              initialCameraPosition: CameraPosition(
                  target: LatLng(_userLat, _userLng), zoom: 13),
              onMapCreated: (ctrl) => _mapController = ctrl,
              markers: _markers,
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
              mapToolbarEnabled: false,
              zoomControlsEnabled: false,
            ),
          ),

          // SEARCH BAR
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.06), blurRadius: 8)
                ],
              ),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Nhập tên hoặc địa chỉ để tìm kiếm...',
                  hintStyle:
                  TextStyle(color: Colors.grey.shade400, fontSize: 14),
                  prefixIcon: Icon(Icons.search,
                      color: Colors.grey.shade400, size: 22),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () {
                      _searchCtrl.clear();
                      _filter();
                    },
                  )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding:
                  const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),

          // Count
          Padding(
            padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Icon(_icon, size: 14, color: _color),
                const SizedBox(width: 6),
                Text(
                  'Tìm thấy ${_filtered.length} cơ quan gần bạn',
                  style:
                  TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),

          // LIST
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: _color))
                : _filtered.isEmpty
                ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_icon,
                      size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  const Text('Không tìm thấy kết quả',
                      style: TextStyle(
                          color: AppColors.textSecondary)),
                ],
              ),
            )
                : ListView.separated(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 4),
              itemCount: _filtered.length,
              separatorBuilder: (_, __) =>
              const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final agency = _filtered[i];
                final dist =
                LocationService.calculateDistanceStatic(
                  _userLat,
                  _userLng,
                  agency.latitude,
                  agency.longitude,
                );
                final isSelected = _selectedIdx == i;

                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedIdx = i);
                    _focusOn(agency);
                  },
                  child: AnimatedContainer(
                    duration:
                    const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: isSelected
                          ? Border.all(
                          color: _color, width: 2)
                          : null,
                      boxShadow: [
                        BoxShadow(
                          color: isSelected
                              ? _color.withOpacity(0.15)
                              : Colors.black.withOpacity(0.05),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Row(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        // Icon
                        Container(
                          width: 46, height: 46,
                          decoration: BoxDecoration(
                            color: _color.withOpacity(0.1),
                            borderRadius:
                            BorderRadius.circular(12),
                          ),
                          child: Icon(_icon,
                              color: _color, size: 24),
                        ),
                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(agency.name,
                                      style: const TextStyle(
                                          fontWeight:
                                          FontWeight.bold,
                                          fontSize: 14)),
                                ),
                                if (i == 0)
                                  Container(
                                    padding: const EdgeInsets
                                        .symmetric(
                                        horizontal: 8,
                                        vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _color,
                                      borderRadius:
                                      BorderRadius.circular(
                                          8),
                                    ),
                                    child: const Text(
                                        'Gần nhất',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight:
                                            FontWeight
                                                .bold)),
                                  ),
                              ]),
                              const SizedBox(height: 4),
                              Text(agency.address,
                                  style: const TextStyle(
                                      color:
                                      AppColors.textSecondary,
                                      fontSize: 12),
                                  maxLines: 2,
                                  overflow:
                                  TextOverflow.ellipsis),
                              const SizedBox(height: 8),
                              Row(children: [
                                GestureDetector(
                                  onTap: () =>
                                      _callPhone(agency.phone),
                                  child: Row(
                                    mainAxisSize:
                                    MainAxisSize.min,
                                    children: [
                                      Icon(Icons.phone,
                                          color: _color,
                                          size: 14),
                                      const SizedBox(width: 4),
                                      Text(agency.phone,
                                          style: TextStyle(
                                              color: _color,
                                              fontWeight:
                                              FontWeight.w600,
                                              fontSize: 14)),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                Icon(
                                    Icons.location_on_outlined,
                                    size: 12,
                                    color: Colors.grey.shade500),
                                const SizedBox(width: 2),
                                Text(
                                  LocationService
                                      .formatDistanceStatic(
                                      dist),
                                  style: TextStyle(
                                      fontSize: 11,
                                      color:
                                      Colors.grey.shade500),
                                ),
                              ]),
                            ],
                          ),
                        ),

                        // Direction
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () =>
                              _openDirections(agency),
                          child: Container(
                            width: 40, height: 40,
                            decoration: BoxDecoration(
                              color: _color.withOpacity(0.1),
                              borderRadius:
                              BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.near_me,
                                color: _color, size: 20),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _agencies.isNotEmpty
            ? _callPhone(_agencies.first.phone)
            : null,
        backgroundColor: _color,
        child: const Icon(Icons.phone, color: Colors.white),
      ),
    );
  }
}