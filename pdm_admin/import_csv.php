<?php
header("Access-Control-Allow-Origin: *");
include 'db_conn.php'; 

if (isset($_POST["import"]) || isset($_FILES["file"])) { // [cite: 93]
    $fileName = $_FILES["file"]["tmp_name"];
    if ($_FILES["file"]["size"] > 0) { // [cite: 95]
        $file = fopen($fileName, "r");
        fgetcsv($file); // Skip headers [cite: 98]
        
        $count = 0;
        while (($column = fgetcsv($file, 1000, ",")) !== FALSE) {
            $s_id = $column[0];
            $f_name = $column[1];
            $m_name = $column[2];
            $l_name = $column[3];
            $course = $column[4];

            $sql = "INSERT INTO master_list (student_id, first_name, middle_name, last_name, course, status)
                    VALUES ('$s_id', '$f_name', '$m_name', '$l_name', '$course', 'Disabled')
                    ON DUPLICATE KEY UPDATE first_name='$f_name', last_name='$l_name', course='$course'"; // [cite: 108-110]

            if ($conn->query($sql)) { $count++; } // [cite: 111]
        }
        fclose($file);
        echo "Success! Imported $count students."; // [cite: 115]
    }
}
?>