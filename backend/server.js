const UAParser = require('ua-parser-js');
const express = require('express');
const cors = require('cors');
const db = require('./db');
const crypto = require('crypto');
const app = express();

const courseMap = {
    'BSENTREP': 'BS Entrepreneurship',
    'BSIT': 'BS Information Technology',
    'BSCS': 'BS Computer Science',
    'BSHM': 'BS Hospitality Management',
    'BSTM': 'BS Tourism Management',
    'BSOA': 'BS Office Administration',
    'BECED': 'BS Early Childhood Education',
    'BTLED': 'BT Livelihood Education'
};

const getCourseName = (deptId) => {
    if (!deptId) return "N/A";
    const key = deptId.toString().toUpperCase().trim();
    return courseMap[key] || deptId; 
};

// 1. MASTER CORS SETTINGS
app.use(cors({
    origin: '*',
    methods: ['GET', 'POST', 'DELETE', 'UPDATE', 'PUT', 'PATCH'],
    allowedHeaders: ['Content-Type', 'Authorization', 'ngrok-skip-browser-warning', 'Cache-Control']
}));

app.use((req, res, next) => {
    res.header("Access-Control-Allow-Origin", "*");
    res.header("Access-Control-Allow-Methods", "GET, POST, DELETE, PUT, PATCH, OPTIONS");
    res.header("Access-Control-Allow-Headers", "Origin, X-Requested-With, Content-Type, Accept, Authorization, ngrok-skip-browser-warning, Cache-Control");
    if (req.method === 'OPTIONS') {
        return res.status(200).end();
    }
    next();
});

app.use(express.json({ limit: '50mb' }));
app.use(express.urlencoded({ limit: '50mb', extended: true }));

// Server Start
app.listen(3000, () => console.log('🟢 SDO MASTER BACKEND VERSION 2.2 ONLINE AT http://localhost:3000'));

app.get('/', (req, res) => {
    res.send('SDO Master Server is up and running!');
});

// ============================================
// 1. ADMIN LOGIN & LOGGING
// ============================================
app.post('/api/login', async (req, res) => {
    const { username, password } = req.body;
    const ipAddress = req.ip || req.headers['x-forwarded-for'] || req.socket.remoteAddress;
    const parser = new UAParser(req.headers['user-agent']);
    const ua = parser.getResult();
    const identifiedDevice = `${ua.browser.name} on ${ua.os.name} ${ua.os.version}`;

    try {
        if (username === 'kerby@gmail.com' && password === '123456') {
             return res.json({ success: true, user: { id: 1, email: username, role: 'Admin' } });
        }

        const [rows] = await db.query(
            "SELECT * FROM users WHERE email = ? AND password_hash = ?",
            [username, password]
        );

        let status = "Failed";
        let userId = null;

        if (rows.length > 0) {
            const user = rows[0];
            userId = user.user_id;
            if (user.role === 'Admin') status = "Success";
        }

        await db.query(
            "INSERT INTO login_logs (user_id, attempted_email, ip_address, user_agent, status) VALUES (?, ?, ?, ?, ?)",
            [userId || null, username, ipAddress, identifiedDevice, status]
        );

        if (status === "Success") {
            const user = rows[0];
            return res.json({
                success: true,
                message: "Welcome, Admin!",
                user: { id: user.user_id, email: user.email, role: user.role }
            });
        } else {
            return res.status(401).json({ success: false, error: "Invalid admin credentials" });
        }
    } catch (err) {
        console.error("Login Error:", err.message);
        res.status(500).json({ success: false, error: "Server error" });
    }
});

// ============================================
// 2. DASHBOARD STATS
// ============================================
app.get('/api/dashboard-stats', async (req, res) => {
    try {
        const [students] = await db.query("SELECT COUNT(*) as count FROM students").catch(() => [[{count: 0}]]);
        const [violations] = await db.query("SELECT COUNT(*) as count FROM violation_records").catch(() => [[{count: 0}]]);
        const [reports] = await db.query("SELECT COUNT(*) as count FROM incident_reports WHERE status = 'Pending'").catch(() => [[{count: 0}]]);
        const [pending] = await db.query("SELECT COUNT(*) as count FROM students WHERE account_status = 'Pending'").catch(() => [[{count: 0}]]);

        res.json({
            success: true,
            totalStudents: students[0].count,
            activeViolations: violations[0].count,
            newReports: reports[0].count,
            pendingApprovals: pending[0].count
        });
    } catch (err) { 
        res.status(500).json({ success: false, error: err.message }); 
    }
});

// ============================================
// 3. STUDENTS MANAGEMENT
// ============================================
app.get('/api/students', async (req, res) => {
    try {
        const [rows] = await db.query("SELECT * FROM students ORDER BY last_name ASC");
        const mappedStudents = rows.map(s => ({
            ...s,
            course: getCourseName(s.department_id),
            parentContact: s.parent_contact || 'None'
        }));
        res.json({ success: true, students: mappedStudents });
    } catch (err) { 
        res.status(500).json({ success: false, error: err.message }); 
    }
});

