import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:native_reverse_geocoder/native_reverse_geocoder.dart';

void main() {
  runApp(const MaterialApp(home: ReverseGeocodeBenchmarkApp()));
}

class SamplePoint {
  final String expected;
  final double lat;
  final double lng;
  const SamplePoint(this.expected, this.lat, this.lng);
}

const List<SamplePoint> _samplePoints = [
  SamplePoint('PT 1', 21.9974, 79.0011),
  SamplePoint('Collectorate Main Road, Narmadapuram, MP 461001', 22.7542637, 77.7354857),
  SamplePoint('Collectorate Main Road, Narmadapuram, MP 461001', 22.7541866, 77.735504),
  SamplePoint('Indra Marg, Civil Lines, Jabalpur, MP 482001', 23.1613762, 79.9549366),
  SamplePoint('Indra Marg, Royal Delite, Jabalpur, MP 482001', 23.1615144, 79.9549072),
  SamplePoint('Kulti College Road, Kulti, WB 713333', 23.7211907, 86.8542167),
  SamplePoint('Patna', 24.1234, 84.1234),
  SamplePoint('NH 333A, Katoria, Banka, Bihar 813106', 24.7434768, 86.7253804),
  SamplePoint('NH 333A, Katoria, Banka, Bihar 813106', 24.7444558, 86.7254793),
  SamplePoint('NH 333A, Katoria, Banka, Bihar 813106', 24.7436404, 86.7263601),
  SamplePoint('Katari Hill Road, Ashok Nagar, Gaya, Bihar 823001', 24.7937243, 84.9816857),
  SamplePoint('Station Road, Bata More, Gaya, Bihar 823001', 24.8007303, 85.0003285),
  SamplePoint('SH 8, Shiv Nagar, Nawada, Bihar 805110', 24.8918523, 85.5536535),
  SamplePoint('Budhaul, Nawada, Bihar 805110', 24.8928246, 85.5316617),
  SamplePoint('Baba Baidyanath Shrine Rd, Sangrampur, Munger 813221', 24.9901759, 86.6330302),
  SamplePoint('Maldih, Shambhuganj, Banka, Bihar 813207', 25.005042, 86.7209302),
  SamplePoint('Murlachak, Warisaliganj, Bihar 805130', 25.0064547, 85.6391102),
  SamplePoint('Dariyapur Road, Thana Chowk, Warisaliganj 805130', 25.0073381, 85.6377801),
  SamplePoint('Gaya Mokama Road, Nimal, Rajgir, Bihar 803116', 25.0163248, 85.4203242),
  SamplePoint('Gaya Mokama Road, Jagdev Nagar, Rajgir 803116', 25.0310404, 85.4164831),
  SamplePoint('Gaya Mokama Road, Dangi Tola, Rajgir 803116', 25.0312484, 85.4177273),
  SamplePoint('Goraur, Rajgir, Nalanda, Bihar 803116', 25.033382, 85.3322947),
  SamplePoint('Pai Bigha, Makhdumpur, Bihar 804422', 25.0739769, 84.9709757),
  SamplePoint('NH 22, Pai Bigha, Makhdumpur, Bihar 804422', 25.0738767, 84.97153),
  SamplePoint('NH 333A, Chewara, Sheikhpura, Bihar 811304', 25.073898, 85.9317996),
  SamplePoint('Misraulia, Rajpur, Rohtas, Bihar 802219', 25.0794741, 84.2097977),
  SamplePoint('Station Road, Silao Chowk, Silao, Bihar 803117', 25.0803573, 85.4313326),
  SamplePoint('Sheikhpura Kusmaha Rd, Makdumpur 811105', 25.1318943, 85.8478237),
  SamplePoint('Station Road, Makdumpur, Sheikhpura 811105', 25.1323624, 85.8513426),
  SamplePoint('SH 17, Kargahar, Rohtas, Bihar 821107', 25.1334528, 83.9264466),
  SamplePoint('Mahatma Gandhi Road, Lakhisarai, Bihar 811311', 25.1555832, 86.1018743),
  SamplePoint('Mamhalipur, Ghoshi, Jehanabad, Bihar 804420', 25.1682783, 85.0982375),
  SamplePoint('STPI / Patliputra Industrial Area, Patna 800013', 25.629039, 85.102522),
  SamplePoint('Hajipur', 25.6892, 85.2090),
  SamplePoint('Godrej Office Patna', 25.6127, 85.1589),
  SamplePoint('Delhi Connaught Place', 28.6315, 77.2167),
  SamplePoint('Mumbai Bandra Kurla Complex', 19.0653, 72.8682),
  SamplePoint('Bengaluru MG Road', 12.9756, 77.6066),
  SamplePoint('Hyderabad HITEC City', 17.4435, 78.3772),
  SamplePoint('Chennai T Nagar', 13.0418, 80.2341),
  SamplePoint('Kolkata Salt Lake Sector V', 22.5726, 88.4310),
  SamplePoint('Pune Hinjewadi Phase 1', 18.5913, 73.7389),
  SamplePoint('Ahmedabad SG Highway', 23.0395, 72.5117),
  SamplePoint('Jaipur MI Road', 26.9154, 75.8020),
  SamplePoint('Lucknow Hazratganj', 26.8500, 80.9499),
  SamplePoint('Ranchi Main Road', 23.3636, 85.3257),
  SamplePoint('Bhopal MP Nagar', 23.2332, 77.4343),
  SamplePoint('Varanasi Lanka', 25.2789, 82.9990),
  SamplePoint('Noida Sector 62', 28.6279, 77.3649),
  SamplePoint('Gurugram Cyber City', 28.4950, 77.0895),
];

