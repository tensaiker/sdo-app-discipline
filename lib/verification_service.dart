import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class VerificationService {
  static const String _cloudName = "dnk4oieux";
  static const String _uploadPreset = "pdm_upload";

  // ✅ UPDATED: Pointing to the Node.js API tunnel
  static const String _apiBaseUrl =
      "https://railway-hurray-uncurled.ngrok-free.dev/api";

  Future<Map<String, dynamic>?> fetchMasterData({
    required File imageFile,
  }) async {
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      // 1. OCR: Read the text on the card
      final RecognizedText recognizedText = await textRecognizer.processImage(
        InputImage.fromFile(imageFile),
      );

      String scannedText = recognizedText.text;

      // REGEX: Case-insensitive and flexible with ID length
      RegExp pdmRegex = RegExp(r"PDM-?\d{4}-?(\d+)", caseSensitive: false);
      String? detectedID = pdmRegex.stringMatch(scannedText);

      if (detectedID == null) {
        print("DEBUG: No PDM ID detected in image.");
        return null;
      }

      // 2. SEARCH THE MYSQL MASTER LIST (Through Node.js API)
      // ✅ We use the student-login endpoint because it securely fetches the exact profile data we need!
      final response = await http
          .post(
            Uri.parse("$_apiBaseUrl/student-login"),
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
              "ngrok-skip-browser-warning": "true", // BYPASS NGROK WARNING PAGE
            },
            body: jsonEncode({"student_id": detectedID}),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        print("Server returned ${response.statusCode}");
        return null;
      }

      // 🛡️ JSON SAFETY GUARD
      if (!response.body.trim().startsWith('{')) {
        print("Server sent HTML/Warning instead of JSON. Ngrok bypass failed.");
        return null;
      }

      final result = json.decode(response.body);

      // ✅ CHECK STATUS: Node.js returns 'success': true if found
      if (result['success'] != true) {
        print("DEBUG: ID $detectedID not found in master list.");
        return null;
      }

      // 3. Upload the ID photo to Cloudinary
      var uploadRequest = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload'),
      );

      uploadRequest.fields['upload_preset'] = _uploadPreset;
      uploadRequest.files.add(
        await http.MultipartFile.fromPath('file', imageFile.path),
      );

      var uploadResponse = await uploadRequest.send();
      if (uploadResponse.statusCode != 200) return null;

      var uploadData = await uploadResponse.stream.bytesToString();
      String imageUrl = jsonDecode(uploadData)['secure_url'];

      // 4. MAP TO UI FIELDS
      // ✅ Node.js returns the student object under 'student'
      final data = result['student'];

      return {
        'first_name': data?['first_name'] ?? 'N/A',
        'middle_name': data?['middle_name'] ?? '',
        'last_name': data?['last_name'] ?? 'N/A',
        'suffix': data?['suffix'] ?? '',
        'sex': data?['sex'] ?? 'Unknown',
        'parentContact': data?['parentContact'] ?? '',
        'course': data?['department_name'] ?? data?['course'] ?? 'N/A',
        'studentID': detectedID.toUpperCase(),
        'idCardUrl': imageUrl,
      };
    } catch (e) {
      print("System Error in VerificationService: $e");
      return null;
    } finally {
      textRecognizer.close();
    }
  }
}
