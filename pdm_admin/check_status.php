
<?php
// 1. Give the browser permission
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: GET, POST, OPTIONS");
header("Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With");

// 2. If the browser is just "testing" the connection, stop here and say OK
if ($_SERVER['REQUEST_METHOD'] == 'OPTIONS') {
    http_response_code(200);
    exit;
}

header('Content-Type: application/json');

// ... rest of your database connection code ...
$conn = new mysqli("localhost", "root", "", "pdm_admin");

$student_id = isset($_GET['student_id']) ? $_GET['student_id'] : '';

$sql = "SELECT status FROM master_list WHERE student_id = '$student_id'";
$result = $conn->query($sql);

if ($result->num_rows > 0) {
    $row = $result->fetch_assoc();
    echo json_encode(["status" => $row['status']]); // Returns 'Active' or 'Disabled'
} else {
    echo json_encode(["status" => "not_found"]);
}

$conn->close();
?>