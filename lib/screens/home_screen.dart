import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter/scheduler.dart'; // Cần cho hàm kiểm tra ngày
import 'history_screen.dart'; // Import này đã có

// Import DB và Models
import '../utils/database_helper.dart';
import '../models/medicine.dart';
import '../models/dose_history.dart';
import 'add_medicine_screen.dart';

// (Class _TodayDose giữ nguyên)
class _TodayDose {
  final Medicine medicine;
  final DateTime scheduledTime;
  DoseStatus status;
  DoseHistory? historyRecord;

  _TodayDose({
    required this.medicine,
    required this.scheduledTime,
    this.status = DoseStatus.PENDING,
    this.historyRecord,
  });
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // (Tất cả các hàm logic: _refreshData, _checkAndCreateMissedDoses,
  // _generateTodayDoseList, _navigateToEditScreen, _navigateToAddNewScreen,
  // _deleteMedicine, _onToggleSwitch... đều giữ nguyên)

  // Kết nối DB
  late final DatabaseHelper dbHelper;

  // Biến State
  bool _isLoading = true;
  List<Medicine> _allMedicines = []; // <-- THÊM: Lưu lại danh sách thuốc
  List<_TodayDose> _todaysDoses = [];
  List<DoseHistory> _missedDosesWarning = []; // Chỉ lưu các liều bỏ lỡ

  @override
  void initState() {
    super.initState();
    dbHelper = DatabaseHelper.instance;
    // Tải dữ liệu ngay khi mở màn hình
    _refreshData();
  }

  // --- HÀM TẢI DỮ LIỆU CHÍNH ---
  Future<void> _refreshData() async {
    setState(() { _isLoading = true; });

    // 1. Chạy logic kiểm tra và tự động tạo các liều đã bỏ lỡ
    await _checkAndCreateMissedDoses();

    // 2. Tải tất cả đơn thuốc (templates)
    final allMedicines = await dbHelper.getAllMedicines();

    // 3. Tải các bản ghi lịch sử CỦA HÔM NÂY
    final todaysHistory = await dbHelper.getHistoryByDay(DateTime.now());

    // 4. Tải TẤT CẢ các liều đã bỏ lỡ (cho cảnh báo)
    final allMissedDoses = await dbHelper.getAllMissedDoses();

    // 5. Tạo danh sách hiển thị cho hôm nay
    final generatedDoses = _generateTodayDoseList(allMedicines, todaysHistory);

    // 6. Cập nhật UI
    setState(() {
      _allMedicines = allMedicines; // <-- LƯU LẠI
      _todaysDoses = generatedDoses;
      _missedDosesWarning = allMissedDoses;
      _isLoading = false;
    });
  }

  // --- LOGIC NGHIỆP VỤ (Yêu cầu của bạn) ---

  // Hàm tự động kiểm tra và tạo bản ghi "MISSED"
  Future<void> _checkAndCreateMissedDoses() async {
    final allMeds = await dbHelper.getAllMedicines();
    final now = DateTime.now();

    for (final med in allMeds) {
      int daysSinceStart = now.difference(med.startDate).inDays;
      if (daysSinceStart < 0) continue;

      for (int i = 0; i <= daysSinceStart; i++) {
        final dateToCheck = med.startDate.add(Duration(days: i));
        if (i >= med.treatmentDays) break;

        final scheduledTime = DateTime(
          dateToCheck.year,
          dateToCheck.month,
          dateToCheck.day,
          med.timeToTake.hour,
          med.timeToTake.minute,
        );

        if (now.isAfter(scheduledTime)) {
          final existingRecord = await dbHelper.getHistoryForDose(med.id, scheduledTime);

          if (existingRecord == null) {
            final missedDose = DoseHistory(
              medicineId: med.id,
              scheduledTime: scheduledTime,
              status: DoseStatus.MISSED,
            );
            await dbHelper.addDoseHistory(missedDose);
          }
        }
      }
    }
  }

