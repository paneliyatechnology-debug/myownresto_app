part of '../main.dart';

/// Restore view controls only. Reload records using the current user's access.
class _Visit {
  final String page, filter, group, status, type;
  final DateTimeRange? range;
  final bool fullHistory;

  _Visit(StationState app)
    : page = app.page,
      filter = app.filter,
      group = app.appGroup,
      status = app.selectedStatus,
      type = app.selectedType,
      range = app.range,
      fullHistory = app.fullHistory;
}
