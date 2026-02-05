import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const ClaimProApp());
}


class ClaimProApp extends StatelessWidget {
  const ClaimProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ClaimPro',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
      ),
      home: const DashboardScreen(),
    );
  }
}

enum ClaimStatus {
  Draft,
  Submitted,
  Approved,
  Rejected,
  PartiallySettled,
}

class Bill {
  String title;
  double amount;

  Bill(this.title, this.amount);

  Map<String, dynamic> toJson() => {
        'title': title,
        'amount': amount,
      };

  factory Bill.fromJson(Map<String, dynamic> json) =>
      Bill(json['title'], json['amount']);
}

class Claim {
  String patientName;
  List<Bill> bills;
  double advance;
  double settlement;
  ClaimStatus status;

  Claim({
    required this.patientName,
    required this.bills,
    this.advance = 0,
    this.settlement = 0,
    this.status = ClaimStatus.Draft,
  });

  double get totalBills =>
      bills.fold(0.0, (sum, b) => sum + b.amount);

  double get pendingAmount =>
      totalBills - advance - settlement;

  Map<String, dynamic> toJson() => {
        'patientName': patientName,
        'bills': bills.map((b) => b.toJson()).toList(),
        'advance': advance,
        'settlement': settlement,
        'status': status.index,
      };

  factory Claim.fromJson(Map<String, dynamic> json) => Claim(
        patientName: json['patientName'],
        bills: (json['bills'] as List)
            .map((b) => Bill.fromJson(b))
            .toList(),
        advance: json['advance'],
        settlement: json['settlement'],
        status: ClaimStatus.values[json['status']],
      );
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Claim> claims = [];

  @override
  void initState() {
    super.initState();
    _loadClaims();
  }

  Future<void> _saveClaims() async {
    final prefs = await SharedPreferences.getInstance();
    final data =
        claims.map((c) => jsonEncode(c.toJson())).toList();
    await prefs.setStringList('claims', data);
  }

  Future<void> _loadClaims() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getStringList('claims');
    if (data != null) {
      setState(() {
        claims =
            data.map((e) => Claim.fromJson(jsonDecode(e))).toList();
      });
    }
  }

  Color statusColor(ClaimStatus s) {
    switch (s) {
      case ClaimStatus.Approved:
        return Colors.green;
      case ClaimStatus.Rejected:
        return Colors.red;
      case ClaimStatus.PartiallySettled:
        return Colors.orange;
      case ClaimStatus.Submitted:
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  void createClaim() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Create Claim'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Patient Name'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                setState(() {
                  claims.add(
                    Claim(patientName: controller.text.trim(), bills: []),
                  );
                });
                _saveClaims();
                Navigator.pop(context);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Lottie.asset('animations/first.json', height: 40),
            const SizedBox(width: 10),
            const Text('Insurance Claims Dashboard',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: createClaim,
        icon: const Icon(Icons.add),
        label: const Text('New Claim'),
      ),
      body: claims.isEmpty
          ? const Center(child: Text('No claims created'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: claims.length,
              itemBuilder: (_, i) {
                final c = claims[i];
                return Card(
                  elevation: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            Text(c.patientName,
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold)),
                            Chip(
                              label: Text(c.status.name),
                              backgroundColor:
                                  statusColor(c.status).withOpacity(0.15),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            _moneyTile(
                                'Total Bills', c.totalBills, Colors.indigo),
                            _moneyTile(
                                'Pending', c.pendingAmount, Colors.red),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            child: const Text('View Details →'),
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ClaimDetailsScreen(
                                          claim: c,
                                          onSave: _saveClaims),
                                ),
                              );
                              setState(() {});
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _moneyTile(String label, double value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 4),
        Text(
          '₹${value.toStringAsFixed(2)}',
          style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: color),
        ),
      ],
    );
  }
}

/* ===================== DETAILS ===================== */

class ClaimDetailsScreen extends StatefulWidget {
  final Claim claim;
  final VoidCallback onSave;

  const ClaimDetailsScreen(
      {super.key, required this.claim, required this.onSave});

  @override
  State<ClaimDetailsScreen> createState() => _ClaimDetailsScreenState();
}

class _ClaimDetailsScreenState extends State<ClaimDetailsScreen> {
  late TextEditingController advanceCtrl;
  late TextEditingController settlementCtrl;

  @override
  void initState() {
    super.initState();
    advanceCtrl =
        TextEditingController(text: widget.claim.advance.toString());
    settlementCtrl =
        TextEditingController(text: widget.claim.settlement.toString());
  }

  void addBill() {
    final title = TextEditingController();
    final amount = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Add Bill', style: TextStyle(fontSize: 18)),
            TextField(
                controller: title,
                decoration:
                    const InputDecoration(labelText: 'Description')),
            TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Amount')),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  widget.claim.bills.add(Bill(
                      title.text,
                      double.tryParse(amount.text) ?? 0));
                });
                widget.onSave();
                Navigator.pop(context);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.claim;

    return Scaffold(
      appBar: AppBar(title: Text(c.patientName)),
      floatingActionButton: FloatingActionButton(
        onPressed: addBill,
        child: const Icon(Icons.receipt_long),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Bills',
              style:
                  TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...c.bills.map(
            (b) => Card(
              child: ListTile(
                title: Text(b.title),
                trailing:
                    Text('₹${b.amount.toStringAsFixed(2)}'),
              ),
            ),
          ),
          const Divider(height: 32),
          _moneyInput('Advance', advanceCtrl,
              (v) => setState(() => c.advance = v)),
          _moneyInput('Settlement', settlementCtrl,
              (v) => setState(() => c.settlement = v)),
          Card(
            color: Colors.indigo.withOpacity(0.05),
            child: ListTile(
              title: const Text('Pending Amount'),
              trailing: Text(
                '₹${c.pendingAmount.toStringAsFixed(2)}',
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.red),
              ),
            ),
          ),
          const Divider(height: 32),
          DropdownButton<ClaimStatus>(
            value: c.status,
            isExpanded: true,
            items: ClaimStatus.values
                .map((s) =>
                    DropdownMenuItem(value: s, child: Text(s.name)))
                .toList(),
            onChanged: (s) {
              setState(() => c.status = s!);
              widget.onSave();
            },
          ),
        ],
      ),
    );
  }

  Widget _moneyInput(String label, TextEditingController controller,
      Function(double) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        onChanged: (v) {
          onChanged(double.tryParse(v) ?? 0);
          widget.onSave();
        },
      ),
    );
  }
}
