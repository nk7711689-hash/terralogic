import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/shared/widgets/farm_empty_state.dart';

class WorkersScreen extends StatefulWidget {
  const WorkersScreen({super.key});

  @override
  State<WorkersScreen> createState() => _WorkersScreenState();
}

class _WorkersScreenState extends State<WorkersScreen> {
  final _nameController = TextEditingController();
  final _salaryController = TextEditingController();
  String _selectedRole = 'worker'; // worker أو admin
  bool isArabic = true;

  // جلب كود المزرعة الخاص بالـ Owner الحالي لقراءة عمال مزرعته فقط
  String? currentFarmCode;

  @override
  void initState() {
    super.initState();
    _loadCurrentFarmCode();
  }

  Future<void> _loadCurrentFarmCode() async {
    User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (userDoc.exists && mounted) {
        final profile = userDoc.data() as Map<String, dynamic>;
        final farmCode = profile['farm_code']?.toString() ?? '';
        final role = profile['role']?.toString().toLowerCase();
        final isManager = ['owner', 'manager', 'admin'].contains(role);
        setState(() {
          currentFarmCode = farmCode;
        });
        if (farmCode.isNotEmpty && isManager) {
          try {
            await FarmSessionService.syncFarmMembersToWorkers(farmCode);
          } on FirebaseException catch (error) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  isArabic
                      ? 'تعذر تحديث قائمة أعضاء المزرعة: ${error.message ?? error.code}'
                      : 'Could not sync farm members: ${error.message ?? error.code}',
                ),
              ),
            );
          }
        }
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  // دالة إضافة عامل جديد إلى الفايربيس
  Future<void> _addWorker() async {
    if (_nameController.text.isEmpty || _salaryController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic ? 'الرجاء تعبئة جميع الحقول' : 'Please fill all fields',
          ),
        ),
      );
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('workers').add({
        'name': _nameController.text.trim(),
        'salary': double.parse(_salaryController.text.trim()),
        'role': _selectedRole,
        'farm_code': currentFarmCode, // ربط العامل بمزرعة هذا المزارع
        'createdAt': DateTime.now(),
      });

      _nameController.clear();
      _salaryController.clear();
      if (!mounted) return;
      Navigator.pop(context); // إغلاق النافذة المنبثقة
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  // دالة تعديل بيانات العامل (الراتب أو الصلاحية)
  Future<void> _editWorker(
    String docId,
    String currentName,
    double currentSalary,
    String currentRole,
  ) async {
    _nameController.text = currentName;
    _salaryController.text = currentSalary.toString();
    _selectedRole = currentRole;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isArabic ? 'تعديل بيانات العامل' : 'Edit Worker'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: isArabic ? 'الاسم' : 'Name',
              ),
            ),
            TextField(
              controller: _salaryController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: isArabic ? 'الراتب الشهري' : 'Salary',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('workers')
                  .doc(docId)
                  .update({
                    'name': _nameController.text.trim(),
                    'salary': double.parse(_salaryController.text.trim()),
                  });
              if (!mounted || !context.mounted) return;
              _nameController.clear();
              _salaryController.clear();
              Navigator.pop(context);
            },
            child: Text(isArabic ? 'حفظ التغييرات' : 'Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!FarmSessionService.isManager) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isArabic ? 'إدارة العمال' : 'Worker management'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              isArabic
                  ? 'إدارة بيانات الفريق متاحة للمالك والمدير فقط.'
                  : 'Team records are available to owners and managers only.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    if (currentFarmCode == null) {
      return Scaffold(body: FarmEmptyState(isArabic: isArabic));
    }
    if (currentFarmCode!.trim().isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isArabic ? 'إدارة شؤون العمال' : 'Workers Management'),
        ),
        body: FarmEmptyState(isArabic: isArabic),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'إدارة شؤون العمال' : 'Workers Management'),
        backgroundColor: Colors.green,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.green,
        onPressed: _showAddWorkerDialog,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        // جلب عمال هذه المزرعة فقط بشكل مباشر وحي (Real-time)
        stream: FirebaseFirestore.instance
            .collection('workers')
            .where('farm_code', isEqualTo: currentFarmCode)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = FarmSessionService.deduplicateWorkerDocuments(
            snapshot.data!.docs,
          );
          if (docs.isEmpty) {
            return Center(
              child: Text(
                isArabic
                    ? 'لا يوجد عمال مضافين حالياً'
                    : 'No workers added yet',
              ),
            );
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var worker = docs[index];
              final name = worker.data()['name']?.toString() ?? '';
              final role = worker.data()['role']?.toString() ?? 'worker';
              final roleLabel = isArabic
                  ? switch (role.toLowerCase()) {
                      'manager' || 'admin' => 'مدير',
                      'owner' => 'مالك',
                      'worker' => 'عامل',
                      _ => role,
                    }
                  : role;
              final phone = worker.data()['phone']?.toString().trim() ?? '';
              final email = worker.data()['email']?.toString().trim() ?? '';
              final status = worker.data()['status']?.toString() ?? 'active';
              final statusLabel = ['active', 'نشط'].contains(
                status.toLowerCase(),
              )
                  ? (isArabic ? 'نشط' : 'Active')
                  : (isArabic ? 'غير نشط' : 'Inactive');
              final salary = worker.data()['salary'];
              final contact = [phone, email]
                  .where((value) => value.isNotEmpty)
                  .join(' · ');
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.green,
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8EAF6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          roleLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3949AB),
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    [
                      isArabic
                          ? 'الحالة: $statusLabel'
                          : 'Status: $statusLabel',
                      if (contact.isNotEmpty) contact,
                      '${isArabic ? 'الراتب:' : 'Salary:'} \$${salary ?? 0}',
                    ].join(' · '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _editWorker(
                          worker.id,
                          name,
                          salary is num
                              ? salary.toDouble()
                              : double.tryParse(salary?.toString() ?? '') ?? 0,
                          role,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // نافذة منبثقة لإضافة عامل جديد
  void _showAddWorkerDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 24,
          right: 24,
          top: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isArabic ? 'إضافة عامل جديد للمزرعة' : 'Add New Worker',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: isArabic ? 'اسم العامل الكامل' : 'Worker Name',
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _salaryController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: isArabic ? 'الراتب الشهري (\$)' : 'Monthly Salary',
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: _addWorker,
                child: Text(
                  isArabic ? 'إضافة العامل الآن' : 'Add Worker',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
