<?php
header("Access-Control-Allow-Origin: *");
header('Content-Type: application/json');

include 'db_conn.php'; // [cite: 66]

$sql = "SELECT COUNT(*) as total FROM master_list"; // [cite: 67]
$result = $conn->query($sql);
$row = $result->fetch_assoc();

echo json_encode(["total" => $row['total']]); // [cite: 70]
$conn->close();
?>