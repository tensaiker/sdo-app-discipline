import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'constants.dart'; // Ensure ApiConstants.baseUrl is set to your Ngrok link

class ApiService {
  // 1. LOGIN STUDENT
  Future<Map<String, dynamic>?> loginStudent(String studentId) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/student-login');
    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "ngrok-skip-browser-warning": "true",
        },
        body: jsonEncode({"student_id": studentId}),
      );
      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (e) {
      debugPrint("Login Error: $e");
      return null;
    }
  }

  // 2. SEND VIOLATION (Direct to violation_records table)
  Future<bool> sendViolationToAdmin({
    required String studentId,
    required String type,
    required String desc,
    required String status,
    String? imageUrl,
  }) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/violations');
    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "ngrok-skip-browser-warning": "true"
        },
        body: jsonEncode({
          "student_id": studentId,
          "violation_type": type,
          "description": desc,
          "status": status,
          "image_url": imageUrl,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Send Violation Error: $e");
      return false;
    }
  }

  // 3. SYNC INCIDENT STATUS (Update status in incident_reports)
  Future<bool> updateIncidentStatusToWeb({
    required String reporterId,
    required String desc,
    required String newStatus,
  }) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/update-incident');
    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "ngrok-skip-browser-warning": "true"
        },
        body: jsonEncode({
          "user_id": reporterId,
          "violation_details": desc,
          "status": newStatus
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Update Incident Status Error: $e");
      return false;
    }
  }

  // 4. FETCH VIOLATIONS
  Future<List<dynamic>> fetchViolations() async {
    final url = Uri.parse('${ApiConstants.baseUrl}/violations');
    try {
      final response = await http.get(url, headers: {
        "ngrok-skip-browser-warning": "true",
        "Cache-Control": "no-cache"
      });
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded['violations'] ?? [];
      }
      return [];
    } catch (e) {
      debugPrint("Fetch Violations Error: $e");
      return [];
    }
  }

  // 5. CLEAR VIOLATION
  Future<bool> clearViolation(String studentId) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/clear-violation');
    try {
      final response = await http.post(url,
          headers: {
            "Content-Type": "application/json",
            "ngrok-skip-browser-warning": "true"
          },
          body: jsonEncode({"student_id": studentId}));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Clear Violation Error: $e");
      return false;
    }
  }

  // 6. DASHBOARD STATS
  Future<Map<String, dynamic>?> fetchDashboardStats() async {
    final url = Uri.parse('${ApiConstants.baseUrl}/dashboard-stats');
    try {
      final response = await http.get(url, headers: {
        "ngrok-skip-browser-warning": "true",
        "Cache-Control": "no-cache"
      });
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded;
      }
      return null;
    } catch (e) {
      debugPrint("Dashboard Stats Error: $e");
      return null;
    }
  }

  // 7. FETCH INCIDENTS
  Future<List<dynamic>> fetchIncidents() async {
    final url = Uri.parse('${ApiConstants.baseUrl}/incidents');
    try {
      final response = await http.get(url, headers: {
        "ngrok-skip-browser-warning": "true",
        "Cache-Control": "no-cache"
      });
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded['incidents'] ?? [];
      }
      return [];
    } catch (e) {
      debugPrint("Fetch Incidents Error: $e");
      return [];
    }
  }

  // 8. FETCH HANDBOOK
  Future<List<dynamic>> fetchHandbook() async {
    final url = Uri.parse('${ApiConstants.baseUrl}/handbook');
    try {
      final response = await http.get(url, headers: {
        "ngrok-skip-browser-warning": "true",
        "Cache-Control": "no-cache"
      });
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded['policies'] ?? [];
      }
      return [];
    } catch (e) {
      debugPrint("Fetch Handbook Error: $e");
      return [];
    }
  }

  // 9. SEND INCIDENT REPORT TO MYSQL (MATCHED TO REPORT SCREEN)
  Future<bool> sendIncidentToAdmin({
    required String studentId,
    required String reporterName,
    required String violationName,
    required String description,
    required String imageUrl,
  }) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/incidents');
    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "ngrok-skip-browser-warning": "true"
        },
        body: jsonEncode({
          "user_id": studentId,
          "reporter_name": reporterName,
          "violation_category": violationName,
          "violation_details": description,
          "evidence_url": imageUrl,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Send Incident Error: $e");
      return false;
    }
  }

  // 10. TOGGLE STUDENT STATUS
  Future<bool> toggleStudentStatus(String studentId, String newStatus) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/activate-student');
    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "ngrok-skip-browser-warning": "true"
        },
        body: jsonEncode({"student_id": studentId, "status": newStatus}),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Toggle Status Error: $e");
      return false;
    }
  }

  // 11. FETCH NOTIFICATIONS
  Future<List<dynamic>> fetchNotifications(String studentId) async {
    final url = Uri.parse(
        '${ApiConstants.baseUrl}/notifications?student_id=$studentId');
    try {
      final response = await http.get(url, headers: {
        "ngrok-skip-browser-warning": "true",
        "Cache-Control": "no-cache"
      });
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded['notifications'] ?? [];
      }
      return [];
    } catch (e) {
      debugPrint("Fetch Notifications Error: $e");
      return [];
    }
  }

  // ==========================================
  // NEW SYNCED HANDBOOK METHODS FOR MYSQL
  // ==========================================

  // 12. ADD HANDBOOK POLICY
  Future<bool> addHandbookPolicy(Map<String, dynamic> data) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/handbook');
    try {
      final response = await http.post(url,
          headers: {
            "Content-Type": "application/json",
            "ngrok-skip-browser-warning": "true"
          },
          body: jsonEncode(data));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Add Handbook Policy Error: $e");
      return false;
    }
  }

  // 13. UPDATE HANDBOOK POLICY (For Editing)
  Future<bool> updateHandbookPolicy(int id, Map<String, dynamic> data) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/handbook/$id');
    try {
      final response = await http.put(url,
          headers: {
            "Content-Type": "application/json",
            "ngrok-skip-browser-warning": "true"
          },
          body: jsonEncode(data));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Update Handbook Policy Error: $e");
      return false;
    }
  }

  // 14. DELETE HANDBOOK POLICY
  Future<bool> deleteHandbookPolicy(int id) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/handbook/$id');
    try {
      final response = await http
          .delete(url, headers: {"ngrok-skip-browser-warning": "true"});
      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Delete Handbook Policy Error: $e");
      return false;
    }
  }
}
