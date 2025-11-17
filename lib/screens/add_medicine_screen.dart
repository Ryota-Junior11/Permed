import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart'; // Để tạo ID
import '../models/medicine.dart';
import '../utils/database_helper.dart'; // Import DB Helper

class AddMedicineScreen extends StatefulWidget {
  // Nhận thuốc (nếu là Sửa) hoặc null (nếu là Thêm)
  final Medicine? existingMedicine;

  // Xóa 'onAdd' vì chúng ta sẽ dùng Navigator.pop để trả dữ liệu
  const AddMedicineScreen({super.key, this.existingMedicine});

  @override
  _AddMedicineScreenState createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  // Lấy instance của DatabaseHelper
  final dbHelper = DatabaseHelper.instance;
  final _formKey = GlobalKey<FormState>(); // Dùng cho validation

  // Các controller
  final TextEditingController nameController = TextEditingController();
  final TextEditingController dosageController = TextEditingController();
  final TextEditingController daysController = TextEditingController();

  // Biến state
  DateTime? _selectedTime;
  DateTime? _selectedStartDate; // <-- Thêm state cho ngày bắt đầu

  bool get isEditing => widget.existingMedicine != null;

  @override
  void initState() {
    super.initState();
    // Nếu là "Sửa", điền thông tin cũ vào
    if (isEditing) {
      final med = widget.existingMedicine!;
      nameController.text = med.name;
      dosageController.text = med.dosage;
      daysController.text = med.treatmentDays.toString();
      _selectedTime = med.timeToTake;
      _selectedStartDate = med.startDate; // <-- Thêm
    } else {
      // Mặc định ngày bắt đầu là hôm nay nếu là "Thêm"
      _selectedStartDate = DateTime.now();
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    dosageController.dispose();
    daysController.dispose();
    super.dispose();
  }

  // Hàm chọn giờ (Giữ nguyên)
  Future<void> _pickTime() async {
    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: _selectedTime != null
          ? TimeOfDay.fromDateTime(_selectedTime!)
          : TimeOfDay.now(),
    );

    if (pickedTime != null) {
      final now = DateTime.now();
      setState(() {
        _selectedTime = DateTime(
          now.year,
          now.month,
          now.day,
          pickedTime.hour,
          pickedTime.minute,
        );
      });
    }
  }

  // --- HÀM MỚI: Chọn ngày bắt đầu ---
  Future<void> _pickStartDate() async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedStartDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2101),
    );

    if (pickedDate != null && pickedDate != _selectedStartDate) {
      setState(() {
        _selectedStartDate = pickedDate;
      });
    }
  }

  // --- HÀM XỬ LÝ LƯU (CẬP NHẬT LỚN) ---
  Future<void> _submitData() async {
    // 1. Kiểm tra validation cơ bản
    if (nameController.text.isEmpty ||
        dosageController.text.isEmpty ||
        daysController.text.isEmpty ||
        _selectedTime == null ||
        _selectedStartDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Vui lòng nhập đầy đủ thông tin")),
      );
      return;
    }

    final int? days = int.tryParse(daysController.text);
    if (days == null || days <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Số ngày điều trị không hợp lệ")),
      );
      return;
    }

    // 2. Tạo hoặc Cập nhật đối tượng Medicine
    final Medicine medToSave = Medicine(
      id: isEditing ? widget.existingMedicine!.id : const Uuid().v4(),
      name: nameController.text,
      dosage: dosageController.text,
      timeToTake: _selectedTime!,
      treatmentDays: days,
      startDate: _selectedStartDate!,
      taken: isEditing ? widget.existingMedicine!.taken : false,
    );

    try {
      // 3. Gọi Database
      if (isEditing) {
        await dbHelper.updateMedicine(medToSave);
      } else {
        await dbHelper.addMedicine(medToSave);
      }

      // 4. Trả về đối tượng đã lưu cho HomeScreen (để cập nhật UI)
      if (mounted) {
        Navigator.pop(context, medToSave);
      }
    } catch (e) {
      // Xử lý nếu có lỗi
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Lỗi khi lưu: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? "Sửa Thuốc" : "Thêm Thuốc Mới"),
        backgroundColor: Colors.blueAccent,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form( // Bọc trong Form
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              children: [
                // Tên thuốc
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: "Tên thuốc"),
                ),
                const SizedBox(height: 16),

                // Liều lượng
                TextFormField(
                  controller: dosageController,
                  decoration: const InputDecoration(labelText: "Liều lượng (ví dụ: 1 viên)"),
                ),
                const SizedBox(height: 16),

                // Số ngày
                TextFormField(
                  controller: daysController,
                  decoration: const InputDecoration(labelText: "Số ngày điều trị"),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
                const SizedBox(height: 20),

                // --- HÀNG CHỌN NGÀY VÀ GIỜ ---
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Nút chọn Giờ uống
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Giờ uống:", style: TextStyle(color: Colors.grey)),
                        TextButton(
                          onPressed: _pickTime,
                          child: Text(
                            _selectedTime == null
                                ? 'Chọn giờ'
                                : DateFormat('HH:mm').format(_selectedTime!),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    // Nút chọn Ngày bắt đầu
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Ngày bắt đầu:", style: TextStyle(color: Colors.grey)),
                        TextButton(
                          onPressed: _pickStartDate,
                          child: Text(
                            _selectedStartDate == null
                                ? 'Chọn ngày'
                                : DateFormat('dd/MM/yyyy').format(_selectedStartDate!),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 30),

                // Nút Lưu
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    minimumSize: const Size(double.infinity, 50),
                  ),
                  onPressed: _submitData,
                  child: const Text(
                    "Lưu Thuốc",
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}