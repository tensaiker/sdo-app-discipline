import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';

class ReportIncident extends StatefulWidget {
  const ReportIncident({super.key});

  @override
  State<ReportIncident> createState() => _ReportIncidentState();
}

class _ReportIncidentState extends State<ReportIncident> {
  final _detailsController = TextEditingController();

  // Variables to hold autofilled reporter data
  String _myStudentID = "Loading...";
  String _myFullName = "Loading...";

  String? _selectedViolation;
  DateTime? _pickedDate;
  File? _imageFile;
  bool _isSubmitting = false;

  final Color _darkBrown = const Color(0xFF4A3424);
  final Color _bgColor = const Color(0xFFF9F7F2);

  // Cloudinary Config
  final String _cloudName = "dnk4oieux";
  final String _uploadPreset = "pdm_preset";

  @override
  void initState() {
    super.initState();
    _loadReporterData(); // Autofill data as soon as the screen opens
  }

  // ✅ FETCH CURRENT USER INFO FROM FIREBASE FOR AUTOFILL
  Future<void> _loadReporterData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        DocumentSnapshot doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          if (mounted) {
            setState(() {
              _myStudentID = doc['studentID'] ?? "N/A";
              _myFullName = doc['fullName'] ?? "Unknown Student";
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Error loading profile: $e");
    }
  }

  Future<void> _pickImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (pickedFile != null) {
      setState(() => _imageFile = File(pickedFile.path));
    }
  }

  Future<String?> _uploadToCloudinary(File file) async {
    try {
      final url =
          Uri.parse("https://api.cloudinary.com/v1_1/$_cloudName/image/upload");
      var request = http.MultipartRequest("POST", url);
      request.fields['upload_preset'] = _uploadPreset;
      request.files.add(await http.MultipartFile.fromPath('file', file.path));
      var response = await request.send();
      if (response.statusCode == 200) {
        var responseData = await response.stream.toBytes();
        var jsonResponse = jsonDecode(String.fromCharCodes(responseData));
        return jsonResponse['secure_url'];
      }
    } catch (e) {
      debugPrint("Cloudinary Error: $e");
    }
    return null;
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: _darkBrown,
              onPrimary: Colors.white,
              onSurface: _darkBrown,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _pickedDate) {
      setState(() => _pickedDate = picked);
    }
  }

  Future<void> _submitReport() async {
    FocusScope.of(context).unfocus();

    // Validation: Checking fields
    if (_selectedViolation == null ||
        _detailsController.text.trim().isEmpty ||
        _pickedDate == null ||
        _imageFile == null) {
      _showSnackBar("Please fill out all fields and provide evidence.");
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      // 1. Upload to Cloudinary
      String? imageUrl = await _uploadToCloudinary(_imageFile!);
      if (imageUrl == null) throw Exception("Image upload failed.");

      // MySQL standard date format
      String mysqlDate = DateFormat('yyyy-MM-dd').format(_pickedDate!);

      // 2. SAVE TO FIREBASE (Student's App History)
      await FirebaseFirestore.instance.collection('violations').add({
        'reporterID': _myStudentID,
        'reporterName': _myFullName,
        'involvedStudentID': _myStudentID,
        'type': _selectedViolation,
        'description': _detailsController.text.trim(),
        'date': mysqlDate,
        'evidenceUrl': imageUrl,
        'status': 'pending',
        'isRead': false,
        'timestamp': FieldValue.serverTimestamp(),
      });

      // 3. SYNC TO MYSQL (Matched to ApiService Method #9)
      // We pass 5 arguments: studentId, reporterName, violationName, description, imageUrl
      bool success = await ApiService().sendIncidentToAdmin(
        studentId: _myStudentID,
        reporterName: _myFullName,
        violationName: _selectedViolation!,
        description: _detailsController.text.trim(),
        imageUrl: imageUrl,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (success) {
        _showSnackBar("Reported successfully!", isSuccess: true);

        // ✅ THE FINAL BLACK SCREEN FIX:
        // Navigator.pop(context) is the safest way to exit a screen
        // without crashing the underlying home page.
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.of(context).pop();
          }
        });
      } else {
        _showSnackBar("Synced to Firebase, but MySQL failed. Check server.");
      }
    } catch (e) {
      if (mounted) setState(() => _isSubmitting = false);
      _showSnackBar("Error: $e");
    }
  }

  void _showSnackBar(String msg, {bool isSuccess = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isSuccess ? Colors.green : Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: BackButton(color: _darkBrown)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 25.0, vertical: 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Report Incident',
                  style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: _darkBrown)),
              const SizedBox(height: 10),
              Text('Your profile details will be included automatically.',
                  style: TextStyle(color: Colors.grey.shade600)),
              const SizedBox(height: 30),

              // AUTOFILL DISPLAY (Read-Only Info)
              Container(
                padding: const EdgeInsets.all(18),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Reporting as:",
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 5),
                    Text("$_myFullName ($_myStudentID)",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _darkBrown,
                            fontSize: 16)),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              DropdownButtonFormField<String>(
                value: _selectedViolation,
                decoration: _inputDecoration("Type of Violation"),
                items: [
                  'Bullying',
                  'Vandalism',
                  'Cheating',
                  'Uniform Violation',
                  'Smoking',
                  'Alcohol'
                ]
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (val) => setState(() => _selectedViolation = val),
              ),
              const SizedBox(height: 20),

              GestureDetector(
                onTap: () => _selectDate(context),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_pickedDate == null
                          ? "Date of Incident"
                          : DateFormat('MMMM d, yyyy').format(_pickedDate!)),
                      Icon(Icons.calendar_today, color: _darkBrown, size: 20),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 180,
                  width: double.infinity,
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.grey.shade300)),
                  child: _imageFile != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(15),
                          child: Image.file(_imageFile!, fit: BoxFit.cover))
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                              Icon(Icons.camera_alt_outlined,
                                  color: _darkBrown, size: 40),
                              const SizedBox(height: 10),
                              const Text("Upload Evidence (Photo)",
                                  style: TextStyle(fontWeight: FontWeight.w600))
                            ]),
                ),
              ),
              const SizedBox(height: 20),

              TextField(
                  controller: _detailsController,
                  maxLines: 4,
                  decoration: _inputDecoration("Describe what happened...")),
              const SizedBox(height: 40),

              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _darkBrown,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15))),
                  onPressed: _isSubmitting ? null : _submitReport,
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Submit Report',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.all(18),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _darkBrown, width: 2)));
  }
}
