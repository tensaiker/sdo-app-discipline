import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:discipline/services/api_service.dart';

class LogViolationDialog extends StatefulWidget {
  const LogViolationDialog({super.key});
  @override
  State<LogViolationDialog> createState() => _LogViolationDialogState();
}

class _LogViolationDialogState extends State<LogViolationDialog> {
  final _idController = TextEditingController();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  String? _selectedViolation;
  String? _targetStudentUid;
  bool _isSearching = false;
  bool _isSaving = false;
  final Color _darkBrown = const Color(0xFF513C2C);

  @override
  void initState() {
    super.initState();
    _idController.addListener(() {
      if (_idController.text.length == 15) {
        _fetchStudentData(_idController.text);
      }
    });
  }

  Future<void> _fetchStudentData(String studentID) async {
    setState(() => _isSearching = true);
    var result = await FirebaseFirestore.instance
        .collection('users')
        .where('studentID', isEqualTo: studentID)
        .limit(1)
        .get();
    if (result.docs.isNotEmpty) {
      var userData = result.docs.first.data();
      setState(() {
        _nameController.text = userData['fullName'] ?? "";
        _targetStudentUid = userData['uid'];
      });
    }
    setState(() => _isSearching = false);
  }

  Future<void> _saveViolation() async {
    if (_targetStudentUid == null || _selectedViolation == null) {
      _showSnackBar("Please fill in valid details.", isError: true);
      return;
    }
    setState(() => _isSaving = true);
    try {
      // 1. SAVE TO FIREBASE VIOLATIONS COLLECTION
      await FirebaseFirestore.instance.collection('violations').add({
        'studentID': _idController.text.trim(),
        'reporterID': _idController.text.trim(),
        'reporterName': _nameController.text.trim(),
        'type': _selectedViolation,
        'description': _descController.text.trim(),
        'status': 'approved',
        'evidenceUrl': '',
        'timestamp': FieldValue.serverTimestamp(),
      });

      // 2. ✅ SAFELY UPDATE USER PROFILE (Does NOT touch 'status'!)
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_targetStudentUid)
          .update({
        'activeViolation': _selectedViolation,
      });

      // 3. SYNC TO WEB PORTAL (MySQL)
      await ApiService().sendViolationToAdmin(
        studentId: _idController.text.trim(),
        type: _selectedViolation!,
        desc: _descController.text.trim(),
        status: 'Active',
      );

      if (!mounted) return;
      Navigator.pop(context);
      _showSnackBar("Logged and synced successfully!", isError: false);
    } catch (e) {
      _showSnackBar("Error: $e", isError: true);
    } finally {
      setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Log New Violation",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 20),
            TextField(
                controller: _idController,
                decoration: InputDecoration(
                    labelText: "Student ID",
                    suffix: _isSearching
                        ? const CircularProgressIndicator()
                        : null)),
            TextField(
                controller: _nameController,
                readOnly: true,
                decoration: const InputDecoration(labelText: "Student Name")),
            DropdownButtonFormField<String>(
              value: _selectedViolation,
              items: [
                "Bullying",
                "Cheating",
                "Vandalism",
                "Uniform Violation",
                "Smoking"
              ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (val) => setState(() => _selectedViolation = val),
              decoration: const InputDecoration(labelText: "Type"),
            ),
            TextField(
                controller: _descController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: "Description")),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _darkBrown,
                  minimumSize: const Size(double.infinity, 50)),
              onPressed: _isSaving ? null : _saveViolation,
              child: _isSaving
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text("Save Violation",
                      style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
