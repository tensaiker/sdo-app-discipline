<?php
include 'db_conn.php'; // [cite: 3]

if(isset($_POST['student_id']) && isset($_POST['status'])){
    $student_id = $_POST['student_id'];
    $status = $_POST['status'];
    
    // Updated to use master_list [cite: 8]
    $sql = "UPDATE master_list SET status = '$status' WHERE student_id = '$student_id'";
    
    if ($conn->query($sql) === TRUE) {
        echo "Sync Successful"; // [cite: 10]
    } else {
        echo "Error: " . $conn->error; // [cite: 12]
    }
} else {
    echo "Missing Data"; // [cite: 15]
}
?>