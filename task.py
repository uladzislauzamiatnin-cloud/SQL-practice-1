import json
import psycopg2
import xml.etree.ElementTree as ET
import argparse
from abc import ABC, abstractmethod
from decimal import Decimal
from psycopg2.extras import RealDictCursor

class DatabaseManager:
    def __init__(self, db_config):
        self.db_config = db_config
        self.conn = None

    def __enter__(self):
        self.conn = psycopg2.connect(**self.db_config)
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        if self.conn:
            if exc_type:
                self.conn.rollback()
            self.conn.close()

    def init_schema(self, schema_path):
        with open(schema_path, "r", encoding="utf-8") as f:
            sql = f.read()
        with self.conn.cursor() as cur:
            cur.execute(sql)
        self.conn.commit()

    def insert_rooms(self, rooms):
        data = [(r["id"], r["name"]) for r in rooms]
        with self.conn.cursor() as cur:
            cur.executemany(
                "INSERT INTO rooms (id, name) VALUES (%s, %s) ON CONFLICT (id) DO NOTHING;",
                data,
            )
        self.conn.commit()

    def insert_students(self, students):
        data = [
            (s["id"], s["name"], s["birthday"], s["room"], s["sex"])
            for s in students
        ]
        with self.conn.cursor() as cur:
            cur.executemany(
                """
                INSERT INTO students (id, name, birthday, room_id, sex)
                VALUES (%s, %s, %s, %s, %s)
                ON CONFLICT (id) DO NOTHING;
                """,
                data,
            )
        self.conn.commit()

    def _fetch_query(self, query):
        with self.conn.cursor(cursor_factory=RealDictCursor) as cur:
            cur.execute(query)
            return [dict(row) for row in cur.fetchall()]

    def get_all_analytics(self):
        return {
            "rooms_with_student_count": self._fetch_query("""
                SELECT r.id, r.name, COUNT(s.id) AS student_count
                FROM rooms r
                LEFT JOIN students s on r.id = s.room_id
                GROUP BY r.id, r.name
                ORDER BY r.id;
            """),
            "smallest_avg_age_rooms": self._fetch_query("""
                SELECT r.id, r.name, ROUND(AVG(EXTRACT(YEAR FROM AGE(CURRENT_DATE, s.birthday))), 2) AS avg_age
                FROM rooms r
                JOIN students s ON r.id = s.room_id
                GROUP BY r.id, r.name
                ORDER BY avg_age ASC
                LIMIT 5;
            """),
            "largest_age_diff_rooms": self._fetch_query("""
                SELECT r.id, r.name, (MAX(s.birthday) - MIN(s.birthday)) AS age_diff_days
                FROM rooms r
                JOIN students s ON r.id = s.room_id
                GROUP BY r.id, r.name
                ORDER BY age_diff_days DESC
                LIMIT 5;
            """),
            "mixed_sex_rooms": self._fetch_query("""
                SELECT r.id, r.name
                FROM rooms r
                JOIN students s ON r.id = s.room_id
                GROUP BY r.id, r.name
                HAVING COUNT(DISTINCT s.sex) > 1
                ORDER BY r.id;
            """),
        }

class BaseExporter(ABC):
    @abstractmethod
    def export(self, data, filepath):
        pass

class JsonExporter(BaseExporter):
    def export(self, data, filepath):
        with open(filepath, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2, default=self._convert)
    
    @staticmethod
    def _convert(obj):
        if isinstance(obj, Decimal):
            return float(obj)
        return str(obj)

class XmlExporter(BaseExporter):
    def export(self, data, filepath):
        root = ET.Element("results")
        for query_name, rows in data.items():
            section = ET.SubElement(root, query_name)
            for row in rows:
                item = ET.SubElement(section, "row")
                for key, value in row.items():
                    field = ET.SubElement(item, key)
                    field.text = str(value)
        tree = ET.ElementTree(root)
        ET.indent(tree, space="  ")
        tree.write(filepath, encoding="utf-8", xml_declaration=True)

def get_exporter(fmt):
    exporters = {
        "json": JsonExporter,
        "xml": XmlExporter
    }
    return exporters[fmt]()

def parse_args():
    parser = argparse.ArgumentParser(
        description="Load rooms and students into PostgreSQL and export analytics."
    )
    parser.add_argument("--students", required=True, help="Path to students JSON file")
    parser.add_argument("--rooms", required=True, help="Path to rooms JSON file")
    parser.add_argument("--format", choices=["json", "xml"], required=True, help="Output format")
    return parser.parse_args()

def main():
    args = parse_args()    
    
    with open(args.rooms, "r", encoding="utf-8") as f:
        rooms = json.load(f)
        
    with open(args.students, "r", encoding="utf-8") as f:
        students = json.load(f)
    
    db_config = {
        "host": "localhost",
        "port": 5432,
        "dbname": "pagila",
        "user": "postgres",
        "password": "1212",
    }

    with DatabaseManager(db_config) as db:
        db.init_schema("table.sql")
        db.insert_rooms(rooms)
        db.insert_students(students)
        results = db.get_all_analytics()

    exporter = get_exporter(args.format)
    output_file = f"results.{args.format}"
    exporter.export(results, output_file)
    print(f"Done! Saved to {output_file}")

if __name__ == "__main__":
    main()