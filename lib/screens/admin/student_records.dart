import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';

const Map<String, String> _pdmCourseMap = {
  'BSENTREP': 'BS Entrepreneurship',
  'BSIT': 'BS Information Technology',
  'BSCS': 'BS Computer Science',
  'BSHM': 'BS Hospitality Management',
  'BSTM': 'BS Tourism Management',
  'BSOA': 'BS Office Administration',
  'BECED': 'BS Early Childhood Education',
  'BTLED': 'BT Livelihood Education',
};

class StudentRecords extends StatefulWidget {
  const StudentRecords({super.key});

  @override
  State<StudentRecords> createState() => _StudentRecordsState();
}

class _StudentRecordsState extends State<StudentRecords> {
  final Color _darkBrown = const Color(0xFF513C2C);
  final Color _yellow = const Color(0xFFFFC107);
  final Color _bgColor = const Color(0xFFF9F7F2);

  bool _isSyncing = false;
  bool _isLoadingData = true;
  String _searchQuery = "";
  String _selectedCourse = "All";

  List<dynamic> _globalStudentsData = [];
  Timer? _authRefreshTimer;

  final String _apiBaseUrl =
      "https://railway-hurray-uncurled.ngrok-free.dev/api";
  final List<String> _courseFilters = ["All", ..._pdmCourseMap.keys];

