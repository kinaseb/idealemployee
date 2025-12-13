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
      'payroll_v7.db',
    ); // Changed name to force new DB for dev
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 9,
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
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE Employee ADD COLUMN position TEXT');
    }
    if (oldVersion < 5) {
      const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
      const integerType = 'INTEGER NOT NULL';
      const textType = 'TEXT NOT NULL';
      await db.execute('''
        CREATE TABLE LoanDeferrals (
          id $idType,
          loanId $integerType,
          deferredMonth $textType,
          FOREIGN KEY (loanId) REFERENCES Loans (id) ON DELETE CASCADE
        )
      ''');
    }
    if (oldVersion < 6) {
      try {
        await db.execute(
          'ALTER TABLE Employee ADD COLUMN manualLeaveTaken REAL DEFAULT 0.0',
        );
      } catch (e) {
        // Column might already exist
        print('Error adding column manualLeaveTaken: $e');
      }
    }
    if (oldVersion < 7) {
      await db.execute(
        'ALTER TABLE LeaveRequests ADD COLUMN requestType TEXT DEFAULT \'Standard\'',
      );
      await db.execute(
        'ALTER TABLE LeaveRequests ADD COLUMN linkedEntityId INTEGER',
      );
      await db.execute(
        'ALTER TABLE LeaveRequests ADD COLUMN valueAmount REAL DEFAULT 0.0',
      );
    }
    if (oldVersion < 8) {
      await db.execute('ALTER TABLE Events ADD COLUMN createdAt TEXT');
    }
    if (oldVersion < 9) {
      const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
      const textType = 'TEXT NOT NULL';
      const boolType = 'INTEGER NOT NULL';
      await db.execute('''
        CREATE TABLE Users (
          id $idType,
          username $textType UNIQUE,
          passwordHash $textType,
          isBiometricEnabled $boolType DEFAULT 0
        )
      ''');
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
  initialLeaveBalance $realType DEFAULT 0.0,
  manualLeaveTaken $realType DEFAULT 0.0,
  position $textNullable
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
  requestType $textNullable,
  linkedEntityId $integerType,
  valueAmount $realType,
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

    await db.execute('''
CREATE TABLE LoanDeferrals (
  id $idType,
  loanId $integerType,
  deferredMonth $textType,
  FOREIGN KEY (loanId) REFERENCES Loans (id) ON DELETE CASCADE
)
''');

    await db.execute('''
CREATE TABLE Users (
  id $idType,
  username $textType UNIQUE,
  passwordHash $textType,
  isBiometricEnabled $boolType DEFAULT 0
)
''');
  }

  Future<int> addEmployee(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('Employee', row);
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

  Future<List<Map<String, dynamic>>> getAllEvents() async {
    final db = await instance.database;
    return await db.query('Events', orderBy: 'date DESC');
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

  Future<int> updateLeaveRequestStatus(int id, String status) async {
    final db = await instance.database;
    return await db.update(
      'LeaveRequests',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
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

  // Loan Deferral Methods
  Future<int> addLoanDeferral(int loanId, String month) async {
    final db = await instance.database;
    return await db.insert('LoanDeferrals', {
      'loanId': loanId,
      'deferredMonth': month,
    });
  }

  Future<List<String>> getLoanDeferrals(int loanId) async {
    final db = await instance.database;
    final result = await db.query(
      'LoanDeferrals',
      columns: ['deferredMonth'],
      where: 'loanId = ?',
      whereArgs: [loanId],
    );
    return result.map((e) => e['deferredMonth'] as String).toList();
  }

  Future<int> removeLoanDeferral(int loanId, String month) async {
    final db = await instance.database;
    return await db.delete(
      'LoanDeferrals',
      where: 'loanId = ? AND deferredMonth = ?',
      whereArgs: [loanId, month],
    );
  }

  // Event Methods
  Future<int> addEvent(Map<String, dynamic> row) async {
    final db = await instance.database;
    final rowWithDate = Map<String, dynamic>.from(row);
    if (!rowWithDate.containsKey('createdAt')) {
      rowWithDate['createdAt'] = DateTime.now().toIso8601String();
    }
    return await db.insert('Events', rowWithDate);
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

  // User Methods
  Future<int> createUser(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('Users', row);
  }

  Future<Map<String, dynamic>?> getUser(String username) async {
    final db = await instance.database;
    final maps = await db.query(
      'Users',
      where: 'username = ?',
      whereArgs: [username],
    );

    if (maps.isNotEmpty) {
      return maps.first;
    } else {
      return null;
    }
  }

  Future<int> updateUser(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.update(
      'Users',
      row,
      where: 'id = ?',
      whereArgs: [row['id']],
    );
  }

  Future<bool> hasUsers() async {
    final db = await instance.database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM Users'),
    );
    return count != null && count > 0;
  }

  Future<List<Map<String, dynamic>>> getAllUsersDebug() async {
    final db = await instance.database;
    return await db.query('Users');
  }

  Future<void> close() async {
    final db = await instance.database;
    await db.close();
    _database = null;
  }
}
