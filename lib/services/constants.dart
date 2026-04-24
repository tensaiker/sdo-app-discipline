class ApiConstants {
  // 1. Use your secure Ngrok link
  // Ensure this points to the root where your Node.js is listening
  static const String baseUrl =
      'https://railway-hurray-uncurled.ngrok-free.dev/api';

  // 2. Point to the Node.js ROUTES (No .php extensions!)
  static const String violations = '/violations';
  static const String students = '/students';
  static const String incidents = '/incidents';
  static const String handbook = '/handbook';
}
