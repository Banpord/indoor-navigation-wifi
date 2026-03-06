// db.js
const mysql = require('mysql2');

const db = mysql.createConnection({
    host: '172.18.149.7',     // IP ของ Server (ดูจากหัวบน Remote Desktop ของคุณ)
    user: 'admin_remote',     // ชื่อ User ที่เราเพิ่งสร้างตะกี้
    password: '18122545', // ⚠️ อย่าลืมแก้ตรงนี้เป็นรหัสที่คุณตั้งนะครับ
    database: 'myapp_db',     // ชื่อ Database ใน Server
    port: 3306                // Port มาตรฐาน
});

db.connect((err) => {
    if (err) {
        console.error('❌ เชื่อมต่อ Server ไม่ได้:', err);
        return;
    }
    console.log('✅ เชื่อมต่อ Database บน Server สำเร็จแล้ว!');
});

module.exports = db;