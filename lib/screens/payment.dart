import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:flutter/services.dart';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:vancroft/loginScreen.dart';
import 'package:vancroft/screens/chat.dart';
import 'package:vancroft/screens/findLawyer.dart';
import 'package:vancroft/utilities/appClient.dart';
import 'package:vancroft/utilities/formatCurrency.dart';
import 'package:vancroft/utilities/serverClock.dart';
import 'package:vancroft/utilities/shared_pref.dart';

class PaymentScreen extends StatelessWidget {
  final String? price;
  Map<dynamic, dynamic>? lawyerData;

  PaymentScreen({super.key, this.price, this.lawyerData});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3B4CCA)),
        scaffoldBackgroundColor: const Color(0xFF12142B),
      ),
      home: CheckoutScreen(price: price, lawyer: lawyerData),
    );
  }
}

final ApiClient _api = ApiClient();

class CheckoutScreen extends StatefulWidget {
  String? price;
  Map<dynamic, dynamic>? lawyer;
  String? type_entry;
  CheckoutScreen({super.key, this.price, this.lawyer, this.type_entry});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _priceController = TextEditingController(text: 'IDR 700,000.00');
  final _nameController = TextEditingController(text: 'Rina Amelia');
  final _descController = TextEditingController(text: 'Monthly subscription');
  final _monthController = TextEditingController(text: '06');
  final _yearController = TextEditingController(text: '27');
  String showTime = '';
  //TimeOfDay? _paymentTime; // empty until the user picks
  bool _timeError = false;
  String _selectedPaymentMethod = 'bca';
  Map<dynamic, dynamic>? user;
  TimeOfDay? _paymentTime = TimeOfDay.now();
  static const int _maxAheadMinutes = 120; // 2 hours
  static const int _maxDaysAhead = 30;
  int _toMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

  TimeOfDay _fromMinutes(int m) {
    final v = m % 1440; // Dart's % is always non-negative
    return TimeOfDay(hour: v ~/ 60, minute: v % 60);
  }

  bool _dateError = false;
  dynamic get _lawyer_id => widget.lawyer?['lawyer_id'] ?? widget.lawyer?['id'];

  Future<void> _showDurationSheet() async {
    ServerClock.refreshIfStale();
    final n = ServerClock.now();
    final now = DateTime(n.year, n.month, n.day, n.hour, n.minute);

    PickerOption opt(
      String id,
      String title,
      int min,
      IconData icon, {
      String? badge,
    }) {
      return PickerOption(
        id: id,
        title: title,
        icon: icon,
        badge: badge,
        chip: '$min min',
        detail: 'Starts right away',
        price: min * _pricePerMinute,
      );
    }

    final options = [
      opt('30', 'Quick Consultation', 30, Icons.bolt, badge: 'CEPAAAT'),
      opt('60', 'Standard Consultation', 60, Icons.schedule),
      opt('120', 'Extended Consultation', 120, Icons.hourglass_bottom),
    ].where((o) => int.parse(o.id) <= _maxAheadMinutes).toList();

    final picked = await showOptionSheet(
      context,
      options: options,
      formatPrice: _idr,
      initialId: _minutesFromNow != null ? '$_minutesFromNow' : null,
      onVoucherTap: () {
        // TODO: open voucher screen
      },
    );

    if (picked == null || !mounted) return;

    final minutes = int.parse(picked.id);
    final end = now.add(Duration(minutes: minutes));

    setState(() {
      _minutesFromNow = minutes;
      _paymentDateTime = end;
      _paymentTime = TimeOfDay.fromDateTime(end);
      _paymentDate = _dateOnly(end);
      _timeError = false;
    });
  }

  /// Date is mandatory only when the lawyer is explicitly offline.
  /// Handles bool / 0-1 / "true"-"false" values coming from the API.
  /// Date is mandatory when the lawyer is offline (false) or unknown (null).
  /// Date is optional only when the lawyer is online (true).
  bool get _isDateRequired {
    final v = widget.lawyer?['isOnline'];

    if (v == null) return true; // null -> required
    if (v is bool) return v == false; // false -> required, true -> optional
    if (v is num) return v == 0; // 0 -> required, 1 -> optional
    if (v is String) {
      final s = v.trim().toLowerCase();
      return s != 'true' && s != '1'; // only "true"/"1" is optional
    }

    return true; // any other unexpected type -> required (safe default)
  }

