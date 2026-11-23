import 'package:drift/drift.dart';

/// Expense or income category.
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get kind => text()(); // expense | income
  TextColumn get iconName => text()();
  IntColumn get colorValue => integer()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// Financial transaction stored with integer minor units.
@TableIndex(name: 'transactions_occurred_at_idx', columns: {#occurredAt})
@TableIndex(
  name: 'transactions_type_occurred_at_idx',
  columns: {#type, #occurredAt},
)
@TableIndex(name: 'transactions_category_id_idx', columns: {#categoryId})
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get amountMinor => integer()();
  TextColumn get type => text()(); // expense | income
  IntColumn get categoryId => integer().references(Categories, #id)();
  TextColumn get title => text().withLength(min: 0, max: 120)();
  TextColumn get note => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get source =>
      text().withDefault(const Constant('manual'))(); // manual | notification
  TextColumn get idempotencyKey => text().nullable().unique()();
}

/// Monthly or category budget in minor units.
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get year => integer()();
  IntColumn get month => integer()();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  IntColumn get limitMinor => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {year, month, categoryId},
  ];
}

/// Spending reminder with independent recurrence configuration.
class Reminders extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 80)();
  TextColumn get message => text().withLength(min: 1, max: 200)();
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get hour => integer()();
  IntColumn get minute => integer()();
  TextColumn get recurrenceType =>
      text()(); // oneTime|daily|weekly|monthly|custom
  TextColumn get recurrenceJson => text().withDefault(const Constant('{}'))();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  IntColumn get snoozeMinutes => integer().nullable()();
  DateTimeColumn get oneTimeAt => dateTime().nullable()();
  DateTimeColumn get nextScheduledAt => dateTime().nullable()();
  DateTimeColumn get lastTriggeredAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// App preferences key/value store.
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
