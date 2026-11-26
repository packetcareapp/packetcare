import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../config/constants.dart';
import '../data/locations/location_data.dart';
import '../data/mock/mock_data.dart';
import '../models/models.dart';
import '../widgets/common_widgets.dart';

/// Professional, modern PDF report generation service for Barangay Puyat Health Center.
class PdfReportGenerator {
  /// Generate and present interactive PDF preview dialog with Print, Save, and Share options.
  static Future<void> exportPuyatImmunizationReport(
    BuildContext context, {
    CoverageStats? stats,
    List<Child>? children,
    List<DefaulterEntry>? defaulters,
    String? generatedByName,
  }) async {
    final pdfBytes = await buildPuyatReportBytes(
      stats: stats,
      children: children,
      defaulters: defaulters,
      generatedByName: generatedByName,
    );

    if (!context.mounted) return;

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name:
          'Barangay_Puyat_Immunization_Report_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  /// Generate and present interactive PDF preview for an individual Child Immunization Record.
  /// Exactly mirrors the official physical card (Child Immunization Record) used in Barangay Puyat.
  static Future<void> exportChildImmunizationCard(
    BuildContext context, {
    required Child child,
    List<ImmunizationSchedule>? schedules,
    List<Vaccine>? vaccines,
    String? healthWorkerName,
  }) async {
    final pdfBytes = await buildChildCardBytes(
      child: child,
      schedules: schedules,
      vaccines: vaccines,
      healthWorkerName: healthWorkerName,
    );

    if (!context.mounted) return;

    final sanitizedName = child.fullName
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .toLowerCase();
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: 'Child_Immunization_Record_$sanitizedName.pdf',
    );
  }