  bool _validateDate() {
    if (!_isDateRequired) return true;

    final valid = _paymentDate != null;
    setState(() => _dateError = !valid);

    if (!valid) {
      _showToast('Payment date is required. Please select a date.');
    }
    return valid;
  }

  /// Minutes from [now] to [t], wrapping past midnight.
  int _minutesFrom(TimeOfDay now, TimeOfDay t) =>
      (_toMinutes(t) - _toMinutes(now)) % 1440;

  bool _isWithinLimit(TimeOfDay now, TimeOfDay t) =>
      _minutesFrom(now, t) <= _maxAheadMinutes;
  // --- add to _CheckoutScreenState ---
  DateTime? _paymentDateTime; // full picked date + time
  int? _minutesFromNow; // range between _fetchNow() and picked time

  bool _validateTime() {
    bool valid;

    valid =
        _paymentTime != null &&
        _paymentDateTime != null &&
        _minutesFromNow != null &&
        _minutesFromNow! > 0;

    if (widget.lawyer!['isOnline'] == false) {
      valid =
          _paymentTime != null &&
          _paymentDateTime != null &&
          _paymentDate != null &&
          _minutesFromNow != null &&
          _minutesFromNow! > 0;
    }
    setState(() => _timeError = !valid);

    if (!valid) {
      _showToast(
        _paymentTime == null
            ? 'Payment time is required. Please select a time.'
            : 'Please choose a time later than now.',
      );
    }
    return valid;
  }

  Future<void> _pickPaymentTime() async {
    const maxAhead = Duration(hours: 2);

    ServerClock.refreshIfStale();

    final n = ServerClock.now();
    if (!mounted) return;
    final now = DateTime(n.year, n.month, n.day, n.hour, n.minute);
    final day = _paymentDate ?? _dateOnly(now); // NEW

    int? initialAhead;
    if (_paymentTime != null) {
      for (final dayOffset in [0, 1]) {
        final c = DateTime(
          n.year,
          n.month,
          n.day + dayOffset,
          _paymentTime!.hour,
          _paymentTime!.minute,
        );
        if (_dateOnly(c) != day) continue; // NEW
        if (!c.isBefore(now) && !c.isAfter(now.add(maxAhead))) {
          initialAhead = c.difference(now).inMinutes;
          break;
        }
      }
    }

    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => WheelTimeSheet(
        now: now,
        maxAhead: maxAhead,
        day: day, // NEW
        initialAheadMinutes: initialAhead,
        pricePerMinute: _pricePerMinute,
      ),
    );

