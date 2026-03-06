const express = require('express');
const router = express.Router();
const db = require('../db'); // เรียกใช้ database จากไฟล์ db.js

// --- สูตร Dijkstra (Logic: เหมือนเดิม) --- 
function findShortestPath(graph, startNode, endNode) {
    let distances = {};
    let prev = {};
    let queue = [];

    for (let node in graph) {
        distances[node] = Infinity;
        prev[node] = null;
        queue.push(node);
    }
    distances[startNode] = 0;

    while (queue.length > 0) {
        let minNode = queue.reduce((min, node) => 
            distances[node] < distances[min] ? node : min, queue[0]);

        if (minNode === String(endNode)) {
            let path = [];
            let u = String(endNode);
            while (u) {
                path.unshift(u);
                u = prev[u];
            }
            return path;
        }

        queue = queue.filter(n => n !== minNode);

        if (distances[minNode] !== Infinity) {
            for (let neighbor of graph[minNode]) {
                let alt = distances[minNode] + neighbor.weight;
                if (alt < distances[neighbor.node]) {
                    distances[neighbor.node] = alt;
                    prev[neighbor.node] = minNode;
                }
            }
        }
    }
    return null;
}

// --- API สำหรับคำนวณเส้นทาง ---
// GET: http://localhost:3000/api/navigate?start=1&end=3
router.get('/navigate', async (req, res) => {
    const startNode = req.query.start;
    const endNode = req.query.end;

    if (!startNode || !endNode) {
        return res.status(400).json({ error: 'ระบุ start และ end ด้วยครับ' });
    }

    try {
        // 1. ดึงข้อมูลจำเป็นทั้งหมด: Router, Area และ [เพิ่ม] Place
        const [routers] = await db.promise().query('SELECT * FROM router');
        const [areas] = await db.promise().query('SELECT * FROM area');
        // 🔥 ดึงข้อมูลร้านค้ามาด้วย เพื่อเอาชื่อร้านมาแปะทับชื่อ Router
        const [places] = await db.promise().query('SELECT Router_id, Name_Place FROM place');

        // 2. สร้างกราฟสำหรับคำนวณ
        let graph = {};
        routers.forEach(r => graph[r.Router_id] = []);
        
        areas.forEach(a => {
            if(graph[a.RouterStart]) graph[a.RouterStart].push({ node: String(a.RouterEnd), weight: a.Weight });
            if(graph[a.RouterEnd]) graph[a.RouterEnd].push({ node: String(a.RouterStart), weight: a.Weight });
        });

        // 3. คำนวณเส้นทาง
        const path = findShortestPath(graph, startNode, endNode);

        if (path) {
            // A: ดึงข้อมูลรายละเอียดของจุดที่อยู่ในเส้นทาง
            let pathObjects = routers.filter(r => path.includes(String(r.Router_id)));

            // B: เรียงลำดับข้อมูลให้ตรงตามเส้นทาง (Start -> End)
            pathObjects.sort((a, b) => path.indexOf(String(a.Router_id)) - path.indexOf(String(b.Router_id)));
            
            // 🔥 สร้าง Map สำหรับค้นหาชื่อร้านจาก Router_id
            // (เช่น ID 8 -> "Shabushi")
            let placeNameMap = {};
            places.forEach(p => {
                placeNameMap[p.Router_id] = p.Name_Place;
            });

            // C: จัดรูปแบบข้อมูลส่งกลับ Frontend
            const pathDetails = pathObjects.map(r => {
                // 🔥 Logic สำคัญ: ถ้าจุดนี้มีชื่อร้าน (ในตาราง place) ให้ใช้ชื่อร้าน
                // ถ้าไม่มี (เช่น เป็นทางแยก) ให้ใช้ชื่อ Router_Name เดิม
                let displayName = placeNameMap[r.Router_id] ? placeNameMap[r.Router_id] : r.Router_Name;

                return {
                    Router_id: r.Router_id,      
                    Router_Name: displayName,    // ✅ ส่งชื่อร้านค้ากลับไปแทนชื่อ Router เดิม
                    X: r.X,                      
                    Y: r.Y,                      
                    Floor_ID: r.Floor_ID,        
                    
                    floorId: r.Floor_ID
                };
            });

            res.json({ path, details: pathDetails });

        } else {
            res.status(404).json({ error: 'ไม่พบเส้นทาง' });
        }
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: err.message });
    }
});

// --- API ดึงรายชื่อเฉพาะ "สถานที่/ร้านค้า" (สำหรับ Dropdown) ---
router.get('/routers', (req, res) => {
    // ใช้ JOIN ดึงชื่อจากตาราง place มาแสดงเป็น Router_Name เลย
    const sql = `
        SELECT r.Router_id, p.Name_Place as Router_Name 
        FROM place p
        JOIN router r ON p.Router_id = r.Router_id
        ORDER BY p.Name_Place ASC
    `;
    
    db.query(sql, (err, results) => {
        if (err) {
            return res.status(500).json({ error: err.message });
        }
        res.json(results);
    });
});

module.exports = router;