  /// Build official Child Immunization Record PDF bytes following the physical DOH card.
  static Future<Uint8List> buildChildCardBytes({
    required Child child,
    List<ImmunizationSchedule>? schedules,
    List<Vaccine>? vaccines,
    String? healthWorkerName,
  }) async {
    final doc = pw.Document();
    final effectiveSchedules =
        schedules ?? MockData.childSchedules[child.id] ?? [];
    final effectiveVaccines = vaccines ?? MockData.vaccines;

    final dobFormatted = DateFormat('MMMM d, yyyy').format(child.dateOfBirth);

    final primaryBlue = PdfColor.fromHex('#1E40AF');
    final darkNavy = PdfColor.fromHex('#0F172A');
    final slateGrey = PdfColor.fromHex('#475569');
    final cardBg = PdfColor.fromHex('#F8FAFC');
    final borderColour = PdfColor.fromHex('#CBD5E1');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Republic Header
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'REPUBLIC OF THE PHILIPPINES · DEPARTMENT OF HEALTH',
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 0.5,
                          color: slateGrey,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Municipality of Carmen · Barangay Puyat Health Station',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#EFF6FF'),
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(
                        color: PdfColor.fromHex('#93C5FD'),
                        width: 0.8,
                      ),
                    ),
                    child: pw.Text(
                      'EXPANDED PROGRAM ON IMMUNIZATION (EPI)',
                      style: pw.TextStyle(
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        color: primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),

              // Title: Exactly matching the physical card
              pw.Text(
                'Child Immunization Record',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: darkNavy,
                ),
              ),
              pw.SizedBox(height: 10),

              // 3-Column Physical Card Header Box
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: cardBg,
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: borderColour, width: 1),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Left Column
                    pw.Expanded(
                      flex: 4,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildCardField("Child's name:", child.fullName),
                          pw.SizedBox(height: 6),
                          _buildCardField('Date of birth:', dobFormatted),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            'Place of birth:',
                            child.birthplace?.trim().isNotEmpty == true
                                ? child.birthplace!
                                : 'Barangay Puyat, Carmen',
                          ),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            'Address:',
                            child.address?.trim().isNotEmpty == true
                                ? child.address!
                                : 'Barangay Puyat, Carmen, Surigao del Sur',
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 14),

                    // Middle Column
                    pw.Expanded(
                      flex: 4,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildCardField(
                            "Mother's name:",
                            child.motherName ?? '—',
                          ),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            "Father's name:",
                            child.fatherName ?? '—',
                          ),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            'Birth height:',
                            child.birthHeightCm != null
                                ? '${child.birthHeightCm!.toStringAsFixed(1)} cm'
                                : '—',
                          ),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            'Birth weight:',
                            child.birthWeightKg != null
                                ? '${child.birthWeightKg!.toStringAsFixed(2)} kg'
                                : '—',
                          ),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            'Sex:',
                            child.sex.toLowerCase() == 'male'
                                ? '[x] Male   [ ] Female'
                                : '[ ] Male   [x] Female',
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 14),

                    // Right Column
                    pw.Expanded(
                      flex: 3,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildCardField(
                            'Health Center:',
                            child.healthCenter ??
                                'Barangay Puyat Health Station',
                          ),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            'Barangay:',
                            child.barangayName ?? 'Barangay Puyat',
                          ),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            'Family no.:',
                            child.familyNumber ?? '—',
                          ),
                          pw.SizedBox(height: 6),
                          _buildCardField(
                            'Status:',
                            child.overallStatus.name.toUpperCase(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // Table Title
              pw.Text(
                'DOH MANDATORY IMMUNIZATION SCHEDULE & DOSES ADMINISTERED',
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.5,
                  color: primaryBlue,
                ),
              ),
              pw.SizedBox(height: 6),

              // Vaccine Table Header
              pw.Container(
                decoration: pw.BoxDecoration(
                  color: primaryBlue,
                  borderRadius: const pw.BorderRadius.vertical(
                    top: pw.Radius.circular(6),
                  ),
                ),
                child: pw.Row(
                  children: [
                    _buildTableHeaderCell('VACCINE / DOSE', flex: 3),
                    _buildTableHeaderCell('TARGET AGE', flex: 2),
                    _buildTableHeaderCell('DATE GIVEN', flex: 2),
                    _buildTableHeaderCell('STATUS', flex: 2),
                    _buildTableHeaderCell('ADMINISTERED BY / REMARKS', flex: 3),
                  ],
                ),
              ),

              // Vaccine Table Rows
              ...effectiveSchedules.map((schedule) {
                final vaccine = effectiveVaccines
                    .where((v) => v.id == schedule.vaccineId)
                    .firstOrNull;
                final doseNum = vaccine?.doseNumber ?? 1;
                final vName = vaccine != null
                    ? '${vaccine.vaccineName} (Dose $doseNum)'
                    : (schedule.vaccineName ?? 'Vaccine Dose $doseNum');
                final isCompleted = schedule.status == VaccineStatus.completed;
                final dateStr = isCompleted && schedule.dateGiven != null
                    ? DateFormat('MM/dd/yyyy').format(schedule.dateGiven!)
                    : DateFormat('MM/dd/yyyy').format(schedule.scheduledDate);
                final targetAge = schedule.recommendedAge ??
                    vaccine?.recommendedAge ??
                    '—';

                return pw.Container(
                  decoration: pw.BoxDecoration(
                    color: effectiveSchedules.indexOf(schedule) % 2 == 0
                        ? PdfColors.white
                        : PdfColor.fromHex('#F8FAFC'),
                    border: pw.Border(
                      bottom: pw.BorderSide(color: borderColour, width: 0.5),
                      left: pw.BorderSide(color: borderColour, width: 0.5),
                      right: pw.BorderSide(color: borderColour, width: 0.5),
                    ),
                  ),
                  child: pw.Row(
                    children: [
                      _buildTableCell(vName, flex: 3, isBold: true),
                      _buildTableCell(targetAge, flex: 2),
                      _buildTableCell(
                        dateStr,
                        flex: 2,
                        textColor: isCompleted
                            ? PdfColor.fromHex('#166534')
                            : PdfColor.fromHex('#475569'),
                      ),
                      _buildTableCell(
                        schedule.status.name.toUpperCase(),
                        flex: 2,
                        textColor: isCompleted
                            ? PdfColor.fromHex('#166534')
                            : (schedule.status == VaccineStatus.overdue
                                  ? PdfColor.fromHex('#DC2626')
                                  : PdfColor.fromHex('#D97706')),
                      ),
                      _buildTableCell(
                        schedule.remarks ??
                            (isCompleted
                                ? 'Administered at BHS'
                                : 'Scheduled routine visit'),
                        flex: 3,
                      ),
                    ],
                  ),
                );
              }),

              pw.Spacer(),

              // Signatures
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  _buildSignatureLine(
                    name: healthWorkerName ?? 'Ana Reyes, BHW',
                    role: 'Barangay Health Worker / Recorder',
                  ),
                  _buildSignatureLine(
                    name: 'Liza Mercado, RN',
                    role: 'Public Health Nurse / Supervisor',
                  ),
                  _buildSignatureLine(
                    name: child.guardianName ??
                        child.motherName ??
                        child.fatherName ??
                        'Parent / Guardian',
                    role: 'Parent / Legal Guardian',
                  ),
                ],
              ),
              pw.SizedBox(height: 8),

              // Footer Note
              pw.Center(
                child: pw.Text(
                  'PACKET CARE · Barangay Puyat Health Station, Carmen, Surigao del Sur · DOH EPI Official Standard',
                  style: pw.TextStyle(
                    fontSize: 7,
                    color: PdfColor.fromHex('#94A3B8'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildCardField(String label, String value) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: PdfColor.fromHex('#334155'),
          ),
        ),
        pw.SizedBox(width: 4),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 8,
              color: PdfColor.fromHex('#0F172A'),
            ),
            maxLines: 2,
          ),
        ),
      ],
    );
  }

  /// Build the complete multi-page or single-page executive A4 PDF document.
  static Future<Uint8List> buildPuyatReportBytes({
    CoverageStats? stats,
    List<Child>? children,
    List<DefaulterEntry>? defaulters,
    String? generatedByName,
  }) async {
    final doc = pw.Document();

    final now = DateTime.now();
    final dateFormatted = DateFormat('MMMM d, yyyy').format(now);
    final timeFormatted = DateFormat('h:mm a').format(now);
    final reportCode =
        'PUYAT-EPI-${DateFormat('yyyyMM').format(now)}-${now.millisecondsSinceEpoch.toString().substring(7)}';

    // Aggregate statistics
    final allChildren = children ?? MockData.children;
    final puyatChildren = allChildren
        .where(
          (c) =>
              c.barangayId == LocationData.defaultBarangayId ||
              (c.barangayName != null &&
                  c.barangayName!.toLowerCase().contains('puyat')),
        )
        .toList();

    final effectiveChildren = puyatChildren.isNotEmpty
        ? puyatChildren
        : allChildren;

    final totalCount = stats?.totalChildren ?? effectiveChildren.length;
    final completedCount =
        stats?.completed ??
        effectiveChildren
            .where((c) => c.overallStatus == VaccineStatus.completed)
            .length;
    final dueCount =
        stats?.due ??
        effectiveChildren
            .where((c) => c.overallStatus == VaccineStatus.due)
            .length;
    final overdueCount =
        stats?.overdue ??
        effectiveChildren
            .where((c) => c.overallStatus == VaccineStatus.overdue)
            .length;
    final ficRate = totalCount == 0
        ? 0.0
        : (stats?.coveragePercent ?? ((completedCount / totalCount) * 100));

    // Calculate metrics for each of the 7 official Puyat Puroks
    final purokMetrics = PuyatPuroks.list.map((p) {
      final inPurok = effectiveChildren
          .where((c) => c.purokId == p.id)
          .toList();
      final pTotal = inPurok.length;
      final pCompleted = inPurok
          .where((c) => c.overallStatus == VaccineStatus.completed)
          .length;
      final pDue = inPurok
          .where((c) => c.overallStatus == VaccineStatus.due)
          .length;
      final pOverdue = inPurok
          .where((c) => c.overallStatus == VaccineStatus.overdue)
          .length;
      final pRate = pTotal == 0 ? 0.0 : (pCompleted / pTotal) * 100;
      return (
        name: p.name,
        total: pTotal,
        completed: pCompleted,
        due: pDue,
        overdue: pOverdue,
        rate: pRate,
      );
    }).toList();

    // Defaulters surveillance list
    final activeDefaulters =
        defaulters ??
        effectiveChildren
            .where((c) => c.overallStatus == VaccineStatus.overdue)
            .take(6)
            .map(
              (c) => DefaulterEntry(
                child: c,
                missedSchedule: ImmunizationSchedule(
                  id: 'sched-${c.id}',
                  childId: c.id,
                  vaccineId: 'v-penta-3',
                  vaccineName: 'Pentavalent (DPT-HepB-HiB 3)',
                  scheduledDate: now.subtract(const Duration(days: 21)),
                  status: VaccineStatus.overdue,
                ),
                daysOverdue: 21,
                assignedBhw: 'Maria Santos, BHW',
              ),
            )
            .toList();

    // Custom modern color palette
    final primaryBlue = PdfColor.fromHex('#1E3A8A');
    final secondaryTeal = PdfColor.fromHex('#0D9488');
    final darkNavy = PdfColor.fromHex('#0F172A');
    final textMuted = PdfColor.fromHex('#64748B');
    final lightBg = PdfColor.fromHex('#F8FAFC');
    final borderSubtle = PdfColor.fromHex('#E2E8F0');
    final successGreen = PdfColor.fromHex('#15803D');
    final warningAmber = PdfColor.fromHex('#B45309');
    final errorRed = PdfColor.fromHex('#B91C1C');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context pdfContext) {
          return [
            // =================================================================
            // 1. EXECUTIVE HEADER BANNER
            // =================================================================
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 12),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: primaryBlue, width: 2.5),
                ),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'REPUBLIC OF THE PHILIPPINES · PROVINCE OF SURIGAO DEL SUR',
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 0.6,
                            color: textMuted,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'MUNICIPALITY OF CARMEN · RURAL HEALTH UNIT',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: darkNavy,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'BARANGAY PUYAT HEALTH STATION',
                          style: pw.TextStyle(
                            fontSize: 16,
                            fontWeight: pw.FontWeight.bold,
                            color: primaryBlue,
                            letterSpacing: -0.2,
                          ),
                        ),
                        pw.Text(
                          'Expanded Program on Immunization (EPI) · Community Surveillance Post',
                          style: pw.TextStyle(fontSize: 9, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: pw.BoxDecoration(
                      color: lightBg,
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(color: borderSubtle),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'OFFICIAL REPORT',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 0.8,
                            color: secondaryTeal,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          reportCode,
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: darkNavy,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Generated: $dateFormatted',
                          style: pw.TextStyle(fontSize: 8, color: textMuted),
                        ),
                        pw.Text(
                          'Time: $timeFormatted',
                          style: pw.TextStyle(fontSize: 8, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 14),

            // Jurisdiction metadata pill row
            pw.Row(
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#EFF6FF'),
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(color: PdfColor.fromHex('#BFDBFE')),
                  ),
                  child: pw.Text(
                    'Exclusive Catchment: Barangay Puyat (7 Puroks)',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryBlue,
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#F0FDF4'),
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(color: PdfColor.fromHex('#BBF7D0')),
                  ),
                  child: pw.Text(
                    'DOH Benchmark Target: 95.0% FIC',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: successGreen,
                    ),
                  ),
                ),
                pw.Spacer(),
                pw.Text(
                  'Reporting Officer: ${generatedByName ?? "Barangay Health In-Charge"}',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    color: textMuted,
                    fontStyle: pw.FontStyle.italic,
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 16),

            // =================================================================
            // 2. EXECUTIVE KPI CARDS GRID
            // =================================================================
            pw.Row(
              children: [
                _buildPdfKpiCard(
                  title: 'REGISTERED COHORT',
                  value: '$totalCount',
                  subtext: 'Infants & Children (0-23m)',
                  accentColor: primaryBlue,
                  lightBg: PdfColor.fromHex('#EFF6FF'),
                ),
                pw.SizedBox(width: 10),
                _buildPdfKpiCard(
                  title: 'FULLY IMMUNIZED (FIC)',
                  value: '${ficRate.toStringAsFixed(1)}%',
                  subtext: '$completedCount of $totalCount completed',
                  accentColor: successGreen,
                  lightBg: PdfColor.fromHex('#F0FDF4'),
                ),
                pw.SizedBox(width: 10),
                _buildPdfKpiCard(
                  title: 'DOSES DUE THIS MONTH',
                  value: '$dueCount',
                  subtext: 'Scheduled for administration',
                  accentColor: warningAmber,
                  lightBg: PdfColor.fromHex('#FEF3C7'),
                ),
                pw.SizedBox(width: 10),
                _buildPdfKpiCard(
                  title: 'DEFAULTERS SURVEILLANCE',
                  value: '$overdueCount',
                  subtext: 'Actionable home visits',
                  accentColor: errorRed,
                  lightBg: PdfColor.fromHex('#FEE2E2'),
                ),
              ],
            ),

            pw.SizedBox(height: 20),

            // =================================================================
            // 3. PUROK 1 TO PUROK 7 IMMUNIZATION BREAKDOWN TABLE
            // =================================================================
            pw.Text(
              '1. PUROK-LEVEL IMMUNIZATION PERFORMANCE (7 PUROKS OF BRGY. PUYAT)',
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: darkNavy,
              ),
            ),
            pw.SizedBox(height: 6),

            pw.Table(
              border: pw.TableBorder.all(color: borderSubtle, width: 0.8),
              children: [
                // Header row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFF1E293B),
                  ),
                  children: [
                    _buildTableHeaderCell('PUROK JURISDICTION', flex: 3),
                    _buildTableHeaderCell('REGISTERED', flex: 2),
                    _buildTableHeaderCell('FIC COMPLETED', flex: 2),
                    _buildTableHeaderCell('DUE DOSES', flex: 2),
                    _buildTableHeaderCell('DEFAULTERS', flex: 2),
                    _buildTableHeaderCell('FIC COVERAGE %', flex: 2),
                    _buildTableHeaderCell('STATUS', flex: 2),
                  ],
                ),
                // 7 Puroks rows
                for (int i = 0; i < purokMetrics.length; i++) ...[
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: i % 2 == 0 ? PdfColors.white : lightBg,
                    ),
                    children: [
                      _buildTableCell(
                        purokMetrics[i].name,
                        isBold: true,
                        flex: 3,
                      ),
                      _buildTableCell('${purokMetrics[i].total}', flex: 2),
                      _buildTableCell('${purokMetrics[i].completed}', flex: 2),
                      _buildTableCell('${purokMetrics[i].due}', flex: 2),
                      _buildTableCell(
                        '${purokMetrics[i].overdue}',
                        flex: 2,
                        textColor: purokMetrics[i].overdue > 0
                            ? errorRed
                            : textMuted,
                      ),
                      _buildTableCell(
                        '${purokMetrics[i].rate.toStringAsFixed(1)}%',
                        flex: 2,
                        isBold: true,
                        textColor: purokMetrics[i].rate >= 90
                            ? successGreen
                            : (purokMetrics[i].rate >= 75
                                  ? primaryBlue
                                  : warningAmber),
                      ),
                      _buildTableCell(
                        purokMetrics[i].rate >= 90
                            ? 'ON TARGET'
                            : (purokMetrics[i].rate >= 75
                                  ? 'MONITOR'
                                  : 'CATCH-UP'),
                        flex: 2,
                        isBold: true,
                        textColor: purokMetrics[i].rate >= 90
                            ? successGreen
                            : (purokMetrics[i].rate >= 75
                                  ? primaryBlue
                                  : errorRed),
                      ),
                    ],
                  ),
                ],
                // Summary Totals row
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#E2E8F0'),
                  ),
                  children: [
                    _buildTableCell(
                      'BARANGAY PUYAT TOTAL',
                      isBold: true,
                      flex: 3,
                    ),
                    _buildTableCell('$totalCount', isBold: true, flex: 2),
                    _buildTableCell('$completedCount', isBold: true, flex: 2),
                    _buildTableCell('$dueCount', isBold: true, flex: 2),
                    _buildTableCell(
                      '$overdueCount',
                      isBold: true,
                      flex: 2,
                      textColor: overdueCount > 0 ? errorRed : darkNavy,
                    ),
                    _buildTableCell(
                      '${ficRate.toStringAsFixed(1)}%',
                      isBold: true,
                      flex: 2,
                      textColor: ficRate >= 85 ? successGreen : errorRed,
                    ),
                    _buildTableCell(
                      ficRate >= 85 ? 'ACHIEVED' : 'ACTIVE CATCH-UP',
                      isBold: true,
                      flex: 2,
                      textColor: ficRate >= 85 ? successGreen : errorRed,
                    ),
                  ],
                ),
              ],
            ),

            pw.SizedBox(height: 20),

            // =================================================================
            // 4. DEFAULTER & SURVEILLANCE PRIORITY LINE-LIST
            // =================================================================
            pw.Text(
              '2. PRIORITY DEFAULTER SURVEILLANCE & RECOVERY LINE-LIST',
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: darkNavy,
              ),
            ),
            pw.SizedBox(height: 6),

            if (activeDefaulters.isEmpty)
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F0FDF4'),
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: PdfColor.fromHex('#BBF7D0')),
                ),
                child: pw.Text(
                  'No active defaulters reported in Barangay Puyat. Routine immunization is 100% up to date for this period.',
                  style: pw.TextStyle(
                    fontSize: 9,
                    color: successGreen,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              )
            else
              pw.Table(
                border: pw.TableBorder.all(color: borderSubtle, width: 0.8),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFF1E293B),
                    ),
                    children: [
                      _buildTableHeaderCell('CHILD FULL NAME', flex: 3),
                      _buildTableHeaderCell('PUROK', flex: 2),
                      _buildTableHeaderCell('MISSED ANTIGEN / DOSE', flex: 3),
                      _buildTableHeaderCell('OVERDUE', flex: 2),
                      _buildTableHeaderCell('PARENT / PHONE', flex: 3),
                      _buildTableHeaderCell('ASSIGNED BHW', flex: 2),
                    ],
                  ),
                  for (int j = 0; j < activeDefaulters.length; j++) ...[
                    pw.TableRow(
                      decoration: pw.BoxDecoration(
                        color: j % 2 == 0 ? PdfColors.white : lightBg,
                      ),
                      children: [
                        _buildTableCell(
                          activeDefaulters[j].child.fullName,
                          isBold: true,
                          flex: 3,
                        ),
                        _buildTableCell(
                          activeDefaulters[j].child.purokName ?? 'Purok 1',
                          flex: 2,
                        ),
                        _buildTableCell(
                          activeDefaulters[j].missedSchedule.vaccineName ??
                              'Pentavalent 3',
                          flex: 3,
                        ),
                        _buildTableCell(
                          '${activeDefaulters[j].daysOverdue} Days',
                          flex: 2,
                          isBold: true,
                          textColor: errorRed,
                        ),
                        _buildTableCell(
                          '${activeDefaulters[j].child.guardianName ?? "Parent"}\n${activeDefaulters[j].child.contactNumber ?? "No Phone"}',
                          flex: 3,
                        ),
                        _buildTableCell(
                          activeDefaulters[j].assignedBhw ??
                              'BHW Barangay Puyat',
                          flex: 2,
                        ),
                      ],
                    ),
                  ],
                ],
              ),

            pw.SizedBox(height: 28),

            // =================================================================
            // 5. OFFICIAL CERTIFICATION & SIGNATURES BLOCK
            // =================================================================
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: lightBg,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: borderSubtle),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'CERTIFICATION & ENDORSEMENT',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 0.6,
                      color: primaryBlue,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'I hereby certify that the immunization metrics, defaulter registries, and resident data presented in this report represent the authentic records of Barangay Puyat, Carmen, Surigao del Sur, synchronized via the PACKET CARE Child Immunization System.',
                    style: pw.TextStyle(fontSize: 8, color: textMuted),
                  ),
                  pw.SizedBox(height: 24),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      _buildSignatureLine(
                        name: generatedByName ?? 'MARIA ELENA SANTOS',
                        role:
                            'BHW In-Charge / Immunization Lead\nBarangay Puyat Health Station',
                      ),
                      _buildSignatureLine(
                        name: 'NURSE JOVELYN ALBA, RN',
                        role:
                            'Public Health Midwife / Nurse II\nCarmen Rural Health Unit',
                      ),
                      _buildSignatureLine(
                        name: 'DR. JUAN DELA CRUZ, MD',
                        role:
                            'Municipal Health Officer (MHO)\nMunicipality of Carmen, Surigao del Sur',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 12),

            // Footer note
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'PACKET CARE · Barangay Puyat Community Child Health Care System',
                  style: pw.TextStyle(fontSize: 7.5, color: textMuted),
                ),
                pw.Text(
                  'FHSIS Routine Immunization Format · Page 1 of 1',
                  style: pw.TextStyle(fontSize: 7.5, color: textMuted),
                ),
              ],
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildPdfKpiCard({
    required String title,
    required String value,
    required String subtext,
    required PdfColor accentColor,
    required PdfColor lightBg,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: lightBg,
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: accentColor, width: 1),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 0.4,
                color: accentColor,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#0F172A'),
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              subtext,
              style: pw.TextStyle(
                fontSize: 7.5,
                color: PdfColor.fromHex('#475569'),
              ),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildTableHeaderCell(String text, {required int flex}) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
      ),
    );
  }

  static pw.Widget _buildTableCell(
    String text, {
    required int flex,
    bool isBold = false,
    PdfColor? textColor,
  }) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 7.5,
            fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: textColor ?? PdfColor.fromHex('#1E293B'),
          ),
        ),
      ),
    );
  }

  static pw.Widget _buildSignatureLine({
    required String name,
    required String role,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Container(
          width: 140,
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey600, width: 1),
            ),
          ),
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: pw.Text(
            name,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#0F172A'),
            ),
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          role,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 7, color: PdfColor.fromHex('#64748B')),
        ),
      ],
    );
  }
}
