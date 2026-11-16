enum TaskStatus {
  backlog('Backlog'),
  ready('Ready'),
  inProgress('In Progress'),
  inReview('In Review'),
  done('Done'),
  fix('Fix');

  const TaskStatus(this.label);
  final String label;
}