    if (picked != null && mounted) {
      final diffMinutes = picked.difference(now).inMinutes;
      setState(() {
        _paymentTime = TimeOfDay.fromDateTime(picked);
        _paymentDateTime = picked;
        _paymentDate = _dateOnly(picked); // NEW
        _minutesFromNow = diffMinutes;
        _timeError = false;
      });
    }
  }

  Future<void> _pickPaymentTime2() async {
    const maxAhead = Duration(hours: 2);

    ServerClock.refreshIfStale(); // background, non-blocking

    final n = ServerClock.now();
    if (!mounted) return;
    final now = DateTime(n.year, n.month, n.day, n.hour, n.minute);

    int? initialAhead;
    if (_paymentTime != null) {
      for (final dayOffset in [0, 1]) {
        final c = DateTime(
          n.year,
          n.month,
          n.day + dayOffset,
          _paymentTime!.hour,
          _paymentTime!.minute,
        );
        if (!c.isBefore(now) && !c.isAfter(now.add(maxAhead))) {
          initialAhead = c.difference(now).inMinutes;
          break;
        }
      }
    }

    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => WheelTimeSheet(
        now: now,
        maxAhead: maxAhead,
        initialAheadMinutes: initialAhead,
        pricePerMinute: _pricePerMinute,
      ),
    );

    if (picked != null && mounted) {
      final diffMinutes = picked.difference(now).inMinutes; // <-- the range
      debugPrint('now=$now picked=$picked -> $diffMinutes min');

      setState(() {
        _paymentTime = TimeOfDay.fromDateTime(picked);
        _paymentDateTime = picked;
        _minutesFromNow = diffMinutes;
        _timeError = false;
      });
    }
  }

  String get _formattedPaymentTime {
    // Before picking: live server time. After picking: the picked time.
    final t = _paymentDateTime ?? ServerClock.now();
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _showToast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Widget _buildTimePickerTile() {
    final isEmpty = _paymentTime == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: _pickPaymentTime,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F5F8),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _timeError ? Colors.red : Colors.transparent,
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.access_time,
                  color: _timeError
                      ? Colors.red
                      : const Color.fromARGB(255, 5, 13, 73),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _formattedPaymentTime,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: isEmpty
                          ? const Color.fromARGB(255, 30, 22, 22)
                          : Colors.black87,
                    ),
                  ),
                ),
                const Icon(Icons.arrow_drop_down, color: Colors.grey),
              ],
            ),
          ),
        ),
        if (_timeError)
          const Padding(
            padding: EdgeInsets.only(top: 6, left: 4),
            child: Text(
              'Payment time is required',
              style: TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
      ],
    );
  }

  final List<_PaymentMethod> _paymentMethods = const [
    _PaymentMethod(id: 'bca', bank: 'Bank BCA', code: 'BCA'),
    _PaymentMethod(id: 'mandiri', bank: 'Bank Mandiri', code: 'MANDIRI'),
  ];
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: '${dotenv.env['API_BASE_URL']}',
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );

  @override
  void initState() {
    super.initState();
    _loadUserData();
    initData();
    //fetchNow();
  }

  void initData() {
    setState(() {
      _nameController.text = "${widget.lawyer!['username']}";
    });
    print('widget lawyer =${widget.lawyer!['isOnline']}');
  }

  Widget _buildDatePickerTile() {
    // Offline lawyer: no silent default to "today", the user must choose.
    final showPlaceholder = _isDateRequired && _paymentDate == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: _pickPaymentDate,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F5F8),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _dateError ? Colors.red : Colors.transparent,
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  color: _dateError
                      ? Colors.red
                      : const Color.fromARGB(255, 5, 13, 73),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    showPlaceholder ? 'Select date' : _formattedPaymentDate,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: showPlaceholder ? Colors.grey : Colors.black87,
                    ),
                  ),
                ),
                const Icon(Icons.arrow_drop_down, color: Colors.grey),
              ],
            ),
          ),
        ),
        if (_dateError)
          const Padding(
            padding: EdgeInsets.only(top: 6, left: 4),
            child: Text(
              'Payment date is required',
              style: TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
      ],
    );
  }

  static const Duration _maxAheadDuration = Duration(minutes: _maxAheadMinutes);
  Future<void> _loadUserData() async {
    final sprefs = SharePreferences();
    final prefUser = await sprefs.getPrefsUser();
    // print('lawyeer data ${widget.lawyer}');
    setState(() {
      user = Map<dynamic, dynamic>.from(prefUser);
    });
  }

  @override
  void dispose() {
    _priceController.dispose();
    _nameController.dispose();
    _descController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  String _idr(num v) {
    final s = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return 'IDR $buf';
  }

  DateTime? _paymentDate; // date only (00:00), null until picked

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  String get _formattedPaymentDate {
    final d = _paymentDate ?? ServerClock.now();
    return '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';
  }

  String _toSqlDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  double get _pricePerMinute =>
      double.tryParse(
        '${widget.lawyer?['price'] ?? widget.lawyer?['lawyer_price']}',
      ) ??
      0;

  int get _billableMinutes => math.max(0, _minutesFromNow ?? 0);

  int get _subtotal => (_billableMinutes * _pricePerMinute).round();

  String _toSqlTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}:00';

  Future<void> _pickPaymentDate() async {
    ServerClock.refreshIfStale();
    final n = ServerClock.now();
    final today = _dateOnly(n);
    final lastDay = today.add(const Duration(days: _maxDaysAhead));
    var initial = _paymentDate ?? today;
    if (initial.isBefore(today)) initial = today;
    if (initial.isAfter(lastDay)) initial = lastDay;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: lastDay,
      helpText: 'Select Date',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: const Color(0xFF3B4CCA),
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: Colors.black87,
          ),
        ),
        child: child!,
      ),
    );

    if (picked == null || !mounted) return;
    final day = _dateOnly(picked);

    setState(() {
      _paymentDate = day;
      _dateError = false; //
      // A time chosen for another day is no longer valid.
      if (_paymentDateTime != null && _dateOnly(_paymentDateTime!) != day) {
        _paymentDateTime = null;
        _minutesFromNow = null;
      }
    });
  }

  Future<void> _submit() async {
    if (!_validateTime()) return;
    if (!_validateDate()) return;

    var encoder = const JsonEncoder.withIndent('  ');
    var total = _minutesFromNow! * int.tryParse('${widget.lawyer?['price']}')!;
    final lawyerName =
        (widget.lawyer?['username'] ??
                widget.lawyer?['name'] ??
                widget.lawyer?['lawyer_name'] ??
                '')
            .toString()
            .trim();
    try {
      final response = await _api.post('/concriege/concierge-requests', {
        'lawyer_id': '${widget.lawyer?['id']}',
        'lawyer_name': lawyerName,
        'total_cost': '$total',
        'status': 'paid',
        'requested_time': _toSqlTime(_paymentTime!),
        'requested_date': _toSqlDate(_paymentDate!),
        'lawyer_price': '${widget.lawyer!['price']}',
        'description': '${widget.lawyer?['skill']}',
        'client_name': '${user?['user']!['name']}',
        'avatar': '${user?['user']!['avatar']}',
        'client_id': '${user?['user']!['id']}',
        'user_id': '${user?['user']!['id']}',
      });
      await _submitPayment();
      print('response submit: ${response.statusCode}');

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          mounted) {
        final lawyer_id = widget.lawyer?['id'] ?? widget.lawyer?['lawyer_id'];
        final clientId = user?['user']?['id'] ?? user?['id'];
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatScreen(
              lawyer_id: lawyer_id?.toString(),
              lawyerName: widget.lawyer?['name']?.toString(),
              data: {
                ...?widget.lawyer,
                'id': lawyer_id,
                'lawyer_id': lawyer_id,
                'client_id': clientId,
                'requested_time': _toSqlTime(_paymentTime!),
                'request_time': _toSqlTime(_paymentTime!),
                'name': widget.lawyer?['name'],
              },
            ),
          ),
        );
      }
    } catch (e) {
      print('response submit error: ${e}');

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => LoginScreen(lawyerData: widget.lawyer),
        ),
      );
    }
  }

  Widget _buildSubtotalCard() {
    final hasTime = _paymentDateTime != null;

    return InkWell(
      onTap: _showDurationSheet,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F5F8),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Subtotal',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text(
              hasTime
                  ? '$_billableMinutes min × ${_idr(_pricePerMinute)}'
                  : 'Select a payment time to calculate',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                _idr(_subtotal),
                key: ValueKey(_subtotal),
                style: const TextStyle(
                  color: Color(0xFF3B4CCA),
                  fontWeight: FontWeight.w800,
                  fontSize: 24,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitPayment() async {
    final lawyer_id = '${widget.lawyer!['id']}';
    final clientId = '${user?['user']?['id']}';
    final price =
        '${widget.lawyer!['price'] ?? widget.lawyer!['lawyer_price']}';

    String? paymentId;

    // 1) Payment
    try {
      final respayment = await _api.post('/payment/insert', {
        'amount': price,
        'lawyer_id': lawyer_id,
        'payment_method': _selectedPaymentMethod,
        'client_id': clientId,
        'payment_status': 'Completed',
      });

      paymentId = '${respayment.data['id']}';
      print('payment id: $paymentId');
    } on DioException catch (e) {
      _logDio('payment/insert', e);
      return; // no payment -> nothing else makes sense
    }

    // 2) Client case (failure here should not block step 3)
    try {
      await _api.post('/client/client-case', {
        'amount': price,
        'lawyer_id': lawyer_id,
        'payment_method': _selectedPaymentMethod,
        'client_id': clientId,
        'payment_status': 'paid',
      });
    } on DioException catch (e) {
      _logDio('client/client-case', e);
    }

    // 3) Update lawyer
    try {
      final formData = FormData.fromMap({
        'id': lawyer_id,
        'payment_id': paymentId,
        'status_payment': 'paid',
      });
      final updateLaw = await _api.putForm(
        '/lawyer/update_lawyer/$lawyer_id',
        formData,
      );
      print('update_lawyer: ${updateLaw.data}');
    } on DioException catch (e) {
      _logDio('lawyer/update_lawyer', e);
    }
  }

  void _logDio(String step, DioException e) {
    print('[$step] Dio error: ${e.type}');
    print('[$step] status: ${e.response?.statusCode}');
    print('[$step] body: ${e.response?.data}');
    print(
      '[$step] request: ${e.requestOptions.method} ${e.requestOptions.uri}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final lawyerName =
        (widget.lawyer?['username'] ??
                widget.lawyer?['name'] ??
                widget.lawyer?['lawyer_name'] ??
                '')
            .toString()
            .trim();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            margin: const EdgeInsets.symmetric(vertical: 24),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 24),
                  // _buildFieldLabel('Harga', editable: false),
                  const SizedBox(height: 4),
                  Text(
                    'Enter the order amount',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  _buildFieldLabel('Harga', editable: false),

                  _buildValueTile(
                    label: '',
                    price:
                        '${CurrencyFormatter.idr.format(widget.lawyer!['price'] ?? widget.lawyer!['lawyer_price'])}',
                  ),
                  const SizedBox(height: 20),
                  _buildFieldLabel('Nama', editable: false),
                  const SizedBox(height: 8),
                  _buildValueTile(label: '', price: lawyerName),
                  const SizedBox(height: 20),
                  _buildSubtotalCard(),
                  const SizedBox(height: 20),
                  Text(
                    'Select the payment date',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  //_buildDatePickerTile(),
                  const SizedBox(height: 20),

                  _buildFieldLabel('', editable: false),
                  const SizedBox(height: 8),
                  _buildValueTile(
                    label: 'Sepsialis',
                    price: widget.lawyer!['skill'],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Payment Time',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Select the payment time',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  _buildTimePickerTile(),
                  const SizedBox(height: 24),
                  const Text(
                    'Select Payment Method',
                    style: TextStyle(
                      color: Color(0xFFB08D57),
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._paymentMethods.map(_buildPaymentMethodTile),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () {
                        _submit();
                        // Navigator.push(
                        //   context,
                        //   MaterialPageRoute(
                        //     builder: (context) =>
                        //         ChatScreen(data: widget.lawyer),
                        //   ),
                        // );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3B4CCA),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'PAY NOW',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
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
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF3B4CCA),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.credit_card, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 10),
        const Text(
          'MyPay',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ],
    );
  }

  num parseAmount(dynamic v) {
    if (v is num) return v;
    final cleaned = '$v'.replaceAll(
      RegExp(r'[^0-9.]'),
      '',
    ); // keeps digits and "."
    return num.tryParse(cleaned) ?? 0;
  }

  Widget _buildFieldLabel(String label, {required bool editable}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        if (editable)
          Row(
            children: const [
              // Icon(Icons.edit, size: 14, color: Color(0xFF3B4CCA)),
              // SizedBox(width: 4),
              // Text(
              //   'Edit',
              //   style: TextStyle(color: Color(0xFF3B4CCA), fontSize: 14),
              // ),
            ],
          ),
      ],
    );
  }

  Widget _buildValueTile({String? label, String? price}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        //border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          if (label != null) ...[
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF3B4CCA),
                fontWeight: FontWeight.bold,
                fontStyle: FontStyle.italic,
                fontSize: 14,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              '${price}',
              style: const TextStyle(
                color: Color(0xFF3B4CCA),
                fontWeight: FontWeight.bold,
                fontStyle: FontStyle.italic,
                fontSize: 14,
              ),
            ),
          ),
          // Expanded(
          //   child: TextField(
          //     controller: controller,
          //     decoration: const InputDecoration(
          //       border: InputBorder.none,
          //       isDense: true,
          //     ),
          //     style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          //   ),
          // ),
          const Icon(Icons.check_circle, color: Colors.green, size: 20),
        ],
      ),
    );
  }

  Widget _buildSmallField(TextEditingController controller) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F5F8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: controller,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
        ),
      ),
    );
  }

  Widget _buildPaymentMethodTile(_PaymentMethod method) {
    final bool selected = _selectedPaymentMethod == method.id;
    return GestureDetector(
      onTap: () => setState(() => _selectedPaymentMethod = method.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF3D6FA8), Color(0xFF2C4E7C)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected ? null : const Color(0xFFF4F5F8),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? Colors.white24 : Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      method.code,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: selected ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    method.bank,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: selected ? Colors.white : Colors.black87,
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(height: 2),
                    const Text(
                      'Selected payment method',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? Colors.white : Colors.grey,
            ),
          ],
        ),
      ),
    );
  }
}

