import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:discipline/services/api_service.dart';

class ViolationManagement extends StatefulWidget {
  const ViolationManagement({super.key});

  @override
  State<ViolationManagement> createState() => _ViolationManagementState();
}

class _ViolationManagementState extends State<ViolationManagement> {
  int _view = 0; // 0 = List View, 1 = Add Form
  String _activeTab = "All Students";

  // Search & Course Filter States
  String _searchQuery = "";
  String _selectedCourse = "All Courses";
  final TextEditingController _searchController = TextEditingController();

  final List<String> _courses = [
    "All Courses",
    "BS Computer Science",
    "BS Information Technology",
    "BS Entrepreneurship",
    "BS Hospitality Management",
    "BS Tourism Management",
    "BS Office Administration",
    "BS Early Childhood Education",
    "BT Livelihood Education"
  ];

  // MySQL Data State
  List<dynamic> _studentsData = [];
  bool _isLoading = true;

  // Form Controllers
  final _idController = TextEditingController();
  final _nameController = TextEditingController();
  final _courseController = TextEditingController();
  final _descController = TextEditingController();
  String? _selectedViolation;

  // Background Data for Database
  String? _targetStudentUid;
  String? _gender;

  // Design Colors
  final Color _darkBrown = const Color(0xFF513C2C);
  final Color _bgColor = const Color(0xFFE5DCD3);
  final Color _cardColor = const Color(0xFFF9F7F2);

  @override
  void initState() {
    super.initState();
    _fetchDataFromMySQL();
  }

