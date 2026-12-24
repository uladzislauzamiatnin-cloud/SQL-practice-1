--Rooms table
CREATE TABLE IF NOT EXISTS rooms (
    id INT PRIMARY KEY,
    name VARCHAR(50) NOT NULL
);
--Students table
CREATE TABLE IF NOT EXISTS students (
    id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    birthday DATE NOT NULL,
    room_id INT NOT NULL REFERENCES rooms(id),
    sex CHAR(1) NOT NULL CHECK (sex IN ('M', 'F'))
);
--Indexes
CREATE INDEX IF NOT EXISTS idx_students_room_id ON students(room_id);
CREATE INDEX IF NOT EXISTS idx_students_room_birthday ON students(room_id, birthday);
CREATE INDEX IF NOT EXISTS idx_students_room_sex ON students(room_id, sex);