const _wInk = Color(0xFF1E2A44); // selected number
const _wFaded = Color(0xFFC5C9D0); // neighbouring numbers
const _wMuted = Color(0xFF6B7280); // secondary text
const _wChip = Color(0xFFF1F2F4); // chip background
const _wLine = Color(0xFFE3E5E9); // outlines
const _wAccent = Color(0xFF00C8FF); // selected chip outline

/// One hour on the wheel and the minutes that are allowed inside it.
class _HourSlot {
  const _HourSlot(this.start, this.minMinute, this.maxMinute);
  final DateTime start; // e.g. 14:00
  final int minMinute; // first allowed minute in this hour
  final int maxMinute; // last allowed minute in this hour
}

class WheelTimeSheet extends StatefulWidget {
  const WheelTimeSheet({
    super.key,
    required this.now,
    required this.maxAhead,
    this.initialAheadMinutes,
    this.day,
    this.pricePerMinute = 0,
    this.title = 'Select Time',
  });

  final DateTime now;
  final Duration maxAhead;
  final int? initialAheadMinutes; // minutes after "now"
  final double pricePerMinute;
  final DateTime? day; // NEW
  final String title;

  @override
  State<WheelTimeSheet> createState() => _WheelTimeSheetState();
}

class _WheelTimeSheetState extends State<WheelTimeSheet> {
  static const double _itemExtent = 76;

