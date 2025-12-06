import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/payslip_data.dart';

class PayslipPreview extends StatelessWidget {
  final PayslipData data;
  final String employeeName;
  final String employeePosition;
  final String employeeId;

  const PayslipPreview({
    super.key,
    required this.data,
    required this.employeeName,
    required this.employeePosition,
    required this.employeeId,
  });

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat("#,##0.00", "fr_DZ");
    final dateFormat = DateFormat('MMMM yyyy', 'fr_FR');

    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 4,
      color: Colors.white, // Always white for payslip look
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Fiche de Paie',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  dateFormat.format(data.period).toUpperCase(),
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
            const Divider(height: 32, thickness: 2),

            // Employee Info
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('Employé'),
                      _buildValue(employeeName),
                      _buildValue('Matricule: $employeeId'),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildLabel('Fonction'),
                      _buildValue(employeePosition),
                      const SizedBox(height: 8),
                      _buildLabel('Salaire de Base'),
                      _buildValue(
                        '${currencyFormat.format(data.baseSalary)} DA',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Table Header
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              color: Colors.grey[200],
              child: Row(
                children: [
                  Expanded(flex: 3, child: _buildTableHeader('Désignation')),
                  Expanded(flex: 1, child: _buildTableHeader('Base/Taux')),
                  Expanded(
                    flex: 2,
                    child: _buildTableHeader('Montant', align: TextAlign.right),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Earnings
            ...data.earnings.map(
              (e) => _buildRow(
                e.label,
                e.amount,
                isDeduction: false,
                rate: e.rate,
                value: e.value,
                formatter: currencyFormat,
              ),
            ),

            // Deductions
            ...data.deductions.map(
              (d) => _buildRow(
                d.label,
                d.amount,
                isDeduction: true,
                rate: d.rate,
                value: d.value,
                formatter: currencyFormat,
              ),
            ),

            const Divider(height: 32),

            // Totals
            _buildTotalRow(
              'Total Gains',
              data.grossSalary,
              Colors.green,
              currencyFormat,
            ),
            _buildTotalRow(
              'Total Retenues',
              data.totalDeductions,
              Colors.red,
              currencyFormat,
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1A237E),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'NET À PAYER',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  Text(
                    '${currencyFormat.format(data.netSalary)} DA',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        color: Colors.grey[600],
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildValue(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        // color: Colors.black87, // Removed hardcoded color
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildTableHeader(String text, {TextAlign align = TextAlign.left}) {
    return Text(
      text.toUpperCase(),
      textAlign: align,
      style: GoogleFonts.poppins(
        color: Colors.black54,
        fontSize: 12,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildRow(
    String label,
    double amount, {
    required bool isDeduction,
    double? rate,
    double? value,
    required NumberFormat formatter,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: GoogleFonts.poppins(color: Colors.black87, fontSize: 13),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              rate != null
                  ? formatter.format(rate)
                  : (value?.toString() ?? '-'),
              style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 12),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '${isDeduction ? "-" : ""}${formatter.format(amount)}',
              textAlign: TextAlign.right,
              style: GoogleFonts.poppins(
                color: isDeduction ? Colors.red[700] : Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalRow(
    String label,
    double amount,
    Color color,
    NumberFormat formatter,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              color: Colors.black54,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            formatter.format(amount),
            style: GoogleFonts.poppins(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
