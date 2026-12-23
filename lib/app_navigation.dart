import 'package:flutter/foundation.dart';

/// Shared tab request used by nested pages to switch the app's bottom navigation.
final ValueNotifier<int> appSelectedTab = ValueNotifier<int>(2);
