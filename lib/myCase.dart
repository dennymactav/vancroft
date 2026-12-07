import 'package:flutter/material.dart';

class MyCasesScreen extends StatefulWidget {
  const MyCasesScreen({super.key});

  @override
  State<MyCasesScreen> createState() => _MyCasesScreenState();
}

class _MyCasesScreenState extends State<MyCasesScreen> {
  int selectedTab = 0;
  int selectedNav = 2;

  final Color navy = const Color(0xFF071A31);

  final List<CaseItem> cases = const [
    CaseItem(
      title: 'Divorce Settlement',
      caseId: 'CH-2024-00123',
      status: 'In Progress',
      updated: 'Updated 2 days ago',
      icon: Icons.person_outline_rounded,
      color: Color(0xFF82B89B),
      statusColor: Color(0xFFE8F3FA),
      statusTextColor: Color(0xFF4B9BD1),
    ),
    CaseItem(
      title: 'Employment Dispute',
      caseId: 'CH-2024-00124',
      status: 'In Progress',
      updated: 'Updated 5 days ago',
      icon: Icons.work_outline_rounded,
      color: Color(0xFF75AEEB),
      statusColor: Color(0xFFE8F3FA),
      statusTextColor: Color(0xFF4B9BD1),
    ),
    CaseItem(
      title: 'Tenant Agreement Review',
      caseId: 'CH-2024-00125',
      status: 'Pending',
      updated: 'Updated 1 week ago',
      icon: Icons.home_work_outlined,
      color: Color(0xFFE5A678),
      statusColor: Color(0xFFFFF1D9),
      statusTextColor: Color(0xFFE19A35),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(5, 5, 5, 12),
      child: Column(
        children: [
          SizedBox(
            height: 45,
            child: Row(
              children: [
                IconButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 17),
                  color: const Color(0xFF202832),
                ),

                const Expanded(
                  child: Center(
                    child: Text(
                      'My Cases',
                      style: TextStyle(
                        color: Color(0xFF17202B),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 48),
              ],
            ),
          ),

          const SizedBox(height: 5),

          // Tabs
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 0),
            child: Row(
              children: [
                _buildTab('Active', 0),
                const SizedBox(width: 7),
                _buildTab('Completed', 1),
                const SizedBox(width: 7),
                _buildTab('Drafts', 2),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String title, int index) {
    final selected = selectedTab == index;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            selectedTab = index;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 27,
          decoration: BoxDecoration(
            color: selected ? navy : const Color(0xFFF1F2F4),
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(.08),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF737A83),
              fontSize: 8.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(5, 12, 5, 18),
      child: Column(
        children: [
          ...cases.map((item) => _buildCaseCard(item)),

          const SizedBox(height: 9),

          _buildNewCaseButton(),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // ============================================================
  // CASE CARD
  // ============================================================

  Widget _buildCaseCard(CaseItem item) {
    return Container(
      height: 73,
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF0F1F2), width: .7),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.035),
            blurRadius: 7,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Icon container
          Container(
            width: 29,
            height: 29,
            decoration: BoxDecoration(
              color: item.color.withOpacity(.10),
              shape: BoxShape.circle,
              border: Border.all(color: item.color.withOpacity(.35), width: .8),
            ),
            child: Icon(item.icon, color: item.color, size: 15),
          ),

          const SizedBox(width: 9),

          // Main information
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF20262E),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  'Case ID: ${item.caseId}',
                  style: const TextStyle(
                    color: Color(0xFF757D85),
                    fontSize: 7.5,
                  ),
                ),

                const Spacer(),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: item.statusColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    item.status,
                    style: TextStyle(
                      color: item.statusTextColor,
                      fontSize: 6.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Updated + arrow
          SizedBox(
            width: 82,
            height: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF9AA0A6),
                  size: 16,
                ),

                const Spacer(),

                Text(
                  item.updated,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: Color(0xFF858C94),
                    fontSize: 6.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // NEW CASE
  // ============================================================

  Widget _buildNewCaseButton() {
    return SizedBox(
      width: double.infinity,
      height: 34,
      child: ElevatedButton(
        onPressed: () {
          _showNewCaseDialog();
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: const Text(
          '+  New Case',
          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  // ============================================================
  // NEW CASE DIALOG
  // ============================================================

  void _showNewCaseDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Create New Case',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          content: const Text(
            'Start a new legal case and provide the details you need help with.',
            style: TextStyle(fontSize: 12),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF071A31),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // BOTTOM NAVIGATION
  // ============================================================

  Widget _buildBottomNavigation() {
    final items = [
      (Icons.home_outlined, 'Home'),
      (Icons.chat_bubble_outline_rounded, 'Consultation'),
      (Icons.work_outline_rounded, 'My Cases'),
      (Icons.mail_outline_rounded, 'Messages'),
      (Icons.person_outline_rounded, 'Profile'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.07),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (index) {
              final selected = selectedNav == index;

              return GestureDetector(
                onTap: () {
                  setState(() {
                    selectedNav = index;
                  });
                },
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 58,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            items[index].$1,
                            size: 18,
                            color: selected ? navy : const Color(0xFFA2A7AD),
                          ),

                          if (index == 3)
                            Positioned(
                              right: -3,
                              top: -2,
                              child: Container(
                                width: 5,
                                height: 5,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFD98282),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 4),

                      Text(
                        items[index].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected ? navy : const Color(0xFF999FA6),
                          fontSize: 7,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ================================================================
// CASE MODEL
// ================================================================

class CaseItem {
  final String title;
  final String caseId;
  final String status;
  final String updated;
  final IconData icon;
  final Color color;
  final Color statusColor;
  final Color statusTextColor;

  const CaseItem({
    required this.title,
    required this.caseId,
    required this.status,
    required this.updated,
    required this.icon,
    required this.color,
    required this.statusColor,
    required this.statusTextColor,
  });
}
