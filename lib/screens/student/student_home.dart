import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;

class StudentHome extends StatefulWidget {
  const StudentHome({super.key});

  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  final User? user = FirebaseAuth.instance.currentUser;
  final Color _darkBrown = const Color(0xFF513C2C);
  final Color _bgColor = const Color(0xFFF9F7F2);

  // ✅ NGROK LINK (Same as Admin App)
  final String _apiBaseUrl =
      "https://railway-hurray-uncurled.ngrok-free.dev/api";

  List<dynamic> _allViolations = [];
  List<dynamic> _allIncidents = [];
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _fetchMySqlData();
    // Auto-refresh data every 5 seconds to keep the app perfectly in sync
    _refreshTimer =
        Timer.periodic(const Duration(seconds: 5), (_) => _fetchMySqlData());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  // ✅ FETCH DATA DIRECTLY FROM MYSQL
  Future<void> _fetchMySqlData() async {
    try {
      final vRes = await http.get(
        Uri.parse(
            "$_apiBaseUrl/violations?v=${DateTime.now().millisecondsSinceEpoch}"),
        headers: {"ngrok-skip-browser-warning": "true"},
      );
      final iRes = await http.get(
        Uri.parse(
            "$_apiBaseUrl/incidents?v=${DateTime.now().millisecondsSinceEpoch}"),
        headers: {"ngrok-skip-browser-warning": "true"},
      );

      if (vRes.statusCode == 200 && iRes.statusCode == 200) {
        if (mounted) {
          setState(() {
            _allViolations = jsonDecode(vRes.body)['violations'] ?? [];
            _allIncidents = jsonDecode(iRes.body)['incidents'] ?? [];
          });
        }
      }
    } catch (e) {
      print("Error fetching MySQL Data: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: StreamBuilder<DocumentSnapshot>(
        // 1. GET PROFILE INFO (We keep this on Firebase to get the logged-in user's PDM-ID)
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user?.uid)
            .snapshots(),
        builder: (context, userSnapshot) {
          if (!userSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          var userData =
              userSnapshot.data!.data() as Map<String, dynamic>? ?? {};
          String name = userData['fullName'] ?? "Student";
          String studentID = userData['studentID'] ?? "No ID";
          String course = userData['course'] ?? "No Course";

          // 2. FILTER MYSQL DATA FOR THIS SPECIFIC STUDENT
          var myActiveViolations = _allViolations.where((v) {
            bool matchesId =
                (v['school_id'] == studentID || v['student_id'] == studentID);
            bool hasViolation = v['violation_type'] !=
                null; // If null, it means 'Cleared' in MySQL
            return matchesId && hasViolation;
          }).toList();

          var myReports = _allIncidents.where((i) {
            return i['user_id'] == studentID;
          }).toList();

          // 3. CALCULATE STATS
          int activeViolationsCount = myActiveViolations.length;
          int totalIReported = myReports.length;
          int pendingMyReports = myReports
              .where((d) => d['status'].toString().toLowerCase() == 'pending')
              .length;
          int myResolvedReports = myReports
              .where((d) =>
                  d['status'].toString().toLowerCase() == 'resolved' ||
                  d['status'].toString().toLowerCase() == 'approved')
              .length;
          int myAlertsCount = myReports.length;

          return SingleChildScrollView(
            padding: const EdgeInsets.only(
              top: 60,
              left: 25,
              right: 25,
              bottom: 30,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- HEADER (FIXED OVERFLOW) ---
                Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: _darkBrown,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.person,
                        color: Color(0xFFFFC107),
                        size: 35,
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            studentID,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            course,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: Colors.grey,
                      ),
                      onPressed: () => FirebaseAuth.instance.signOut().then(
                            (_) => Navigator.pushReplacementNamed(
                              context,
                              '/login',
                            ),
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),

                Text(
                  "Welcome, ${name.split(' ')[0].toLowerCase()}",
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                  ),
                ),
                const Text(
                  "Here's an overview of your discipline record",
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 25),

                _buildActiveViolationCard(activeViolationsCount),
                const SizedBox(height: 25),

                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 15,
                  mainAxisSpacing: 15,
                  childAspectRatio: 1.4,
                  children: [
                    _statCard(
                      "Total Reports Sent",
                      totalIReported.toString(),
                      Colors.indigo,
                    ),
                    _statCard(
                      "Pending Approval",
                      pendingMyReports.toString(),
                      Colors.pink,
                    ),
                    _statCard(
                      "Resolved Offenses",
                      myResolvedReports.toString(),
                      Colors.green,
                    ),
                    _statCard(
                      "Alerts",
                      myAlertsCount.toString(),
                      Colors.red,
                    ),
                  ],
                ),

                const SizedBox(height: 35),
                const Text(
                  "Recent Records",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 15),

                if (myActiveViolations.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        "No violation records found on your ID.",
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: myActiveViolations.length,
                    itemBuilder: (context, index) =>
                        _buildViolationItem(myActiveViolations[index]),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActiveViolationCard(int count) {
    bool isClear = count == 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: isClear ? const Color(0xFFEFFFF4) : const Color(0xFFFFF1F1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isClear ? Colors.green.shade200 : Colors.red.shade200,
          width: 2,
        ),
      ),
      child: Column(
        children: [
          Icon(
            isClear ? Icons.check_circle_outline : Icons.warning_amber_rounded,
            color: isClear ? Colors.green : Colors.red,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            isClear ? "Clean Record" : "Active Violation",
            style: TextStyle(
              color: isClear ? Colors.green.shade900 : Colors.red.shade900,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (!isClear)
            Text(
              "You have $count recorded offenses",
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  // ✅ REFACTORED to parse MySQL Data Map instead of Firebase DocumentSnapshot
  Widget _buildViolationItem(Map<String, dynamic> data) {
    String type = data['violation_type'] ?? "Violation";
    String desc = data['description'] ?? "No details provided.";

    // Parse MySQL Date format safely
    String formattedDate = "N/A";
    if (data['date_recorded'] != null) {
      DateTime? parsed = DateTime.tryParse(data['date_recorded'].toString());
      if (parsed != null) {
        formattedDate = DateFormat('MMM d, yyyy').format(parsed);
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 6,
              decoration: const BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(15),
                  bottomLeft: Radius.circular(15),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          type,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          formattedDate,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      desc,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                val,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                width: 35,
                height: 4,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
