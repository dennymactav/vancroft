import 'package:flutter/material.dart';

class ConsultationScreen extends StatelessWidget {
  const ConsultationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: SafeArea(
        child: Column(
          children: [
            const _TopHeader(),
            Expanded(
              child: Container(color: Colors.white, child: const _ChatArea()),
            ),
            const _MessageInput(),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// TOP HEADER
// ------------------------------------------------------------

class _TopHeader extends StatelessWidget {
  const _TopHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      decoration: const BoxDecoration(
        color: Color(0xFF10253B),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 14,
            top: 14,
            child: IconButton(
              onPressed: () {},
              icon: const Icon(
                Icons.arrow_back_ios_new,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),

          const Positioned.fill(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Consultation',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Chat with a Lawyer',
                  style: TextStyle(color: Color(0xFFB7C0CA), fontSize: 10),
                ),
              ],
            ),
          ),

          Positioned(
            right: 16,
            top: 20,
            child: Icon(Icons.more_horiz, color: Colors.white, size: 20),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// CHAT AREA
// ------------------------------------------------------------

class _ChatArea extends StatelessWidget {
  const _ChatArea();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 14, right: 14, top: 10, bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LawyerInfo(),

          const SizedBox(height: 22),

          // User message
          Align(
            alignment: Alignment.centerRight,
            child: _MessageBubble(
              text:
                  'Hi, I need help with a divorce process. What are the basic steps involved?',
              time: '10:30 AM',
              isUser: true,
            ),
          ),

          const SizedBox(height: 14),

          // Lawyer message
          Align(
            alignment: Alignment.centerLeft,
            child: _MessageBubble(
              text:
                  'Hello Alex, I\'m here to help you. The basic steps typically include filing a petition, serving your spouse, and negotiating terms.',
              time: '10:32 AM',
              isUser: false,
            ),
          ),

          const SizedBox(height: 14),

          // Typing indicator
          const Align(
            alignment: Alignment.centerLeft,
            child: _TypingIndicator(),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// LAWYER PROFILE
// ------------------------------------------------------------

class _LawyerInfo extends StatelessWidget {
  const _LawyerInfo();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Stack(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE9ECEF),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const CircleAvatar(
                backgroundColor: Color(0xFFD6DCE2),
                child: Icon(Icons.person, color: Color(0xFF59636E), size: 27),
              ),
            ),

            Positioned(
              right: 0,
              bottom: 1,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: const Color(0xFF36C275),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Jessica Hamer',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1B2733),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 15,
                    height: 15,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF1683FF),
                    ),
                    child: const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 9,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              const Text(
                'Family Law Attorney',
                style: TextStyle(color: Color(0xFF68727D), fontSize: 10),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF35C77A),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Online',
                    style: TextStyle(color: Color(0xFF7B858F), fontSize: 9),
                  ),
                ],
              ),
            ],
          ),
        ),

        Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            color: Color(0xFF10253B),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.phone, color: Colors.white, size: 19),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------
// CHAT BUBBLE
// ------------------------------------------------------------

class _MessageBubble extends StatelessWidget {
  final String text;
  final String time;
  final bool isUser;

  const _MessageBubble({
    required this.text,
    required this.time,
    required this.isUser,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 245),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 8),
      decoration: BoxDecoration(
        color: isUser ? const Color(0xFF10253B) : const Color(0xFFE9EBEE),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(15),
          topRight: const Radius.circular(15),
          bottomLeft: Radius.circular(isUser ? 15 : 3),
          bottomRight: Radius.circular(isUser ? 3 : 15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              style: TextStyle(
                color: isUser ? Colors.white : const Color(0xFF27323D),
                fontSize: 11.5,
                height: 1.45,
              ),
            ),
          ),

          const SizedBox(height: 5),

          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                time,
                style: TextStyle(
                  color: isUser
                      ? const Color(0xFFB7C2CD)
                      : const Color(0xFF8B949D),
                  fontSize: 8,
                ),
              ),

              if (isUser) ...[
                const SizedBox(width: 3),
                const Icon(Icons.done_all, color: Color(0xFF8FB1CC), size: 11),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// TYPING INDICATOR
// ------------------------------------------------------------

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 105,
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EBEE),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Text(
            'Jessica is typing...',
            style: TextStyle(color: Color(0xFF68727D), fontSize: 8.5),
          ),
          const SizedBox(width: 5),
          Row(
            children: [
              _Dot(),
              const SizedBox(width: 2),
              _Dot(),
              const SizedBox(width: 2),
              _Dot(),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 3,
      height: 3,
      decoration: const BoxDecoration(
        color: Color(0xFF8A939C),
        shape: BoxShape.circle,
      ),
    );
  }
}

// ------------------------------------------------------------
// MESSAGE INPUT
// ------------------------------------------------------------

class _MessageInput extends StatelessWidget {
  const _MessageInput();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      color: Colors.white,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFF2F3F5),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE3E5E8)),
            ),
            child: const Icon(
              Icons.attach_file,
              size: 18,
              color: Color(0xFF66717C),
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F3F5),
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.centerLeft,
              child: const Text(
                'Type your message...',
                style: TextStyle(color: Color(0xFF9BA2A9), fontSize: 11),
              ),
            ),
          ),

          const SizedBox(width: 8),

          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Color(0xFF10253B),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.send, color: Colors.white, size: 17),
          ),
        ],
      ),
    );
  }
}
