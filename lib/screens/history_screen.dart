import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/dose_history.dart';
import '../models/medicine.dart';
import '../utils/database_helper.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final dbHelper = DatabaseHelper.instance;
  bool _isLoading = true;

  // Dữ liệu đã được nhóm theo ngày
  Map<String, List<DoseHistory>> _groupedHistory = {};

  // Danh sách thuốc để tra cứu tên
  List<Medicine> _allMedicines = [];

  // --- THAY ĐỔI: Thêm 2 biến state để quản lý tuần ---
  late DateTime _weekStart; // Ngày đầu tuần (Thứ 2)
  late DateTime _weekEnd;   // Ngày cuối tuần (Chủ Nhật)

  @override
  void initState() {
    super.initState();
    // Khởi tạo tuần là tuần hiện tại
    _calculateCurrentWeek(DateTime.now());
    _loadHistory();
  }

  // --- HÀM MỚI: Tính toán đầu tuần và cuối tuần ---
  void _calculateCurrentWeek(DateTime selectedDate) {
    // Tính toán ngày Thứ Hai (Monday)
    // DateTime.monday là 1, Sunday là 7.
    // Ví dụ: selectedDate là Thứ 4 (weekday = 3).
    // daysToSubtract = 3 - 1 = 2.
    // selectedDate.subtract(Duration(days: 2)) -> ra Thứ 2.
    int daysToSubtract = selectedDate.weekday - DateTime.monday;
    _weekStart = DateTime(selectedDate.year, selectedDate.month, selectedDate.day)
        .subtract(Duration(days: daysToSubtract));

    // Cuối tuần là 6 ngày sau Thứ 2
    _weekEnd = _weekStart.add(const Duration(days: 6));
  }

  // --- HÀM MỚI: Mở bộ chọn ngày ---
  Future<void> _pickWeek() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _weekStart.add(const Duration(days: 3)), // Gợi ý ngày giữa tuần
      firstDate: DateTime(2020),
      lastDate: DateTime(2101),
    );

    if (pickedDate != null) {
      setState(() {
        // Tính toán lại tuần dựa trên ngày đã chọn
        _calculateCurrentWeek(pickedDate);
      });
      // Tải lại lịch sử cho tuần mới
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    setState(() { _isLoading = true; });

    // 1. LẤY KHOẢNG THỜI GIAN THEO TUẦN ĐÃ CHỌN
    final historyList = await dbHelper.getHistoryByDateRange(_weekStart, _weekEnd);
    final medicineList = await dbHelper.getAllMedicines();

    // 2. Nhóm dữ liệu theo ngày
    final Map<String, List<DoseHistory>> tempGroup = {};
    for (var dose in historyList) {
      final dayKey = DateFormat('yyyy-MM-dd').format(dose.scheduledTime);
      if (tempGroup[dayKey] == null) {
        tempGroup[dayKey] = [];
      }
      tempGroup[dayKey]!.add(dose);
    }

    // 3. Cập nhật UI
    setState(() {
      _allMedicines = medicineList;
      _groupedHistory = tempGroup;
      _isLoading = false;
    });
  }

  // (Các hàm helper _getMedName, _formatDateHeader, _getIcon, _getColor
  // giữ nguyên như trước)

  String _getMedName(String medId) {
    try {
      return _allMedicines.firstWhere((med) => med.id == medId).name;
    } catch (e) {
      return "Thuốc đã bị xóa";
    }
  }

  String _formatDateHeader(String dateKey) {
    final DateTime date = DateTime.parse(dateKey);
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime yesterday = today.subtract(const Duration(days: 1));

    if (date == today) {
      return "Hôm nay, ${DateFormat('dd/MM').format(date)}";
    } else if (date == yesterday) {
      return "Hôm qua, ${DateFormat('dd/MM').format(date)}";
    } else {
      return DateFormat('EEEE, dd/MM', 'vi_VN').format(date);
    }
  }

  IconData _getIcon(DoseStatus status) =>
      status == DoseStatus.TAKEN ? Icons.check_circle : Icons.cancel;

  Color _getColor(DoseStatus status) =>
      status == DoseStatus.TAKEN ? Colors.green : Colors.red;

  @override
  Widget build(BuildContext buildContext) {
    // Sắp xếp các key ngày (vì Map không có thứ tự)
    final dateKeys = _groupedHistory.keys.toList();
    dateKeys.sort((a, b) => b.compareTo(a)); // Sắp xếp ngày mới nhất lên đầu

    // --- CẬP NHẬT TIÊU ĐỀ TUẦN ---
    final String weekTitle =
        "${DateFormat('dd/MM').format(_weekStart)} - ${DateFormat('dd/MM/yyyy').format(_weekEnd)}";

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Lịch sử uống thuốc", style: TextStyle(fontSize: 16)),
            Text(
              "Tuần: $weekTitle",
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w300),
            ),
          ],
        ),
        backgroundColor: Colors.blueAccent,
        actions: [
          // --- THÊM NÚT CHỌN TUẦN ---
          IconButton(
            icon: const Icon(Icons.calendar_today),
            tooltip: "Chọn tuần",
            onPressed: _pickWeek,
          )
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _groupedHistory.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Text(
            "Không có dữ liệu lịch sử cho tuần\n$weekTitle",
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ),
      )
          : ListView.builder(
        itemCount: dateKeys.length, // Số lượng ngày
        itemBuilder: (context, index) {
          final dateKey = dateKeys[index];
          final dosesForDay = _groupedHistory[dateKey]!;

          dosesForDay.sort((a,b) => a.scheduledTime.compareTo(b.scheduledTime));

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tiêu đề của ngày
                Padding(
                  padding: const EdgeInsets.only(left: 12.0, bottom: 8.0),
                  child: Text(
                    _formatDateHeader(dateKey),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.blueAccent,
                    ),
                  ),
                ),
                // Danh sách các liều thuốc trong ngày
                ...dosesForDay.map((dose) {
                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: ListTile(
                      leading: Icon(
                        _getIcon(dose.status),
                        color: _getColor(dose.status),
                        size: 30,
                      ),
                      title: Text(
                        _getMedName(dose.medicineId),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        dose.status == DoseStatus.TAKEN
                            ? "Đã uống lúc ${DateFormat('HH:mm').format(dose.actualTakenTime!)}"
                            : "Đã bỏ lỡ lúc ${DateFormat('HH:mm').format(dose.scheduledTime)}",
                      ),
                    ),
                  );
                }).toList(),
              ],
            ),
          );
        },
      ),
    );
  }
}