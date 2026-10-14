import '../../models/models.dart';

/// Geographic hierarchy for PACKET CARE.
/// Scope is strictly Barangay Puyat, Municipality of Carmen, Surigao del Sur.
class LocationData {
  static const String province = 'Surigao del Sur';
  static const String defaultMunicipalityId = 'mun-carmen';
  static const String defaultBarangayId = 'brgy-mun-carmen-puyat';

  static const defaultMunicipality = Municipality(
    id: defaultMunicipalityId,
    name: 'Carmen',
    province: province,
    isPrimary: true,
    targetCoverage: 95,
    currentCoverage: 91.4,
  );

  /// Only Carmen is in scope.
  static final municipalities = [defaultMunicipality];

  /// Only Barangay Puyat is in scope.
  static final barangays = <Barangay>[
    Barangay(
      id: defaultBarangayId,
      name: 'Barangay Puyat',
      municipality: 'Carmen',
      municipalityId: defaultMunicipalityId,
      childCount: 54,
      coveragePercent: 94.5,
    ),
  ];

  static Barangay get defaultBarangay => barangays.first;

  static final List<Purok> _puroks = _initPuroks();

  static List<Purok> _initPuroks() {
    final list = <Purok>[];
    for (var p = 1; p <= 7; p++) {
      list.add(
        Purok(
          id: 'purok-$defaultBarangayId-$p',
          barangayId: defaultBarangayId,
          name: 'Purok $p',
        ),
      );
    }
    return list;
  }

  static List<Purok> get puroks => _puroks;

  static List<Purok> puroksForBarangay(String barangayId) =>
      _puroks.where((p) => p.barangayId == barangayId).toList();

  static Municipality? municipalityById(String id) {
    try {
      return municipalities.firstWhere((m) => m.id == id);
    } catch (_) {
      return null;
    }
  }

  static Barangay? barangayById(String id) {
    try {
      return barangays.firstWhere((b) => b.id == id);
    } catch (_) {
      return null;
    }
  }

  static Purok? purokById(String id) {
    try {
      return puroks.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  static List<Barangay> barangaysForMunicipality(String municipalityId) =>
      barangays.where((b) => b.municipalityId == municipalityId).toList();

  static List<MunicipalCoverage> get municipalCoverageList {
    return municipalities.map((mun) {
      final brgys = barangaysForMunicipality(mun.id);
      final avgCoverage = brgys.isEmpty
          ? mun.currentCoverage
          : brgys
                  .map((b) => b.coveragePercent ?? 0)
                  .reduce((a, b) => a + b) /
              brgys.length;
      final totalChildren = brgys.fold<int>(
        0,
        (sum, b) => sum + (b.childCount ?? 0),
      );
      return MunicipalCoverage(
        municipality: mun,
        totalChildren: totalChildren,
        totalBarangays: brgys.length,
        coveragePercent: avgCoverage,
        due: (totalChildren * 0.08).round(),
        overdue: (totalChildren * 0.04).round(),
        barangays: brgys,
      );
    }).toList();
  }

  static List<RoadmapMilestone> roadmapForMunicipality(String municipalityId) {
    final mun = municipalityById(municipalityId);
    if (mun == null) return [];
    final current = mun.currentCoverage;
    final target = mun.targetCoverage.toDouble();
    return [
      RoadmapMilestone(
        period: 'Q1 2026',
        targetPercent: target * 0.6,
        currentPercent: current * 0.85,
        status: 'on_track',
      ),
      RoadmapMilestone(
        period: 'Q2 2026',
        targetPercent: target * 0.75,
        currentPercent: current * 0.92,
        status: 'on_track',
      ),
      RoadmapMilestone(
        period: 'Q3 2026',
        targetPercent: target * 0.9,
        currentPercent: current,
        status: current >= target * 0.85 ? 'on_track' : 'at_risk',
      ),
      RoadmapMilestone(
        period: 'Q4 2026',
        targetPercent: target,
        currentPercent: current,
        status: current >= target * 0.95 ? 'on_track' : 'behind',
      ),
    ];
  }
}
