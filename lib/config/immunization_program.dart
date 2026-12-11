/// Configurable immunization program for children one year and below.
///
/// Transcribed from the DOH "Magpabakuna para sa Healthy Pilipinas" card.
/// The schedule lives here as data, not inside any screen, so the local health
/// center can change visit ages or doses in one place. The vaccine catalog,
/// the parent visit grid and the BHW/Nurse immunization record are all built
/// from this config.
///
/// CLINICAL NOTE: The local health center or the authorized immunization
/// program must check these ages and doses against current official
/// Philippine guidelines before deployment.
library;

import '../models/models.dart';

/// One column on the parent schedule card (At Birth, 1st Visit, ...).
class ImmunizationVisit {
  final String key;
  final String label;
  final String ageLabel;
  final int ageInDays;

  const ImmunizationVisit({
    required this.key,
    required this.label,
    required this.ageLabel,
    required this.ageInDays,
  });
}

/// One row on the card ("Bakuna"), with the visit at which each dose is given.
class ProgramVaccine {
  /// Matches [Vaccine.vaccineName] in the vaccine catalog.
  final String code;

  /// Name printed on the card, e.g. "Pentavalent Vaccine (DPT-Hep B-HIB)".
  final String cardName;

  /// "Sakit na maiiwasan" — disease(s) prevented.
  final String diseasesPrevented;

  /// Visit keys in dose order: dose 1 is given at visitKeys[0], and so on.
  final List<String> visitKeys;

  /// Catalog ids (dose order) — kept stable so stored records stay linked.
  final List<String> vaccineIds;

  const ProgramVaccine({
    required this.code,
    required this.cardName,
    required this.diseasesPrevented,
    required this.visitKeys,
    required this.vaccineIds,
  });

  int get requiredDoses => visitKeys.length;
}

/// Where a single vaccine dose sits on the card.
class ProgramDoseSlot {
  final ProgramVaccine vaccine;
  final ImmunizationVisit visit;
  final int doseNumber;

  const ProgramDoseSlot({
    required this.vaccine,
    required this.visit,
    required this.doseNumber,
  });
}

class ImmunizationProgram {
  final List<ImmunizationVisit> visits;
  final List<ProgramVaccine> vaccines;

  const ImmunizationProgram({required this.visits, required this.vaccines});

  /// Program currently configured for Barangay Puyat (DOH EPI card).
  static const ImmunizationProgram current = ImmunizationProgram(
    visits: [
      ImmunizationVisit(
        key: 'birth',
        label: 'At Birth',
        ageLabel: 'At birth',
        ageInDays: 0,
      ),
      ImmunizationVisit(
        key: 'visit1',
        label: '1st Visit',
        ageLabel: '1½ months',
        ageInDays: 42,
      ),
      ImmunizationVisit(
        key: 'visit2',
        label: '2nd Visit',
        ageLabel: '2½ months',
        ageInDays: 70,
      ),
      ImmunizationVisit(
        key: 'visit3',
        label: '3rd Visit',
        ageLabel: '3½ months',
        ageInDays: 98,
      ),
      ImmunizationVisit(
        key: 'visit4',
        label: '4th Visit',
        ageLabel: '9 months',
        ageInDays: 270,
      ),
      ImmunizationVisit(
        key: 'visit5',
        label: '5th Visit',
        ageLabel: '1 year',
        ageInDays: 365,
      ),
    ],
    vaccines: [
      ProgramVaccine(
        code: 'BCG',
        cardName: 'BCG Vaccine',
        diseasesPrevented: 'Tuberculosis (TB)',
        visitKeys: ['birth'],
        vaccineIds: ['v1'],
      ),
      ProgramVaccine(
        code: 'Hepatitis B',
        cardName: 'Hepatitis B Vaccine',
        diseasesPrevented: 'Hepatitis B',
        visitKeys: ['birth'],
        vaccineIds: ['v2'],
      ),
      ProgramVaccine(
        code: 'Pentavalent',
        cardName: 'Pentavalent Vaccine (DPT-Hep B-HIB)',
        diseasesPrevented:
            'Diphtheria, tetanus, pertussis, pneumonia, meningitis, hepatitis',
        visitKeys: ['visit1', 'visit2', 'visit3'],
        vaccineIds: ['v3', 'v4', 'v5'],
      ),
      ProgramVaccine(
        code: 'OPV',
        cardName: 'Oral Polio Vaccine (OPV)',
        diseasesPrevented: 'Polio',
        visitKeys: ['visit1', 'visit2', 'visit3'],
        vaccineIds: ['v6', 'v7', 'v8'],
      ),
      ProgramVaccine(
        code: 'IPV',
        cardName: 'Inactivated Polio Vaccine (IPV)',
        diseasesPrevented: 'Polio',
        visitKeys: ['visit3', 'visit4'],
        vaccineIds: ['v9', 'v14'],
      ),
      ProgramVaccine(
        code: 'PCV',
        cardName: 'Pneumococcal Conjugate Vaccine (PCV)',
        diseasesPrevented: 'Pneumonia, meningitis',
        visitKeys: ['visit1', 'visit2', 'visit3'],
        vaccineIds: ['v10', 'v11', 'v12'],
      ),
      ProgramVaccine(
        code: 'MMR',
        cardName: 'Measles, Mumps, Rubella Vaccine (MMR)',
        diseasesPrevented: 'Measles, mumps, rubella (German measles)',
        visitKeys: ['visit4', 'visit5'],
        vaccineIds: ['v13', 'v15'],
      ),
    ],
  );

  ImmunizationVisit visitByKey(String key) =>
      visits.firstWhere((v) => v.key == key);

  ProgramVaccine? vaccineByCode(String code) {
    final normalized = code.trim().toLowerCase();
    for (final v in vaccines) {
      if (v.code.toLowerCase() == normalized) return v;
    }
    return null;
  }

  /// Flattens the program into the per-dose vaccine catalog used for
  /// generating each child's schedule.
  List<Vaccine> buildCatalog() {
    final catalog = <Vaccine>[];
    for (final pv in vaccines) {
      for (var i = 0; i < pv.requiredDoses; i++) {
        final visit = visitByKey(pv.visitKeys[i]);
        catalog.add(
          Vaccine(
            id: pv.vaccineIds[i],
            vaccineName: pv.code,
            description: pv.diseasesPrevented,
            recommendedAge: visit.ageLabel,
            doseNumber: i + 1,
            ageInDays: visit.ageInDays,
          ),
        );
      }
    }
    return catalog;
  }

  /// Places a catalog vaccine dose on the card. Returns null for vaccines
  /// outside this program, such as ones added by the health center later.
  ProgramDoseSlot? slotFor(Vaccine vaccine) {
    final pv = vaccineByCode(vaccine.vaccineName);
    if (pv == null) return null;
    final index = vaccine.doseNumber - 1;
    if (index < 0 || index >= pv.requiredDoses) return null;
    return ProgramDoseSlot(
      vaccine: pv,
      visit: visitByKey(pv.visitKeys[index]),
      doseNumber: vaccine.doseNumber,
    );
  }

  /// Short "Doses" column text, e.g. "1½, 2½, 3½ months" or "9 months & 1 year".
  String doseScheduleLabel(ProgramVaccine pv) {
    final labels = pv.visitKeys.map((k) => visitByKey(k).ageLabel).toList();
    if (labels.length == 1) return labels.first;
    final head = labels.sublist(0, labels.length - 1).join(', ');
    return '$head & ${labels.last}';
  }
}
