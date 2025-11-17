import 'package:intl/intl.dart';

// Định nghĩa trạng thái
enum DoseStatus { PENDING, TAKEN, MISSED }

class DoseHistory {
  final int? historyId; // ID tự tăng của DB (có thể null khi tạo mới)
  final String medicineId; // ID của thuốc liên quan
  final DateTime scheduledTime; // Giờ dự kiến uống
  final DoseStatus status; // Trạng thái: Đã uống (TAKEN) hay Bỏ lỡ (MISSED)
  final DateTime? actualTakenTime; // Giờ thực tế đã uống (có thể null nếu MISSED)

  DoseHistory({
    this.historyId,
    required this.medicineId,
    required this.scheduledTime,
    required this.status,
    this.actualTakenTime,
  });

  // Chuyển DoseHistory object thành Map để lưu vào DB
  Map<String, dynamic> toMap() {
    return {
      // historyId không cần truyền vào map vì nó tự tăng
      'medicineId': medicineId,
      // Lưu DateTime đầy đủ dạng "yyyy-MM-dd HH:mm:ss"
      'scheduledTime': DateFormat('yyyy-MM-dd HH:mm:ss').format(scheduledTime),
      // Lưu status dạng String
      'status': status.name, // Sẽ lưu là "TAKEN" hoặc "MISSED"
      'actualTakenTime': actualTakenTime != null
          ? DateFormat('yyyy-MM-dd HH:mm:ss').format(actualTakenTime!)
          : null,
    };
  }

  // Chuyển Map từ DB thành DoseHistory object
  factory DoseHistory.fromMap(Map<String, dynamic> map) {
    return DoseHistory(
      historyId: map['historyId'] as int,
      medicineId: map['medicineId'] as String,
      scheduledTime: DateFormat('yyyy-MM-dd HH:mm:ss').parse(map['scheduledTime'] as String),
      // Cập nhật logic parse
      status: (map['status'] as String) == 'TAKEN'
          ? DoseStatus.TAKEN
          : DoseStatus.MISSED,
      actualTakenTime: map['actualTakenTime'] != null
          ? DateFormat('yyyy-MM-dd HH:mm:ss').parse(map['actualTakenTime'] as String)
          : null,
    );
  }
}