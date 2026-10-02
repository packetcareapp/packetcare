import '../../models/models.dart';

/// Geographic hierarchy for PAKET CARE — Municipality of Carmen (primary focus: Barangay Puyat) and regional coverage.
class LocationData {
  static const String province = 'Cebu';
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

  static final municipalities = [
    defaultMunicipality,
    const Municipality(
      id: 'mun-carcar',
      name: 'Carcar City',
      province: province,
      targetCoverage: 85,
      currentCoverage: 79.2,
    ),
    const Municipality(
      id: 'mun-sibonga',
      name: 'Sibonga',
      province: province,
      targetCoverage: 80,
      currentCoverage: 74.5,
    ),
    const Municipality(
      id: 'mun-barili',
      name: 'Barili',
      province: province,
      targetCoverage: 80,
      currentCoverage: 71.8,
    ),
    const Municipality(
      id: 'mun-aloguinsan',
      name: 'Aloguinsan',
      province: province,
      targetCoverage: 78,
      currentCoverage: 68.3,
    ),
    const Municipality(
      id: 'mun-dumanjug',
      name: 'Dumanjug',
      province: province,
      targetCoverage: 78,
      currentCoverage: 76.1,
    ),
  ];

  /// Municipality of Carmen barangays. Barangay Puyat is the focal barangay.
  static const _carmenBarangays = [
    'Barangay Puyat',
    'Baring',
    'Cantipay',
    'Cantuod',
    'Cantumog',
    'Caurasan',
    'Cogon',
    'Dawis',
    'Hagnaya',
    'Ipil',
    'Lanipga',
    'Liburon',
    'Lower Natimao-an',
    'Luyang',
    'Poblacion',
    'Puente',
    'San Jose',
    'Triumfo',
    'Upper Natimao-an',
  ];

  /// Carcar City barangays (15 official barangays).
  static const _carcarBarangays = [
    'Bolinawan',
    'Buenavista',
    'Calidngan',
    'Can-asujan',
    'Guadalupe',
    'Liburon',
    'Nangka',
    'Perrelos',
    'Poblacion I',
    'Poblacion II',
    'Poblacion III',
    'Tuyom',
    'Valencia',
    'Valladolid',
    'Can-amakan',
  ];

  static const _sibongaBarangays = [
    'Abugon',
    'Bae',
    'Bagacay',
    'Bahay',
    'Banlot',
    'Basak',
    'Bato',
    'Cagay',
    'Can-aga',
    'Candaguit',
    'Gawaygaway',
    'Lengigon',
    'Libo',
    'Lindogon',
    'Magcagong',
    'Manatad',
    'Papan',
    'Poblacion',
    'Sab-a',
    'San Isidro',
    'San Juan',
    'Simala',
    'Tubod',
  ];

  static const _bariliBarangays = [
    'Azgui',
    'Bagakay',
    'Balanan',
    'Bolocboloc',
    'Budbud',
    'Bugtong Kawayan',
    'Cabcaban',
    'Cagay',
    'Campangga',
    'Dalingding',
    'Giloctog',
    'Giwanon',
    'Guibuangan',
    'Gunting',
    'Hilasgasan',
    'Japitan',
    'Kangdiong',
    'Luhod',
    'Lupo',
    'Luyo',
    'Maghanoy',
    'Maigang',
    'Malolos',
    'Mantayupan',
    'Mayana',
    'Minolos',
    'Nabunturan',
    'Nasipit',
    'Pancil',
    'Pangpang',
    'Paril',
    'Patupat',
    'Poblacion',
    'San Rafael',
    'Santa Ana',
    'Sayaw',
    'Songon',
    'Sudan',
    'Tacup',
    'Tubod',
    'Usmad',
  ];

  static const _aloguinsanBarangays = [
    'Bonbon',
    'Esperanza',
    'Kandingan',
    'Kantabogon',
    'Kawasan',
    'Olango',
    'Poblacion',
    'Punay',
    'Rosario',
    'Saksak',
    'Tampa-an',
    'Tangub',
    'Upao',
  ];

  static const _dumanjugBarangays = [
    'Balaygtiki',
    'Bitoon',
    'Bulak',
    'Bullogan',
    'Calaboon',
    'Camboang',
    'Candabong',
    'Cansayong',
    'Casay',
    'Catolohan',
    'Danglag',
    'Ilaya',
    'Kabalaasnan',
    'Kabatbatan',
    'Kambanog',
    'Kang-actol',
    'Kanghalo',
    'Kanghumaod',
    'Kantangkas',
    'Kanyuko',
    'Kolabtingon',
    'Lamak',
    'Lawaan',
    'Liong',
    'Looc',
    'Malones',
    'Manlapay',
    'Masa',
    'Matalao',
    'Paculob',
    'Panlaan',
    'Pawa',
    'Poblacion Central',
    'Poblacion Looc',
    'Poblacion Sima',
    'Tangil',
    'Tapon',
    'Tubod-Bitoon',
    'Tubod-Dugoan',
  ];

