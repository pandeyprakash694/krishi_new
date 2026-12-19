import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/services/onesignal_service.dart';
import 'package:krishi_kranti/widgets/empty_state.dart';

class ChatScreen extends StatefulWidget {
  final String appointmentId;
  final String otherPersonName;
  final String otherPersonPhone; // for WhatsApp
  final String otherPersonRole; // 'doctor' or 'farmer'

  const ChatScreen({
    super.key,
    required this.appointmentId,
    required this.otherPersonName,
    required this.otherPersonPhone,
    required this.otherPersonRole,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _currentUid = FirebaseAuth.instance.currentUser!.uid;

  bool _isSending = false;

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ── Send message ─────────────────────────────────────────────────────────────

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isSending = true);
    _messageController.clear();

    try {
      final senderName = (await _getCurrentUserName()) ?? 'Unknown';

      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(widget.appointmentId)
          .collection('messages')
          .add({
            'text': text,
            'senderId': _currentUid,
            'senderName': senderName,
            'timestamp': FieldValue.serverTimestamp(),
            'read': false,
          });

      await _notifyOtherParticipant(text: text, senderName: senderName);

      // Scroll to bottom after sending
      await Future.delayed(const Duration(milliseconds: 100));
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to send: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<String?> _getCurrentUserName() async {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUid)
        .get();
    return doc.data()?['name'] as String?;
  }

  Future<void> _notifyOtherParticipant({
    required String text,
    required String senderName,
  }) async {
    try {
      final apptDoc = await FirebaseFirestore.instance
          .collection('appointments')
          .doc(widget.appointmentId)
          .get();

      if (!apptDoc.exists) return;

      final data = apptDoc.data() ?? <String, dynamic>{};
      final farmerId = (data['farmerId'] ?? '').toString();
      final doctorId = (data['doctorId'] ?? '').toString();

      String targetUid = '';
      if (_currentUid == farmerId) {
        targetUid = doctorId;
      } else {
        targetUid = farmerId;
      }

      if (targetUid.isEmpty) return;

      final preview = text.length > 90
          ? '${text.substring(0, 90).trim()}...'
          : text;

      await OneSignalService.instance.sendToUser(
        uid: targetUid,
        title: '💬 New message from $senderName',
        body: preview,
        data: {
          'type': 'chat_message',
          'apptId': widget.appointmentId,
          'senderId': _currentUid,
        },
      );
    } catch (e) {
      debugPrint('Chat push notify failed: $e');
    }
  }

  // ── WhatsApp launch ──────────────────────────────────────────────────────────

  Future<void> _openWhatsApp() async {
    var phone = widget.otherPersonPhone.replaceAll(' ', '').replaceAll('-', '');

    // Add Nepal country code if not present
    if (!phone.startsWith('+')) {
      phone = '+977$phone';
    }

    final waUrl = Uri.parse(
      'https://wa.me/$phone?text=Hello%2C%20I%20am%20contacting%20you%20regarding%20appointment%20${widget.appointmentId}',
    );

    try {
      if (await canLaunchUrl(waUrl)) {
        await launchUrl(waUrl, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('WhatsApp not installed on this device.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not open WhatsApp: $e')));
      }
    }
  }

  // ── Phone call ───────────────────────────────────────────────────────────────

  Future<void> _makePhoneCall() async {
    var phone = widget.otherPersonPhone.replaceAll(' ', '');
    if (!phone.startsWith('+')) {
      phone = '+977$phone';
    }

    final telUrl = Uri.parse('tel:$phone');
    try {
      if (await canLaunchUrl(telUrl)) {
        await launchUrl(telUrl);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cannot make calls on this device.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not make call: $e')));
      }
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.otherPersonRole == 'doctor'
                  ? 'Dr. ${widget.otherPersonName}'
                  : widget.otherPersonName,
              style: const TextStyle(fontSize: 16),
            ),
            const Text(
              'Appointment Chat',
              style: TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          // Phone call button
          IconButton(
            icon: const Icon(Icons.phone_outlined),
            tooltip: 'Call',
            onPressed: widget.otherPersonPhone.isNotEmpty
                ? _makePhoneCall
                : null,
          ),
          // WhatsApp button
          IconButton(
            icon: Image.asset(
              'assets/whatsapp_icon.png',
              width: 24,
              height: 24,
              color: Colors.white,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.chat_outlined, color: Colors.white),
            ),
            tooltip: 'WhatsApp',
            onPressed: widget.otherPersonPhone.isNotEmpty
                ? _openWhatsApp
                : null,
          ),
          const SizedBox(width: 4),
        ],
      ),

      body: Column(
        children: [
          // Contact banner
          if (widget.otherPersonPhone.isNotEmpty)
            Material(
              color: Colors.green.withValues(alpha: 0.16),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: Colors.green,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'You can also reach ${widget.otherPersonRole == "doctor" ? "Dr. " : ""}${widget.otherPersonName} via WhatsApp or phone call.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _openWhatsApp,
                      icon: const Icon(
                        Icons.chat,
                        color: Colors.green,
                        size: 16,
                      ),
                      label: const Text(
                        'WhatsApp',
                        style: TextStyle(color: Colors.green, fontSize: 12),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Messages list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('appointments')
                  .doc(widget.appointmentId)
                  .collection('messages')
                  .orderBy('timestamp', descending: false)
                  .snapshots(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snap.data?.docs ?? [];

                if (docs.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.chat_bubble_outline,
                    title: 'No messages yet',
                    subtitle: 'Start the conversation!',
                  );
                }

                // Auto scroll to bottom on new message
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      _scrollController.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                    );
                  }
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    final isMe = data['senderId'] == _currentUid;
                    final timestamp = (data['timestamp'] as Timestamp?)
                        ?.toDate();
                    final timeStr = timestamp != null
                        ? _formatTime(timestamp)
                        : '';

                    return _MessageBubble(
                      text: data['text'] ?? '',
                      senderName: data['senderName'] ?? '',
                      timeStr: timeStr,
                      isMe: isMe,
                    );
                  },
                );
              },
            ),
          ),

          // Input bar
          Container(
            color: AppTheme.card,
            padding: EdgeInsets.only(
              left: 12,
              right: 8,
              top: 8,
              bottom: MediaQuery.of(context).viewInsets.bottom + 8,
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      maxLines: 4,
                      minLines: 1,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Type a message...',
                        filled: true,
                        fillColor: AppTheme.card,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: AppTheme.primary,
                    radius: 24,
                    child: _isSending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : IconButton(
                            icon: const Icon(
                              Icons.send,
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: _sendMessage,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDate = DateTime(dt.year, dt.month, dt.day);

    final hour = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final timeStr = '$hour:$min';

    if (msgDate == today) return timeStr;

    final yesterday = today.subtract(const Duration(days: 1));
    if (msgDate == yesterday) return 'Yesterday $timeStr';

    return '${dt.day}/${dt.month} $timeStr';
  }
}

// ── Message bubble widget ─────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final String text;
  final String senderName;
  final String timeStr;
  final bool isMe;

  const _MessageBubble({
    required this.text,
    required this.senderName,
    required this.timeStr,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72,
        ),
        decoration: BoxDecoration(
          color: isMe ? AppTheme.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  senderName,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            Text(
              text,
              style: TextStyle(
                color: isMe ? Colors.white : AppTheme.textDark,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                timeStr,
                style: TextStyle(
                  fontSize: 10,
                  color: isMe ? Colors.white60 : AppTheme.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
