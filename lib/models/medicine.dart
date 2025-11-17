import 'package:intl/intl.dart';

class Medicine {
  final String id;
  final String name;
  final DateTime timeToTake;
  final String dosage;
  final int treatmentDays;
  final DateTime startDate; //
  bool taken;

  Medicine({
    required this.id,
    required this.name,
    required this.timeToTake,
    required this.dosage,
    required this.treatmentDays,
    required this.startDate,
    this.taken = false,
  });


  // Chuyển Medicine object thành Map để lưu vào DB
  // (Lưu ý: lưu DateTime thành String)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'dosage': dosage,
      // Lưu 'timeToTake' chỉ là giờ:phút (ví dụ "07:30")
      'timeToTake': DateFormat('HH:mm').format(timeToTake),
      'treatmentDays': treatmentDays,
      // Lưu 'startDate' chỉ là ngày (ví dụ "2025-11-16")
      'startDate': DateFormat('yyyy-MM-dd').format(startDate),
    };
  }

  // Chuyển Map từ DB thành Medicine object
  factory Medicine.fromMap(Map<String, dynamic> map) {
    // Phải parse (chuyển đổi) các chuỗi String về lại DateTime

    // 1. Parse 'timeToTake' (HH:mm)
    final timeParts = (map['timeToTake'] as String).split(':');
    final now = DateTime.now();
    final time = DateTime(now.year, now.month, now.day, int.parse(timeParts[0]), int.parse(timeParts[1]));

    // 2. Parse 'startDate' (yyyy-MM-dd)
    final date = DateFormat('yyyy-MM-dd').parse(map['startDate'] as String);

    return Medicine(
      id: map['id'] as String,
      name: map['name'] as String,
      dosage: map['dosage'] as String,
      timeToTake: time,
      treatmentDays: map['treatmentDays'] as int,
      startDate: date,
    );
  }
}