<?php
$servername = "localhost";
$username = "root";
$password = "";
$dbname = "studentdiscipline"; // Updated to match your Web Admin!
// Example of what your PHP connection should look like:
$conn = new mysqli($servername, $username, $password, $dbname);

if ($conn->connect_error) {
    die("Connection failed: " . $conn->connect_error);
}
?>


