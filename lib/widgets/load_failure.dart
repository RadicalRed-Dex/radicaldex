import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/theme.dart';

/// Error message with a Retry button.
class LoadFailure extends StatelessWidget {
  /// Creates the error view.
  const LoadFailure({required this.message, required this.onRetry, super.key});

  /// Message shown above the button.
  final String message;

  /// Called when Retry is tapped.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: CustomThemeData.whiteColor),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: CustomThemeData.whiteColor,
              ),
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
