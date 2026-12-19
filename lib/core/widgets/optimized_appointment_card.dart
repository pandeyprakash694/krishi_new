import 'package:flutter/material.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';
import 'package:krishi_kranti/models/appointment_model.dart';
import 'cached_base64_image.dart';

/// A const-safe, optimized appointment card that avoids unnecessary rebuilds.
/// Uses RepaintBoundary to isolate repaints to just this widget.
class OptimizedAppointmentCard extends StatelessWidget {
  final AppointmentModel appt;
  final VoidCallback? onChat;
  final VoidCallback? onWhatsApp;
  final VoidCallback? onUploadReceipt;
  final VoidCallback? onSubmitReceipt;
  final VoidCallback? onUploadPrescription;
  final VoidCallback? onMarkInProgress;
  final VoidCallback? onViewReceipt;
  final VoidCallback? onViewPrescription;
  final bool isUploadingReceipt;
  final bool isUploadingPrescription;
  final bool isSelectedForReceipt;
  final bool isSelectedForPrescription;
  final Widget? receiptPreview;
  final Widget? prescriptionPreview;

  const OptimizedAppointmentCard({
    super.key,
    required this.appt,
    this.onChat,
    this.onWhatsApp,
    this.onUploadReceipt,
    this.onSubmitReceipt,
    this.onUploadPrescription,
    this.onMarkInProgress,
    this.onViewReceipt,
    this.onViewPrescription,
    this.isUploadingReceipt = false,
    this.isUploadingPrescription = false,
    this.isSelectedForReceipt = false,
    this.isSelectedForPrescription = false,
    this.receiptPreview,
    this.prescriptionPreview,
  });

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary isolates this card's repaints from the rest of the list
    return RepaintBoundary(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ────────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: Text(
                      appt.problem,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(appt.status),
                ],
              ),

              const SizedBox(height: 8),
              const Divider(),
              const SizedBox(height: 8),

              // ── Info rows ─────────────────────────────────────────
              _infoRow(
                Icons.calendar_today_outlined,
                'Preferred: ${appt.formattedDate}',
              ),
              if (appt.doctorName != null)
                _infoRow(
                  Icons.person_outline,
                  'Doctor: Dr. ${appt.doctorName}',
                ),
              _infoRow(
                Icons.payment_outlined,
                'Payment: ${appt.paymentStatus}',
              ),

              // ── Contact buttons ───────────────────────────────────
              if ((appt.status == 'approved' || appt.status == 'in_progress') &&
                  appt.doctorName != null) ...[
                const SizedBox(height: 14),
                const Text(
                  'Contact Doctor',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onChat,
                        icon: const Icon(Icons.chat_outlined, size: 16),
                        label: const Text('In-App Chat'),
                      ),
                    ),
                  ],
                ),
              ],

              // ── Payment section ───────────────────────────────────
              if (appt.status == 'approved') ...[
                const SizedBox(height: 12),
                const Text(
                  'Payment',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                if (appt.receiptBase64 != null)
                  _imagePreview(
                    appt.receiptBase64!,
                    label: '✓ Payment submitted',
                    labelColor: Colors.green,
                    onTap: onViewReceipt,
                  )
                else ...[
                  OutlinedButton.icon(
                    onPressed: isUploadingReceipt ? null : onUploadReceipt,
                    icon: const Icon(Icons.upload_outlined, size: 18),
                    label: const Text('Upload Payment Receipt'),
                  ),
                  if (isSelectedForReceipt && receiptPreview != null) ...[
                    const SizedBox(height: 10),
                    receiptPreview!,
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isUploadingReceipt ? null : onSubmitReceipt,
                        child: isUploadingReceipt
                            ? const _LoadingSpinner()
                            : const Text('Submit Receipt'),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 12),
              ],

              // ── Prescription section ──────────────────────────────
              const Text(
                'Prescription',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 8),
              if (appt.prescriptionBase64 != null)
                _imagePreview(
                  appt.prescriptionBase64!,
                  label: '✓ Prescription available',
                  labelColor: Colors.green,
                  onTap: onViewPrescription,
                )
              else
                Row(
                  children: [
                    const Icon(
                      Icons.pending_outlined,
                      size: 16,
                      color: AppTheme.textMuted,
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Prescription not yet uploaded',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppTheme.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imagePreview(
    String base64, {
    required String label,
    required Color labelColor,
    VoidCallback? onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.check_circle, color: labelColor, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: labelColor, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Uses CachedBase64Image — decodes once, never again
        CachedBase64Image(
          base64String: base64,
          height: 80,
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
        ),
      ],
    );
  }
}

class _LoadingSpinner extends StatelessWidget {
  const _LoadingSpinner();
  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 20,
      width: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
    );
  }
}
