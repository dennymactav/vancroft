// lawyer_form.dart
//
// Flutter port of the React "UserForm" component (Material Dashboard 2 React).
// Recreates: text fields, skill dropdown, case count / price fields, join date
// picker, drag-free multi-file picker with thumbnail grid + remove + full
// screen image preview, and a submit handler that posts multipart/form-data
// to the same backend endpoints ("lawyer" / "lawyer/update_lawyer") using Dio.
//
// pubspec.yaml dependencies you need:
//   file_picker: ^8.0.0
//   dio: ^5.4.0
//   intl: ^0.19.0
//   path: ^1.9.0

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

const String kApiBaseUrl = 'http://10.0.2.2:2000';

/// Shared Dio instance for this form. Create once and reuse/inject as needed.
final Dio _dio = Dio(
  BaseOptions(
    baseUrl: kApiBaseUrl,
    connectTimeout: const Duration(seconds: 20),
    receiveTimeout: const Duration(seconds: 20),
  ),
);

/// Options mirrored from the original React component.
const List<String> kRoleOptions = [
  "Admin",
  "Manager",
  "Agent",
  "Analyst",
  "Viewer",
];

const List<String> kSkillOptions = [
  "Pencemaran nama baik",
  "Penipuan Online",
  "Wanprestasi (utang/piutang)",
  "Perceraian",
  "Sengketa warisan",
  "Sengketa tanah",
  "Sengketa sewa rumah",
  "Pinjaman online bermasalah",
];

const List<String> kAllowedExtensions = [
  "pdf",
  "doc",
  "docx",
  "jpg",
  "jpeg",
  "png",
];
const int kMaxFileSizeBytes = 5 * 1024 * 1024; // 5MB
const int kMaxFiles = 10;

/// Represents either a newly-picked file (with bytes/path on disk) or an
/// existing document already stored on the server (identified by its path).
class PickedDoc {
  final String name;
  final int? size; // null for existing docs
  final String? localPath; // path on device, for newly picked files
  final String? serverPath; // e.g. "/uploads/4/documents-....png"
  final bool isExisting;

  PickedDoc.newFile({
    required this.name,
    required this.size,
    required this.localPath,
  }) : serverPath = null,
       isExisting = false;

  PickedDoc.existing({required this.serverPath, required String name})
    : name = name,
      size = null,
      localPath = null,
      isExisting = true;

  bool get isImage {
    final ext = p
        .extension(isExisting ? (serverPath ?? '') : name)
        .toLowerCase();
    return ['.jpg', '.jpeg', '.png', '.gif', '.webp'].contains(ext);
  }

  /// URL/path usable by an Image widget.
  String previewSource() {
    if (isExisting) return '$kApiBaseUrl$serverPath';
    return localPath ?? '';
  }
}

class LawyerFormPage extends StatefulWidget {
  /// Pass existing record data when editing; leave null to create a new one.
  final Map<String, dynamic>? initialData;

  const LawyerFormPage({super.key, this.initialData});

  @override
  State<LawyerFormPage> createState() => _LawyerFormPageState();
}

