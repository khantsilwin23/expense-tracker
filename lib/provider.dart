import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class Expense {
  int? id;
  String title;
  double amount;
  String category;
  DateTime date;
  String type; // 'income' or 'expense'

  Expense({
    this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.date,
    required this.type,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'category': category,
      'date': date.toIso8601String(),
      'type': type,
    };
  }

  factory Expense.fromMap(Map<String, dynamic> map) {
    return Expense(
      id: map['id'],
      title: map['title'],
      amount: map['amount'],
      category: map['category'],
      date: DateTime.parse(map['date']),
      type: map['type'],
    );
  }
}

class ExpenseProvider extends ChangeNotifier {
  List<Expense> _expenses = [];
  List<Expense> get expenses => _expenses;

  double get totalIncome {
    return _expenses
        .where((e) => e.type == 'income')
        .fold(0.0, (sum, expense) => sum + expense.amount);
  }

  double get totalExpense {
    return _expenses
        .where((e) => e.type == 'expense')
        .fold(0.0, (sum, expense) => sum + expense.amount);
  }

  double get balance => totalIncome - totalExpense;

  // Monthly summary
  Map<String, double> getMonthlySummary(int year, int month) {
    final filtered = _expenses.where((expense) {
      return expense.date.year == year && expense.date.month == month;
    }).toList();

    final income = filtered
        .where((e) => e.type == 'income')
        .fold(0.0, (sum, expense) => sum + expense.amount);

    final expense = filtered
        .where((e) => e.type == 'expense')
        .fold(0.0, (sum, expense) => sum + expense.amount);

    return {
      'income': income,
      'expense': expense,
      'balance': income - expense,
    };
  }

  // Category-wise summary
  Map<String, double> getCategorySummary(String type) {
    final filtered = _expenses.where((e) => e.type == type).toList();
    final Map<String, double> categoryMap = {};

    for (var expense in filtered) {
      categoryMap.update(
        expense.category,
        (value) => value + expense.amount,
        ifAbsent: () => expense.amount,
      );
    }

    return categoryMap;
  }

  // Database helper
  static Database? _database;
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await initDatabase();
    return _database!;
  }

  initDatabase() async {
    final path = join(await getDatabasesPath(), 'expenses.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE expenses(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT,
            amount REAL,
            category TEXT,
            date TEXT,
            type TEXT
          )
        ''');
      },
    );
  }

  Future<void> loadExpenses() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('expenses');
    _expenses = List.generate(maps.length, (i) => Expense.fromMap(maps[i]));
    notifyListeners();
  }

  Future<void> addExpense(Expense expense) async {
    final db = await database;
    await db.insert('expenses', expense.toMap());
    _expenses.add(expense);
    notifyListeners();
  }

  Future<void> deleteExpense(int id) async {
    final db = await database;
    await db.delete(
      'expenses',
      where: 'id = ?',
      whereArgs: [id],
    );
    _expenses.removeWhere((expense) => expense.id == id);
    notifyListeners();
  }

  // Get expenses for specific month
  List<Expense> getExpensesForMonth(int year, int month) {
    return _expenses.where((expense) {
      return expense.date.year == year && expense.date.month == month;
    }).toList();
  }
}