  @override
  void initState() {
    super.initState();
    _fetchStudentsFromMySQL();

    _authRefreshTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _fetchStudentsFromMySQL(isSilent: true);
    });
  }

  @override
  void dispose() {
    _authRefreshTimer?.cancel();
    super.dispose();
  }

  String _getCourseFullName(String? input) {
    if (input == null || input.isEmpty) return "N/A";
    String key = input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    return _pdmCourseMap[key] ?? input;
  }

  void _showSnackBar(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(msg),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _fetchStudentsFromMySQL({bool isSilent = false}) async {
    if (mounted && !isSilent) setState(() => _isLoadingData = true);
    try {
      final response = await http.get(
        Uri.parse(
            "$_apiBaseUrl/students?v=${DateTime.now().millisecondsSinceEpoch}"),
        headers: {
          "ngrok-skip-browser-warning": "true",
          "Cache-Control": "no-cache"
        },
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && mounted) {
          setState(() {
            _globalStudentsData = data['students'];
            _isLoadingData = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  Future<void> _toggleAccount(
      String mysqlId, String schoolId, String targetStatus) async {
    try {
      bool newIsActive = targetStatus == 'Approved';
      String idToSend = mysqlId.isNotEmpty ? mysqlId : schoolId;

      final response = await http.post(
        Uri.parse("$_apiBaseUrl/activate-student"),
        headers: {
          "Content-Type": "application/json",
          "ngrok-skip-browser-warning": "true"
        },
        body: jsonEncode({"student_id": idToSend, "status": targetStatus}),
      );

      if (response.statusCode == 200) {
        _showSnackBar(
            newIsActive
                ? "Student moved to Active"
                : "Student moved to Inactive",
            newIsActive ? Colors.green : Colors.orange);

        await _fetchStudentsFromMySQL();

        try {
          var query = await FirebaseFirestore.instance
              .collection('users')
              .where('studentID', isEqualTo: schoolId)
              .get();

          if (query.docs.isNotEmpty) {
            await query.docs.first.reference.update({
              'isActive': newIsActive,
              'status': targetStatus,
            });
          }
        } catch (firebaseError) {
          print("Firebase Sync Skipped: $firebaseError");
        }
      } else {
        _showSnackBar("Server failed to update.", Colors.red);
      }
    } catch (e) {
      _showSnackBar("Connection Error: $e", Colors.red);
    }
  }

  Future<void> _importCSV() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
          type: FileType.custom, allowedExtensions: ['csv'], withData: true);
      if (result != null && result.files.first.bytes != null) {
        setState(() => _isSyncing = true);
        final String fileData = utf8.decode(result.files.first.bytes!);
        List<List<dynamic>> csvTable =
            const CsvToListConverter().convert(fileData);
        if (csvTable.length < 2) throw "CSV is empty or missing headers.";

        List<String> headers =
            csvTable[0].map((e) => e.toString().trim()).toList();
        List<Map<String, dynamic>> studentsJson = [];
        for (int i = 1; i < csvTable.length; i++) {
          Map<String, dynamic> rowData = {};
          for (int j = 0; j < headers.length; j++) {
            if (j < csvTable[i].length) rowData[headers[j]] = csvTable[i][j];
          }
          studentsJson.add(rowData);
        }

        final response = await http
            .post(
              Uri.parse("$_apiBaseUrl/students/bulk-register"),
              headers: {
                "Content-Type": "application/json",
                "ngrok-skip-browser-warning": "true",
                "Accept": "application/json"
              },
              body: jsonEncode({"students": studentsJson}),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final resData = jsonDecode(response.body);
          if (resData['success'] == true) {
            _showSnackBar("Master List updated! (${resData['count']} imported)",
                Colors.green);
            await _fetchStudentsFromMySQL();
          } else
            throw resData['error'] ?? "Unknown Server Error";
        } else
          throw "Server returned ${response.statusCode}";
      }
    } catch (e) {
      _showSnackBar("Import Error: $e", Colors.red);
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: _bgColor,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          title: Text("Student Records",
              style: TextStyle(
                  color: _darkBrown,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          actions: [
            _isSyncing
                ? const Center(
                    child: Padding(
                        padding: EdgeInsets.all(15),
                        child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))))
                : IconButton(
                    icon: Icon(Icons.file_upload_outlined, color: _darkBrown),
                    onPressed: _importCSV,
                    tooltip: "Import CSV"),
          ],
          bottom: TabBar(
            labelColor: _darkBrown,
            unselectedLabelColor: Colors.grey,
            indicatorColor: _yellow,
            tabs: const [
              Tab(text: "Active"),
              Tab(text: "Pending"),
              Tab(text: "Inactive")
            ],
          ),
        ),
        body: Column(
          children: [
            _buildSearchAndFilter(),
            Expanded(
                child: TabBarView(children: [
              _buildFilteredList('active'),
              _buildFilteredList('pending'),
              _buildFilteredList('inactive')
            ])),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: TextField(
              onChanged: (val) =>
                  setState(() => _searchQuery = val.toLowerCase().trim()),
              decoration: InputDecoration(
                  hintText: "Search Name or ID...",
                  prefixIcon: const Icon(Icons.search, size: 20),
                  filled: true,
                  fillColor: _bgColor,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                  color: _bgColor, borderRadius: BorderRadius.circular(10)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCourse,
                  isExpanded: true,
                  style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black87,
                      fontWeight: FontWeight.bold),
                  items: _courseFilters
                      .map((c) => DropdownMenuItem(
                          value: c,
                          child: Text(
                              c == "All"
                                  ? "All Courses"
                                  : _getCourseFullName(c),
                              overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (val) => setState(() => _selectedCourse = val!),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredList(String filterType) {
    if (_isLoadingData && _globalStudentsData.isEmpty)
      return const Center(child: CircularProgressIndicator());

    List<Map<String, dynamic>> safeData = [];
    for (var s in _globalStudentsData) {
      if (s == null) continue;
      Map<String, dynamic> data = Map<String, dynamic>.from(s as Map);

      String rawStatus = (data['account_status'] ?? '').toString().trim();

      // ✅ THE FIX: Catch MySQL blank ENUM errors as Inactive so they never vanish
      if (rawStatus.isEmpty || rawStatus == 'null') {
        rawStatus = 'Inactive';
      }

      data['account_status'] = rawStatus;
      data['clean_status'] = rawStatus.toLowerCase();
      safeData.add(data);
    }

    List<Map<String, dynamic>> filteredList = [];
    if (filterType == 'active') {
      filteredList = safeData
          .where((s) => ['approved', 'active'].contains(s['clean_status']))
          .toList();
    } else if (filterType == 'pending') {
      filteredList =
          safeData.where((s) => s['clean_status'] == 'pending').toList();
    } else if (filterType == 'inactive') {
      filteredList = safeData
          .where((s) => !['approved', 'active', 'pending', 'unregistered']
              .contains(s['clean_status']))
          .toList();
    }

    if (_searchQuery.isNotEmpty) {
      filteredList = filteredList.where((s) {
        String name =
            "${s['first_name'] ?? ''} ${s['last_name'] ?? ''}".toLowerCase();
        String id =
            (s['school_id'] ?? s['student_id'] ?? "").toString().toLowerCase();
        return name.contains(_searchQuery) || id.contains(_searchQuery);
      }).toList();
    }

    if (_selectedCourse != "All") {
      String expected = _getCourseFullName(_selectedCourse).toUpperCase();
      filteredList = filteredList.where((s) {
        String dbCourse = (s['department_name'] ?? s['course'] ?? "")
            .toString()
            .toUpperCase();
        return dbCourse == expected ||
            dbCourse == _selectedCourse.toUpperCase();
      }).toList();
    }

    if (filteredList.isEmpty)
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(20),
              child: Text("No records found.",
                  style: TextStyle(color: Colors.grey))));

    return ListView.builder(
      padding: const EdgeInsets.all(15),
      itemCount: filteredList.length,
      itemBuilder: (context, index) => _buildStudentCard(filteredList[index]),
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> data) {
    String currentStatus =
        (data['account_status'] ?? 'Unregistered').toString();
    String cleanStatus = data['clean_status'];
    String fullName = "${data['first_name'] ?? ''} ${data['last_name'] ?? ''}"
        .trim()
        .toUpperCase();

    String mysqlId = (data['student_id'] ?? '').toString();
    String schoolId = (data['school_id'] ?? '').toString();
    String displayId = schoolId.isNotEmpty ? schoolId : mysqlId;

    String btnText = '';
    Color btnColor = Colors.grey;
    String targetStatus = 'Approved';

    if (cleanStatus == 'pending') {
      btnText = 'Approve';
      btnColor = Colors.blue;
      targetStatus = 'Approved';
    } else if (['approved', 'active'].contains(cleanStatus)) {
      btnText = 'Deactivate';
      btnColor = Colors.red;
      targetStatus = 'Inactive';
    } else {
      btnText = 'Activate';
      btnColor = Colors.green;
      targetStatus = 'Approved';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)
          ]),
      child: ListTile(
        leading: CircleAvatar(
            backgroundColor: _darkBrown.withOpacity(0.1),
            child: Icon(Icons.person, color: _darkBrown)),
        title: Text(fullName,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("ID: $displayId", style: const TextStyle(fontSize: 11)),
            const SizedBox(height: 2),
            Text("Status: $currentStatus",
                style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade600,
                    fontStyle: FontStyle.italic)),
          ],
        ),
        trailing: TextButton(
          onPressed: () => _toggleAccount(mysqlId, schoolId, targetStatus),
          child: Text(btnText,
              style: TextStyle(
                  color: btnColor, fontWeight: FontWeight.bold, fontSize: 12)),
        ),
      ),
    );
  }
}