class _LawyerFormPageState extends State<LawyerFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _usernameCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _caseCountsCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();

  String _skill = kSkillOptions[1]; // default "Penipuan Online"
  DateTime? _joinDate;

  int? _id; // null/0 => create, otherwise update
  String?
  _password; // carried over from navigation state, like React's datastate.password

  final List<PickedDoc> _files = [];

  String? _error;
  String? _success;
  bool _submitting = false;

  /// Lets in-flight requests be cancelled (e.g. if the user navigates away).
  CancelToken? _cancelToken;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    if (data != null) {
      _id = data['id'] is int
          ? data['id'] as int
          : int.tryParse('${data['id']}');
      _usernameCtrl.text = data['username']?.toString() ?? '';
      _nameCtrl.text = data['name']?.toString() ?? '';
      _emailCtrl.text = data['email']?.toString() ?? '';
      _caseCountsCtrl.text = data['case_counts']?.toString() ?? '';
      _priceCtrl.text = data['price']?.toString() ?? '';
      _skill = data['skill']?.toString() ?? kSkillOptions[1];
      _password = data['password']?.toString();
      final joinDateStr = data['join_date']?.toString();
      if (joinDateStr != null && joinDateStr.isNotEmpty) {
        _joinDate = DateTime.tryParse(joinDateStr);
      }
      final rawDocs = data['documents'];
      List<dynamic> existingDocs;
      if (rawDocs is List) {
        existingDocs = rawDocs;
      } else if (rawDocs is String && rawDocs.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawDocs);
          existingDocs = decoded is List ? decoded : const [];
        } catch (_) {
          existingDocs = const [];
        }
      } else {
        existingDocs = const [];
      }

      for (final path in existingDocs) {
        final pathStr = path.toString();
        if (pathStr.isEmpty) continue;
        _files.add(
          PickedDoc.existing(serverPath: pathStr, name: p.basename(pathStr)),
        );
      }
    }
  }

  @override
  void dispose() {
    _cancelToken?.cancel('Form disposed');
    _usernameCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _caseCountsCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }
  // Add this helper method inside _LawyerFormPageState, near _buildTextFields:

  InputDecoration _fieldDecoration(String label, {String? prefixText}) {
    return InputDecoration(
      labelText: label,
      prefixText: prefixText,
      filled: true,
      fillColor: Colors.white,
      counterText: '',
      labelStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF1B4FD8), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // File handling
  // ---------------------------------------------------------------------
  Future<void> _pickFiles() async {
    final result = await FilePicker.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: kAllowedExtensions,
      withData: false,
    );
    if (result == null) return;
    _addFiles(result);
  }

  void _addFiles(FilePickerResult picked) {
    final errors = <String>[];
    final valid = <PickedDoc>[];

    for (final file in picked.files) {
      final ext = (file.extension ?? '').toLowerCase();
      if (!kAllowedExtensions.contains(ext)) {
        errors.add('${file.name}: file type is not allowed.');
        continue;
      }
      if ((file.size ?? 0) > kMaxFileSizeBytes) {
        errors.add('${file.name}: maximum file size is 5MB.');
        continue;
      }
      if (file.path == null) {
        errors.add('${file.name}: could not read file from disk.');
        continue;
      }
      valid.add(
        PickedDoc.newFile(
          name: file.name,
          size: file.size,
          localPath: file.path,
        ),
      );
    }

    setState(() {
      _error = errors.isNotEmpty ? errors.join(' ') : null;

      final combined = [..._files, ...valid];
      // De-duplicate: existing docs by serverPath, new files by name+size.
      final seen = <String>{};
      final unique = <PickedDoc>[];
      for (final f in combined) {
        final key = f.isExisting
            ? 'existing:${f.serverPath}'
            : 'new:${f.name}:${f.size}';
        if (seen.add(key)) unique.add(f);
      }

      if (unique.length > kMaxFiles) {
        _error = 'You can upload a maximum of $kMaxFiles files.';
        _files
          ..clear()
          ..addAll(unique.take(kMaxFiles));
      } else {
        _files
          ..clear()
          ..addAll(unique);
      }
    });
  }

  void _removeFile(int index) {
    setState(() => _files.removeAt(index));
  }

  void _openPreview(String url) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.75),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(ctx).size.width * 0.9,
                maxHeight: MediaQuery.of(ctx).size.height * 0.9,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _previewImageWidget(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: -8,
              right: -8,
              child: CircleAvatar(
                backgroundColor: Colors.black.withOpacity(0.6),
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _previewImageWidget(String source, {BoxFit fit = BoxFit.cover}) {
    print('source http $source');
    if (source.startsWith('http')) {
      return Image.network(
        source,
        fit: fit,
        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
      );
    }
    return Image.file(
      File(source),
      fit: fit,
      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
    );
  }

  // ---------------------------------------------------------------------
  // Date picker
  // ---------------------------------------------------------------------

  Future<void> _pickJoinDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _joinDate ?? now,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) setState(() => _joinDate = picked);
  }

  // ---------------------------------------------------------------------
  // Submit (Dio)
  // ---------------------------------------------------------------------

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _success = null;
    });

    if (_usernameCtrl.text.trim().isEmpty ||
        _emailCtrl.text.trim().isEmpty ||
        _nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Username, email, and name are required.');
      return;
    }

    setState(() => _submitting = true);

    final isUpdate = _id != null && _id != 0;
    final path = isUpdate ? '/lawyer/update_lawyer/$_id' : '/lawyer';

    _cancelToken = CancelToken();

    try {
      final keepDocuments = _files
          .where((f) => f.isExisting)
          .map((f) => f.serverPath)
          .toList();
      final newFiles = _files.where((f) => !f.isExisting).toList();

      final formData = FormData.fromMap({
        'id': isUpdate ? '$_id' : '',
        'username': _usernameCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'name': _nameCtrl.text.trim(),
        'skill': _skill,
        'case_counts': (int.tryParse(_caseCountsCtrl.text) ?? 0).toString(),
        'price': _priceCtrl.text.isNotEmpty
            ? (double.tryParse(_priceCtrl.text) ?? 0).toString()
            : '',
        'join_date': _joinDate != null
            ? DateFormat('yyyy-MM-dd').format(_joinDate!)
            : '',
        // Always sent explicitly, even when empty, since an empty array means
        // "the user removed everything," not "nothing changed."
        'documents': jsonEncode(keepDocuments),
        'documents_files': [
          for (final f in newFiles)
            await MultipartFile.fromFile(f.localPath!, filename: f.name),
        ],
      });

      final response = await _dio.request(
        path,
        data: formData,
        options: Options(method: isUpdate ? 'PUT' : 'POST'),
        cancelToken: _cancelToken,
      );

      // Dio decodes JSON bodies automatically into Map/List/primitives.
      final body = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : null;

      final ok =
          response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300 &&
          (body == null || body['success'] == null || body['success'] == true);

      if (ok) {
        setState(() => _success = 'Lawyer and files saved successfully.');
        await Future.delayed(const Duration(milliseconds: 1200));
        if (mounted) {
          Navigator.of(context).pop(true); // pop back to list_lawyer equivalent
        }
      } else {
        setState(
          () => _error =
              body?['message']?.toString() ??
              'Something went wrong. Please try again.',
        );
      }
    } on DioException catch (err) {
      String message;
      switch (err.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          message = 'The request timed out. Please try again.';
          break;
        case DioExceptionType.connectionError:
          message = 'Could not reach the server. Check your connection.';
          break;
        case DioExceptionType.cancel:
          message = 'Request was cancelled.';
          break;
        case DioExceptionType.badResponse:
          final data = err.response?.data;
          final serverMessage = data is Map<String, dynamic>
              ? data['message']?.toString()
              : null;
          message =
              serverMessage ??
              'Server error (${err.response?.statusCode ?? 'unknown'}).';
          break;
        default:
          message = 'Failed to submit the lawyer. Please try again.\n$err';
      }
      setState(() => _error = message);
    } catch (err) {
      setState(
        () => _error = 'Failed to submit the lawyer. Please try again.\n$err',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ---------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),

            child: Card(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          if (_error != null)
                            _buildAlert(_error!, isError: true),
                          if (_success != null)
                            _buildAlert(_success!, isError: false),
                          _buildTextFields(),
                          const SizedBox(height: 16),
                          _buildFileDropZone(),
                          const SizedBox(height: 12),
                          _buildFileGrid(),
                          const SizedBox(height: 32),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _submitting ? null : _submit,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF272c48),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              child: _submitting
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Approve'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1a1a2e), Color(0xFF272c48)],
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 20),
      alignment: Alignment.center,
      child: Column(
        children: const [
          Text(
            'User Details',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Fill in the details below to create or update a user record',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildAlert(String message, {required bool isError}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? Colors.red : Colors.green,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildTextFields() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _usernameCtrl,
                maxLength: 50,
                decoration: _fieldDecoration('Username'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _nameCtrl,
                maxLength: 255,
                decoration: _fieldDecoration('Full Name'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          maxLength: 255,
          decoration: _fieldDecoration('Email'),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String>(
                initialValue: _skill,
                decoration: _fieldDecoration('Skill'),
                items: kSkillOptions
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(s, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _skill = v ?? _skill),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _caseCountsCtrl,
                keyboardType: TextInputType.number,
                decoration: _fieldDecoration('Case Count'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _fieldDecoration('Price', prefixText: '\$ '),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: _pickJoinDate,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: _fieldDecoration('Join Date'),
                  child: Text(
                    _joinDate != null
                        ? DateFormat('yyyy-MM-dd').format(_joinDate!)
                        : '',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFileDropZone() {
    return InkWell(
      onTap: _pickFiles,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          border: Border.all(
            color: Colors.grey.shade400,
            width: 2,
            style: BorderStyle.solid,
          ),
          borderRadius: BorderRadius.circular(8),
          color: Colors.grey.withOpacity(0.04),
        ),
        child: Column(
          children: [
            const Text(
              'Choose files or tap to browse',
              style: TextStyle(
                color: Color(0xFF272c48),
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'PDF, DOC, DOCX, JPG, JPEG, PNG — max 5MB per file, up to $kMaxFiles files',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _pickFiles,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFe85a8a),
                side: const BorderSide(color: Color(0xFFe85a8a)),
              ),
              child: const Text('Browse Files'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileGrid() {
    if (_files.isEmpty) return const SizedBox.shrink();

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 480),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const AlwaysScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.8,
        ),
        itemCount: _files.length,
        itemBuilder: (context, index) {
          final file = _files[index];
          final isImage = file.isImage;
          final previewUrl = isImage ? file.previewSource() : null;

          return Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Expanded(
                  child: isImage && previewUrl != null
                      ? GestureDetector(
                          onTap: () => _openPreview(previewUrl),
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: _previewImageWidget(previewUrl),
                            ),
                          ),
                        )
                      : Container(
                          color: const Color(0xFFF5F5F5),
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.request_page,
                                size: 40,
                                color: Color(0xFFe85a8a),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${p.extension(file.name).replaceAll('.', '').toUpperCase()} Document',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.black54,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => _removeFile(index),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                      ),
                      child: const Text(
                        'Remove',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
