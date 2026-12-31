class SeedPacket {
  const SeedPacket({
    required this.id,
    required this.varietyName,
    this.plantId,
    required this.quantity,
    this.source,
    this.packedYear,
    this.packedDate,
    this.notes,
  });

  final String id;
  final String varietyName;
  final String? plantId;
  final int quantity;
  final String? source;
  final int? packedYear;
  final String? packedDate;
  final String? notes;

  bool get isLow => quantity <= 5;

  bool isOld({DateTime? now}) {
    final today = now ?? DateTime.now();
    if (packedDate != null && packedDate!.isNotEmpty) {
      final parsed = DateTime.tryParse(packedDate!);
      if (parsed != null) {
        return today.difference(parsed).inDays >= 730;
      }
    }
    if (packedYear != null) {
      return packedYear! <= today.year - 2;
    }
    return false;
  }

  String? hint({DateTime? now}) {
    final parts = <String>[];
    if (quantity <= 0) {
      parts.add('None left');
    } else if (isLow) {
      parts.add('Low seed');
    }
    if (isOld(now: now)) {
      parts.add('Old seed');
    }
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  SeedPacket copyWith({
    String? varietyName,
    String? plantId,
    int? quantity,
    String? source,
    int? packedYear,
    String? packedDate,
    String? notes,
  }) {
    return SeedPacket(
      id: id,
      varietyName: varietyName ?? this.varietyName,
      plantId: plantId ?? this.plantId,
      quantity: quantity ?? this.quantity,
      source: source ?? this.source,
      packedYear: packedYear ?? this.packedYear,
      packedDate: packedDate ?? this.packedDate,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'varietyName': varietyName,
        'plantId': plantId,
        'quantity': quantity,
        'source': source,
        'packedYear': packedYear,
        'packedDate': packedDate,
        'notes': notes,
      };

  factory SeedPacket.fromJson(Map<String, dynamic> json) {
    return SeedPacket(
      id: json['id'] as String,
      varietyName: (json['varietyName'] ?? json['variety_name'] ?? '') as String,
      plantId: json['plantId'] as String? ?? json['plant_id'] as String?,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      source: json['source'] as String?,
      packedYear:
          (json['packedYear'] as num?)?.toInt() ?? (json['packed_year'] as num?)?.toInt(),
      packedDate: json['packedDate'] as String? ?? json['packed_date'] as String?,
      notes: json['notes'] as String?,
    );
  }
}
