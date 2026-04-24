<?php
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json");
include 'db_conn.php'; 

$student_id = isset($_GET['student_id']) ? $_GET['student_id'] : '';

if ($student_id != '') {
    $safe_id = $conn->real_escape_string(trim($student_id));
    $sql = "SELECT * FROM master_list WHERE student_id = '$safe_id'"; 
    $result = $conn->query($sql);

    if ($result && $result->num_rows > 0) {
        $row = $result->fetch_assoc();
        echo json_encode([
            "status" => "success",
            "data" => [
                "first_name"  => $row['first_name'],
                "middle_name" => $row['middle_name'] ?? '',
                "last_name"   => $row['last_name'],
                "course"      => $row['course'] ?? '',
                "status"      => $row['status'] // This is 'Active' or 'Disabled' 
            ]
        ]);
    } else {
        echo json_encode(["status" => "not_found"]);
    }
}
$conn->close();
?>