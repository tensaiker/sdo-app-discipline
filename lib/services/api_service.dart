import 'dart:convert';
import 'package:http/http.dart' as http;
import 'constants.dart'; // Ensure ApiConstants.baseUrl is correctly set to your IP or Ngrok link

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
          "ngrok-skip-browser-warning": "true", // Bypasses Ngrok warning page
        },
        body: jsonEncode({"student_id": studentId}),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        print("Login Failed: Status ${response.statusCode}");
        return null;
      }
    } catch (e) {
      print("Connection Error: $e");
      return null;
    }
  }

  // 2. SEND VIOLATION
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
          "Accept": "application/json",
          "ngrok-skip-browser-warning": "true",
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
      print("Send Violation Error: $e");
      return false;
    }
  }

  // 3. SYNC INCIDENT STATUS TO WEB ADMIN (MATCHED TO DB)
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
          "ngrok-skip-browser-warning": "true",
        },
        body: jsonEncode({
          "user_id": reporterId, // Matches 'user_id' in your MySQL DB
          "violation_details":
              desc, // Matches 'violation_details' in your MySQL DB
          "status": newStatus,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Incident Status Update Error: $e");
      return false;
    }
  }

  // 4. FETCH VIOLATIONS FROM MYSQL
  Future<List<dynamic>> fetchViolations() async {
    final url = Uri.parse('${ApiConstants.baseUrl}/violations');
    try {
      final response = await http.get(
        url,
        headers: {
          "Accept": "application/json",
          "ngrok-skip-browser-warning": "true",
          "Cache-Control": "no-cache" // Ensures fresh data
        },
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded['violations'];
      }
      return [];
    } catch (e) {
      print("Fetch Violations Error: $e");
      return [];
    }
  }

  // 5. CLEAR VIOLATION IN MYSQL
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
      print("Clear Violation Error: $e");
      return false;
    }
  }

  // 6. FETCH DASHBOARD STATS
  Future<Map<String, dynamic>?> fetchDashboardStats() async {
    final url = Uri.parse('${ApiConstants.baseUrl}/dashboard-stats');
    try {
      final response = await http.get(
        url,
        headers: {
          "Accept": "application/json",
          "ngrok-skip-browser-warning": "true",
          "Cache-Control": "no-cache" // Added cache block
        },
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded;
      }
      return null;
    } catch (e) {
      print("Fetch Dashboard Stats Error: $e");
      return null;
    }
  }

  // 7. FETCH INCIDENT REPORTS
  Future<List<dynamic>> fetchIncidents() async {
    final url = Uri.parse('${ApiConstants.baseUrl}/incidents');
    try {
      final response = await http.get(
        url,
        headers: {
          "Accept": "application/json",
          "ngrok-skip-browser-warning": "true",
          "Cache-Control": "no-cache" // Added cache block
        },
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded['incidents'];
      }
      return [];
    } catch (e) {
      print("Fetch Incidents Error: $e");
      return [];
    }
  }

  // 8. FETCH HANDBOOK POLICIES
  Future<List<dynamic>> fetchHandbook() async {
    final url = Uri.parse('${ApiConstants.baseUrl}/handbook');
    try {
      final response = await http.get(
        url,
        headers: {
          "Accept": "application/json",
          "ngrok-skip-browser-warning": "true",
          "Cache-Control": "no-cache" // Added cache block
        },
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true) return decoded['policies'];
      }
      return [];
    } catch (e) {
      print("Fetch Handbook Error: $e");
      return [];
    }
  }

  // 9. SEND INCIDENT REPORT TO MYSQL (MATCHED TO DB)
  Future<bool> sendIncidentToAdmin({
    required String reporterId,
    required String reporterName,
    required String type,
    required String desc,
    required String imageUrl,
  }) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/incidents');
    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "ngrok-skip-browser-warning": "true",
        },
        body: jsonEncode({
          "user_id": reporterId, // Matches 'user_id' in your MySQL DB
          "reporter_name":
              reporterName, // Matches 'reporter_name' in your MySQL DB
          "violation_category":
              type, // Matches 'violation_category' in your MySQL DB
          "violation_details":
              desc, // Matches 'violation_details' in your MySQL DB
          "evidence_url": imageUrl, // Matches 'evidence_url' in your MySQL DB
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Send Incident Error: $e");
      return false;
    }
  }

  // 10. TOGGLE STUDENT STATUS (Active <-> Inactive)
  Future<bool> toggleStudentStatus(String studentId, String newStatus) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/activate-student');
    try {
      final response = await http.post(
        url,
        headers: {
          "Content-Type": "application/json",
          "ngrok-skip-browser-warning": "true",
        },
        body: jsonEncode({
          "student_id": studentId,
          "status": newStatus, // This will pass 'Inactive' or 'Approved'
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("Toggle Status Error: $e");
      return false;
    }
  }
}
