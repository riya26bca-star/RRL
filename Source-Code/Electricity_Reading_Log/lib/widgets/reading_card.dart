import 'package:flutter/material.dart';

import '../models/electricity_reading.dart';
import '../utils/app_constants.dart';
import '../utils/date_formatter.dart';

/// Card displaying a single logged meter reading and its consumption delta.
class ReadingCard extends StatelessWidget {
  const ReadingCard({
    super.key,
    required this.entry,
    required this.onEdit,
    required this.onDelete,
  });

  final ReadingEntry entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final reading = entry.reading;
    final delta = entry.unitsUsed;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: colorScheme.secondaryContainer,
          foregroundColor: colorScheme.onSecondaryContainer,
          child: const Icon(Icons.bolt),
        ),
        title: Text(
          '${DateFormatter.formatMeterValue(reading.meterValue)} ${AppConstants.unitLabel}',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(DateFormatter.formatDateTime(reading.recordedAt)),
            if (delta != null) ...[
              const SizedBox(height: 4),
              Text(
                'Change: ${DateFormatter.formatDelta(delta)} ${AppConstants.unitLabel}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: delta < 0 ? colorScheme.error : colorScheme.primary,
                ),
              ),
            ],
            if (reading.notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                reading.notes,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              onEdit();
            } else if (value == 'delete') {
              onDelete();
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(
              value: 'edit',
              child: Text('Edit'),
            ),
            PopupMenuItem<String>(
              value: 'delete',
              child: Text('Delete'),
            ),
          ],
        ),
      ),
    );
  }
}
