/// How long before a due date a reminder fires (`notifications.dueLeads`).
enum DueLead {
  oneHour(Duration(hours: 1)),
  threeHours(Duration(hours: 3)),
  oneDay(Duration(days: 1)),
  twoDays(Duration(days: 2));

  const DueLead(this.duration);

  final Duration duration;
}
