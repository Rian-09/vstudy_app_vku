import 'package:material_ui/material_ui.dart';

import '../../../ai_planner/domain/entities/ocr_schedule_draft.dart';

class TimetableWeeklyDraftView extends StatelessWidget {
  const TimetableWeeklyDraftView({super.key, required this.draft});

  final WeeklyScheduleDraft draft;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1F2A44);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        horizontalMargin: 8,
        columnSpacing: 8,
        headingRowColor: WidgetStateProperty.all(const Color(0xFFF1E3C7)),
        columns: [
          const DataColumn(label: Text('Tiết')),
          for (var index = 0; index < draft.days.length; index++)
            DataColumn(
              label: Text(
                const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'][index],
              ),
            ),
        ],
        rows: [
          for (final period in draft.periods)
            DataRow(
              cells: [
                DataCell(
                  Text('Tiết $period', style: const TextStyle(color: navy)),
                ),
                for (var weekday = 1; weekday <= draft.days.length; weekday++)
                  DataCell(
                    SizedBox(
                      width: 102,
                      child: Text(
                        draft.entries
                            .where(
                              (entry) =>
                                  entry.weekday == weekday &&
                                  entry.periods.contains(period),
                            )
                            .map((entry) => entry.subject)
                            .join('\n'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
