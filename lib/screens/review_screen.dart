import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../providers/review_provider.dart';
import '../widgets/loading_status.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    required this.sessionId,
    required this.reviewerId,
    required this.reviewedUserId,
    required this.partnerName,
    super.key,
  });

  final String sessionId;
  final String reviewerId;
  final String reviewedUserId;
  final String partnerName;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final _commentController = TextEditingController();
  int _rating = 0;
  bool _alreadyReviewed = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _checkReview();
  }

  Future<void> _checkReview() async {
    final exists = await context.read<ReviewProvider>().hasSubmitted(
          widget.sessionId,
          widget.reviewerId,
        );
    if (!mounted) return;
    setState(() {
      _alreadyReviewed = exists;
      _checking = false;
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Pilih rating terlebih dahulu.'),
      ));
      return;
    }
    final success = await context.read<ReviewProvider>().submit(
          sessionId: widget.sessionId,
          reviewerId: widget.reviewerId,
          rating: _rating,
          comment: _commentController.text,
        );
    if (success && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReviewProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Beri rating dan review')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.ink, width: 1.5),
                  boxShadow: const [
                    BoxShadow(
                      color: AppColors.lime,
                      offset: Offset(4, 4),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Bagaimana sesi belajar dengan ${widget.partnerName}?',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    if (_checking)
                      const LoadingStatus(message: 'Memeriksa status review...')
                    else if (_alreadyReviewed)
                      const Text(
                        'Kamu sudah mengirim review untuk sesi ini.',
                        textAlign: TextAlign.center,
                      )
                    else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (index) {
                          final value = index + 1;
                          return IconButton(
                            tooltip: '$value dari 5',
                            onPressed: provider.isSubmitting
                                ? null
                                : () => setState(() => _rating = value),
                            icon: Icon(
                              value <= _rating ? Icons.star : Icons.star_border,
                              size: 36,
                              color: AppColors.ochre,
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _commentController,
                        enabled: !provider.isSubmitting,
                        maxLength: 300,
                        minLines: 3,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Komentar (opsional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (provider.errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          provider.errorMessage!,
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: provider.isSubmitting ? null : _submit,
                        icon: provider.isSubmitting
                            ? const SizedBox.square(
                                dimension: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send),
                        label: Text(
                          provider.isSubmitting
                              ? 'Mengirim...'
                              : 'Kirim review',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