  static final List<Barangay> _customBarangays = [];

  static List<Barangay> get barangays {
    final list = <Barangay>[];
    _addBarangays(
      list,
      defaultMunicipalityId,
      'Carmen',
      _carmenBarangays,
      baseChildCount: 42,
    );
    _addBarangays(
      list,
      'mun-carcar',
      'Carcar City',
      _carcarBarangays,
      baseChildCount: 28,
    );
    _addBarangays(
      list,
      'mun-sibonga',
      'Sibonga',
      _sibongaBarangays,
      baseChildCount: 18,
    );
    _addBarangays(
      list,
      'mun-barili',
      'Barili',
      _bariliBarangays.take(12).toList(),
      baseChildCount: 15,
    );
    _addBarangays(
      list,
      'mun-aloguinsan',
      'Aloguinsan',
      _aloguinsanBarangays,
      baseChildCount: 12,
    );
    _addBarangays(
      list,
      'mun-dumanjug',
      'Dumanjug',
      _dumanjugBarangays.take(10).toList(),
      baseChildCount: 14,
    );
    list.addAll(_customBarangays);
    return list;
  }

  static Barangay get defaultBarangay => barangays.firstWhere(
        (b) => b.id == defaultBarangayId,
        orElse: () => barangays.first,
      );

  static void addCustomBarangay(Barangay b) {
    _customBarangays.add(b);
  }

  static void _addBarangays(
    List<Barangay> list,
    String municipalityId,
    String municipalityName,
    List<String> names, {
    required int baseChildCount,
  }) {
    for (var i = 0; i < names.length; i++) {
      final isPuyat = municipalityId == defaultMunicipalityId &&
          (names[i] == 'Barangay Puyat' || names[i] == 'Puyat');
      final id = isPuyat ? defaultBarangayId : 'brgy-$municipalityId-$i';
      list.add(
        Barangay(
          id: id,
          name: names[i],
          municipality: municipalityName,
          municipalityId: municipalityId,
          childCount: isPuyat ? 54 : baseChildCount + (i % 5) * 3,
          coveragePercent: isPuyat ? 94.5 : 65 + (i % 8) * 3.5,
        ),
      );
    }
  }

  static final List<Purok> _puroks = _initPuroks();

  static List<Purok> _initPuroks() {
    final list = <Purok>[];
    for (final brgy in barangays) {
      final isPuyat = brgy.id == defaultBarangayId ||
          brgy.name.toLowerCase().contains('puyat');
      final purokCount = isPuyat ? 7 : 4;
      for (var p = 1; p <= purokCount; p++) {
        list.add(
          Purok(
            id: 'purok-${brgy.id}-$p',
            barangayId: brgy.id,
            name: 'Purok $p',
          ),
        );
      }
    }
    return list;
  }

  static List<Purok> get puroks => _puroks;

  static List<Purok> puroksForBarangay(String barangayId) =>
      _puroks.where((p) => p.barangayId == barangayId).toList();

  static Purok addCustomPurok({
    required String barangayId,
    required String name,
  }) {
    final trimmed = name.trim();
    final existing = _puroks.where(
      (p) =>
          p.barangayId == barangayId &&
          p.name.toLowerCase() == trimmed.toLowerCase(),
    ).firstOrNull;
    if (existing != null) return existing;

    final id = 'purok-$barangayId-${DateTime.now().millisecondsSinceEpoch}';
    final newPurok = Purok(
      id: id,
      barangayId: barangayId,
      name: trimmed,
    );
    _puroks.add(newPurok);
    return newPurok;
  }

  static bool deductPurok(String purokId) {
    final index = _puroks.indexWhere((p) => p.id == purokId);
    if (index != -1) {
      _puroks.removeAt(index);
      return true;
    }
    return false;
  }

  static bool deductPurokByName({
    required String barangayId,
    required String name,
  }) {
    final trimmed = name.trim().toLowerCase();
    final index = _puroks.indexWhere(
      (p) =>
          p.barangayId == barangayId && p.name.toLowerCase() == trimmed,
    );
    if (index != -1) {
      _puroks.removeAt(index);
      return true;
    }
    return false;
  }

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
          : brgys.map((b) => b.coveragePercent ?? 0).reduce((a, b) => a + b) /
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
