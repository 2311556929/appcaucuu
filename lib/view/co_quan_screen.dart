import 'package:appcaucuu/models/models.dart';
import 'package:appcaucuu/service/location_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:appcaucuu/theme/constant.dart';

class CoQuanScreen extends StatefulWidget {
  final String agencyType;

  const CoQuanScreen({super.key, required this.agencyType});

  @override
  State<CoQuanScreen> createState() => _CoQuanScreenState();
}

class _CoQuanScreenState extends State<CoQuanScreen> {
  List<AgencyModel> _agencies = [];
  bool _isLoading = true;
  double? _userLat;
  double? _userLng;

  String get _title {
    switch (widget.agencyType) {
      case 'police':
        return 'Cơ Quan Công An';
      case 'fire':
        return 'Phòng Cháy Chữa Cháy';
      case 'medical':
        return 'Cơ Sở Y Tế';
      default:
        return 'Cơ Quan';
    }
  }

  Color get _color {
    switch (widget.agencyType) {
      case 'police':
        return AppColors.policeBlue;
      case 'fire':
        return AppColors.fireOrange;
      case 'medical':
        return AppColors.medicalGreen;
      default:
        return AppColors.primary;
    }
  }

  IconData get _icon {
    switch (widget.agencyType) {
      case 'police':
        return Icons.local_police;
      case 'fire':
        return Icons.local_fire_department;
      case 'medical':
        return Icons.local_hospital;
      default:
        return Icons.emergency;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadAgencies();
  }

  Future<void> _loadAgencies() async {
    setState(() => _isLoading = true);

    try {
      // Get current position
      final position = await LocationService.instance.getCurrentPosition();

      double lat = position?.latitude ?? 10.7769;
      double lng = position?.longitude ?? 106.7009;

      _userLat = lat;
      _userLng = lng;

      // Get agencies
      final agencies = LocationService.instance.getMockAgencies(
        widget.agencyType,
        lat,
        lng,
      );

      setState(() {
        _agencies = agencies;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _makeCall(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Không thể gọi $phone')));
      }
    }
  }

  Future<void> _openGps(double lat, double lng, String name) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_title),
        backgroundColor: _color,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAgencies),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Map placeholder / GPS header
                Container(
                  width: double.infinity,
                  height: 200,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [_color.withOpacity(0.8), _color],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Map-like background
                      CustomPaint(
                        size: const Size(double.infinity, 200),
                        painter: _MapGridPainter(color: Colors.white24),
                      ),
                      // Agencies as pins
                      ..._agencies.asMap().entries.map((entry) {
                        final i = entry.key;
                        final agency = entry.value;
                        return Positioned(
                          left: 40.0 + (i % 3) * 110.0,
                          top: 40.0 + (i ~/ 3) * 60.0,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(_icon, color: _color, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      agency.name.split(' ').take(2).join(' '),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: _color,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.location_on,
                                color: Colors.white,
                                size: 20,
                              ),
                            ],
                          ),
                        );
                      }),
                      // User location
                      Positioned(
                        left: MediaQuery.of(context).size.width / 2 - 15,
                        top: 80,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: _color, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: _color.withOpacity(0.4),
                                blurRadius: 12,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.person_pin,
                            color: Colors.blue,
                            size: 16,
                          ),
                        ),
                      ),
                      // Overlay text
                      Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Tìm thấy ${_agencies.length} cơ quan gần nhất',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Agency list
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _agencies.length,
                    itemBuilder: (context, index) {
                      final agency = _agencies[index];
                      return _AgencyListItem(
                        agency: agency,
                        color: _color,
                        icon: _icon,
                        isNearest: index == 0,
                        onCall: () => _makeCall(agency.phone),
                        onGps: () => _openGps(
                          agency.latitude,
                          agency.longitude,
                          agency.name,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _AgencyListItem extends StatelessWidget {
  final AgencyModel agency;
  final Color color;
  final IconData icon;
  final bool isNearest;
  final VoidCallback onCall;
  final VoidCallback onGps;

  const _AgencyListItem({
    required this.agency,
    required this.color,
    required this.icon,
    required this.isNearest,
    required this.onCall,
    required this.onGps,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: isNearest
            ? Border.all(color: color, width: 2)
            : Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isNearest ? color.withOpacity(0.05) : Colors.transparent,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              agency.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (isNearest)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Gần nhất',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 12,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              agency.address,
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (agency.distance != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '📍 ${LocationService.instance.formatDistance(agency.distance!)} từ bạn',
                            style: TextStyle(
                              color: color,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Action buttons
          Container(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                // Phone number
                Expanded(
                  flex: 5,
                  child: Row(
                    children: [
                      Icon(Icons.phone, color: color, size: 15),
                      const SizedBox(width: 4),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            agency.phone,
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                // GPS button
                Expanded(
                  flex: 6,
                  child: OutlinedButton.icon(
                    onPressed: onGps,
                    icon: const Icon(Icons.navigation, size: 15),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Chỉ đường'),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      side: BorderSide(color: color),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Call button
                Expanded(
                  flex: 4,
                  child: ElevatedButton.icon(
                    onPressed: onCall,
                    icon: const Icon(Icons.phone_in_talk, size: 15),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Gọi'),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                    ),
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

class _MapGridPainter extends CustomPainter {
  final Color color;

  _MapGridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;

    // Draw grid lines
    for (double x = 0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