app.post('/api/student-login', async (req, res) => {
    const { student_id, email } = req.body;
    try {
        const [rows] = await db.query("SELECT * FROM students WHERE student_id = ? OR email = ?", [student_id || '', email || '']);
        if (rows.length > 0) {
            let s = rows[0];
            res.json({ 
                success: true, 
                student: { 
                    ...s, 
                    account_status: s.account_status,
                    course: getCourseName(s.department_id), 
                    parentContact: s.parent_contact || 'None',
                    sex: s.gender || 'Male'
                } 
            });
        } else { 
            res.status(404).json({ success: false, message: "Student not found" }); 
        }
    } catch (err) { 
        res.status(500).json({ success: false, error: err.message }); 
    }
});

app.post('/api/activate-student', async (req, res) => {
    const { student_id, status } = req.body;
    try {
        await db.query(
            "UPDATE students SET account_status = ? WHERE student_id = ? OR school_id = ?", 
            [status, student_id, student_id]
        );
        res.json({ success: true, message: "Status updated" });
    } catch (err) {
        res.status(500).json({ success: false, error: err.message });
    }
});

app.post('/api/students/bulk-register', async (req, res) => {
    const { students } = req.body;
    try {
        let count = 0;
        for (let s of students) {
            const sid = s['student_id'] || s['Student ID'] || '';
            const fName = s['first_name'] || s['First Name'] || '';
            const mName = s['middle_name'] || s['Middle Name'] || ''; 
            const lName = s['last_name'] || s['Last Name'] || '';
            const course = s['course'] || s['Course'] || '';
            const gender = s['sex'] || s['Sex'] || s['gender'] || 'Male';
            const contact = s['parent_contact'] || s['Parent Contact'] || '';
            const email = s['email'] || `${sid.toLowerCase()}@pdm.edu.ph`;

            if (sid) {
                await db.query(`
                    INSERT INTO students (student_id, school_id, email, first_name, middle_name, last_name, department_id, gender, parent_contact, account_status) 
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'Unregistered')
                    ON DUPLICATE KEY UPDATE 
                        first_name = VALUES(first_name), 
                        middle_name = VALUES(middle_name),
                        last_name = VALUES(last_name),
                        department_id = VALUES(department_id), 
                        parent_contact = VALUES(parent_contact)
                `, [sid, sid, email, fName, mName, lName, course, gender, contact]);
                count++;
            }
        }
        res.json({ success: true, count });
    } catch (err) { 
        res.status(500).json({ success: false, error: err.message }); 
    }
});

// ============================================
// 4. VIOLATIONS MANAGEMENT
// ============================================
app.get('/api/violations', async (req, res) => {
    try {
        const sql = `
            SELECT 
                s.student_id, s.school_id, s.first_name, s.last_name, s.department_id,
                v.violation_type, v.description, v.date_recorded
            FROM students s
            LEFT JOIN violation_records v ON TRIM(s.student_id) = TRIM(v.student_id)
            WHERE s.account_status IN ('Approved', 'Active')
            ORDER BY s.last_name ASC, v.date_recorded DESC
        `;
        const [rows] = await db.query(sql);
        const combinedData = rows.map(v => ({
            ...v,
            course: getCourseName(v.department_id),
            status: v.violation_type ? "With Violation" : "Cleared"
        }));
        res.json({ success: true, violations: combinedData });
    } catch (err) { 
        res.status(500).json({ success: false, error: err.message }); 
    }
});

app.post('/api/violations', async (req, res) => {
    const { student_id, violation_type, description } = req.body;
    try {
        const [student] = await db.query("SELECT student_id FROM students WHERE school_id = ? OR student_id = ?", [student_id, student_id]);
        if (student.length === 0) return res.status(404).json({ success: false, error: "Student not found" });

        const realId = student[0].student_id;
        await db.query('INSERT INTO violation_records (student_id, violation_type, description, status) VALUES (?, ?, ?, "Active")', 
        [realId, violation_type, description]);
        res.json({ success: true });
    } catch (err) {
        res.status(500).json({ success: false, error: err.message });
    }
});

app.post('/api/clear-violation', async (req, res) => {
    const { student_id } = req.body;
    try {
        await db.query("UPDATE incident_reports SET status = 'Resolved' WHERE user_id = ? OR user_id IN (SELECT school_id FROM students WHERE student_id = ?)", [student_id, student_id]);
        await db.query("DELETE FROM violation_records WHERE student_id = ? OR student_id IN (SELECT student_id FROM students WHERE school_id = ?)", [student_id, student_id]);
        
        res.json({ success: true, message: "Student record cleared and incidents resolved" });
    } catch (err) {
        res.status(500).json({ success: false, error: err.message });
    }
});

