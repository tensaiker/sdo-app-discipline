<?php
header("Access-Control-Allow-Origin: *");
header("Content-Type: application/json; charset=UTF-8");
header("Access-Control-Allow-Methods: POST");

// Connect to your MySQL database
include_once 'db_conn.php';

// Read the JSON data sent from Flutter
$data = json_decode(file_get_contents("php://input"));

if(isset($data->student_id) && isset($data->violation_type)) {
    
    // Clean the data to prevent errors
    $student_id = $conn->real_escape_string($data->student_id);
    $type = $conn->real_escape_string($data->violation_type);
    $desc = $conn->real_escape_string($data->description);
    $status = $conn->real_escape_string($data->status);
    $image_url = isset($data->image_url) ? $conn->real_escape_string($data->image_url) : '';
    $sanction = isset($data->sanction) ? $conn->real_escape_string($data->sanction) : 'Pending Review';

    // Insert into your MySQL table (Make sure your table is named 'violations')
    $sql = "INSERT INTO violations (student_id, violation_type, description, status, image_url, sanction) 
            VALUES ('$student_id', '$type', '$desc', '$status', '$image_url', '$sanction')";

    if($conn->query($sql) === TRUE) {
        http_response_code(200);
        echo json_encode(["message" => "Violation saved successfully."]);
    } else {
        http_response_code(500);
        echo json_encode(["message" => "Database error: " . $conn->error]);
    }
} else {
    http_response_code(400);
    echo json_encode(["message" => "Incomplete data received."]);
}
?>