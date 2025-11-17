import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:intl/intl.dart'; // Cần thiết cho các hàm query ngày tháng

// Import 2 file model
import '../models/medicine.dart';
import '../models/dose_history.dart';

class DatabaseHelper {
  // Tên của file database
  static const _databaseName = "permed.db";
  // Phiên bản database, tăng lên 1 mỗi khi bạn thay đổi cấu trúc bảng
  static const _databaseVersion = 1;

  // --- Tên Bảng và Tên Cột ---

  // Bảng 1: Đơn thuốc
  static const tableMedicines = 'medicines';
  static const colId = 'id';
  static const colName = 'name';
  static const colDosage = 'dosage'; // Liều lượng
  static const colTime = 'timeToTake'; // Giờ uống (lưu dạng "HH:mm")
  static const colDays = 'treatmentDays'; // Số ngày điều trị
  static const colStartDate = 'startDate'; // Ngày bắt đầu (lưu dạng "yyyy-MM-dd")

  // Bảng 2: Lịch sử uống
  static const tableDoseHistory = 'dose_history';
  static const colHistoryId = 'historyId'; // ID tự tăng của lịch sử
  static const colMedId = 'medicineId'; // Khóa ngoại, liên kết với 'medicines.id'
  static const colScheduledTime = 'scheduledTime'; // Giờ dự kiến uống (lưu "yyyy-MM-dd HH:mm:ss")
  static const colStatus = 'status'; // Trạng thái ("TAKEN", "MISSED")
  static const colActualTime = 'actualTakenTime'; // Giờ thực tế đã uống (lưu "yyyy-MM-dd HH:mm:ss")