  Future<void> _fetchDataFromMySQL() async {
    setState(() => _isLoading = true);
    try {
      final data = await ApiService().fetchViolations();

      final Map<String, dynamic> uniqueStudents = {};
      for (var row in data) {
        final sid = row['student_id']?.toString() ?? '';
        if (sid.isEmpty) continue;
        if (!uniqueStudents.containsKey(sid)) {
          uniqueStudents[sid] = row;
        }
      }

      setState(() {
        _studentsData = uniqueStudents.values.toList();
        _isLoading = false;
      });
    } catch (e) {
      print("Error fetching MySQL data: $e");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _searchAndFill(String id) async {
    if (id.length < 5) return;

    var res = await FirebaseFirestore.instance
        .collection('users')
        .where('studentID', isEqualTo: id)
        .limit(1)
        .get();

    if (res.docs.isNotEmpty) {
      var d = res.docs.first.data();
      setState(() {
        _nameController.text = d['fullName'] ?? '';
        _courseController.text = d['course'] ?? '';
        _targetStudentUid = d['uid'];
        _gender = d['sex'];
      });
    } else {
      setState(() {
        _nameController.clear();
        _courseController.clear();
        _targetStudentUid = null;
        _gender = null;
      });
    }
  }

  Future<void> _saveViolation() async {
    if (_idController.text.isEmpty ||
        _selectedViolation == null ||
        _targetStudentUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid Student ID")),
      );
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('violations').add({
        'studentUid': _targetStudentUid,
        'studentID': _idController.text.trim(),
        'studentName': _nameController.text,
        'reporterID': _idController.text.trim(),
        'reporterName': _nameController.text.trim(),
        'course': _courseController.text,
        'gender': _gender ?? "N/A",
        'type': _selectedViolation,
        'description': _descController.text.trim(),
        'status': 'approved',
        'evidenceUrl': '',
        'timestamp': FieldValue.serverTimestamp(),
        'date': DateFormat('MMMM d, yyyy').format(DateTime.now()),
        'reporterUid': 'ADMIN_LOG',
      });

      await FirebaseFirestore.instance
          .collection('users')
          .doc(_targetStudentUid)
          .update({
        'activeViolation': _selectedViolation,
      });

      await ApiService().sendViolationToAdmin(
        studentId: _idController.text.trim(),
        type: _selectedViolation!,
        desc: _descController.text.trim(),
        status: 'Active',
      );

      _showSuccessSnackBar("Violation logged successfully!");
      _resetForm();
      _fetchDataFromMySQL();
    } catch (e) {
      print("Error saving violation: $e");
    }
  }

  void _resetForm() {
    _idController.clear();
    _nameController.clear();
    _courseController.clear();
    _descController.clear();
    setState(() {
      _selectedViolation = null;
      _targetStudentUid = null;
      _gender = null;
      _view = 0;
    });
  }

  void _showSuccessSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: _view == 0 ? _buildListView() : _buildFormView(),
    );
  }

  Widget _buildListView() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(15.0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 4)
                        ],
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.toLowerCase()),
                        decoration: const InputDecoration(
                          hintText: "Search ID or Name...",
                          prefixIcon: Icon(Icons.search),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 15),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  GestureDetector(
                    onTap: () => setState(() => _view = 1),
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: _darkBrown,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.add, color: Colors.white, size: 20),
                          Text(" Add",
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 4)
                  ],
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _selectedCourse,
                    icon: const Icon(Icons.filter_list),
                    items: _courses
                        .map((c) => DropdownMenuItem(
                            value: c,
                            child: Text(c,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500))))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedCourse = v!),
                  ),
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: ["All Students", "With Violations", "Clear Students"].map(
              (tab) {
                bool isActive = _activeTab == tab;
                return GestureDetector(
                  onTap: () => setState(() => _activeTab = tab),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: isActive ? _darkBrown : const Color(0xFFD2C1AF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      tab,
                      style: TextStyle(
                        color: isActive ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                );
              },
            ).toList(),
          ),
        ),
        const SizedBox(height: 15),
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            decoration: BoxDecoration(
              color: _cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 10)
              ],
            ),
            child: Column(
              children: [
                _buildTableHeader(),
                const Divider(height: 1),
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _buildMySQLDataList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMySQLDataList() {
    var filteredDocs = _studentsData.where((data) {
      var fName = (data['first_name'] ?? '').toString().toLowerCase();
      var lName = (data['last_name'] ?? '').toString().toLowerCase();
      var sID = (data['student_id'] ?? '').toString().toLowerCase();
      var course = (data['course'] ?? '');

      bool matchesSearch = fName.contains(_searchQuery) ||
          lName.contains(_searchQuery) ||
          sID.contains(_searchQuery);

      bool matchesCourse =
          _selectedCourse == "All Courses" || course == _selectedCourse;

      bool matchesTab = true;
      bool hasViolation = data['violation_type'] != null;
      if (_activeTab == "With Violations") {
        matchesTab = hasViolation;
      } else if (_activeTab == "Clear Students") {
        matchesTab = !hasViolation;
      }

      return matchesSearch && matchesCourse && matchesTab;
    }).toList();

    if (filteredDocs.isEmpty) {
      return const Center(
        child: Text(
          "No students found in this category.",
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchDataFromMySQL,
      child: ListView.builder(
        itemCount: filteredDocs.length,
        itemBuilder: (context, i) => _buildStudentRow(filteredDocs[i]),
      ),
    );
  }

  Widget _buildTableHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text("Student Information",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
          ),
          Expanded(
            flex: 2,
            child: Text("Violation",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
          ),
          Expanded(
            flex: 1,
            child: Text("Action",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentRow(Map<String, dynamic> data) {
    var fName = data['first_name'] ?? '';
    var lName = data['last_name'] ?? '';
    var fullName = "$fName $lName".trim();
    if (fullName.isEmpty) fullName = "Unknown Student";

    var sID = data['student_id'] ?? 'N/A';
    var course = data['course'] ?? 'N/A';

    var vType = data['violation_type'];
    bool hasViolation = vType != null && vType.toString().isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.black12, width: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fullName,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13)),
                Text(sID,
                    style: const TextStyle(fontSize: 10, color: Colors.grey)),
                Text(course,
                    style: const TextStyle(fontSize: 10, color: Colors.grey)),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(hasViolation ? vType : 'None',
                style: const TextStyle(fontSize: 12)),
          ),
          Expanded(
            flex: 1,
            child: Align(
              alignment: Alignment.centerRight,
              child: _buildActionButtons(data, hasViolation),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(Map<String, dynamic> data, bool hasViolation) {
    if (hasViolation) {
      return ElevatedButton(
        onPressed: () async {
          bool success = await ApiService().clearViolation(data['student_id']);

          if (!mounted) return;

          if (success) {
            _fetchDataFromMySQL();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text("Violation Cleared!"),
                  backgroundColor: Colors.green),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text("Failed to clear."),
                  backgroundColor: Colors.red),
            );
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF8DBB52),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
        child: const Text(
          "Clear",
          style: TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
        ),
      );
    }
    return const SizedBox();
  }

  Widget _buildFormView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15)
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Log New Violation",
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  IconButton(
                    onPressed: () => setState(() {
                      _view = 0;
                      _fetchDataFromMySQL();
                    }),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _label("Student ID"),
              TextField(
                  controller: _idController,
                  onChanged: _searchAndFill,
                  decoration: _inputDeco("Type ID (e.g. PDM-2023-000000)")),
              _label("Student Name"),
              TextField(
                  controller: _nameController,
                  readOnly: true,
                  decoration: _inputDeco("Auto-filled")),
              _label("Course"),
              TextField(
                  controller: _courseController,
                  readOnly: true,
                  decoration: _inputDeco("Auto-filled")),
              _label("Violation Type"),
              DropdownButtonFormField<String>(
                value: _selectedViolation,
                decoration: _inputDeco("Select"),
                items: [
                  "Bullying",
                  "Smoking",
                  "Cheating",
                  "Vandalism",
                  "Alcohol"
                ]
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedViolation = v),
              ),
              _label("Description"),
              TextField(
                  controller: _descController,
                  maxLines: 3,
                  decoration: _inputDeco("Details...")),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _saveViolation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _darkBrown,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text("Save Violation",
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 15, bottom: 5),
        child: Text(t,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      );

  InputDecoration _inputDeco(String h) => InputDecoration(
        hintText: h,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      );
}