  // Hàm tạo danh sách hiển thị
  List<_TodayDose> _generateTodayDoseList(
      List<Medicine> allMeds,
      List<DoseHistory> todaysHistory,
      ) {
    List<_TodayDose> generatedList = [];
    final now = DateTime.now();

    for (final med in allMeds) {
      final diffDays = now.difference(med.startDate).inDays;
      if (diffDays >= 0 && diffDays < med.treatmentDays) {
        final scheduledTime = DateTime(
          now.year,
          now.month,
          now.day,
          med.timeToTake.hour,
          med.timeToTake.minute,
        );

        final historyIndex = todaysHistory.indexWhere(
              (h) => h.medicineId == med.id,
        );

        if (historyIndex != -1) {
          final record = todaysHistory[historyIndex];
          generatedList.add(_TodayDose(
            medicine: med,
            scheduledTime: scheduledTime,
            status: record.status,
            historyRecord: record,
          ));
        } else {
          generatedList.add(_TodayDose(
            medicine: med,
            scheduledTime: scheduledTime,
            status: DoseStatus.PENDING,
          ));
        }
      }
    }

    generatedList.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    return generatedList;
  }

  // --- HÀM XỬ LÝ CRUD (Thêm/Sửa/Xóa) ---

  Future<void> _navigateToEditScreen(Medicine medToEdit) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddMedicineScreen(existingMedicine: medToEdit),
      ),
    );
    if (result != null) {
      _refreshData();
    }
  }

  Future<void> _navigateToAddNewScreen() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddMedicineScreen()),
    );
    if (result != null) {
      _refreshData();
      // TODO: Lên lịch thông báo cho 'result' (là Medicine) ở đây
    }
  }

  void _deleteMedicine(String id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Xác nhận Xóa"),
        content: const Text("Bạn có chắc muốn xóa đơn thuốc này? Toàn bộ lịch sử của nó cũng sẽ bị xóa."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Hủy"),
          ),
          TextButton(
            onPressed: () async {
              await dbHelper.deleteMedicine(id);
              Navigator.pop(ctx);
              _refreshData();
              // TODO: Hủy tất cả thông báo đã lên lịch cho 'id' này
            },
            child: const Text("Xóa", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // --- HÀM XỬ LÝ SWITCH (Đã uống) ---
  Future<void> _onToggleSwitch(bool val, _TodayDose dose) async {
    final now = DateTime.now();

    if (val == true) {
      // Đánh dấu LÀ ĐÃ UỐNG
      DoseHistory? recordToSave;
      if (dose.status == DoseStatus.PENDING) {
        recordToSave = DoseHistory(
          medicineId: dose.medicine.id,
          scheduledTime: dose.scheduledTime,
          status: DoseStatus.TAKEN,
          actualTakenTime: now,
        );
        await dbHelper.addDoseHistory(recordToSave);

      } else if (dose.status == DoseStatus.MISSED) {
        recordToSave = DoseHistory(
          historyId: dose.historyRecord!.historyId,
          medicineId: dose.medicine.id,
          scheduledTime: dose.scheduledTime,
          status: DoseStatus.TAKEN,
          actualTakenTime: now,
        );
        await dbHelper.updateDoseHistory(recordToSave);
      }

      // Gửi thông báo tức thì
      if (recordToSave != null && mounted) {
        final timeString = DateFormat('HH:mm').format(now);
        // await NotificationService.showInstantNotification(
        //   "✅ Đã uống thuốc",
        //   "Bạn vừa uống ${dose.medicine.name} lúc $timeString",
        // );
      }

    } else {
      // Đánh dấu LÀ CHƯA UỐNG (hủy)
      if (dose.status == DoseStatus.TAKEN) {
        await dbHelper.deleteDoseHistory(dose.historyRecord!.historyId!);
      }
    }

    _refreshData();
  }

  // --- BUILD WIDGETS ---

  @override
  Widget build(BuildContext context) {
    // --- (LOGIC THANH TIẾN ĐỘ) ---
    final int takenCount = _todaysDoses.where((d) => d.status == DoseStatus.TAKEN).length;
    final int totalDoses = _todaysDoses.length;
    final double percent = (totalDoses == 0) ? 0 : (takenCount / totalDoses);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),

      // =============================================
      // === BẮT ĐẦU SỬA TẠI ĐÂY ===
      // =============================================
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        title: const Text(
          "PERMED",
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [ // Bỏ 'const'
          // THÊM NÚT LỊCH SỬ
          IconButton(
            icon: const Icon(Icons.history, color: Colors.black54),
            tooltip: "Lịch sử",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const HistoryScreen()),
              );
            },
          ),

          // Giữ nguyên icon thông báo
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.notifications_none, color: Colors.black54),
          )
        ],
      ),
      // =============================================
      // === KẾT THÚC SỬA ===
      // =============================================

      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- (LỜI CHÀO) ---
            const Text(
              "Xin chào, Ryota 👋",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),

            // --- CẢNH BÁO BỎ LỠ (Yêu cầu của bạn) ---
            _buildMissedDoseWarning(), // <--- Đã Cải Thiện

            // --- (THANH TIẾN ĐỘ) ---
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Mức độ tuân thủ hôm nay",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text("${(percent * 100).toInt()}%"),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: percent,
                    color: Colors.blueAccent,
                    backgroundColor: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                    minHeight: 10,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            Text(
              "Lịch thuốc hôm nay:",
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),

            // --- DANH SÁCH THUỐC (Đã cập nhật) ---
            Expanded(
              child: _todaysDoses.isEmpty
                  ? const Center(
                child: Text("Không có lịch thuốc nào hôm nay."),
              )
                  : ListView.builder(
                itemCount: _todaysDoses.length,
                itemBuilder: (context, index) {
                  final dose = _todaysDoses[index];
                  final med = dose.medicine;
                  final timeString =
                  DateFormat('HH:mm').format(dose.scheduledTime);

                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    margin:
                    const EdgeInsets.symmetric(vertical: 8),
                    child: InkWell(
                      onTap: () {
                        _navigateToEditScreen(med);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 8.0),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _getColorForStatus(dose.status),
                            child: Icon(_getIconForStatus(dose.status),
                                color: Colors.white),
                          ),
                          title: Text(
                            med.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                              "Giờ: $timeString - Liều: ${med.dosage}"),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Chỉ cho phép bật/tắt liều của hôm nay
                              if (dose.scheduledTime.day == DateTime.now().day)
                                Switch(
                                  value: dose.status == DoseStatus.TAKEN,
                                  activeColor: Colors.green,
                                  onChanged: (val) {
                                    _onToggleSwitch(val, dose);
                                  },
                                ),
                              IconButton(
                                icon: const Icon(Icons.delete,
                                    color: Colors.redAccent),
                                onPressed: () {
                                  _deleteMedicine(med.id);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.blueAccent,
        onPressed: _navigateToAddNewScreen,
        child: const Icon(Icons.add),
      ),
    );
  }

  // --- WIDGET HELPER (ĐÃ CẢI THIỆN) ---
  Widget _buildMissedDoseWarning() {
    if (_missedDosesWarning.isEmpty) {
      return const SizedBox.shrink();
    }

    final warningsToShow = _missedDosesWarning.take(3).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(top: 8, bottom: 16),
      decoration: BoxDecoration(
        color: Colors.red[100],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "⚠️ Cảnh báo bỏ lỡ thuốc!",
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.red[800],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Bạn đã bỏ lỡ ${_missedDosesWarning.length} liều. Dưới đây là các liều gần nhất:",
            style: TextStyle(color: Colors.red[700], fontSize: 13),
          ),
          ...warningsToShow.map((dose) {
            // --- CẢI THIỆN: Tìm tên thuốc ---
            String medName = "Thuốc (đã xóa)";
            try {
              medName = _allMedicines.firstWhere(
                    (m) => m.id == dose.medicineId,
              ).name;
            } catch (e) {
              // Bỏ qua nếu không tìm thấy (do thuốc đã bị xóa)
            }

            return Text(
              "- $medName lúc ${DateFormat('HH:mm, dd/MM').format(dose.scheduledTime)}",
              style: TextStyle(color: Colors.red[700], fontSize: 13, fontWeight: FontWeight.w500),
            );
          }),
        ],
      ),
    );
  }

  Color _getColorForStatus(DoseStatus status) {
    switch (status) {
      case DoseStatus.TAKEN:
        return Colors.green;
      case DoseStatus.MISSED:
        return Colors.red;
      case DoseStatus.PENDING:
        return Colors.blueAccent;
    }
  }

  IconData _getIconForStatus(DoseStatus status) {
    switch (status) {
      case DoseStatus.TAKEN:
        return Icons.check;
      case DoseStatus.MISSED:
        return Icons.close;
      case DoseStatus.PENDING:
        return Icons.notifications;
    }
  }
}