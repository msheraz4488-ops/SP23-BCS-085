import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'package:quiz2_crud_app/models/task_bundle.dart';

class ExportService {
  Future<File> exportCsv(List<TaskBundle> tasks) async {
    final now = DateTime.now();
    final directory = await _ensureExportDirectory();
    final path = p.join(
      directory.path,
      'tasks_${DateFormat('yyyyMMdd_HHmmss').format(now)}.csv',
    );

    final rows = <String>[
      'Title,Description,Category,Due Date,Completed,Repeat Type,Progress',
    ];

    for (final entry in tasks) {
      rows.add(
        [
          _escape(entry.task.title),
          _escape(entry.task.description),
          _escape(entry.task.category),
          _escape(DateFormat('yyyy-MM-dd HH:mm').format(entry.task.dueAt)),
          entry.task.isCompleted ? 'Yes' : 'No',
          entry.task.repeatType.name,
          '${(entry.progress * 100).toStringAsFixed(0)}%',
        ].join(','),
      );
    }

    final file = File(path);
    await file.writeAsString(rows.join('\n'));
    return file;
  }

  Future<File> exportPdf(List<TaskBundle> tasks) async {
    final now = DateTime.now();
    final directory = await _ensureExportDirectory();
    final path = p.join(
      directory.path,
      'tasks_${DateFormat('yyyyMMdd_HHmmss').format(now)}.pdf',
    );

    final pdf = pw.Document();
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');

    pdf.addPage(
      pw.MultiPage(
        margin: const pw.EdgeInsets.all(24),
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(
            'Task Manager Export',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Generated: ${dateFormat.format(now)}'),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellAlignment: pw.Alignment.centerLeft,
            headers: const [
              'Title',
              'Category',
              'Due',
              'Status',
              'Repeat',
              'Progress',
            ],
            data: tasks
                .map(
                  (entry) => [
                    entry.task.title,
                    entry.task.category,
                    dateFormat.format(entry.task.dueAt),
                    entry.task.isCompleted ? 'Completed' : 'Pending',
                    entry.task.repeatType.name,
                    '${(entry.progress * 100).toStringAsFixed(0)}%',
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );

    final file = File(path);
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<void> shareViaEmail(File file) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Task Manager Export',
        text: 'Attached is the exported task report.',
      ),
    );
  }

  Future<Directory> _ensureExportDirectory() async {
    final root = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(root.path, 'exports'));
    if (!directory.existsSync()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  String _escape(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}
