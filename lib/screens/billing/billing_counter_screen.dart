import 'package:flutter/material.dart';

import '../counter/billing_page.dart';

/// Legacy billing screen entry.
///
/// Prefer [CounterShell] → [BillingPage] inside LabKOT Counter.
/// Kept so older imports continue to resolve; shows the same billing queue UI.
class BillingCounterScreen extends StatelessWidget {
  const BillingCounterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: BillingPage(),
    );
  }
}