List<SamplePoint> _buildRadiusPoints({
  double centerLat = 25.629039,
  double centerLng = 85.102522,
  List<int> radiiMeters = const [5, 10, 15, 25, 50, 75, 100, 150, 200, 300],
}) {
  const directions = <(String, double)>[
    ('North (0°)', 0),
    ('North-East (45°)', 45),
    ('East (90°)', 90),
    ('South-East (135°)', 135),
    ('South (180°)', 180),
    ('South-West (225°)', 225),
    ('West (270°)', 270),
    ('North-West (315°)', 315),
  ];

  final points = <SamplePoint>[
    SamplePoint('Center (0m)', centerLat, centerLng),
  ];

  final cosLat = math.cos(centerLat * math.pi / 180.0);
  for (final radius in radiiMeters) {
    for (final (label, deg) in directions) {
      final rad = deg * math.pi / 180.0;
      final dLat = (radius * math.cos(rad)) / 111320.0;
      final dLng = (radius * math.sin(rad)) / (111320.0 * cosLat);
      points.add(
        SamplePoint(
          '$label @ ${radius}m',
          double.parse((centerLat + dLat).toStringAsFixed(7)),
          double.parse((centerLng + dLng).toStringAsFixed(7)),
        ),
      );
    }
  }
  return points;
}

class ReverseGeocodeBenchmarkApp extends StatefulWidget {
  const ReverseGeocodeBenchmarkApp({super.key});

  @override
  State<ReverseGeocodeBenchmarkApp> createState() =>
      _ReverseGeocodeBenchmarkAppState();
}

class _ReverseGeocodeBenchmarkAppState
    extends State<ReverseGeocodeBenchmarkApp> {
  bool _running = false;
  int _done = 0;
  int _total = 0;
  final List<String> _results = [];

  Future<void> _runPoints(List<SamplePoint> points) async {
    setState(() {
      _running = true;
      _done = 0;
      _total = points.length;
      _results.clear();
    });

    const stepDelay = Duration(milliseconds: 1350);

    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final sw = Stopwatch()..start();
      String actual;
      try {
        var res = await NativeReverseGeocoder.reverseGeocode(
          latitude: pt.lat,
          longitude: pt.lng,
        );
        if (res == null) {
          // Cool down once & retry if OS Geocoder throttled a burst
          await Future.delayed(const Duration(seconds: 15));
          if (!mounted) return;
          res = await NativeReverseGeocoder.reverseGeocode(
            latitude: pt.lat,
            longitude: pt.lng,
          );
        }
        actual = res?.formattedAddress ?? 'NULL';
      } catch (e) {
        actual = 'ERR: $e';
      }
      sw.stop();

      final line =
          '#${i + 1} (${sw.elapsedMilliseconds}ms) [${pt.lat}, ${pt.lng}]\n'
          'Expected: ${pt.expected}\n'
          'Actual:   $actual';
      debugPrint(line);

      if (!mounted) return;
      setState(() {
        _done = i + 1;
        _results.add(line);
      });

      await Future.delayed(stepDelay);
    }

    if (mounted) {
      setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final radiusPoints = _buildRadiusPoints();
    return Scaffold(
      appBar: AppBar(title: const Text('Native Reverse Geocoder Test')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ElevatedButton(
                  onPressed:
                      _running ? null : () => _runPoints(radiusPoints),
                  child: Text(
                    _running
                        ? 'Running $_done / $_total...'
                        : 'Run GPS Drift 5m-300m (${radiusPoints.length} pts)',
                  ),
                ),
                ElevatedButton(
                  onPressed:
                      _running ? null : () => _runPoints(_samplePoints),
                  child: const Text('Run 50 Locations'),
                ),
                Text('Done: $_done / $_total'),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: _results.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, idx) => Padding(
                padding: const EdgeInsets.all(10),
                child: SelectableText(
                  _results[idx],
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
