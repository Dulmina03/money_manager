import '../../../core/utilities/money.dart';

enum BudgetStatus { ok, warning, exceeded }

class BudgetProgress {
  const BudgetProgress({required this.limit, required this.spent});

  final Money limit;
  final Money spent;

  Money get remaining {
    final left = limit.minorUnits - spent.minorUnits;
    return Money.fromMinorUnits(left < 0 ? 0 : left);
  }

  /// 0.0–1.0+ (can exceed 1 when over budget).
  double get utilization {
    if (limit.minorUnits <= 0) return spent.minorUnits > 0 ? 1.0 : 0.0;
    return spent.minorUnits / limit.minorUnits;
  }

  double get utilizationPercent => utilization * 100;

  BudgetStatus get status {
    if (spent.minorUnits > limit.minorUnits) return BudgetStatus.exceeded;
    if (utilization >= 0.8) return BudgetStatus.warning;
    return BudgetStatus.ok;
  }
}
