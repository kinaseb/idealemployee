import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:io';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(
      'payroll_v4.db',
    ); // Changed name to force new DB for dev
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE Employee ADD COLUMN initialLeaveBalance REAL DEFAULT 0.0',
      );
    }
    if (oldVersion < 3) {
      await db.execute(
        'ALTER TABLE Employee ADD COLUMN manualLeaveTaken REAL DEFAULT 0.0',
      );
    }
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT NOT NULL';
    const textNullable = 'TEXT';
    const boolType = 'INTEGER NOT NULL';
    const realType = 'REAL NOT NULL';
    const integerType = 'INTEGER NOT NULL';

    await db.execute('''
CREATE TABLE Employee ( 
  id $idType, 
  firstName $textType,
  lastName $textType,
  photoPath $textNullable,
  baseSalary $realType,
  hireDate $textType,
  weekendDays $textType,
  isActive $boolType,
  phone1 $textNullable,
  phone2 $textNullable,
  address $textNullable,
  birthDate $textNullable,
  birthPlace $textNullable,
  nin $textNullable,
  ssn $textNullable,
  bloodGroup $textNullable,
  educationLevel $textNullable,
  emergencyPhone $textNullable,
  emergencyContactName $textNullable,
  terminationReason $textNullable,
  initialLeaveBalance $realType DEFAULT 0.0
  )
''');

    await db.execute('''
CREATE TABLE Events ( 
  id $idType, 
  employeeId $integerType,
  type $integerType,
  date $textType,
  value $realType,
  comment $textNullable,
  FOREIGN KEY (employeeId) REFERENCES Employee (id) ON DELETE CASCADE
  )
''');

    await db.execute('''
CREATE TABLE SalaryHistory ( 
  id $idType, 
  employeeId $integerType,
  oldSalary $realType,
  newSalary $realType,
  changeDate $textType,
  reason $textNullable,
  FOREIGN KEY (employeeId) REFERENCES Employee (id) ON DELETE CASCADE
  )
''');

    await db.execute('''
CREATE TABLE LeaveRequests ( 
  id $idType, 
  employeeId $integerType,
  startDate $textType,
  endDate $textType,
  type $textType,
  status $textType,
  isPaid $boolType,
  comment $textNullable,
  FOREIGN KEY (employeeId) REFERENCES Employee (id) ON DELETE CASCADE
  )
''');

    await db.execute('''
CREATE TABLE Loans ( 
  id $idType, 
  employeeId $integerType,
  totalAmount $realType,
  monthlyAmount $realType,
  startDate $textType,
  isActive $boolType,
  reason $textNullable,
  FOREIGN KEY (employeeId) REFERENCES Employee (id) ON DELETE CASCADE
  )
''');
  }

  Future<List<Map<String, dynamic>>> getEvents(int employeeId) async {
    final db = await instance.database;
    return await db.query(
      'Events',
      where: 'employeeId = ?',
      whereArgs: [employeeId],
      orderBy: 'date DESC',
    );
  }

  // Salary History Methods
  Future<int> addSalaryHistory(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('SalaryHistory', row);
  }

  Future<List<Map<String, dynamic>>> getSalaryHistory(int employeeId) async {
    final db = await instance.database;
    return await db.query(
      'SalaryHistory',
      where: 'employeeId = ?',
      whereArgs: [employeeId],
      orderBy: 'changeDate DESC',
    );
  }

  // Leave Request Methods
  Future<int> addLeaveRequest(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('LeaveRequests', row);
  }

  Future<List<Map<String, dynamic>>> getLeaveRequests(int employeeId) async {
    final db = await instance.database;
    return await db.query(
      'LeaveRequests',
      where: 'employeeId = ?',
      whereArgs: [employeeId],
      orderBy: 'startDate DESC',
    );
  }

  // Loan Methods
  Future<int> addLoan(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('Loans', row);
  }

  Future<List<Map<String, dynamic>>> getLoans(int employeeId) async {
    final db = await instance.database;
    return await db.query(
      'Loans',
      where: 'employeeId = ?',
      whereArgs: [employeeId],
      orderBy: 'startDate DESC',
    );
  }

  Future<int> updateLoan(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.update(
      'Loans',
      row,
      where: 'id = ?',
      whereArgs: [row['id']],
    );
  }

  Future<int> deleteLoan(int id) async {
    final db = await instance.database;
    return await db.delete('Loans', where: 'id = ?', whereArgs: [id]);
  }

  // Event Methods
  Future<int> addEvent(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('Events', row);
  }

  Future<int> updateEvent(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.update(
      'Events',
      row,
      where: 'id = ?',
      whereArgs: [row['id']],
    );
  }

  Future<int> deleteEvent(int id) async {
    final db = await instance.database;
    return await db.delete('Events', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> close() async {
    final db = await instance.database;
    db.close();
  }
}