  late final DateTime _end;
  late final List<_HourSlot> _slots;

  late int _hourIndex;
  late int _minute;
  int _minuteGen = 0; // changes whenever the minute wheel must be rebuilt

  late final FixedExtentScrollController _hourCtrl;
  late FixedExtentScrollController _minuteCtrl;

  int get _maxMin => widget.maxAhead.inMinutes;

  @override
  void initState() {
    super.initState();
    final now = widget.now;
    _end = now.add(widget.maxAhead);

    // Build the list of hours that touch the window, with the allowed
    // minutes for each (first hour starts at now, last hour ends at _end).
    final first = DateTime(now.year, now.month, now.day, now.hour);
    final last = DateTime(_end.year, _end.month, _end.day, _end.hour);
    final all = <_HourSlot>[];
    for (
      var h = first;
      !h.isAfter(last);
      h = DateTime(h.year, h.month, h.day, h.hour + 1)
    ) {
      all.add(
        _HourSlot(h, h == first ? now.minute : 0, h == last ? _end.minute : 59),
      );
    }

    final d = widget.day;
    final filtered = d == null
        ? all
        : all
              .where(
                (s) =>
                    s.start.year == d.year &&
                    s.start.month == d.month &&
                    s.start.day == d.day,
              )
              .toList();
    _slots = filtered.isEmpty ? all : filtered;

    final ahead = (widget.initialAheadMinutes ?? 0).clamp(0, _maxMin).toInt();
    final t = now.add(Duration(minutes: ahead));
    _hourIndex = _slotIndexFor(t);
    final s0 = _slots[_hourIndex];
    _minute = t.minute.clamp(s0.minMinute, s0.maxMinute).toInt();

    _hourCtrl = FixedExtentScrollController(initialItem: _hourIndex);
    _minuteCtrl = FixedExtentScrollController(
      initialItem: _minute - _slots[_hourIndex].minMinute,
    );
  }

