import 'package:flutter/material.dart';
import 'db/database_helper.dart';
import 'models/expense.dart';
import 'models/favorite_item.dart';
import 'screens/saved_expenses_screen.dart';
import 'screens/schema_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ExpenseTrackerApp());
}

class ExpenseTrackerApp extends StatelessWidget {
  const ExpenseTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Expense> _expenses = [];
  Set<int> _savedExpenseIds = {};
  double _totalAmount = 0.0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final expenses = await DatabaseHelper.instance.getExpenses();
    final favorites = await DatabaseHelper.instance.getFavorites();
    final savedIds = favorites.map((f) => f.expenseId).toSet();

    double total = 0.0;
    for (var e in expenses) {
      total += e.amount;
    }

    setState(() {
      _expenses = expenses;
      _savedExpenseIds = savedIds;
      _totalAmount = total;
      _isLoading = false;
    });
  }

  Future<void> _toggleFavorite(Expense expense) async {
    if (expense.id == null) return;
    final expenseId = expense.id!;

    if (_savedExpenseIds.contains(expenseId)) {
      await DatabaseHelper.instance.removeFavorite(expenseId);
      setState(() {
        _savedExpenseIds.remove(expenseId);
      });
    } else {
      final favorite = FavoriteItem(
        expenseId: expenseId,
        title: expense.title,
        amount: expense.amount,
        category: expense.category,
        savedOn: DateTime.now().toIso8601String().split('T')[0],
      );
      await DatabaseHelper.instance.addFavorite(favorite);
      setState(() {
        _savedExpenseIds.add(expenseId);
      });
    }
  }

  Future<void> _deleteExpense(int id) async {
    await DatabaseHelper.instance.deleteExpense(id);
    await _loadData();
  }

  void _showAddExpenseDialog() {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final categoryController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add Expense'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
                TextField(
                  controller: categoryController,
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final title = titleController.text.trim();
                final amount = double.tryParse(amountController.text.trim()) ?? 0.0;
                final category = categoryController.text.trim();
                if (title.isNotEmpty && amount > 0) {
                  final newExpense = Expense(
                    title: title,
                    amount: amount,
                    category: category.isEmpty ? 'General' : category,
                    date: DateTime.now().toIso8601String().split('T')[0],
                  );
                  await DatabaseHelper.instance.insertExpense(newExpense);
                  if (context.mounted) Navigator.pop(context);
                  _loadData();
                }
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalStr = _totalAmount % 1 == 0
        ? _totalAmount.toInt().toString()
        : _totalAmount.toStringAsFixed(2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Tracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.star),
            tooltip: 'Saved Expenses',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SavedExpensesScreen()),
              );
              _loadData();
            },
          ),
          IconButton(
            icon: const Icon(Icons.schema),
            tooltip: 'Schema',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SchemaScreen()),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Card(
                  margin: const EdgeInsets.all(12),
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Expenses',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '₹$totalStr',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _expenses.isEmpty
                      ? const Center(child: Text('No expenses recorded yet.'))
                      : ListView.builder(
                          itemCount: _expenses.length,
                          itemBuilder: (context, index) {
                            final expense = _expenses[index];
                            final isSaved = expense.id != null &&
                                _savedExpenseIds.contains(expense.id!);
                            final amountStr = expense.amount % 1 == 0
                                ? expense.amount.toInt().toString()
                                : expense.amount.toString();

                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: ListTile(
                                leading: IconButton(
                                  icon: Icon(
                                    isSaved ? Icons.star : Icons.star_border,
                                    color: isSaved ? Colors.amber : null,
                                  ),
                                  onPressed: () => _toggleFavorite(expense),
                                ),
                                title: Text(
                                  expense.title,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text('${expense.category} • ${expense.date}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '₹$amountStr',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.grey),
                                      onPressed: () => _deleteExpense(expense.id!),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddExpenseDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}
