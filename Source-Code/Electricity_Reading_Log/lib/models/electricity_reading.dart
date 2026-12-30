/// Represents a single electricity meter reading stored locally.
class ElectricityReading {
  const ElectricityReading({
    this.id,
    required this.meterValue,
    required this.recordedAt,
    this.notes = '',
  });

  final int? id;
  final double meterValue;
  final DateTime recordedAt;
  final String notes;

  ElectricityReading copyWith({
    int? id,
    double? meterValue,
    DateTime? recordedAt,
    String? notes,
  }) {
    return ElectricityReading(
      id: id ?? this.id,
      meterValue: meterValue ?? this.meterValue,
      recordedAt: recordedAt ?? this.recordedAt,
      notes: notes ?? this.notes,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'meter_value': meterValue,
      'recorded_at': recordedAt.toIso8601String(),
      'notes': notes,
    };
  }

  factory ElectricityReading.fromMap(Map<String, Object?> map) {
    return ElectricityReading(
      id: map['id'] as int?,
      meterValue: (map['meter_value'] as num).toDouble(),
      recordedAt: DateTime.parse(map['recorded_at'] as String),
      notes: (map['notes'] as String?) ?? '',
    );
  }
}

/// Reading paired with consumption compared against the prior chronological reading.
class ReadingEntry {
  const ReadingEntry({
    required this.reading,
    required this.unitsUsed,
  });

  final ElectricityReading reading;
  final double? unitsUsed;
}