  // --- Khởi tạo Singleton ---
  DatabaseHelper._privateConstructor();
  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  // Hàm khởi tạo, mở database (hoặc tạo mới nếu chưa có)
  _initDatabase() async {
    Directory documentsDirectory = await getApplicationDocumentsDirectory();
    String path = join(documentsDirectory.path, _databaseName);

    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate, // Hàm này sẽ chạy khi database được tạo lần đầu
    );
  }

  // --- Hàm tạo Bảng ---
  Future _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableMedicines (
        $colId TEXT PRIMARY KEY,
        $colName TEXT NOT NULL,
        $colDosage TEXT NOT NULL,
        $colTime TEXT NOT NULL,
        $colDays INTEGER NOT NULL,
        $colStartDate TEXT NOT NULL
      )
      ''');

    await db.execute('''
      CREATE TABLE $tableDoseHistory (
        $colHistoryId INTEGER PRIMARY KEY AUTOINCREMENT,
        $colMedId TEXT NOT NULL,
        $colScheduledTime TEXT NOT NULL,
        $colStatus TEXT NOT NULL,
        $colActualTime TEXT, 
        FOREIGN KEY ($colMedId) REFERENCES $tableMedicines ($colId) ON DELETE CASCADE
      )
      ''');
  }

  // --- HÀM CRUD (Thêm, Đọc, Sửa, Xóa) ---

  // === Bảng MEDICINES ===

  // Thêm một thuốc mới
  Future<int> addMedicine(Medicine med) async {
    Database db = await instance.database;
    // Dùng toMap() để chuyển object thành Map
    return await db.insert(tableMedicines, med.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace); // Ghi đè nếu ID đã tồn tại
  }

  // Sửa một thuốc
  Future<int> updateMedicine(Medicine med) async {
    Database db = await instance.database;
    return await db.update(
      tableMedicines,
      med.toMap(),
      where: '$colId = ?', // Tìm thuốc theo ID
      whereArgs: [med.id],
    );
  }

  // Xóa một thuốc
  Future<int> deleteMedicine(String id) async {
    Database db = await instance.database;
    return await db.delete(
      tableMedicines,
      where: '$colId = ?', // Tìm thuốc theo ID
      whereArgs: [id],
    );
  }

  // Lấy tất cả thuốc
  Future<List<Medicine>> getAllMedicines() async {
    Database db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query(tableMedicines);

    // Chuyển List<Map> thành List<Medicine>
    return List.generate(maps.length, (i) {
      return Medicine.fromMap(maps[i]);
    });
  }

  // === Bảng DOSE_HISTORY ===

  // Thêm một bản ghi lịch sử
  Future<int> addDoseHistory(DoseHistory history) async {
    Database db = await instance.database;
    return await db.insert(tableDoseHistory, history.toMap());
  }

  // Lấy lịch sử của một ngày cụ thể (ví dụ: hôm nay)
  Future<List<DoseHistory>> getHistoryByDay(DateTime day) async {
    Database db = await instance.database;
    // Định dạng ngày để so sánh (chỉ lấy phần yyyy-MM-dd)
    String dayString = DateFormat('yyyy-MM-dd').format(day);

    final List<Map<String, dynamic>> maps = await db.query(
      tableDoseHistory,
      where: "strftime('%Y-%m-%d', $colScheduledTime) = ?",
      whereArgs: [dayString],
      orderBy: '$colScheduledTime ASC', // Sắp xếp cũ nhất lên đầu
    );

    return List.generate(maps.length, (i) {
      return DoseHistory.fromMap(maps[i]);
    });
  }

  // Lấy TẤT CẢ các liều đã bỏ lỡ (MISSED)
  Future<List<DoseHistory>> getAllMissedDoses() async {
    Database db = await instance.database;

    final List<Map<String, dynamic>> maps = await db.query(
      tableDoseHistory,
      where: '$colStatus = ?',
      whereArgs: [DoseStatus.MISSED.name], // "MISSED"
      orderBy: '$colScheduledTime DESC', // Mới nhất lên đầu
    );

    return List.generate(maps.length, (i) {
      return DoseHistory.fromMap(maps[i]);
    });
  }

  // Lấy 1 bản ghi lịch sử cụ thể
  Future<DoseHistory?> getHistoryForDose(String medId, DateTime scheduledTime) async {
    Database db = await instance.database;
    final String timeString = DateFormat('yyyy-MM-dd HH:mm:ss').format(scheduledTime);

    final List<Map<String, dynamic>> maps = await db.query(
      tableDoseHistory,
      where: '$colMedId = ? AND $colScheduledTime = ?',
      whereArgs: [medId, timeString],
    );

    if (maps.isNotEmpty) {
      return DoseHistory.fromMap(maps.first);
    }
    return null;
  }

  // Cập nhật trạng thái của 1 liều
  Future<int> updateDoseHistory(DoseHistory history) async {
    Database db = await instance.database;
    return await db.update(
      tableDoseHistory,
      history.toMap(),
      where: '$colHistoryId = ?',
      whereArgs: [history.historyId],
    );
  }

  // Xóa 1 bản ghi lịch sử (dùng khi "bỏ uống")
  Future<int> deleteDoseHistory(int historyId) async {
    Database db = await instance.database;
    return await db.delete(
      tableDoseHistory,
      where: '$colHistoryId = ?',
      whereArgs: [historyId],
    );
  }

  // Lấy toàn bộ lịch sử (dùng cho logic kiểm tra bỏ lỡ)
  Future<List<DoseHistory>> getAllHistory() async {
    Database db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query(tableDoseHistory);
    return List.generate(maps.length, (i) => DoseHistory.fromMap(maps[i]));
  }

  // --- HÀM MỚI ĐỂ LẤY LỊCH SỬ THEO TUẦN (ĐÃ BỔ SUNG) ---

  // Lấy lịch sử trong một khoảng ngày
  Future<List<DoseHistory>> getHistoryByDateRange(DateTime start, DateTime end) async {
    Database db = await instance.database;

    // Định dạng ngày giờ về 00:00:00 của ngày bắt đầu
    // và 23:59:59 của ngày kết thúc
    String startTime = DateFormat('yyyy-MM-dd 00:00:00').format(start);
    String endTime = DateFormat('yyyy-MM-dd 23:59:59').format(end);

    final List<Map<String, dynamic>> maps = await db.query(
      tableDoseHistory,
      where: '$colScheduledTime BETWEEN ? AND ?', // Dùng "BETWEEN"
      whereArgs: [startTime, endTime],
      orderBy: '$colScheduledTime DESC', // Mới nhất lên đầu
    );

    return List.generate(maps.length, (i) => DoseHistory.fromMap(maps[i]));
  }

} // Kết thúc class DatabaseHelper