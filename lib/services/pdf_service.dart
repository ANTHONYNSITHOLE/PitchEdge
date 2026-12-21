import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfService {
  static Future<void> downloadSlipPdf(Map<String, dynamic> slip) async {
    final pdf = pw.Document();

    final matches = slip['matches'] as List<Map<String, dynamic>>;
    final totalOdds = slip['totalOdds'] as double;
    final isRecommended = slip['type'] == 'Recommended';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (pw.Context context) {
          return [
            // --- HEADER ---
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(18),
              color: PdfColor.fromHex('#0284C7'), // AppColors.primary
              child: pw.Text(
                'PITCHEDGE PREDICTION SLIP',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 16),

            // --- DISCLAIMER ---
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.amber50,
                border: pw.Border.all(color: PdfColors.amber300),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '⚠️ ',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      'Disclaimer: These predictions are based on statistical data and AI models. They are not 100% guaranteed. Please do your own research and verify the information before placing any bets. Bet responsibly.',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey800,
                        lineSpacing: 2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 24),

            pw.Text(
              isRecommended ? 'RECOMMENDED SLIP' : 'ALTERNATIVE SLIP',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 12),

            // --- MATCHES LIST WITH AI REASONING ---
            ...matches.map(
              (m) => pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 16),
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Match Header Row
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            m['match'] ??
                                '${m['home_team']} vs ${m['away_team']}',
                            style: pw.TextStyle(
                              fontSize: 14,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(
                            color: PdfColor.fromHex(
                              '#E0F2FE',
                            ), // Light blue background
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Text(
                            m['best_pick'] ?? m['pick'] ?? 'AI Pick',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromHex('#0284C7'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 12),

                    // AI Reasoning Section
                    pw.Text(
                      'AI Reasoning:',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 6),

                    // Dynamic Reasoning from the AI Engine
                    if (m['reasoning'] != null &&
                        (m['reasoning'] as List).isNotEmpty)
                      ...(m['reasoning'] as List<dynamic>)
                          .map((reason) => _buildPdfReason(reason.toString()))
                          .toList()
                    else
                      _buildPdfReason(
                        'Analysis based on recent team form and market odds.',
                      ),
                  ],
                ),
              ),
            ),

            pw.Divider(thickness: 1),
            pw.SizedBox(height: 12),

            // --- TOTAL ODDS ---
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Total Combined Odds',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  totalOdds.toStringAsFixed(2),
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#0284C7'),
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 40),
            pw.Divider(),
            pw.SizedBox(height: 8),
            pw.Text(
              'Generated by PitchEdge. The AI analyzed thousands of data points to group these specific matches based on high-value statistical edges.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
          ];
        },
      ),
    );

    final Uint8List bytes = await pdf.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'PitchEdge_Slip_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  // Helper widget for the bullet points in the PDF
  static pw.Widget _buildPdfReason(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 4, right: 6),
            width: 4,
            height: 4,
            decoration: const pw.BoxDecoration(
              color: PdfColors.blue,
              shape: pw.BoxShape.circle,
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              text,
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
                lineSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