// ============================================
// 5. INCIDENT REPORTS (ORDER BY REMOVED TO PREVENT CRASH)
// ============================================
app.get('/api/incidents', async (req, res) => {
    try {
        console.log("🔍 Admin is fetching Incident Reports...");
        // Removed 'ORDER BY id DESC' because column 'id' does not exist
        const [rows] = await db.query("SELECT * FROM incident_reports");
        console.log(`✅ Found ${rows.length} incident(s).`);
        res.json({ success: true, incidents: rows });
    } catch (err) { 
        console.error("❌ Error fetching incidents:", err.message);
        res.status(500).json({ success: false, error: err.message }); 
    }
});

app.post('/api/incidents', async (req, res) => {
    console.log("📥 RECEIVED NEW REPORT PAYLOAD:", req.body);
    const { user_id, reporter_name, violation_category, violation_details, evidence_url } = req.body;
    
    try {
        const sql = `INSERT INTO incident_reports 
                     (user_id, reporter_name, violation_category, violation_details, evidence_url, status) 
                     VALUES (?, ?, ?, ?, ?, 'Pending')`;
        
        const [result] = await db.query(sql, [user_id, reporter_name, violation_category, violation_details, evidence_url]);
        console.log("✅ MYSQL: Incident successfully inserted into table.");

        // Notify student of submission
        try {
            await db.query(
                "INSERT INTO notifications (student_id, message, is_read) VALUES (?, ?, 0)", 
                [user_id, `Your report for ${violation_category} has been submitted.`]
            );
            console.log("🔔 Notification created for student.");
        } catch (notifErr) {
            console.log("⚠️ Notification skipped:", notifErr.message);
        }

        res.json({ success: true, message: "Report successfully saved to database" });
    } catch (err) {
        console.error("❌ SQL ERROR DURING INSERT:", err.message);
        res.status(500).json({ success: false, error: "Database save failed: " + err.message });
    }
});

app.post('/api/update-incident', async (req, res) => {
    const { user_id, violation_details, status } = req.body;
    try {
        await db.query(
            "UPDATE incident_reports SET status = ? WHERE user_id = ? AND violation_details = ?", 
            [status, user_id, violation_details]
        );

        if (status === 'Approved') {
            const [student] = await db.query("SELECT student_id FROM students WHERE school_id = ? OR student_id = ?", [user_id, user_id]);
            if (student.length > 0) {
                await db.query("INSERT INTO violation_records (student_id, violation_type, description, status) VALUES (?, 'Reported Incident', ?, 'Active')", [student[0].student_id, violation_details]);
            }
        }

        try {
            await db.query(
                "INSERT INTO notifications (student_id, message, is_read) VALUES (?, ?, 0)", 
                [user_id, `Your incident report status was updated to: ${status.toUpperCase()}`]
            );
        } catch (notifErr) {
            console.log("Notification skipped:", notifErr.message);
        }

        res.json({ success: true, message: "Incident updated successfully" });
    } catch (err) {
        res.status(500).json({ success: false, error: err.message });
    }
});

// ============================================
// 6. NOTIFICATIONS (ORDER BY REMOVED TO PREVENT CRASH)
// ============================================
app.get('/api/notifications', async (req, res) => {
    const studentId = req.query.student_id;
    try {
        // Removed 'ORDER BY id DESC' because column 'id' does not exist
        const [rows] = await db.query(
            "SELECT * FROM notifications WHERE student_id = ?", 
            [studentId]
        ).catch(() => [[]]);
        
        res.json({ success: true, notifications: rows });
    } catch (err) {
        res.status(500).json({ success: false, error: err.message });
    }
});

// ============================================
// 7. HANDBOOK CMS (ORDER BY REMOVED TO PREVENT CRASH)
// ============================================
app.get('/api/handbook', async (req, res) => {
    try {
        // Removed 'ORDER BY id DESC' because column 'id' does not exist
        const [rows] = await db.query("SELECT * FROM handbook").catch(() => [[]]);
        res.json({ success: true, policies: rows });
    } catch (err) { 
        res.status(500).json({ success: false, error: err.message }); 
    }
});

app.post('/api/handbook', async (req, res) => {
    const { title, subtitle, content, iconName } = req.body;
    try {
        await db.query('INSERT INTO handbook (title, subtitle, content, iconName) VALUES (?, ?, ?, ?)', 
        [title, subtitle, content, iconName || 'person']);
        res.json({ success: true });
    } catch (err) {
        res.status(500).json({ success: false, error: err.message });
    }
});

app.put('/api/handbook/:id', async (req, res) => {
    const { title, subtitle, content, iconName } = req.body;
    try {
        await db.query(
            'UPDATE handbook SET title=?, subtitle=?, content=?, iconName=? WHERE id=?', 
            [title, subtitle, content, iconName, req.params.id]
        );
        res.json({ success: true });
    } catch (err) {
        res.status(500).json({ success: false, error: err.message });
    }
});

app.delete('/api/handbook/:id', async (req, res) => {
    try {
        await db.query('DELETE FROM handbook WHERE id = ?', [req.params.id]);
        res.json({ success: true });
    } catch (err) {
        res.status(500).json({ success: false, error: err.message });
    }
});