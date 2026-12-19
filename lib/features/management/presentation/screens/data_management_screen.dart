import 'dart:io';
import 'dart:convert';

import 'package:excel/excel.dart' hide Border;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:terralogic/core/cloudinary_service.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/terra_theme.dart';
import 'package:terralogic/features/management/data/crop_import_parser.dart';
import 'package:terralogic/shared/widgets/farm_empty_state.dart';

class DataManagementScreen extends StatefulWidget {
  final bool isArabic;
  const DataManagementScreen({super.key, this.isArabic = true});

  @override
  State<DataManagementScreen> createState() => _DataManagementScreenState();
}

class _DataManagementScreenState extends State<DataManagementScreen>
    with SingleTickerProviderStateMixin {
  final ImagePicker _imagePicker = ImagePicker();
  final Set<String> _uploadingCropImageIds = {};
  bool _isImportingCrops = false;
  String? currentFarmCode;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadFarmCode();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadFarmCode() async {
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
                  widget.isArabic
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

  static double _toDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    if (val is String) {
      String clean = val
          .replaceAll('٠', '0')
          .replaceAll('١', '1')
          .replaceAll('٢', '2')
          .replaceAll('٣', '3')
          .replaceAll('٤', '4')
          .replaceAll('٥', '5')
          .replaceAll('٦', '6')
          .replaceAll('٧', '7')
          .replaceAll('٨', '8')
          .replaceAll('٩', '9')
          .replaceAll('٫', '.')
          .replaceAll(',', '.')
          .trim();
      return double.tryParse(clean) ?? 0.0;
    }
    return 0.0;
  }

  Future<void> _importCropsFromFile(bool isAr) async {
    if (!FarmSessionService.canManageFarmSettings) {
      _showImportMessage(
        isAr
            ? 'استيراد المحاصيل متاح لمالك المزرعة والمدير فقط.'
            : 'Only the farm owner or manager can import crops.',
      );
      return;
    }

    final farmCode = FarmSessionService.currentFarmCode.trim();
    try {
      final selection = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx', 'csv'],
        withData: true,
      );
      if (!mounted || selection == null) return;

      final file = selection.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw const FormatException(
          'The selected file is empty or unreadable.',
        );
      }

      final extension = (file.extension ?? file.name.split('.').last)
          .toLowerCase();
      final List<List<String>> rows;
      if (extension == 'csv') {
        rows = parseCropCsv(utf8.decode(bytes, allowMalformed: false));
      } else if (extension == 'xlsx') {
        final workbook = Excel.decodeBytes(bytes);
        final sheets = workbook.tables.values;
        if (sheets.isEmpty) {
          throw const FormatException('The Excel file has no worksheets.');
        }
        rows = sheets.first.rows
            .map((row) => row.map(_excelCellText).toList(growable: false))
            .toList(growable: false);
      } else {
        throw const FormatException('Choose an .xlsx or .csv file.');
      }

      final importResult = parseCropRows(rows, isArabic: isAr);
      if (importResult.crops.isEmpty) {
        _showImportMessage(
          isAr
              ? 'لا توجد صفوف صالحة للاستيراد. الصفوف المتجاوزة: ${importResult.skippedRows}.'
              : 'No valid crop rows to import. Skipped rows: ${importResult.skippedRows}.',
        );
        return;
      }

      final previewNames = importResult.crops
          .take(5)
          .map((crop) => '• ${crop['name']}')
          .join('\n');
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(isAr ? 'تأكيد استيراد المحاصيل' : 'Confirm crop import'),
          content: Text(
            isAr
                ? 'سيتم استيراد ${importResult.crops.length} محصول. '
                      'الصفوف المتجاوزة: ${importResult.skippedRows}.\n\n'
                      '$previewNames'
                : '${importResult.crops.length} crops are ready to import. '
                      'Skipped rows: ${importResult.skippedRows}.\n\n'
                      '$previewNames',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(isAr ? 'استيراد' : 'Import'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      if (!FarmSessionService.canManageFarmSettings ||
          FarmSessionService.currentFarmCode.trim() != farmCode) {
        throw StateError(
          isAr
              ? 'تغيرت صلاحية المزرعة أو المزرعة النشطة قبل الحفظ.'
              : 'Farm access or active farm changed before saving.',
        );
      }

      setState(() => _isImportingCrops = true);
      final crops = FirebaseFirestore.instance.collection('crops');
      var importedCount = 0;
      for (var start = 0; start < importResult.crops.length; start += 450) {
        if (!mounted) return;
        if (!FarmSessionService.canManageFarmSettings ||
            FarmSessionService.currentFarmCode.trim() != farmCode) {
          throw StateError(
            isAr
                ? 'تغيرت صلاحية المزرعة أو المزرعة النشطة أثناء الاستيراد.'
                : 'Farm access or active farm changed during import.',
          );
        }

        final end = (start + 450 < importResult.crops.length)
            ? start + 450
            : importResult.crops.length;
        final batch = FirebaseFirestore.instance.batch();
        for (final crop in importResult.crops.sublist(start, end)) {
          batch.set(crops.doc(), {
            ...crop,
            'farm_code': farmCode,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
        importedCount += end - start;
      }

      if (mounted) {
        _showImportMessage(
          isAr
              ? 'تم استيراد $importedCount محصول. الصفوف المتجاوزة: ${importResult.skippedRows}.'
              : 'Imported $importedCount crops. Skipped rows: ${importResult.skippedRows}.',
        );
      }
    } on FormatException catch (error) {
      if (mounted) {
        _showImportMessage(
          isAr
              ? 'تعذر قراءة الملف: ${error.message}'
              : 'Could not read the file: ${error.message}',
          isError: true,
        );
      }
    } catch (error) {
      if (mounted) {
        _showImportMessage(
          isAr
              ? 'تعذر استيراد المحاصيل: $error'
              : 'Could not import crops: $error',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isImportingCrops = false);
    }
  }

  String _excelCellText(Data? cell) {
    final value = cell?.value;
    if (value == null) return '';
    if (value is TextCellValue) return value.value.toString().trim();
    if (value is DateCellValue) {
      final date = value.asDateTimeUtc();
      return '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    }
    return value.toString().trim();
  }

  void _showImportMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : null,
      ),
    );
  }

  void _showNotesDialog(String title, String notes) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: const TextStyle(
            color: Color(0xFF2E7D32),
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        content: Text(
          notes.isEmpty
              ? (widget.isArabic
                    ? "لا توجد ملاحظات مسجلة"
                    : "No additional notes")
              : notes,
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              widget.isArabic ? "إغلاق" : "Close",
              style: const TextStyle(color: Color(0xFF2E7D32)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;
    final theme = Theme.of(context);
    final isDark = TerraTheme.isDark(context);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: TerraTheme.pageBackground(context),
        appBar: AppBar(
          title: Text(
            isAr ? "إدارة بيانات المزرعة" : "Farm Data Management",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(56),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark
                    ? TerraTheme.darkBackground
                    : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(14),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: isDark ? TerraTheme.darkRaisedSurface : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                labelColor: theme.colorScheme.primary,
                unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                tabs: [
                  Tab(
                    icon: const Icon(Icons.eco_rounded, size: 20),
                    text: isAr ? "المحاصيل" : "Crops",
                  ),
                  Tab(
                    icon: const Icon(Icons.people_alt_rounded, size: 20),
                    text: isAr ? "العمال" : "Workers",
                  ),
                ],
              ),
            ),
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [_buildCropsView(isAr), _buildWorkersView(isAr)],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: isDark
              ? const Color(0xFF28613F)
              : const Color(0xFF2E7D32),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          icon: const Icon(Icons.add_rounded, color: Colors.white),
          label: Text(
            isAr ? "إضافة جديد" : "Add New",
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          onPressed: () {
            if (_tabController.index == 0) {
              _showAddCropBottomSheet(isAr);
            } else {
              if (FarmSessionService.isManager) {
                _showAddWorkerBottomSheet(isAr);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'إدارة وتعيين العمال مقتصرة على مدير المزرعة'
                          : 'Managing staff roster is restricted to managers',
                    ),
                    backgroundColor: Colors.orange.shade800,
                  ),
                );
              }
            }
          },
        ),
      ),
    );
  }

  // --- قسم المحاصيل ---
  Widget _buildCropsView(bool isAr) {
    final farmCode = FarmSessionService.currentFarmCode;
    if (farmCode.isEmpty) return FarmEmptyState(isArabic: isAr);

    final canViewFinancials = FarmSessionService.canViewFinancials;
    return Column(
      children: [
        if (FarmSessionService.canManageFarmSettings)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isImportingCrops
                    ? null
                    : () => _importCropsFromFile(isAr),
                icon: _isImportingCrops
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file_rounded),
                label: Text(
                  _isImportingCrops
                      ? (isAr ? 'جارٍ الاستيراد...' : 'Importing...')
                      : (isAr ? 'استيراد من إكسل' : 'Import from Excel'),
                ),
              ),
            ),
          ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('crops')
                .where('farm_code', isEqualTo: farmCode)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
                );
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Colors.red,
                          size: 48,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isAr
                              ? "حدث خطأ أثناء قراءة المحاصيل:"
                              : "Error reading crops:",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "${snapshot.error}",
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              }

              final cropsDocs = snapshot.hasData ? snapshot.data!.docs : [];

              if (cropsDocs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.spa_outlined,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isAr
                            ? "لا توجد محاصيل مضافة حتى الآن"
                            : "No crops added yet",
                        style: TextStyle(
                          fontSize: 15,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isAr
                            ? "اضغط على زر الإضافة بالأسفل لإضافة أول محصول"
                            : "Tap the add button below to add your first crop",
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }

              double totalQuantity = 0.0;
              double totalSales = 0.0;
              for (var doc in cropsDocs) {
                var d = doc.data() as Map<String, dynamic>;
                totalQuantity += _toDouble(d['quantity']);
                totalSales += _toDouble(d['sales']);
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricCard(
                          isAr ? "إجمالي المحاصيل" : "Total Crops",
                          "${cropsDocs.length}",
                          Icons.inventory_2_outlined,
                          const Color(0xFF2E7D32),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMetricCard(
                          isAr ? "الكمية الكلية" : "Total Qty",
                          "$totalQuantity ${isAr ? 'كغم' : 'kg'}",
                          Icons.scale_outlined,
                          Colors.teal,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMetricCard(
                          isAr ? "المبيعات" : "Sales",
                          "$totalSales JD",
                          Icons.payments_outlined,
                          Colors.amber.shade800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  ...cropsDocs.asMap().entries.map((entry) {
                    int index = entry.key;
                    var doc = entry.value;
                    final data = doc.data() as Map<String, dynamic>;
                    final String id = doc.id;

                    final String name =
                        data['name']?.toString() ??
                        (isAr ? 'بدون اسم' : 'Unnamed');
                    final String type =
                        data['type']?.toString() ??
                        (isAr ? 'خضار' : 'Vegetables');
                    final String harvestDate =
                        data['harvestDate']?.toString() ?? '-';
                    final double quantity = _toDouble(data['quantity']);
                    final double cost = _toDouble(data['cost']);
                    final double sales = _toDouble(data['sales']);
                    final String status =
                        data['status']?.toString() ??
                        (isAr ? 'ممتاز' : 'Excellent');
                    final String notes = data['notes']?.toString() ?? '';

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: TerraTheme.borderColor(context),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    _buildCropPhotoPicker(
                                      imageUrl: data['image_url']?.toString(),
                                      width: 52,
                                      height: 52,
                                      canEdit:
                                          FarmSessionService.canEditCropDetails,
                                      isUploading: _uploadingCropImageIds
                                          .contains(id),
                                      onTap:
                                          FarmSessionService.canEditCropDetails
                                          ? () =>
                                                _uploadCropPhotoToCrop(id, isAr)
                                          : null,
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        Text(
                                          "#CRP-${index + 1} · $type",
                                          style: TextStyle(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: TerraTheme.isDark(context)
                                            ? ((status == "ممتاز" ||
                                                      status == "Excellent")
                                                  ? const Color(0xFF24382A)
                                                  : const Color(0xFF3B3020))
                                            : ((status == "ممتاز" ||
                                                      status == "Excellent")
                                                  ? const Color(0xFFE8F5E9)
                                                  : const Color(0xFFFFF3E0)),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        status,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: TerraTheme.isDark(context)
                                              ? ((status == "ممتاز" ||
                                                        status == "Excellent")
                                                    ? TerraTheme.darkGreen
                                                    : const Color(0xFFFFC45C))
                                              : ((status == "ممتاز" ||
                                                        status == "Excellent")
                                                    ? const Color(0xFF2E7D32)
                                                    : Colors.orange.shade800),
                                        ),
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      icon: Icon(
                                        Icons.more_vert_rounded,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                      onSelected: (value) => _handleCropAction(
                                        value,
                                        doc,
                                        id,
                                        name,
                                        notes,
                                        isAr,
                                      ),
                                      itemBuilder: (context) => [
                                        PopupMenuItem(
                                          value: 'details',
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.info_outline,
                                                size: 18,
                                                color: Colors.blue,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                isAr ? 'التفاصيل' : 'Details',
                                              ),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                                color: Colors.orange,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(isAr ? 'تعديل' : 'Edit'),
                                            ],
                                          ),
                                        ),
                                        if (FarmSessionService.isManager)
                                          PopupMenuItem(
                                            value: 'delete',
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.delete_outline,
                                                  size: 18,
                                                  color: Colors.red,
                                                ),
                                                const SizedBox(width: 8),
                                                Text(isAr ? 'حذف' : 'Delete'),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: TerraTheme.raisedSurfaceColor(context),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  _buildInfoMiniItem(
                                    isAr ? "الكمية" : "Quantity",
                                    "$quantity ${isAr ? 'كغم' : 'kg'}",
                                  ),
                                  if (canViewFinancials)
                                    _buildInfoMiniItem(
                                      isAr ? "التكلفة" : "Cost",
                                      "$cost JD",
                                    ),
                                  if (canViewFinancials)
                                    _buildInfoMiniItem(
                                      isAr ? "المبيعات" : "Sales",
                                      sales == 0
                                          ? (isAr ? "لم يبع" : "Not Sold")
                                          : "$sales JD",
                                    ),
                                  _buildInfoMiniItem(
                                    isAr ? "القطاف" : "Harvest",
                                    harvestDate,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  // --- قسم العمال ---
  Widget _buildWorkersView(bool isAr) {
    if (FarmSessionService.currentFarmCode.isEmpty) {
      return FarmEmptyState(isArabic: isAr);
    }

    if (!FarmSessionService.isManager) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            isAr
                ? 'بيانات الفريق متاحة للمالك فقط حتى اعتماد تفويضات المدير.'
                : 'Team records are owner-only until manager scopes are configured.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ),
      );
    }
    final farmCode = FarmSessionService.currentFarmCode;
    final canViewFinancials = FarmSessionService.canViewFinancials;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: farmCode.isEmpty
          ? const Stream<QuerySnapshot<Map<String, dynamic>>>.empty()
          : FirebaseFirestore.instance
                .collection('workers')
                .where('farm_code', isEqualTo: farmCode)
                .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Colors.red,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isAr
                        ? "حدث خطأ أثناء قراءة بيانات العمال:"
                        : "Error reading workers:",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "${snapshot.error}",
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        final workersDocs = snapshot.hasData
            ? FarmSessionService.deduplicateWorkerDocuments(snapshot.data!.docs)
            : <QueryDocumentSnapshot<Map<String, dynamic>>>[];

        if (workersDocs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.people_outline_rounded,
                  size: 64,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 12),
                Text(
                  isAr
                      ? "لا يوجد عمال مسجلين حالياً"
                      : "No registered workers found",
                  style: TextStyle(
                    fontSize: 15,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isAr
                      ? "اضغط على زر الإضافة بالأسفل لإضافة أول عامل"
                      : "Tap the add button below to add your first worker",
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        }

        int activeCount = 0;
        double totalPayroll = 0.0;
        for (var doc in workersDocs) {
          final d = doc.data();
          String s = d['status']?.toString() ?? 'نشط';
          if (s.toLowerCase() == 'نشط' || s.toLowerCase() == 'active') {
            activeCount++;
          }
          if (canViewFinancials) totalPayroll += _toDouble(d['salary']);
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
          children: [
            Row(
              children: [
                if (canViewFinancials)
                  Expanded(
                    child: _buildMetricCard(
                      isAr ? "إجمالي الفريق" : "Total Team",
                      "${workersDocs.length}",
                      Icons.badge_outlined,
                      const Color(0xFF2E7D32),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricCard(
                    isAr ? "أعضاء الفريق النشطين" : "Active Team Members",
                    "$activeCount",
                    Icons.how_to_reg_outlined,
                    Colors.teal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricCard(
                    isAr ? "الرواتب" : "Payroll",
                    "$totalPayroll JD",
                    Icons.account_balance_wallet_outlined,
                    Colors.amber.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            ...workersDocs.asMap().entries.map((entry) {
              var doc = entry.value;
              final data = doc.data();

              final String name =
                  data['name']?.toString() ?? (isAr ? 'بدون اسم' : 'Unnamed');
              final String role =
                  data['role']?.toString() ??
                  (isAr ? 'عامل قطاف' : 'Harvester');
              final roleLabel = isAr
                  ? switch (role.toLowerCase()) {
                      'manager' || 'admin' => 'مدير',
                      'owner' => 'مالك',
                      'worker' => 'عامل',
                      _ => role,
                    }
                  : role;
              final String status =
                  data['status']?.toString() ?? (isAr ? 'نشط' : 'Active');
              final String salaryType =
                  data['salaryType']?.toString() ?? (isAr ? 'شهري' : 'Monthly');
              final double salary = _toDouble(data['salary']);
              final String notes = data['notes']?.toString() ?? '';
              final String photoUrl =
                  data['photo_url']?.toString().trim() ?? '';
              final isActiveStatus = [
                'نشط',
                'active',
              ].contains(status.toLowerCase());
              final statusLabel = isActiveStatus
                  ? (isAr ? 'نشط' : 'Active')
                  : (isAr ? 'غير نشط' : 'Inactive');

              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: TerraTheme.borderColor(context)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: TerraTheme.raisedSurfaceColor(context),
                        child: photoUrl.isEmpty
                            ? _workerAvatarFallback()
                            : ClipOval(
                                child: Image.network(
                                  photoUrl,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  loadingBuilder:
                                      (context, child, loadingProgress) =>
                                          loadingProgress == null
                                          ? child
                                          : _workerAvatarFallback(),
                                  errorBuilder: (context, error, stackTrace) =>
                                      _workerAvatarFallback(),
                                ),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: TerraTheme.raisedSurfaceColor(
                                      context,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    roleLabel,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: TerraTheme.isDark(context)
                                          ? const Color(0xFFB7C7FF)
                                          : const Color(0xFF3949AB),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: TerraTheme.isDark(context)
                                        ? (isActiveStatus
                                              ? const Color(0xFF24382A)
                                              : TerraTheme.darkRaisedSurface)
                                        : (isActiveStatus
                                              ? const Color(0xFFE8F5E9)
                                              : Colors.grey.shade200),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isActiveStatus
                                          ? (TerraTheme.isDark(context)
                                                ? TerraTheme.darkGreen
                                                : const Color(0xFF2E7D32))
                                          : Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            if (canViewFinancials)
                              Text(
                                "${isAr ? 'راتب' : 'Salary'} $salaryType: $salary JD",
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          color: Colors.grey,
                        ),
                        onSelected: (value) =>
                            _handleWorkerAction(value, doc, name, notes, isAr),
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'details',
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.info_outline,
                                  size: 18,
                                  color: Colors.blue,
                                ),
                                const SizedBox(width: 8),
                                Text(isAr ? 'التفاصيل' : 'Details'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: Colors.orange,
                                ),
                                const SizedBox(width: 8),
                                Text(isAr ? 'تعديل' : 'Edit'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TerraTheme.surfaceColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: TerraTheme.borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _workerAvatarFallback() => Icon(
    Icons.person_rounded,
    color: Theme.of(context).colorScheme.primary,
    size: 24,
  );

  Widget _buildInfoMiniItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildCropPhotoPicker({
    required String? imageUrl,
    required double width,
    required double height,
    required bool canEdit,
    required bool isUploading,
    VoidCallback? onTap,
    File? selectedImage,
  }) {
    final trimmedUrl = imageUrl?.trim() ?? '';
    final Widget image;
    if (selectedImage != null) {
      image = Image.file(
        selectedImage,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _cropPhotoPlaceholder(width, height),
      );
    } else if (trimmedUrl.isNotEmpty) {
      image = Image.network(
        trimmedUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _cropPhotoPlaceholder(width, height),
      );
    } else {
      image = _cropPhotoPlaceholder(width, height);
    }

    return InkWell(
      onTap: canEdit ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              image,
              if (canEdit)
                Positioned(
                  right: 3,
                  bottom: 3,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.camera_alt_rounded,
                      size: width < 70 ? 12 : 17,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              if (isUploading)
                const ColoredBox(
                  color: Color(0x66000000),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cropPhotoPlaceholder(double width, double height) {
    return ColoredBox(
      color: TerraTheme.raisedSurfaceColor(context),
      child: Center(
        child: Icon(
          Icons.eco_rounded,
          color: Theme.of(context).colorScheme.primary,
          size: (width < height ? width : height) * 0.48,
        ),
      ),
    );
  }

  Future<ImageSource?> _chooseCropPhotoSource(bool isAr) {
    return showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(isAr ? 'اختيار من المعرض' : 'Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(isAr ? 'التقاط صورة' : 'Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
  }

  Future<File?> _pickCropPhoto(bool isAr, BuildContext modalContext) async {
    final source = await _chooseCropPhotoSource(isAr);
    if (!modalContext.mounted || source == null) return null;

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (!modalContext.mounted || picked == null) return null;
      return File(picked.path);
    } catch (error) {
      if (modalContext.mounted) {
        ScaffoldMessenger.of(modalContext).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر اختيار الصورة: $error'
                  : 'Could not select the image: $error',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
  }

  Future<void> _uploadCropPhotoToCrop(String cropId, bool isAr) async {
    if (!FarmSessionService.canEditCropDetails) return;
    final photo = await _pickCropPhoto(isAr, context);
    if (!mounted || photo == null) return;
    if (!FarmSessionService.canEditCropDetails) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'لم تعد لديك صلاحية تعديل صورة المحصول.'
                : 'You no longer have permission to edit crop photos.',
          ),
        ),
      );
      return;
    }

    setState(() => _uploadingCropImageIds.add(cropId));
    try {
      final imageUrl = await const CloudinaryService().uploadImage(photo);
      if (imageUrl == null) {
        throw const FormatException('Image upload returned no image URL.');
      }
      if (!mounted) return;
      if (!FarmSessionService.canEditCropDetails) {
        throw StateError(
          isAr
              ? 'لم تعد لديك صلاحية تعديل صورة المحصول.'
              : 'You no longer have permission to edit crop photos.',
        );
      }
      await FirebaseFirestore.instance.collection('crops').doc(cropId).update({
        'image_url': imageUrl,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAr ? 'تم تحديث صورة المحصول' : 'Crop photo updated'),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذر رفع صورة المحصول: $error'
                  : 'Could not upload crop photo: $error',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _uploadingCropImageIds.remove(cropId));
      }
    }
  }

  void _handleCropAction(
    String action,
    DocumentSnapshot doc,
    String id,
    String name,
    String notes,
    bool isAr,
  ) async {
    if (action == 'details') {
      _showNotesDialog(name, notes);
    } else if (action == 'edit') {
      if (FarmSessionService.canEditCropDetails) {
        _showEditCropBottomSheet(isAr, doc);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'لا تملك صلاحية تعديل بيانات المحاصيل.'
                  : 'You do not have permission to edit crop details.',
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
    } else if (action == 'delete') {
      if (!FarmSessionService.canDeleteFarmRecords) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'صلاحية حذف السجلات مقيدة من قبل المدير'
                  : 'Deleting records is restricted by manager',
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(isAr ? 'حذف المحصول؟' : 'Delete crop?'),
          content: Text(
            isAr
                ? 'سيُحذف سجل المحصول نهائيًا. هل تريد المتابعة؟'
                : 'This crop record will be permanently deleted. Continue?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(isAr ? 'حذف' : 'Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      try {
        await FirebaseFirestore.instance.collection('crops').doc(id).delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isAr ? 'تم حذف المحصول بنجاح ✅' : 'Crop deleted successfully ✅',
              ),
              backgroundColor: const Color(0xFF2E7D32),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(isAr ? 'خطأ أثناء الحذف: $e' : 'Delete error: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _handleWorkerAction(
    String action,
    DocumentSnapshot doc,
    String name,
    String notes,
    bool isAr,
  ) async {
    if (action == 'details') {
      _showNotesDialog(name, notes);
    } else if (action == 'edit') {
      if (FarmSessionService.isManager) {
        _showEditWorkerBottomSheet(isAr, doc);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعديل بيانات العمال مقتصر على المدير'
                  : 'Editing staff is restricted to managers',
            ),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
    }
  }

  // نافذة إضافة محصول
  void _showAddCropBottomSheet(bool isAr) {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final salesCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final plantDateCtrl = TextEditingController();
    final harvestDateCtrl = TextEditingController();

    String selectedType = isAr ? 'خضار' : 'Vegetables';
    String selectedStatus = isAr ? 'ممتاز' : 'Excellent';
    File? selectedCropPhoto;
    bool isSaving = false;

    Future<void> selectDate(
      BuildContext ctx,
      TextEditingController ctrl,
    ) async {
      DateTime? picked = await showDatePicker(
        context: ctx,
        initialDate: DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime(2030),
      );
      if (picked != null) {
        ctrl.text =
            "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TerraTheme.surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isAr ? 'إضافة محصول جديد' : 'Add New Crop',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2E7D32),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  isAr ? 'صورة المحصول (اختياري)' : 'Crop photo (optional)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Center(
                  child: _buildCropPhotoPicker(
                    imageUrl: null,
                    selectedImage: selectedCropPhoto,
                    width: 132,
                    height: 104,
                    canEdit: !isSaving,
                    isUploading: isSaving,
                    onTap: isSaving
                        ? null
                        : () async {
                            final photo = await _pickCropPhoto(isAr, context);
                            if (photo == null || !context.mounted) return;
                            setModalState(() => selectedCropPhoto = photo);
                          },
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'اسم المحصول *' : 'Crop Name *',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: InputDecoration(
                    labelText: isAr ? 'نوع المحصول' : 'Crop Category',
                  ),
                  items:
                      (isAr
                              ? ['خضار', 'فواكه', 'حبوب']
                              : ['Vegetables', 'Fruits', 'Grains'])
                          .map(
                            (t) => DropdownMenuItem(value: t, child: Text(t)),
                          )
                          .toList(),
                  onChanged: (val) => setModalState(() => selectedType = val!),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: plantDateCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: isAr ? 'تاريخ الزراعة' : 'Planting Date',
                          suffixIcon: const Icon(
                            Icons.calendar_today,
                            size: 18,
                          ),
                        ),
                        onTap: () => selectDate(context, plantDateCtrl),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: harvestDateCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: isAr ? 'تاريخ القطاف' : 'Harvest Date',
                          suffixIcon: const Icon(
                            Icons.calendar_today,
                            size: 18,
                          ),
                        ),
                        onTap: () => selectDate(context, harvestDateCtrl),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: isAr
                              ? 'الكمية (كغم) *'
                              : 'Quantity (kg) *',
                        ),
                      ),
                    ),
                    if (FarmSessionService.canViewFinancials) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: costCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isAr ? 'التكلفة (JD)' : 'Cost (JD)',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (FarmSessionService.canViewFinancials) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: salesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'سعر البيع المستلم (0 إن لم يبع)'
                          : 'Sales Revenue (0 if not sold)',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedStatus,
                  decoration: InputDecoration(
                    labelText: isAr ? 'حالة الجودة' : 'Quality Status',
                  ),
                  items:
                      (isAr
                              ? ['ممتاز', 'متوسط', 'ضعيف']
                              : ['Excellent', 'Medium', 'Poor'])
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                  onChanged: (val) =>
                      setModalState(() => selectedStatus = val!),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'ملاحظات وتفاصيل' : 'Notes & Details',
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (nameCtrl.text.trim().isEmpty) return;
                          setModalState(() => isSaving = true);
                          try {
                            String? imageUrl;
                            if (selectedCropPhoto != null) {
                              imageUrl = await const CloudinaryService()
                                  .uploadImage(selectedCropPhoto!);
                              if (imageUrl == null) {
                                throw const FormatException(
                                  'Image upload returned no image URL.',
                                );
                              }
                              if (!FarmSessionService.canEditCropDetails) {
                                throw StateError(
                                  'Crop photo editing permission has changed.',
                                );
                              }
                            }
                            if (!context.mounted) return;
                            final cropData = <String, dynamic>{
                              'name': nameCtrl.text.trim(),
                              'type': selectedType,
                              'plantDate': plantDateCtrl.text.isEmpty
                                  ? '-'
                                  : plantDateCtrl.text.trim(),
                              'harvestDate': harvestDateCtrl.text.isEmpty
                                  ? '-'
                                  : harvestDateCtrl.text.trim(),
                              'quantity': _toDouble(qtyCtrl.text),
                              'status': selectedStatus,
                              'notes': notesCtrl.text.trim(),
                              'farm_code': currentFarmCode ?? '',
                              'createdAt': FieldValue.serverTimestamp(),
                              if (imageUrl != null) 'image_url': imageUrl,
                            };
                            if (FarmSessionService.canViewFinancials) {
                              cropData['cost'] = _toDouble(costCtrl.text);
                              cropData['sales'] = _toDouble(salesCtrl.text);
                            }
                            await FirebaseFirestore.instance
                                .collection('crops')
                                .add(cropData);

                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تم حفظ المحصول بنجاح ✅'
                                        : 'Crop saved successfully ✅',
                                  ),
                                  backgroundColor: const Color(0xFF2E7D32),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              setModalState(() => isSaving = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'خطأ أثناء الحفظ: $e'
                                        : 'Save error: $e',
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                  child: Text(
                    isSaving
                        ? (isAr ? 'جارٍ الحفظ...' : 'Saving...')
                        : (isAr ? 'حفظ المحصول' : 'Save Crop'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // نافذة تعديل محصول
  void _showEditCropBottomSheet(bool isAr, DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final nameCtrl = TextEditingController(
      text: data['name']?.toString() ?? '',
    );
    final qtyCtrl = TextEditingController(
      text: (data['quantity'] ?? '').toString(),
    );
    final costCtrl = TextEditingController(
      text: (data['cost'] ?? '0.0').toString(),
    );
    final salesCtrl = TextEditingController(
      text: (data['sales'] ?? '0.0').toString(),
    );
    final notesCtrl = TextEditingController(
      text: data['notes']?.toString() ?? '',
    );
    final plantDateCtrl = TextEditingController(
      text: data['plantDate']?.toString() ?? '',
    );
    final harvestDateCtrl = TextEditingController(
      text: data['harvestDate']?.toString() ?? '',
    );

    String selectedType =
        data['type']?.toString() ?? (isAr ? 'خضار' : 'Vegetables');
    String selectedStatus =
        data['status']?.toString() ?? (isAr ? 'ممتاز' : 'Excellent');
    final existingImageUrl = data['image_url']?.toString();
    File? selectedCropPhoto;
    bool isSaving = false;

    Future<void> selectDate(
      BuildContext ctx,
      TextEditingController ctrl,
    ) async {
      DateTime? picked = await showDatePicker(
        context: ctx,
        initialDate: DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime(2030),
      );
      if (picked != null) {
        ctrl.text =
            "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TerraTheme.surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isAr ? "تعديل بيانات المحصول" : "Edit Crop Details",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.orange,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  isAr ? 'صورة المحصول' : 'Crop photo',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Center(
                  child: _buildCropPhotoPicker(
                    imageUrl: existingImageUrl,
                    selectedImage: selectedCropPhoto,
                    width: 132,
                    height: 104,
                    canEdit: !isSaving,
                    isUploading: isSaving,
                    onTap: isSaving
                        ? null
                        : () async {
                            final photo = await _pickCropPhoto(isAr, context);
                            if (photo == null || !context.mounted) return;
                            setModalState(() => selectedCropPhoto = photo);
                          },
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'اسم المحصول' : 'Crop Name',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: InputDecoration(
                    labelText: isAr ? 'نوع المحصول' : 'Crop Category',
                  ),
                  items:
                      (isAr
                              ? ['خضار', 'فواكه', 'حبوب']
                              : ['Vegetables', 'Fruits', 'Grains'])
                          .map(
                            (t) => DropdownMenuItem(value: t, child: Text(t)),
                          )
                          .toList(),
                  onChanged: (val) => setModalState(() => selectedType = val!),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: plantDateCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: isAr ? 'تاريخ الزراعة' : 'Planting Date',
                          suffixIcon: const Icon(
                            Icons.calendar_today,
                            size: 18,
                          ),
                        ),
                        onTap: () => selectDate(context, plantDateCtrl),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: harvestDateCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: isAr ? 'تاريخ القطاف' : 'Harvest Date',
                          suffixIcon: const Icon(
                            Icons.calendar_today,
                            size: 18,
                          ),
                        ),
                        onTap: () => selectDate(context, harvestDateCtrl),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: isAr ? 'الكمية' : 'Quantity',
                        ),
                      ),
                    ),
                    if (FarmSessionService.canViewFinancials) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: costCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isAr ? 'التكلفة' : 'Cost',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (FarmSessionService.canViewFinancials) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: salesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isAr ? 'سعر البيع المستلم' : 'Sales Revenue',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedStatus,
                  decoration: InputDecoration(
                    labelText: isAr ? 'حالة الجودة' : 'Quality Status',
                  ),
                  items:
                      (isAr
                              ? ['ممتاز', 'متوسط', 'ضعيف']
                              : ['Excellent', 'Medium', 'Poor'])
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                  onChanged: (val) =>
                      setModalState(() => selectedStatus = val!),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'ملاحظات' : 'Notes',
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (nameCtrl.text.trim().isEmpty) return;
                          setModalState(() => isSaving = true);
                          try {
                            String? imageUrl;
                            if (selectedCropPhoto != null) {
                              if (!FarmSessionService.canEditCropDetails) {
                                throw StateError(
                                  'Crop photo editing permission has changed.',
                                );
                              }
                              imageUrl = await const CloudinaryService()
                                  .uploadImage(selectedCropPhoto!);
                              if (imageUrl == null) {
                                throw const FormatException(
                                  'Image upload returned no image URL.',
                                );
                              }
                            }
                            if (!context.mounted) return;
                            final cropUpdates = <String, dynamic>{
                              'name': nameCtrl.text.trim(),
                              'type': selectedType,
                              'plantDate': plantDateCtrl.text.trim(),
                              'harvestDate': harvestDateCtrl.text.trim(),
                              'quantity': _toDouble(qtyCtrl.text),
                              'status': selectedStatus,
                              'notes': notesCtrl.text.trim(),
                              if (imageUrl != null) 'image_url': imageUrl,
                            };
                            if (FarmSessionService.canViewFinancials) {
                              cropUpdates['cost'] = _toDouble(costCtrl.text);
                              cropUpdates['sales'] = _toDouble(salesCtrl.text);
                            }
                            await FirebaseFirestore.instance
                                .collection('crops')
                                .doc(doc.id)
                                .update(cropUpdates);

                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تم تحديث المحصول بنجاح ✅'
                                        : 'Crop updated successfully ✅',
                                  ),
                                  backgroundColor: const Color(0xFF2E7D32),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              setModalState(() => isSaving = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'خطأ أثناء التعديل: $e'
                                        : 'Update error: $e',
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                  child: Text(
                    isSaving
                        ? (isAr ? 'جارٍ التحديث...' : 'Updating...')
                        : (isAr ? 'تحديث البيانات' : 'Update Crop'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // نافذة إضافة عامل
  void _showAddWorkerBottomSheet(bool isAr) {
    final nameCtrl = TextEditingController();
    final salaryCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    String selectedRole = isAr ? 'عامل قطاف' : 'Harvester';
    String selectedStatus = isAr ? 'نشط' : 'Active';
    String selectedSalaryType = isAr ? 'شهري' : 'Monthly';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TerraTheme.surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isAr ? 'إضافة عامل جديد' : 'Add New Worker',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2E7D32),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'اسم العامل الكامل *'
                        : 'Worker Full Name *',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: InputDecoration(
                    labelText: isAr ? 'الوظيفة / الدور' : 'Role / Position',
                  ),
                  items:
                      (isAr
                              ? [
                                  'عامل قطاف',
                                  'مشرف ري',
                                  'سائق تراكتور',
                                  'مهندس زراعي',
                                ]
                              : [
                                  'Harvester',
                                  'Irrigation Supervisor',
                                  'Tractor Driver',
                                  'Agronomist',
                                ])
                          .map(
                            (role) => DropdownMenuItem(
                              value: role,
                              child: Text(role),
                            ),
                          )
                          .toList(),
                  onChanged: (val) => setModalState(() => selectedRole = val!),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedStatus,
                        decoration: InputDecoration(
                          labelText: isAr ? 'حالة النشاط' : 'Activity Status',
                        ),
                        items:
                            (isAr ? ['نشط', 'غير نشط'] : ['Active', 'Inactive'])
                                .map(
                                  (status) => DropdownMenuItem(
                                    value: status,
                                    child: Text(status),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) =>
                            setModalState(() => selectedStatus = val!),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedSalaryType,
                        decoration: InputDecoration(
                          labelText: isAr ? 'نوع الراتب' : 'Salary Type',
                        ),
                        items: (isAr ? ['شهري', 'يومي'] : ['Monthly', 'Daily'])
                            .map(
                              (type) => DropdownMenuItem(
                                value: type,
                                child: Text(type),
                              ),
                            )
                            .toList(),
                        onChanged: (val) =>
                            setModalState(() => selectedSalaryType = val!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: salaryCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: isAr ? 'قيمة الراتب (JD)' : 'Salary Amount (JD)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'ملاحظات وتفاصيل' : 'Notes & Details',
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    try {
                      await FirebaseFirestore.instance
                          .collection('workers')
                          .add({
                            'name': nameCtrl.text.trim(),
                            'role': selectedRole,
                            'status': selectedStatus,
                            'salaryType': selectedSalaryType,
                            'salary': _toDouble(salaryCtrl.text),
                            'notes': notesCtrl.text.trim(),
                            'farm_code': currentFarmCode ?? '',
                            'createdAt': FieldValue.serverTimestamp(),
                          });

                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'تم حفظ العامل بنجاح ✅'
                                  : 'Worker saved successfully ✅',
                            ),
                            backgroundColor: const Color(0xFF2E7D32),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr ? 'خطأ أثناء الحفظ: $e' : 'Save error: $e',
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(
                    isAr ? 'حفظ العامل الجديد' : 'Save Worker',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // نافذة تعديل عامل
  void _showEditWorkerBottomSheet(bool isAr, DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final nameCtrl = TextEditingController(
      text: data['name']?.toString() ?? '',
    );
    final salaryCtrl = TextEditingController(
      text: (data['salary'] ?? '').toString(),
    );
    final notesCtrl = TextEditingController(
      text: data['notes']?.toString() ?? '',
    );

    String selectedRole =
        data['role']?.toString() ?? (isAr ? 'عامل قطاف' : 'Harvester');
    final storedStatus = data['status']?.toString() ?? '';
    String selectedStatus =
        ['active', 'نشط'].contains(storedStatus.toLowerCase())
        ? (isAr ? 'نشط' : 'Active')
        : ['inactive', 'غير نشط'].contains(storedStatus.toLowerCase())
        ? (isAr ? 'غير نشط' : 'Inactive')
        : storedStatus.isEmpty
        ? (isAr ? 'نشط' : 'Active')
        : storedStatus;
    String selectedSalaryType =
        data['salaryType']?.toString() ?? (isAr ? 'شهري' : 'Monthly');
    final roleOptions = isAr
        ? ['عامل قطاف', 'مشرف ري', 'سائق تراكتور', 'مهندس زراعي']
        : [
            'Harvester',
            'Irrigation Supervisor',
            'Tractor Driver',
            'Agronomist',
          ];
    if (!roleOptions.contains(selectedRole)) {
      roleOptions.insert(0, selectedRole);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TerraTheme.surfaceColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isAr ? "تعديل بيانات العامل" : "Edit Worker Details",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.orange,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'اسم العامل' : 'Worker Name',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: InputDecoration(
                    labelText: isAr ? 'الوظيفة' : 'Role',
                  ),
                  items: roleOptions
                      .map(
                        (role) =>
                            DropdownMenuItem(value: role, child: Text(role)),
                      )
                      .toList(),
                  onChanged: (val) => setModalState(() => selectedRole = val!),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedStatus,
                        decoration: InputDecoration(
                          labelText: isAr ? 'حالة النشاط' : 'Activity Status',
                        ),
                        items:
                            (isAr ? ['نشط', 'غير نشط'] : ['Active', 'Inactive'])
                                .map(
                                  (status) => DropdownMenuItem(
                                    value: status,
                                    child: Text(status),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) =>
                            setModalState(() => selectedStatus = val!),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedSalaryType,
                        decoration: InputDecoration(
                          labelText: isAr ? 'نوع الراتب' : 'Salary Type',
                        ),
                        items: (isAr ? ['شهري', 'يومي'] : ['Monthly', 'Daily'])
                            .map(
                              (type) => DropdownMenuItem(
                                value: type,
                                child: Text(type),
                              ),
                            )
                            .toList(),
                        onChanged: (val) =>
                            setModalState(() => selectedSalaryType = val!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: salaryCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: isAr ? 'الراتب (JD)' : 'Salary (JD)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'تفاصيل العمل أو ملاحظات المالك/المدير'
                        : 'Work details or owner/manager notes',
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                  ),
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    try {
                      await FirebaseFirestore.instance
                          .collection('workers')
                          .doc(doc.id)
                          .update({
                            'name': nameCtrl.text.trim(),
                            'role': selectedRole,
                            'status': selectedStatus,
                            'salaryType': selectedSalaryType,
                            'salary': _toDouble(salaryCtrl.text),
                            'notes': notesCtrl.text.trim(),
                          });

                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'تم تحديث بيانات العامل بنجاح ✅'
                                  : 'Worker updated successfully ✅',
                            ),
                            backgroundColor: const Color(0xFF2E7D32),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'خطأ أثناء التعديل: $e'
                                  : 'Update error: $e',
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(
                    isAr ? 'تحديث البيانات' : 'Update Worker',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