  bool _hasSlotFor(DateTime t) {
    final key = DateTime(t.year, t.month, t.day, t.hour);
    return _slots.any((s) => s.start == key);
  }

  String get _rangeLabel {
    final f = _slots.first;
    final l = _slots.last;
    return 'Available from ${_two(f.start.hour)}:${_two(f.minMinute)} '
        'to ${_two(l.start.hour)}:${_two(l.maxMinute)}';
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minuteCtrl.dispose();
    super.dispose();
  }

  // ---- helpers -------------------------------------------------------------

  String _two(int v) => v.toString().padLeft(2, '0');
  String _hhmm(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

  int _slotIndexFor(DateTime t) {
    final key = DateTime(t.year, t.month, t.day, t.hour);
    final i = _slots.indexWhere((s) => s.start == key);
    return i < 0 ? 0 : i;
  }

  DateTime get _selected {
    final s = _slots[_hourIndex].start;
    return DateTime(s.year, s.month, s.day, s.hour, _minute);
  }

  int get _ahead => _selected.difference(widget.now).inMinutes;

  String _chipLabel(int m) {
    if (m == 0) return 'Now';
    if (m < 60) return 'In $m min';
    if (m == 60) return 'In an hour';
    return m % 60 == 0 ? 'In ${m ~/ 60} hours' : 'In $m min';
  }

  // ---- wheel logic ---------------------------------------------------------

  /// The minute wheel has a different range per hour, so it is rebuilt
  /// (new key + new controller) every time the hour changes.
  void _replaceMinuteController(int initialItem) {
    final old = _minuteCtrl;
    _minuteCtrl = FixedExtentScrollController(initialItem: initialItem);
    _minuteGen++;
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _onHourChanged(int i) {
    if (i == _hourIndex) return;
    final slot = _slots[i];
    final m = _minute.clamp(slot.minMinute, slot.maxMinute).toInt();
    _replaceMinuteController(m - slot.minMinute);
    HapticFeedback.selectionClick();
    setState(() {
      _hourIndex = i;
      _minute = m;
    });
  }

  void _onMinuteChanged(int i) {
    final m = _slots[_hourIndex].minMinute + i;
    if (m == _minute) return;
    HapticFeedback.selectionClick();
    setState(() => _minute = m);
  }

  /// Quick-pick chips ("Now", "In an hour", ...)
  void _jumpTo(int ahead) {
    final t = widget.now.add(Duration(minutes: ahead));
    final idx = _slotIndexFor(t);
    final slot = _slots[idx];
    final m = t.minute.clamp(slot.minMinute, slot.maxMinute).toInt();
    _replaceMinuteController(m - slot.minMinute);
    setState(() {
      _hourIndex = idx;
      _minute = m;
    });
    if (_hourCtrl.hasClients) _hourCtrl.jumpToItem(idx);
  }

  // ---- UI ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final slot = _slots[_hourIndex];
    final minuteCount = slot.maxMinute - slot.minMinute + 1;

    final offsets = [0, 30, 60, 120].where((o) => o <= _maxMin).toList();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9DCE1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 22),

            // Title + allowed window
            Text(
              widget.title,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Available from ${_hhmm(widget.now)} to ${_hhmm(_end)}',
              style: const TextStyle(color: _wMuted, fontSize: 12),
            ),
            const SizedBox(height: 18),

            // Quick-pick chips
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: offsets.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final o = offsets[i];
                  final selected = _ahead == o;
                  return GestureDetector(
                    onTap: () => _jumpTo(o),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: selected ? Colors.white : _wChip,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? _wAccent : Colors.transparent,
                          width: 1.4,
                        ),
                      ),
                      child: Text(
                        _chipLabel(o),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: selected ? _wInk : Colors.black87,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),

