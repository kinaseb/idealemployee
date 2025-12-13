import 'package:flutter/material.dart';
import 'package:pluto_grid/pluto_grid.dart';
import 'package:intl/intl.dart';
import '../models/event.dart';
import '../models/employee.dart';

class HistoryGrid extends StatefulWidget {
  final List<Event> events;
  final Map<int, Employee> employees;

  const HistoryGrid({super.key, required this.events, required this.employees});

  @override
  State<HistoryGrid> createState() => _HistoryGridState();
}

class _HistoryGridState extends State<HistoryGrid> {
  late final List<PlutoColumn> columns;
  late final List<PlutoRow> rows;
  late PlutoGridStateManager stateManager;

  @override
  void initState() {
    super.initState();

    columns = [
      PlutoColumn(
        title: 'Date d\'ajout',
        field: 'createdAt',
        type: PlutoColumnType.date(format: 'dd/MM/yyyy HH:mm'),
        width: 160,
      ),
      PlutoColumn(
        title: 'Date d\'effet',
        field: 'date',
        type: PlutoColumnType.date(format: 'dd/MM/yyyy HH:mm'),
        sort: PlutoColumnSort.descending,
        width: 160,
      ),
      PlutoColumn(
        title: 'Employé',
        field: 'employee',
        type: PlutoColumnType.text(),
        width: 180,
      ),
      PlutoColumn(
        title: 'Type',
        field: 'type',
        type: PlutoColumnType.text(),
        width: 120,
      ),
      PlutoColumn(
        title: 'Valeur',
        field: 'value',
        type: PlutoColumnType.number(format: '#,##0.##'),
        width: 100,
        footerRenderer: (rendererContext) {
          return PlutoAggregateColumnFooter(
            rendererContext: rendererContext,
            type: PlutoAggregateColumnType.sum,
            format: '#,##0.##',
            alignment: Alignment.center,
            titleSpanBuilder: (text) {
              return [
                const TextSpan(
                  text: 'Total',
                  style: TextStyle(color: Colors.red),
                ),
                const TextSpan(text: ' : '),
                TextSpan(text: text),
              ];
            },
          );
        },
      ),
      PlutoColumn(
        title: 'Commentaire',
        field: 'comment',
        type: PlutoColumnType.text(),
        width: 250,
      ),
    ];

    rows = widget.events.map((event) {
      final employee = widget.employees[event.employeeId];
      final employeeName = employee != null
          ? '${employee.firstName} ${employee.lastName}'
          : 'Inconnu';

      return PlutoRow(
        cells: {
          'createdAt': PlutoCell(
            value: event.createdAt != null
                ? DateFormat('dd/MM/yyyy HH:mm').format(event.createdAt!)
                : '',
          ),
          'date': PlutoCell(
            value: DateFormat('dd/MM/yyyy HH:mm').format(event.date),
          ),
          'employee': PlutoCell(value: employeeName),
          'type': PlutoCell(
            value: event.type.toString().split('.').last.toUpperCase(),
          ),
          'value': PlutoCell(value: event.value),
          'comment': PlutoCell(value: event.comment ?? ''),
        },
      );
    }).toList();
  }

  @override
  void didUpdateWidget(covariant HistoryGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.events != widget.events) {
      // Ideally we should update rows here, but PlutoGrid handles updates via stateManager.
      // For simplicity in this version, we might need to rebuild or reload.
      // A better approach for PlutoGrid is to use stateManager.removeAllRows() and stateManager.appendRows().
      // But since we are inside a StatefulWidget, we can just check if stateManager is initialized.
      if (mounted) {
        final newRows = widget.events.map((event) {
          final employee = widget.employees[event.employeeId];
          final employeeName = employee != null
              ? '${employee.firstName} ${employee.lastName}'
              : 'Inconnu';

          return PlutoRow(
            cells: {
              'createdAt': PlutoCell(
                value: event.createdAt != null
                    ? DateFormat('dd/MM/yyyy HH:mm').format(event.createdAt!)
                    : '',
              ),
              'date': PlutoCell(
                value: DateFormat('dd/MM/yyyy HH:mm').format(event.date),
              ),
              'employee': PlutoCell(value: employeeName),
              'type': PlutoCell(
                value: event.type.toString().split('.').last.toUpperCase(),
              ),
              'value': PlutoCell(value: event.value),
              'comment': PlutoCell(value: event.comment ?? ''),
            },
          );
        }).toList();

        stateManager.removeAllRows();
        stateManager.appendRows(newRows);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PlutoGrid(
      columns: columns,
      rows: rows,
      onLoaded: (PlutoGridOnLoadedEvent event) {
        stateManager = event.stateManager;
        stateManager.setShowColumnFilter(true);
      },
      configuration: const PlutoGridConfiguration(
        localeText: PlutoGridLocaleText.french(),
        columnSize: PlutoGridColumnSizeConfig(
          autoSizeMode: PlutoAutoSizeMode.scale,
        ),
        style: PlutoGridStyleConfig(
          enableCellBorderVertical: false,
          gridBorderColor: Colors.transparent,
          activatedBorderColor: Colors.blue,
        ),
      ),
    );
  }
}
