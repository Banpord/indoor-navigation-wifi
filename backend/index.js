const express = require('express');
const cors = require('cors');
const bodyParser = require('body-parser');
const path = require('path');
const db = require('./db'); // เชื่อมต่อ DB
const navigationRoutes = require('./routes/navigation'); // นำเข้าไฟล์นำทาง

const app = express();
const PORT = 3000; // กำหนด Port

app.use(cors());
app.use(bodyParser.json());

// เปิดให้เข้าถึงไฟล์ในโฟลเดอร์ public (รูปภาพ)
app.use(express.static(path.join(__dirname, 'public')));

// ------------------------------------------------------------------
// ✅ 1. API ดึงรายชื่อจุด Router (สำหรับ Dropdown หน้าค้นหาเส้นทาง)
//    ✨ เพิ่มใหม่: กรองตาม building_id
// ------------------------------------------------------------------
app.get('/api/routers', (req, res) => {
    const buildingId = req.query.building_id;
    
    // SQL เริ่มต้น: ดึงข้อมูล Router ทั้งหมด
    let sql = 'SELECT * FROM router';

    // ถ้ามี building_id ส่งมา ให้เติม WHERE เพื่อกรองเฉพาะตึกนั้น
    if (buildingId) {
        sql += ` WHERE Building_ID = ${db.escape(buildingId)}`;
    }

    db.query(sql, (err, results) => {
        if (err) {
            console.error('Error fetching routers:', err);
            return res.status(500).json({ error: err.message });
        }
        res.json(results);
    });
});

// ใช้ Route จากไฟล์ navigation.js (สำหรับการคำนวณเส้นทาง)
app.use('/api', navigationRoutes);

// ------------------------------------------------------------------
// ✅ 2. API ดึงข้อมูลร้านค้า (รองรับการกรองตาม building_id)
// ------------------------------------------------------------------
app.get('/places', (req, res) => {
    // รับค่า building_id ที่แอปส่งมา
    const buildingId = req.query.building_id;

    // เขียน SQL เชื่อม Router เพื่อเช็คว่าร้านนี้อยู่ตึกไหน
    let sql = `
        SELECT 
            place.*, 
            place_details.Description, 
            place_details.Opening_hours, 
            place_details.Promotion, 
            place_details.Storefront_image,
            category.Category_Name
        FROM place
        LEFT JOIN place_details ON place.Place_ID = place_details.Place_ID
        LEFT JOIN category ON place.Category_id = category.Category_id
        LEFT JOIN router ON place.Router_id = router.Router_id 
    `;

    // ถ้ามี building_id ส่งมา ให้เติม WHERE กรองเฉพาะตึกนั้น
    if (buildingId) {
        sql += ` WHERE router.Building_ID = ${db.escape(buildingId)}`;
    }

    db.query(sql, (err, results) => {
        if (err) {
            console.error('Error fetching places:', err);
            return res.status(500).json({ error: err.message });
        }
        res.json(results);
    });
});

// ------------------------------------------------------------------
// ✅ 3. API ดึงข้อมูลหมวดหมู่ (แก้ไขให้กรองตามตึกและไม่ซ้ำ)
// ------------------------------------------------------------------
app.get('/api/categories', (req, res) => {
    const buildingId = req.query.building_id;
    let sql = '';

    if (buildingId) {
        // ใช้ DISTINCT และ JOIN เพื่อดึงเฉพาะหมวดหมู่ที่มีในตึกนั้นจริงๆ
        sql = `
            SELECT DISTINCT c.Category_id, c.Category_Name, c.image 
            FROM category c
            JOIN place p ON c.Category_id = p.Category_id
            JOIN router r ON p.Router_id = r.Router_id
            WHERE r.Building_ID = ${db.escape(buildingId)}
            ORDER BY c.Category_id ASC
        `;
    } else {
        // ถ้าไม่ส่ง ID มา ให้ดึงทั้งหมด
        sql = 'SELECT * FROM category';
    }

    db.query(sql, (err, results) => {
        if (err) {
            console.error('Error fetching categories:', err);
            res.status(500).send('Server error');
            return;
        }
        res.json(results);
    });
});

// API สำหรับดึงข้อมูลอาคารทั้งหมด
app.get('/api/buildings', (req, res) => {
    const sql = 'SELECT * FROM building';
    db.query(sql, (err, results) => {
        if (err) {
            console.error('Error fetching buildings:', err);
            res.status(500).send('Server error');
            return;
        }
        res.json(results);
    });
});

app.listen(PORT, '0.0.0.0', () => {
    console.log(`🚀 Server พร้อมใช้งานแล้ว! ให้แอปเชื่อมต่อมาที่: http://172.18.149.7:${PORT}`);
});