            // Wheel panel
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                height: _itemExtent * 3,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFEBEDF0),
                      Color(0xFFFAFBFC),
                      Color(0xFFEBEDF0),
                    ],
                  ),
                ),
                child: Stack(
                  children: [
                    // Ruler ticks on both edges
                    const Positioned.fill(
                      child: CustomPaint(
                        painter: _WheelRulerPainter(itemExtent: _itemExtent),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 44),
                      child: Row(
                        children: [
                          Expanded(
                            child: _wheel(
                              key: const ValueKey('hours'),
                              controller: _hourCtrl,
                              count: _slots.length,
                              label: (i) => _two(_slots[i].start.hour),
                              isSelected: (i) => i == _hourIndex,
                              onChanged: _onHourChanged,
                            ),
                          ),
                          // Colon
                          SizedBox(
                            width: 24,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                _Dot(),
                                SizedBox(height: 14),
                                _Dot(),
                              ],
                            ),
                          ),
                          Expanded(
                            child: _wheel(
                              key: ValueKey('minutes-$_minuteGen'),
                              controller: _minuteCtrl,
                              count: minuteCount,
                              label: (i) => _two(slot.minMinute + i),
                              isSelected: (i) => slot.minMinute + i == _minute,
                              onChanged: _onMinuteChanged,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            // Cancel / Done
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 54,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _wMuted,
                        side: const BorderSide(color: _wLine, width: 1.4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF1ADBFF), Color(0xFF00C2F7)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF00B4E6)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x3300C8FF),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.pop(context, _selected),
                          child: const Center(
                            child: Text(
                              'Done',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _wheel({
    required Key key,
    required FixedExtentScrollController controller,
    required int count,
    required String Function(int) label,
    required bool Function(int) isSelected,
    required ValueChanged<int> onChanged,
  }) {
    return ListWheelScrollView.useDelegate(
      key: key,
      controller: controller,
      itemExtent: _itemExtent,
      diameterRatio: 3.5,
      perspective: 0.002,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: count,
        builder: (context, i) {
          final sel = isSelected(i);
          return Center(
            child: Text(
              label(i),
              style: TextStyle(
                fontSize: sel ? 48 : 36,
                fontWeight: FontWeight.w400,
                color: sel ? _wInk : _wFaded,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(
        color: Color(0xFFA3A8B0),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Ruler-style ticks on the left and right edge of the wheel panel:
/// long lines at the three visible rows, short ticks in between.
class _WheelRulerPainter extends CustomPainter {
  const _WheelRulerPainter({required this.itemExtent});

  final double itemExtent;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final major = Paint()
      ..color = const Color(0xFFB9BEC7)
      ..strokeWidth = 1.5;
    final minor = Paint()
      ..color = const Color(0xFFD3D6DC)
      ..strokeWidth = 1;

    for (var j = -8; j <= 8; j++) {
      final y = cy + j * itemExtent / 8;
      final isMajor = j % 8 == 0;
      final len = isMajor ? 30.0 : 12.0;
      final paint = isMajor ? major : minor;
      canvas.drawLine(Offset(0, y), Offset(len, y), paint);
      canvas.drawLine(
        Offset(size.width - len, y),
        Offset(size.width, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WheelRulerPainter old) => old.itemExtent != itemExtent;
}

class _PaymentMethod {
  final String id;
  final String bank;
  final String code;

  const _PaymentMethod({
    required this.id,
    required this.bank,
    required this.code,
  });
}

const _gGreen = Color(0xFF00880C);
const _gGreenBg = Color(0xFFE6F7E6);
const _gBorder = Color(0xFFE0E0E0);

class PickerOption {
  const PickerOption({
    required this.id,
    required this.title,
    required this.price,
    required this.icon,
    this.oldPrice,
    this.badge,
    this.detail,
    this.chip,
  });

  final String id;
  final String title;
  final num price;
  final num? oldPrice;
  final IconData icon;
  final String? badge;
  final String? detail;
  final String? chip;
}

Future<PickerOption?> showOptionSheet(
  BuildContext context, {
  required List<PickerOption> options,
  required String Function(num) formatPrice,
  String? initialId,
  String buttonText = 'Lanjut',
  String voucherTitle = 'Cek voucher yang tersedia di sini',
  String voucherSubtitle = 'Pakai voucher biar makin hemat.',
  VoidCallback? onVoucherTap,
}) {
  return showModalBottomSheet<PickerOption>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => OptionSheet(
      options: options,
      formatPrice: formatPrice,
      initialId: initialId,
      buttonText: buttonText,
      voucherTitle: voucherTitle,
      voucherSubtitle: voucherSubtitle,
      onVoucherTap: onVoucherTap,
    ),
  );
}

class OptionSheet extends StatefulWidget {
  const OptionSheet({
    super.key,
    required this.options,
    required this.formatPrice,
    required this.buttonText,
    required this.voucherTitle,
    required this.voucherSubtitle,
    this.initialId,
    this.onVoucherTap,
  });

  final List<PickerOption> options;
  final String Function(num) formatPrice;
  final String? initialId;
  final String buttonText;
  final String voucherTitle;
  final String voucherSubtitle;
  final VoidCallback? onVoucherTap;

  @override
  State<OptionSheet> createState() => _OptionSheetState();
}

class _OptionSheetState extends State<OptionSheet> {
  late String _selectedId;

  @override
  void initState() {
    super.initState();
    final ids = widget.options.map((o) => o.id).toSet();
    _selectedId = (widget.initialId != null && ids.contains(widget.initialId))
        ? widget.initialId!
        : widget.options.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.options.firstWhere((o) => o.id == _selectedId);

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 14),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              itemCount: widget.options.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final o = widget.options[i];
                return _optionCard(o, o.id == _selectedId);
              },
            ),
          ),
          const Divider(height: 1),
          InkWell(
            onTap: widget.onVoucherTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: Color(0xFF9E9E9E),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.percent,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.voucherTitle,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.voucherSubtitle,
                          style: TextStyle(
                            color: Colors.grey[700],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.black87),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, selected),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  widget.buttonText,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _optionCard(PickerOption o, bool isSelected) {
    return GestureDetector(
      onTap: () => setState(() => _selectedId = o.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? _gGreenBg : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? _gGreen : _gBorder,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            SizedBox(width: 56, child: Icon(o.icon, size: 40, color: _gGreen)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    o.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  if (o.badge != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE53E3E),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        o.badge!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                  if (o.chip != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _gBorder),
                      ),
                      child: Text(
                        o.chip!,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                  if (o.detail != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      o.detail!,
                      style: TextStyle(color: Colors.grey[700], fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  widget.formatPrice(o.price),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                if (o.oldPrice != null)
                  Text(
                    widget.formatPrice(o.oldPrice!),
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
